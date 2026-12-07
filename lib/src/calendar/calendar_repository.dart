import 'dart:async';

import 'package:drift/drift.dart';

import '../auth/user_lifecycle.dart';
import '../tasks/task_database.dart';
import 'calendar_models.dart';
import 'calendar_provider.dart';

abstract interface class CalendarRepository {
  Future<CalendarImportState> loadImportState();
  Future<CalendarImportState> requestAccess();
  Future<CalendarImportResult> importCalendars(Set<String> sourceIds);

  /// Reads raw occurrences for a manual import preview.
  ///
  /// Read-only: the platform supplies instances inside [from]..[to] and Pacta
  /// writes nothing here. Repeated instances arrive as separate occurrences.
  Future<List<CalendarEventOccurrence>> readOccurrences({
    required Set<String> sourceIds,
    required DateTime from,
    required DateTime to,
  });
  Future<void> removeSources(Set<String> sourceIds);
  Future<CalendarAgenda> getAgenda({
    required DateTime from,
    required DateTime to,
  });
  Stream<CalendarAgenda> watchAgenda({
    required DateTime from,
    required DateTime to,
  });
  Future<void> refreshLocalSources();
  Future<void> dispose();
}

class UnavailableCalendarRepository implements CalendarRepository {
  const UnavailableCalendarRepository();

  @override
  Future<CalendarImportState> loadImportState() async =>
      const CalendarImportState(
        permission: CalendarPermissionState.unsupported,
        availableSources: [],
        importedSources: [],
      );

  @override
  Future<CalendarImportState> requestAccess() => loadImportState();

  @override
  Future<CalendarImportResult> importCalendars(Set<String> sourceIds) async =>
      throw UnsupportedError('当前日历功能暂不可用。');

  @override
  Future<List<CalendarEventOccurrence>> readOccurrences({
    required Set<String> sourceIds,
    required DateTime from,
    required DateTime to,
  }) async => throw UnsupportedError('当前日历功能暂不可用。');

  @override
  Future<void> removeSources(Set<String> sourceIds) async =>
      throw UnsupportedError('当前日历功能暂不可用。');

  @override
  Future<CalendarAgenda> getAgenda({
    required DateTime from,
    required DateTime to,
  }) async => CalendarAgenda(blocks: const [], from: from, to: to);

  @override
  Stream<CalendarAgenda> watchAgenda({
    required DateTime from,
    required DateTime to,
  }) async* {
    yield CalendarAgenda(blocks: const [], from: from, to: to);
  }

  @override
  Future<void> refreshLocalSources() async {}

  @override
  Future<void> dispose() async {}
}

class LocalCalendarRepository implements CalendarRepository {
  LocalCalendarRepository({
    required this.database,
    required this.userId,
    required this.provider,
    UserLifecycleAccess? lifecycleAccess,
    DateTime Function()? now,
  }) : lifecycleAccess =
           lifecycleAccess ?? const AlwaysActiveUserLifecycleAccess(),
       _now = now ?? DateTime.now;

  final PactaDatabase database;
  final String userId;
  final CalendarProvider provider;
  final UserLifecycleAccess lifecycleAccess;
  final DateTime Function() _now;
  final _changes = StreamController<void>.broadcast();

  @override
  Future<CalendarImportState> loadImportState() =>
      _loadImportState(requestPermission: false);

  @override
  Future<CalendarImportState> requestAccess() =>
      _loadImportState(requestPermission: true);

  Future<CalendarImportState> _loadImportState({
    required bool requestPermission,
  }) async {
    var permission = CalendarPermissionState.unsupported;
    var availableSources = const <CalendarSource>[];
    if (provider.isSupported) {
      try {
        permission = requestPermission
            ? await provider.requestPermission()
            : await provider.permissionStatus();
        if (permission == CalendarPermissionState.granted) {
          try {
            availableSources = await provider.listCalendars();
          } catch (_) {
            permission = CalendarPermissionState.unknown;
            await _setSelectedSourcesStale();
          }
        } else {
          await _setSelectedSourcesStale();
        }
      } catch (_) {
        permission = CalendarPermissionState.unknown;
        await _setSelectedSourcesStale();
      }
    }
    final importedSources = provider.isSupported
        ? await _selectedSources()
        : await _allSources();
    return CalendarImportState(
      permission: permission,
      availableSources: availableSources,
      importedSources: importedSources,
      hasPendingUpdates: await _hasPendingUpdates(),
    );
  }

