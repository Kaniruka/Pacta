import '../../auth/user_lifecycle.dart';
import 'system_calendar_models.dart';
import 'system_calendar_provider.dart';

/// Read-only access to the platform calendar for one-time import.
///
/// The source calendar is never written; nothing is cached or continuously
/// synced. Imported copies live in [ScheduleRepository] and ignore later source
/// changes.
abstract interface class SystemCalendarImportRepository {
  Future<CalendarImportState> loadImportState();
  Future<CalendarImportState> requestAccess();

  /// Reads raw occurrences for a manual import preview.
  ///
  /// Read-only: the platform supplies instances inside [from]..[to] and Pacta
  /// writes nothing here. Repeated instances arrive as separate occurrences.
  Future<List<CalendarEventOccurrence>> readOccurrences({
    required Set<String> sourceIds,
    required DateTime from,
    required DateTime to,
  });
}

class UnavailableSystemCalendarImportRepository
    implements SystemCalendarImportRepository {
  const UnavailableSystemCalendarImportRepository();

  @override
  Future<CalendarImportState> loadImportState() async =>
      const CalendarImportState(
        permission: CalendarPermissionState.unsupported,
        availableSources: [],
      );

  @override
  Future<CalendarImportState> requestAccess() => loadImportState();

  @override
  Future<List<CalendarEventOccurrence>> readOccurrences({
    required Set<String> sourceIds,
    required DateTime from,
    required DateTime to,
  }) async => throw UnsupportedError('当前日历功能暂不可用。');
}

class LocalSystemCalendarImportRepository
    implements SystemCalendarImportRepository {
  const LocalSystemCalendarImportRepository({
    required this.provider,
    this.lifecycleAccess = const AlwaysActiveUserLifecycleAccess(),
  });

  final CalendarProvider provider;
  final UserLifecycleAccess lifecycleAccess;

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
          }
        }
      } catch (_) {
        permission = CalendarPermissionState.unknown;
      }
    }
    return CalendarImportState(
      permission: permission,
      availableSources: availableSources,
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
}
