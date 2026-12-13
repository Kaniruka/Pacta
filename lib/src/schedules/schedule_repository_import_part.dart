part of 'schedule_repository.dart';

extension _ScheduleImport on LocalScheduleRepository {
  Future<SchedulePromotionResult> promoteLegacyCalendarBlocksImpl() async {
    await lifecycleAccess.requireActive();
    late SchedulePromotionResult result;
    await database.transaction(() async {
      result = await promoteLegacyCalendarBlocksInTransaction(
        database,
        userId: userId,
        migratedAt: _now().toUtc(),
      );
    });
    return result;
  }

  Future<CalendarImportPreview> previewCalendarImportImpl(
    CalendarImportRequest request,
  ) async {
    await lifecycleAccess.requireActive();
    final needsDeviceAlias = request.occurrences.any(
      (occurrence) =>
          calendarImportEventIsDeviceLocal(occurrence.sourceEventId) ||
          (occurrence.deviceOccurrenceId?.trim().isNotEmpty ?? false),
    );
    // Only an installation alias needs provenance, so a preview of provider
    // occurrences without a device row keeps writing nothing at all.
    final deviceProvenance = needsDeviceAlias
        ? await _importDeviceProvenance()
        : await _existingDeviceProvenance();
    final index = await _importIdentityIndex(
      deviceProvenance: deviceProvenance,
    );
    final pending = <CalendarImportCandidate>[];
    final planned = <CalendarImportAlias>[];
    final aliasUpdates = <String, List<CalendarImportAlias>>{};
    var duplicates = 0;
    var ignored = 0;
    for (final occurrence in request.occurrences) {
      final source = request.sourceFor(occurrence.sourceId);
      if (source == null) {
        ignored++;
        continue;
      }
      if (!_occursWithin(occurrence, request.from, request.to)) continue;
      if (occurrence.title.trim().isEmpty) {
        ignored++;
        continue;
      }
      final aliases = calendarImportIdentityAliases(
        source: source,
        occurrence: occurrence,
        deviceProvenance: deviceProvenance,
      );
      final legacyIdentity = _legacyIdentityKey(source.id, occurrence);
      final owner = _aliasOwner(index, aliases);
      if (owner != null ||
          (legacyIdentity != null &&
              index.legacyIdentities.contains(legacyIdentity)) ||
          _aliasesOverlap(planned, aliases)) {
        duplicates++;
        if (owner != null) {
          // The same copy got a new alias (for example a provider id on the
          // device row that produced it). Recording it never rewrites content
          // and waits for confirm, so a cancelled preview writes nothing.
          final known = index.aliasesBySchedule[owner] ?? const [];
          final learned = aliases
              .where(
                (alias) => !known.any(
                  (existing) => existing.encode() == alias.encode(),
                ),
              )
              .toList();
          if (learned.isNotEmpty) {
            aliasUpdates.putIfAbsent(owner, () => []).addAll(learned);
          }
        }
        continue;
      }
      planned.addAll(aliases);
      pending.add(
        CalendarImportCandidate(
          occurrence: occurrence,
          sourceName: source.displayName,
          identityAliases: aliases,
        ),
      );
    }
    pending.sort((left, right) {
      final byStart = left.occurrence.startsAt.compareTo(
        right.occurrence.startsAt,
      );
      if (byStart != 0) return byStart;
      return left.identityKey.compareTo(right.identityKey);
    });
    return CalendarImportPreview(
      from: request.from,
      to: request.to,
      pending: pending,
      duplicateCount: duplicates,
      ignoredCount: ignored,
      pendingAliasUpdates: aliasUpdates,
    );
  }