  @override
  Future<CalendarImportResult> importCalendars(Set<String> sourceIds) async {
    await lifecycleAccess.requireActive();
    if (!provider.isSupported) {
      throw UnsupportedError('请在 Android 设备上选择系统日历。');
    }
    if (sourceIds.isEmpty) {
      return const CalendarImportResult(importedOccurrences: 0, synced: false);
    }
    CalendarPermissionState permission;
    try {
      permission = await provider.permissionStatus();
    } catch (_) {
      await _setSelectedSourcesStale();
      throw StateError('日历权限状态暂不可用。');
    }
    if (permission != CalendarPermissionState.granted) {
      await _setSelectedSourcesStale();
      throw StateError('尚未获得读取日历权限。');
    }

    List<CalendarSource> available;
    try {
      available = await provider.listCalendars();
    } catch (_) {
      await _setSelectedSourcesStale();
      throw StateError('系统日历暂时无法读取。');
    }
    final selected = [
      for (final source in available)
        if (sourceIds.contains(source.id)) source,
    ];
    if (selected.length != sourceIds.length) {
      throw ArgumentError('所选日历已不可用，请重新选择。');
    }

    final importAt = _now().toUtc();
    await database.transaction(() async {
      for (final source in selected) {
        await _saveSource(
          source,
          isSelected: true,
          isDeleted: false,
          isStale: true,
          updatedAt: importAt,
        );
      }
    });
    await _publish();

    await refreshLocalSources();
    final range = _readRange();
    final eventRows = await (database.select(
      database.localCalendarBlocks,
    )..where((event) => event.userId.equals(userId))).get();
    final importedCount = eventRows
        .map(_occurrenceFromRow)
        .where(
          (event) =>
              sourceIds.contains(event.sourceId) &&
              _overlaps(event, range.from, range.to),
        )
        .length;
    final currentSources = await _selectedSources();
    return CalendarImportResult(
      importedOccurrences: importedCount,
      synced: false,
      isStale: currentSources.any(
        (source) => sourceIds.contains(source.id) && source.isStale,
      ),
    );
  }

  @override
  Future<List<CalendarEventOccurrence>> readOccurrences({
    required Set<String> sourceIds,
    required DateTime from,
    required DateTime to,
  }) async {
    await lifecycleAccess.requireActive();
    if (sourceIds.isEmpty || !to.isAfter(from)) return const [];
    if (!provider.isSupported) {
      throw UnsupportedError('当前平台不支持读取系统日历。');
    }
    if (await provider.permissionStatus() != CalendarPermissionState.granted) {
      throw StateError('尚未获得读取日历权限。');
    }
    final available = {
      for (final source in await provider.listCalendars()) source.id,
    };
    if (!sourceIds.every(available.contains)) {
      throw ArgumentError('所选日历已不可用，请重新选择。');
    }
    return provider.readEvents(sourceIds: sourceIds, from: from, to: to);
  }

  @override
  Future<void> removeSources(Set<String> sourceIds) async {
    await lifecycleAccess.requireActive();
    if (sourceIds.isEmpty) return;
    if (!provider.isSupported) {
      throw UnsupportedError('请在 Android 设备上管理系统日历来源。');
    }
    final selected = await _selectedSourceRows();
    final selectedIds = {
      for (final source in selected)
        if (sourceIds.contains(source.sourceId)) source.sourceId,
    };
    if (selectedIds.isEmpty) return;

    await database.transaction(() => _deleteLocalSourceRows(selectedIds));
    await _publish();
  }

