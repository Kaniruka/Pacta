import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/notifications/device_permission_gateway.dart';
import 'package:pacta/src/schedules/system_calendar/system_calendar_import_page.dart';
import 'package:pacta/src/schedules/system_calendar/system_calendar_models.dart';
import 'package:pacta/src/schedules/system_calendar/system_calendar_repository.dart';

import '../../support/fake_calendar_provider.dart';

void main() {
  late LocalSystemCalendarImportRepository repository;

  setUp(() {
    repository = LocalSystemCalendarImportRepository(
      provider: FakeCalendarProvider(
        sources: const [],
        permission: CalendarPermissionState.denied,
      ),
    );
  });

  tearDown(() async {});

  testWidgets(
    'a denied calendar permission still reaches the system settings',
    (tester) async {
      final gateway = _RecordingPermissionGateway();
      await tester.pumpWidget(
        MaterialApp(
          home: SystemCalendarImportPage(
            repository: repository,
            isAndroid: true,
            displayTimeZoneIdLoader: () async => 'Etc/UTC',
            permissionGateway: gateway,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('设备日历权限已关闭'), findsOneWidget);
      final settingsButton = find.byKey(
        const Key('calendar-open-system-settings'),
      );
      expect(settingsButton, findsOneWidget);

      await tester.tap(settingsButton);
      await tester.pumpAndSettle();

      expect(gateway.appSettingsOpened, 1);
    },
  );
}

class _RecordingPermissionGateway implements DevicePermissionGateway {
  int appSettingsOpened = 0;

  @override
  Future<void> openAppSettings() async {
    appSettingsOpened++;
  }

  @override
  Future<void> openNotificationSettings() async {}
}