  Future<CalendarImportOutcome> confirmCalendarImportImpl(
    CalendarImportPreview preview,
  ) async {
    writeGate?.requireWritesAllowed();
    await lifecycleAccess.requireActive();
    final created = <Schedule>[];
    var skipped = 0;
    await database.transaction(() async {
      final index = await _importIdentityIndex(
        deviceProvenance: await _existingDeviceProvenance(),
      );
      for (final entry in preview.pendingAliasUpdates.entries) {
        await _rememberImportAliases(entry.key, entry.value, index);
      }
      for (final candidate in preview.pending) {
        final legacyIdentity = _legacyIdentityKey(
          candidate.occurrence.sourceId,
          candidate.occurrence,
        );
        final owner = _aliasOwner(index, candidate.identityAliases);
        if (owner != null ||
            (legacyIdentity != null &&
                index.legacyIdentities.contains(legacyIdentity))) {
          skipped++;
          if (owner != null) {
            await _rememberImportAliases(
              owner,
              candidate.identityAliases,
              index,
            );
          }
          continue;
        }
        final copy = _calendarCopy(candidate);
        await _saveSchedule(copy);
        index.addAliases(copy.id, candidate.identityAliases);
        created.add(copy);
      }
    });
    if (created.isNotEmpty) _markPlanChanged();
    return CalendarImportOutcome(created: created, skippedDuplicates: skipped);
  }

  Schedule _calendarCopy(CalendarImportCandidate candidate) {
    final occurrence = candidate.occurrence;
    final timestamp = _nextTimestamp();
    final allDay = occurrence.allDay;
    return Schedule(
      id: _uuid.v4(),
      title: occurrence.title.trim(),
      startsAt: occurrence.startsAt.toUtc(),
      endsAt: occurrence.endsAt.toUtc(),
      allDay: allDay,
      allDayStartDate: allDay
          ? (occurrence.allDayStartDate ?? _utcDateKey(occurrence.startsAt))
          : null,
      allDayEndDateExclusive: allDay
          ? (occurrence.allDayEndDateExclusive ??
                _utcDateKey(occurrence.endsAt))
          : null,
      origin: ScheduleOrigin.calendarImport,
      sourceIds: [occurrence.sourceId],
      sourceNames: [candidate.sourceName],
      sourceEventId: occurrence.sourceEventId,
      occurrenceId: occurrence.occurrenceId,
      eventIdentity: candidate.identityKey,
      createdAt: timestamp,
      updatedAt: timestamp,
    );
  }

  /// Persisted installation identity used to namespace device-local fallback
  /// ids.
  ///
  /// `focus_source_devices` is per-user and deliberately excluded from business
  /// snapshots, so restoring another device's data never renames this
  /// installation. Without it, a `local:` fallback id would claim a global
  /// identity that two devices' numeric calendar and event rows can share.
  Future<String?> _existingDeviceProvenance() async {
    final existing = await (database.select(
      database.focusSourceDevices,
    )..where((row) => row.userId.equals(userId))).getSingleOrNull();
    return existing?.deviceId;
  }

  Future<String> _importDeviceProvenance() async {
    final existing = await (database.select(
      database.focusSourceDevices,
    )..where((row) => row.userId.equals(userId))).getSingleOrNull();
    if (existing != null) return existing.deviceId;
    final generated = _uuid.v4();
    await database
        .into(database.focusSourceDevices)
        .insertOnConflictUpdate(
          FocusSourceDevicesCompanion.insert(
            userId: userId,
            deviceId: generated,
          ),
        );
    return generated;
  }

  /// Identities already owned by this account, indexed for skip checks.
  ///
  /// Every copy contributes all aliases it recorded, so a device-local alias and
  /// a provider alias for the same occurrence both take part in deduplication.
  Future<_ImportIdentityIndex> _importIdentityIndex({
    String? deviceProvenance,
  }) async {
    final rows = await (database.select(
      database.localSchedules,
    )..where((row) => row.userId.equals(userId))).get();
    final index = _ImportIdentityIndex();
    for (final row in rows) {
      final identity = row.eventIdentity?.trim();
      if (identity == null || identity.isEmpty) continue;
      index.addAliases(
        row.id,
        decodeCalendarImportIdentityAliases(
          identity,
          deviceProvenance: deviceProvenance,
        ),
      );
      if (row.origin != ScheduleOrigin.legacyCalendarBlock.storageValue) {
        continue;
      }
      if (calendarImportEventIsDeviceLocal(identity)) {
        continue;
      }
      for (final sourceId in _decodeStrings(row.sourceIds)) {
        index.legacyIdentities.add(
          calendarImportLegacyIdentityKey(
            sourceId: sourceId,
            rawIdentity: identity,
          ),
        );
      }
    }
    return index;
  }