  @override
  Future<CalendarAgenda> getAgenda({
    required DateTime from,
    required DateTime to,
  }) async {
    final sourceRows = await (database.select(
      database.localCalendarSources,
    )..where((source) => source.userId.equals(userId))).get();
    final sourceNames = {
      for (final row in sourceRows) row.sourceId: row.displayName,
    };
    final isStale = sourceRows.any(
      (source) => source.isStale || source.isDeleted,
    );
    final eventRows =
        await (database.select(database.localCalendarBlocks)
              ..where((event) => event.userId.equals(userId))
              ..orderBy([(event) => OrderingTerm(expression: event.startsAt)]))
            .get();
    final byIdentity = <String, CalendarBlock>{};
    for (final row in eventRows) {
      final event = _occurrenceFromRow(row);
      if (!_overlaps(event, from, to)) continue;
      final current = byIdentity[event.eventIdentity];
      if (current == null) {
        byIdentity[event.eventIdentity] = CalendarBlock(
          sourceIds: [event.sourceId],
          sourceNames: [sourceNames[event.sourceId] ?? '日历'],
          sourceEventId: event.sourceEventId,
          occurrenceId: event.occurrenceId,
          eventIdentity: event.eventIdentity,
          title: event.title,
          startsAt: event.startsAt,
          endsAt: event.endsAt,
          allDay: event.allDay,
          allDayStartDate: event.allDayStartDate,
          allDayEndDateExclusive: event.allDayEndDateExclusive,
          availability: event.availability,
          timeZoneId: event.timeZoneId,
        );
      } else if (!current.sourceIds.contains(event.sourceId)) {
        byIdentity[event.eventIdentity] = current.withSource(
          sourceId: event.sourceId,
          sourceName: sourceNames[event.sourceId] ?? '日历',
        );
      }
    }
    final blocks = byIdentity.values.toList()
      ..sort((left, right) {
        final leftStart = left.allDay
            ? DateTime.parse('${left.allDayStartDate}T00:00:00Z')
            : left.startsAt;
        final rightStart = right.allDay
            ? DateTime.parse('${right.allDayStartDate}T00:00:00Z')
            : right.startsAt;
        return leftStart.compareTo(rightStart);
      });
    return CalendarAgenda(blocks: blocks, from: from, to: to, isStale: isStale);
  }

  @override
  Stream<CalendarAgenda> watchAgenda({
    required DateTime from,
    required DateTime to,
  }) async* {
    yield await getAgenda(from: from, to: to);
    await for (final _ in _changes.stream) {
      yield await getAgenda(from: from, to: to);
    }
  }

  @override
  Future<void> refreshLocalSources() async {
    if (await lifecycleAccess.isSuspended()) return;
    if (provider.isSupported) await _refreshSelectedSources();
    await _publish();
  }

  Future<Map<String, List<CalendarEventOccurrence>>>
  _refreshSelectedSources() async {
    final selected = await _selectedSourceRows();
    if (selected.isEmpty) return {};

    CalendarPermissionState permission;
    try {
      permission = await provider.permissionStatus();
    } catch (_) {
      await _setSelectedSourcesStale();
      return {};
    }
    if (permission != CalendarPermissionState.granted) {
      await _setSelectedSourcesStale();
      return {};
    }

    List<CalendarSource> available;
    try {
      available = await provider.listCalendars();
    } catch (_) {
      await _setSelectedSourcesStale();
      return {};
    }
    final availableById = {for (final source in available) source.id: source};
    final range = _readRange();
    final refreshed = <String, List<CalendarEventOccurrence>>{};

    for (final localSource in selected) {
      final source = availableById[localSource.sourceId];
      if (source == null) {
        await database.transaction(
          () => _markSourceDeleted(localSource.sourceId),
        );
        continue;
      }
      try {
        final events = await provider.readEvents(
          sourceIds: {source.id},
          from: range.from,
          to: range.to,
        );
        for (final event in events) {
          if (event.sourceId != source.id) {
            throw StateError('系统日历返回了其他来源的活动。');
          }
          _validateOccurrence(event);
        }
        final inRange = events
            .where((event) => _overlaps(event, range.from, range.to))
            .toList();
        await database.transaction(() async {
          await _saveSource(
            source,
            isSelected: true,
            isStale: false,
            isDeleted: false,
            updatedAt: _now().toUtc(),
          );
          await _replaceLocalEventsInRange(
            source.id,
            inRange,
            from: range.from,
            to: range.to,
          );
        });
        refreshed[source.id] = inRange;
      } catch (_) {
        await _setSourcesStale({source.id});
      }
    }
    await _publish();
    return refreshed;
  }

