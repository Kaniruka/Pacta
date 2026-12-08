import 'package:flutter_timezone/flutter_timezone.dart';

/// The device's IANA time zone, read through the platform plugin.
///
/// Thin indirection so the orchestrator can fall back to a UTC-offset key when
/// the host cannot report one, without importing the plugin everywhere.
abstract final class DeviceLocalTimeZoneId {
  static Future<String> read() async {
    return (await FlutterTimezone.getLocalTimezone()).identifier;
  }
}