  /// Copy that owns any alias of [aliases], if one already exists.
  String? _aliasOwner(
    _ImportIdentityIndex index,
    List<CalendarImportAlias> aliases,
  ) {
    for (final entry in index.aliasesBySchedule.entries) {
      if (_aliasesOverlap(entry.value, aliases)) return entry.key;
    }
    return null;
  }

  bool _aliasesOverlap(
    List<CalendarImportAlias> existing,
    List<CalendarImportAlias> incoming,
  ) {
    for (final alias in existing) {
      for (final candidate in incoming) {
        if (alias.proves(candidate)) return true;
      }
    }
    return false;
  }

  /// Records aliases learned after the copy was created.
  ///
  /// This happens when the platform assigns a provider identity to the device
  /// row that produced a device-local copy: the copy is the same arrangement, so
  /// it keeps its content (title, times, completion, notes) and only gains the
  /// alias that lets other installations skip it. The conversation is never
  /// inferred from a raw numeric id.
  Future<bool> _rememberImportAliases(
    String scheduleId,
    List<CalendarImportAlias> aliases,
    _ImportIdentityIndex index,
  ) async {
    final existing = index.aliasesBySchedule[scheduleId] ?? const [];
    final merged = _canonicalAliases([...existing, ...aliases]);
    if (merged.length == existing.length) return false;
    await (database.update(database.localSchedules)
          ..where((row) => row.id.equals(scheduleId))
          ..where((row) => row.userId.equals(userId)))
        .write(
          LocalSchedulesCompanion(
            eventIdentity: Value(encodeCalendarImportIdentity(merged)),
          ),
        );
    index.addAliases(scheduleId, merged);
    return true;
  }

  List<CalendarImportAlias> _canonicalAliases(
    Iterable<CalendarImportAlias> aliases,
  ) {
    final byEncoding = {for (final alias in aliases) alias.encode(): alias};
    final encodings = byEncoding.keys.toList()..sort();
    return [for (final encoding in encodings) byEncoding[encoding]!];
  }

  /// Raw identity left behind by the one-time legacy block promotion.
  ///
  /// Legacy copies recorded no installation provenance, so a `local:` fallback
  /// identity is not provable across devices: two installations can reuse the
  /// same numeric row id. Matching it would skip a genuine new arrangement, so
  /// only provider identities take part in legacy matching.
  String? _legacyIdentityKey(
    String sourceId,
    CalendarEventOccurrence occurrence,
  ) {
    if (calendarImportEventIsDeviceLocal(occurrence.sourceEventId)) {
      return null;
    }
    final raw = occurrence.occurrenceId.trim().isNotEmpty
        ? occurrence.occurrenceId.trim()
        : occurrence.eventIdentity.trim();
    if (raw.isEmpty) return null;
    return calendarImportLegacyIdentityKey(
      sourceId: sourceId,
      rawIdentity: raw,
    );
  }

  bool _occursWithin(
    CalendarEventOccurrence occurrence,
    DateTime from,
    DateTime to,
  ) {
    final start = occurrence.startsAt.toUtc();
    final end = occurrence.endsAt.toUtc();
    return start.isBefore(to.toUtc()) && end.isAfter(from.toUtc());
  }

  String _utcDateKey(DateTime value) {
    final utc = value.toUtc();
    return '${utc.year.toString().padLeft(4, '0')}-'
        '${utc.month.toString().padLeft(2, '0')}-'
        '${utc.day.toString().padLeft(2, '0')}';
  }
}