  Future<void> _replaceLocalEventsInRange(
    String sourceId,
    List<CalendarEventOccurrence> events, {
    required DateTime from,
    required DateTime to,
  }) async {
    final existingRows =
        await (database.select(database.localCalendarBlocks)..where(
              (event) =>
                  event.userId.equals(userId) & event.sourceId.equals(sourceId),
            ))
            .get();
    final currentIds = {for (final event in events) event.occurrenceId};
    for (final row in existingRows) {
      final event = _occurrenceFromRow(row);
      if (_overlaps(event, from, to) &&
          !currentIds.contains(event.occurrenceId)) {
        await (database.delete(database.localCalendarBlocks)..where(
              (candidate) =>
                  candidate.userId.equals(userId) &
                  candidate.sourceId.equals(sourceId) &
                  candidate.occurrenceId.equals(event.occurrenceId),
            ))
            .go();
      }
    }
    for (final event in events) {
      await _saveEvent(event, updatedAt: _now().toUtc());
    }
  }

  ({DateTime from, DateTime to}) _readRange() {
    final now = _now();
    final today = DateTime(now.year, now.month, now.day);
    return (
      from: today.subtract(const Duration(days: 30)),
      to: today.add(const Duration(days: 91)),
    );
  }

  Future<List<CalendarSource>> _selectedSources() async {
    final rows = await _selectedSourceRows();
    return [for (final row in rows) _sourceFromRow(row)];
  }

  Future<List<CalendarSource>> _allSources() async {
    final rows =
        await (database.select(database.localCalendarSources)
              ..where((source) => source.userId.equals(userId))
              ..where((source) => source.isDeleted.equals(false))
              ..orderBy([
                (source) => OrderingTerm(expression: source.displayName),
              ]))
            .get();
    return [for (final row in rows) _sourceFromRow(row)];
  }

  Future<List<LocalCalendarSource>> _localSourceRows() => (database.select(
    database.localCalendarSources,
  )..where((source) => source.userId.equals(userId))).get();

  Future<List<LocalCalendarSource>> _selectedSourceRows() =>
      (database.select(database.localCalendarSources)
            ..where((source) => source.userId.equals(userId))
            ..where((source) => source.isSelected.equals(true))
            ..where((source) => source.isDeleted.equals(false))
            ..orderBy([
              (source) => OrderingTerm(expression: source.displayName),
            ]))
          .get();

  Future<bool> _hasPendingUpdates() async => (await _localSourceRows()).any(
    (source) => source.isStale || source.isDeleted,
  );

  Future<void> _setSelectedSourcesStale() async {
    final sources = await _selectedSourceRows();
    await _setSourcesStale({for (final source in sources) source.sourceId});
  }

  Future<void> _setSourcesStale(Set<String> sourceIds) async {
    if (sourceIds.isEmpty) return;
    await (database.update(database.localCalendarSources)..where(
          (source) =>
              source.userId.equals(userId) & source.sourceId.isIn(sourceIds),
        ))
        .write(
          LocalCalendarSourcesCompanion(
            isStale: const Value(true),
            updatedAt: Value(_now().toUtc()),
          ),
        );
  }

  Future<void> _markSourceDeleted(String sourceId) async {
    await (database.delete(database.localCalendarBlocks)..where(
          (event) =>
              event.userId.equals(userId) & event.sourceId.equals(sourceId),
        ))
        .go();
    await (database.update(database.localCalendarSources)..where(
          (source) =>
              source.userId.equals(userId) & source.sourceId.equals(sourceId),
        ))
        .write(
          LocalCalendarSourcesCompanion(
            isSelected: const Value(false),
            isStale: const Value(false),
            isDeleted: const Value(true),
            updatedAt: Value(_now().toUtc()),
          ),
        );
  }

  Future<void> _deleteLocalSourceRows(Set<String> sourceIds) async {
    if (sourceIds.isEmpty) return;
    await (database.delete(database.localCalendarBlocks)..where(
          (event) =>
              event.userId.equals(userId) & event.sourceId.isIn(sourceIds),
        ))
        .go();
    await (database.delete(database.localCalendarSources)..where(
          (source) =>
              source.userId.equals(userId) & source.sourceId.isIn(sourceIds),
        ))
        .go();
  }

