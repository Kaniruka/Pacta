/// Availability reported by the source calendar. Unknown states count as busy.
enum CalendarAvailability {
  busy,
  free,
  tentative,
  unknown;

  static CalendarAvailability fromName(Object? value) => values.firstWhere(
    (availability) => availability.name == value,
    orElse: () => CalendarAvailability.unknown,
  );
}

enum CalendarPermissionState { granted, denied, unknown, unsupported }

class CalendarSource {
  const CalendarSource({
    required this.id,
    required this.displayName,
    required this.timeZoneId,
    this.localCalendarId,
  });

  /// A stable, opaque identifier shared by devices for the same calendar.
  final String id;
  final String displayName;
  final String timeZoneId;

  /// Android Calendar Provider's local row id. Never sent to the remote store.
  final String? localCalendarId;
}

class CalendarEventOccurrence {
  const CalendarEventOccurrence({
    required this.sourceId,
    required this.sourceEventId,
    required this.occurrenceId,
    required this.eventIdentity,
    required this.title,
    required this.startsAt,
    required this.endsAt,
    required this.allDay,
    required this.availability,
    required this.timeZoneId,
    this.allDayStartDate,
    this.allDayEndDateExclusive,
    this.deviceOccurrenceId,
    this.isRecurring = false,
  });

  final String sourceId;
  final String sourceEventId;

  /// Stable within a source, including the original instance time for repeats.
  final String occurrenceId;

  /// Source-independent key used to collapse the same imported occurrence.
  final String eventIdentity;

  /// Device-local occurrence identity from the platform's own rows.
  ///
  /// Android reports the event row here, plus the original instance start for a
  /// recurring event or exception. They survive a provider identity appearing
  /// later on that same row, so an import can prove continuity on this
  /// installation. The value is never shared across devices and never used
  /// without the installation identity.
  final String? deviceOccurrenceId;

  /// Whether the source event repeats or is one occurrence of a series.
  ///
  /// A single event's identity is the provider id or device row alone: moving it
  /// must keep the same owned copy. Only a recurring occurrence names its start.
  final bool isRecurring;
  final String title;
  final DateTime startsAt;
  final DateTime endsAt;
  final bool allDay;
  final String? allDayStartDate;
  final String? allDayEndDateExclusive;
  final CalendarAvailability availability;
  final String timeZoneId;
}

/// Read-only view of the platform calendar's permission and sources.
class CalendarImportState {
  const CalendarImportState({
    required this.permission,
    required this.availableSources,
  });

  final CalendarPermissionState permission;
  final List<CalendarSource> availableSources;
}
