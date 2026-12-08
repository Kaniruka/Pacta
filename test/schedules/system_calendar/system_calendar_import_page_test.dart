import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/schedules/system_calendar/system_calendar_import_page.dart';
import 'package:pacta/src/schedules/system_calendar/system_calendar_models.dart';
import 'package:pacta/src/schedules/system_calendar/system_calendar_repository.dart';

import '../../support/fake_calendar_provider.dart';

void main() {
  late LocalSystemCalendarImportRepository repository;

  setUp(() {
    repository = LocalSystemCalendarImportRepository(
      provider: FakeCalendarProvider.unsupported(),
    );
  });

  tearDown(() async {});

  testWidgets(
    'Windows states that reading the system calendar is unavailable',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: SystemCalendarImportPage(
            repository: repository,
            isAndroid: false,
            displayTimeZoneIdLoader: () async => 'Etc/UTC',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Windows 暂不支持读取系统日历'), findsOneWidget);
      expect(find.text('导入系统日历'), findsNothing);
      expect(find.text('刷新本机日历'), findsNothing);
    },
  );

  testWidgets('Android offers the manual import entry and no refresh control', (
    tester,
  ) async {
    repository = LocalSystemCalendarImportRepository(
      provider: FakeCalendarProvider(
        sources: const [],
        permission: CalendarPermissionState.granted,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: SystemCalendarImportPage(
          repository: repository,
          isAndroid: true,
          displayTimeZoneIdLoader: () async => 'Etc/UTC',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('导入系统日历'), findsOneWidget);
    expect(find.text('已允许读取日历'), findsOneWidget);
    expect(find.text('刷新本机日历'), findsNothing);
  });

  testWidgets('未授权日历时说明原因并保留核心功能提示', (tester) async {
    repository = LocalSystemCalendarImportRepository(
      provider: FakeCalendarProvider(
        sources: const [],
        permission: CalendarPermissionState.denied,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: SystemCalendarImportPage(
          repository: repository,
          isAndroid: true,
          displayTimeZoneIdLoader: () async => 'Etc/UTC',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('设备日历权限已关闭'), findsOneWidget);
    expect(find.textContaining('其他功能'), findsOneWidget);
    expect(find.text('导入系统日历'), findsOneWidget);
  });

  testWidgets('撤销设备权限后提供系统设置入口且没有来源删除入口', (tester) async {
    final provider = FakeCalendarProvider(
      sources: const [
        CalendarSource(
          id: 'revoked-source',
          displayName: '权限撤销日历',
          timeZoneId: 'Asia/Shanghai',
          localCalendarId: '9',
        ),
      ],
      permission: CalendarPermissionState.granted,
      events: [
        CalendarEventOccurrence(
          sourceId: 'revoked-source',
          sourceEventId: 'event-one@example.com',
          occurrenceId: 'event-one@example.com@1',
          eventIdentity: 'event-one@example.com@1',
          title: '仍保留的缓存活动',
          startsAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
          endsAt: DateTime.now().toUtc().add(const Duration(hours: 2)),
          allDay: false,
          availability: CalendarAvailability.busy,
          timeZoneId: 'Asia/Shanghai',
        ),
      ],
    );
    repository = LocalSystemCalendarImportRepository(provider: provider);
    provider.permission = CalendarPermissionState.denied;

    await tester.pumpWidget(
      MaterialApp(
        home: SystemCalendarImportPage(
          repository: repository,
          isAndroid: true,
          displayTimeZoneIdLoader: () async => 'Etc/UTC',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('设备日历权限已关闭'), findsOneWidget);
    expect(find.text('去系统设置开启日历权限'), findsOneWidget);
  });
}