  Future<void> _saveSource(
    CalendarSource source, {
    bool? isSelected,
    bool? isStale,
    bool? isDeleted,
    required DateTime updatedAt,
  }) async {
    final existing =
        await (database.select(database.localCalendarSources)
              ..where((row) => row.userId.equals(userId))
              ..where((row) => row.sourceId.equals(source.id)))
            .getSingleOrNull();
    await database
        .into(database.localCalendarSources)
        .insertOnConflictUpdate(
          LocalCalendarSourcesCompanion.insert(
            userId: userId,
            sourceId: source.id,
            displayName: source.displayName,
            timeZoneId: source.timeZoneId,
            localCalendarId: Value(
              source.localCalendarId ?? existing?.localCalendarId,
            ),
            isSelected: Value(isSelected ?? existing?.isSelected ?? false),
            isStale: Value(isStale ?? source.isStale),
            isDeleted: Value(isDeleted ?? existing?.isDeleted ?? false),
            updatedAt: updatedAt,
          ),
        );
  }

  Future<void> _saveEvent(
    CalendarEventOccurrence event, {
    required DateTime updatedAt,
  }) async {
    await database
        .into(database.localCalendarBlocks)
        .insertOnConflictUpdate(
          LocalCalendarBlocksCompanion.insert(
            userId: userId,
            sourceId: event.sourceId,
            sourceEventId: event.sourceEventId,
            occurrenceId: event.occurrenceId,
            eventIdentity: event.eventIdentity,
            title: event.title,
            startsAt: event.startsAt.toUtc(),
            endsAt: event.endsAt.toUtc(),
            allDay: Value(event.allDay),
            allDayStartDate: Value(event.allDayStartDate),
            allDayEndDateExclusive: Value(event.allDayEndDateExclusive),
            availability: event.availability.name,
            timeZoneId: event.timeZoneId,
            updatedAt: updatedAt,
          ),
        );
  }

  Future<void> _publish() async {
    if (!_changes.isClosed) _changes.add(null);
  }

  void _validateOccurrence(CalendarEventOccurrence event) {
    if (event.sourceId.isEmpty ||
        event.sourceEventId.isEmpty ||
        event.occurrenceId.isEmpty ||
        event.eventIdentity.isEmpty ||
        event.title.trim().isEmpty ||
        !event.endsAt.isAfter(event.startsAt)) {
      throw ArgumentError('日历块缺少来源、标题或有效时间。');
    }
    if (event.allDay &&
        (event.allDayStartDate == null ||
            event.allDayEndDateExclusive == null ||
            event.allDayEndDateExclusive!.compareTo(event.allDayStartDate!) <=
                0)) {
      throw ArgumentError('全天日历块必须提供有效的原始日期范围。');
    }
  }

  bool _overlaps(CalendarEventOccurrence event, DateTime from, DateTime to) {
    if (event.allDay) {
      final fromDate = _dateKey(from);
      final toDate = _dateKey(to);
      return event.allDayStartDate!.compareTo(toDate) < 0 &&
          event.allDayEndDateExclusive!.compareTo(fromDate) > 0;
    }
    return event.startsAt.isBefore(to) && event.endsAt.isAfter(from);
  }

  CalendarSource _sourceFromRow(LocalCalendarSource row) => CalendarSource(
    id: row.sourceId,
    displayName: row.displayName,
    timeZoneId: row.timeZoneId,
    localCalendarId: row.localCalendarId,
    isStale: row.isStale,
  );

  CalendarEventOccurrence _occurrenceFromRow(LocalCalendarBlock row) =>
      CalendarEventOccurrence(
        sourceId: row.sourceId,
        sourceEventId: row.sourceEventId,
        occurrenceId: row.occurrenceId,
        eventIdentity: row.eventIdentity,
        title: row.title,
        startsAt: row.startsAt.toUtc(),
        endsAt: row.endsAt.toUtc(),
        allDay: row.allDay,
        allDayStartDate: row.allDayStartDate,
        allDayEndDateExclusive: row.allDayEndDateExclusive,
        availability: CalendarAvailability.fromName(row.availability),
        timeZoneId: row.timeZoneId,
      );

  @override
  Future<void> dispose() async => _changes.close();
}

String _dateKey(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';
