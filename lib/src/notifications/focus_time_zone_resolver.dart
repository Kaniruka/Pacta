import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as timezone_data;
import 'package:timezone/timezone.dart' as timezone;

import 'reminder_plans.dart';

/// Resolves the zone a reminder's wall clock or label is rendered in.
///
/// One place owns every fallback rule: an account zone wins when set, the device
/// zone is the fallback, and an unreadable zone still yields a stable offset so
/// a later change stays detectable. Nothing here talks to a platform beyond the
/// device-zone reader.
class FocusTimeZoneResolver {
  FocusTimeZoneResolver({
    required this._now,
    this._localTimeZone,
    this._accountTimeZoneReader,
  });

  final DateTime Function() _now;
  final Future<String> Function()? _localTimeZone;
  final Future<String> Function()? _accountTimeZoneReader;
  bool _initialized = false;

  /// The zone the countdown label uses: the account zone, else the device zone.
  Future<String> focusTimerLabelTimeZoneId() async {
    try {
      final zoneId = await _accountTimeZoneReader?.call();
      if (zoneId != null && zoneId.trim().isNotEmpty) return zoneId;
    } catch (_) {
      // 读不到账号时区不该让通知正文失败。
    }
    return currentTimeZoneId();
  }

  /// The zone the National Focus reminder's wall clock is planned in.
  Future<String> nationalFocusReminderTimeZoneId() async {
    final reader = _accountTimeZoneReader;
    if (reader == null) return NationalFocusReminderPlan.defaultTimeZoneId;
    try {
      final zoneId = await reader();
      return zoneId.trim().isEmpty
          ? NationalFocusReminderPlan.defaultTimeZoneId
          : zoneId;
    } catch (_) {
      return NationalFocusReminderPlan.defaultTimeZoneId;
    }
  }

  Future<String> currentTimeZoneId() async {
    try {
      final identifier = await _localTimeZone?.call();
      if (identifier != null && identifier.isNotEmpty) return identifier;
      // Deferred import keeps the device-zone plugin out of every test host.
      return await DeviceLocalTimeZoneId.read();
    } catch (_) {
      // An unreadable zone still lets the local clock schedule the reminder;
      // the offset keeps a zone change detectable.
      final offset = _now().timeZoneOffset;
      final sign = offset.isNegative ? '-' : '+';
      final hours = offset.inHours.abs().toString().padLeft(2, '0');
      final minutes = (offset.inMinutes.abs() % 60).toString().padLeft(2, '0');
      return 'UTC$sign$hours:$minutes';
    }
  }

  /// The countdown label of a scheduled end, rendered in the display zone.
  Future<String> focusTimerEndsAtLabel(
    DateTime endsAt, {
    required bool preparing,
  }) async {
    final timeZoneId = await focusTimerLabelTimeZoneId();
    final local = timezone.TZDateTime.from(
      endsAt.toUtc(),
      locationForTimeZone(timeZoneId),
    );
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    final clock = '$hour:$minute';
    return preparing ? '预计 $clock 进入专注' : '预计 $clock 结束';
  }

  timezone.Location locationForTimeZone(String timeZoneId) {
    if (!_initialized) {
      timezone_data.initializeTimeZones();
      _initialized = true;
    }
    try {
      return timezone.getLocation(timeZoneId);
    } catch (_) {
      // An unlisted identifier such as the emulator's "GMT" keeps the device
      // location that initialize() resolved; UTC is the last resort.
      try {
        return timezone.local;
      } catch (_) {
        return timezone.getLocation('Etc/UTC');
      }
    }
  }
}

/// The device's IANA time zone, read through the platform plugin.
///
/// Thin indirection so the orchestrator can fall back to a UTC-offset key when
/// the host cannot report one, without importing the plugin everywhere.
abstract final class DeviceLocalTimeZoneId {
  static Future<String> read() async {
    return (await FlutterTimezone.getLocalTimezone()).identifier;
  }
}
