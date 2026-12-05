import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/notifications/device_permission_gateway.dart';
import 'package:pacta/src/notifications/focus_device_preferences.dart';
import 'package:pacta/src/notifications/focus_notification_service.dart';
import 'package:pacta/src/notifications/focus_notification_settings_page.dart';
import 'package:pacta/src/theme/pacta_icon_sizes.dart';
import 'package:pacta/src/theme/pacta_theme.dart';
import 'package:pacta/src/ui/pacta_grouped_list.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('三个分组覆盖后台权限、专注通知与定时提醒', (tester) async {
    final service = FocusNotificationService(
      preferencesStore: FocusDevicePreferencesStore(
        await SharedPreferences.getInstance(),
      ),
      windowsChannel: const MethodChannel('sections_test/notifications'),
    );
    addTearDown(service.dispose);
    final permissions = _RecordingPermissionGateway();
    final battery = _RecordingBatteryGateway();

    await _pumpPage(
      tester,
      FocusNotificationSettingsPage(
        service: service,
        isAndroid: true,
        permissionGateway: permissions,
        batteryOptimizationGateway: battery,
        calendarSourcesBuilder: (_) => Scaffold(
          appBar: AppBar(title: const Text('日历来源占位页')),
          body: const SizedBox.shrink(),
        ),
      ),
    );

    // 分组标题就是合并后页面的大纲：三个蓝色标题，各带一块分组列表。
    for (final section in ['后台运行与系统权限', '后台倒计时与专注通知', '定时提醒']) {
      expect(find.text(section), findsOneWidget, reason: section);
    }
    expect(find.byType(PactaSectionHeader), findsNWidgets(3));
    expect(find.byType(PactaGroupedList), findsNWidgets(3));

    // 第一组：通知、精确闹钟、后台运行白名单与系统日历只读导入。
    for (final row in ['系统通知权限', '精确提醒（闹钟）', '后台运行', '系统日历只读导入']) {
      expect(find.text(row), findsOneWidget, reason: row);
    }
    expect(find.byKey(const Key('open-notification-settings')), findsOneWidget);
    expect(
      find.byKey(const Key('open-battery-optimization-settings')),
      findsOneWidget,
    );

    // 权限状态是行尾胶囊，入口是整行点击：副标题里不再内嵌任何按钮。
    expect(find.text('已开启'), findsOneWidget);
    expect(find.text('已允许'), findsOneWidget);
    expect(find.text('建议开启'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(ListTile),
        matching: find.byType(TextButton),
      ),
      findsNothing,
      reason: '整行可点后，ListTile.subtitle 不得再放跳转按钮',
    );
    // M3 Expressive 分段卡片：组内相邻行之间不再有 1dp 分隔线，也没有任何
    // 缩进细线把卡片割裂成碎片；每行各自成段，段间只留 2dp 透明间隙。
    expect(find.byType(Divider), findsNothing);
    final firstGroup = find.byType(PactaGroupedList).first;
    final segments = find.descendant(
      of: firstGroup,
      matching: find.byType(Material),
    );
    final rowsInGroup = find.descendant(
      of: firstGroup,
      matching: find.byType(ListTile),
    );
    expect(
      segments.evaluate().length,
      rowsInGroup.evaluate().length,
      reason: '分组内每一行各自成段，段数与行数一致',
    );
    expect(segments.evaluate(), isNotEmpty);
    for (var index = 1; index < segments.evaluate().length; index++) {
      final previous = tester.getRect(segments.at(index - 1));
      final current = tester.getRect(segments.at(index));
      expect(
        current.top - previous.bottom,
        moreOrLessEquals(2, epsilon: 0.01),
        reason: '第 $index 段与上一段之间是 2dp 透明间隙，不是缩进细线',
      );
    }

    // 第二组：后台倒计时与专注流程通知。
    expect(find.text('显示后台倒计时'), findsOneWidget);
    expect(find.text('专注流程通知'), findsOneWidget);

    // 第三组：国策待确认提醒与每天打开 Pacta 及各自时间。
    expect(find.text('国策待确认提醒'), findsOneWidget);
    expect(
      find.byKey(const Key('national-focus-reminder-time')),
      findsOneWidget,
    );
    expect(find.text('每天打开 Pacta'), findsOneWidget);
    expect(find.byKey(const Key('daily-open-reminder-time')), findsOneWidget);

    // 日程提醒副标题说明提醒来自日程中的设置，不再同义反复。
    expect(find.text('按日程中设置的提醒时间通知；不受专注流程通知开关影响。'), findsOneWidget);
    expect(
      find.text('安排上设了提醒就到点提醒；不受专注流程通知开关影响。'),
      findsNothing,
      reason: '同义反复的旧副标题必须删除',
    );

    // 5 行顺序保持不变：开关与各自时间行仍是平级分段，不缩进。
    final orderedRows = <Finder>[
      find.text('日程提醒'),
      find.text('国策待确认提醒'),
      find.byKey(const Key('national-focus-reminder-time')),
      find.text('每天打开 Pacta'),
      find.byKey(const Key('daily-open-reminder-time')),
    ];
    final orderedTops = [
      for (final row in orderedRows) tester.getTopLeft(row).dy,
    ];
    for (var index = 1; index < orderedTops.length; index++) {
      expect(
        orderedTops[index],
        greaterThan(orderedTops[index - 1]),
        reason: '定时提醒分组保持现有 5 行顺序',
      );
    }

    // 分组之间必须留出至少 8dp，避免两块白卡粘连。
    final groups = find.byType(PactaGroupedList);
    final rects = [
      for (var index = 0; index < groups.evaluate().length; index++)
        tester.getRect(groups.at(index)),
    ];
    for (var index = 1; index < rects.length; index++) {
      expect(
        rects[index].top - rects[index - 1].bottom,
        greaterThanOrEqualTo(8 - 0.01),
        reason: '第 $index 与第 ${index + 1} 组分房间距',
      );
    }

    // 系统日历入口把用户送到既有来源勾选页。
    await tester.ensureVisible(find.byKey(const Key('open-calendar-sources')));
    await tester.tap(find.byKey(const Key('open-calendar-sources')));
    await tester.pumpAndSettle();
    expect(find.text('日历来源占位页'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // 电池优化入口会重新读取状态：用户放行后页面立刻反映新值。
    await tester.ensureVisible(
      find.byKey(const Key('open-battery-optimization-settings')),
    );
    await tester.tap(
      find.byKey(const Key('open-battery-optimization-settings')),
    );
    await tester.pumpAndSettle();
    expect(battery.opens, 1);
    // 白名单状态由行尾胶囊承担，不再靠副标题里的长句复述一遍。
    expect(find.text('已加白名单'), findsOneWidget);
    expect(find.text('建议开启'), findsNothing);
    expect(tester.takeException(), isNull);

    // 页面末尾不再有「仅保存在本设备」的免责声明，也没有只为它服务的留白。
    expect(find.textContaining('这些提醒仅保存在本设备'), findsNothing);
    expect(find.textContaining('不随云备份同步'), findsNothing);
  });

  testWidgets('冗余副标题已删除，机制说明折进行内 ⓘ 说明', (tester) async {
    // 缺权限、未加入白名单的 Android 形态：保留可操作提示的行正好同屏可比。
    final service = _StubNotificationService(
      const FocusDevicePreferences(
        notificationsEnabled: false,
        backgroundRunningEnabled: false,
        dailyOpenReminderMinutesAfterMidnight: 9 * 60,
        dailyOpenReminderTimeChosen: true,
      ),
    );

    await _pumpPage(
      tester,
      FocusNotificationSettingsPage(
        service: service,
        isAndroid: true,
        permissionGateway: _RecordingPermissionGateway(),
        batteryOptimizationGateway: _RecordingBatteryGateway(),
      ),
    );

    // 与右侧状态胶囊重复、或只是复述标题的副标题全部删除。
    for (final removed in <String>[
      '直接向系统请求通知授权',
      '已允许通知；专注、国策与每日提醒可以送达',
      '已允许；提醒按设定时刻送达',
      '已加入电池优化白名单；',
      '系统可能限制后台运行',
      '默认关闭。',
      '每天按本机当地时间提醒',
    ]) {
      expect(find.textContaining(removed), findsNothing, reason: removed);
    }

    // 明确的可操作缺权限提示仍然常驻，不能一起被删掉。
    expect(find.textContaining('未授予通知权限'), findsOneWidget);
    expect(find.textContaining('未加入电池优化白名单'), findsOneWidget);
    expect(find.text('已允许'), findsOneWidget, reason: '已允许仍由状态胶囊表达');
    expect(find.textContaining('已允许；'), findsNothing, reason: '胶囊之外不再复述同一结论');

    // 「不影响国策检查点」这类机制说明只在行内 ⓘ 的 tooltip 里，点开即可读全文。
    expect(find.textContaining('不影响国策检查点'), findsNothing);
    final note = find.byKey(const Key('national-focus-reminder-time-note'));
    expect(note, findsOneWidget);
    final tooltip = tester.widget<Tooltip>(note);
    expect(tooltip.message, contains('不影响国策检查点'));
    expect(tooltip.message, contains('04:00'));
    expect(
      tester
          .widget<Icon>(find.descendant(of: note, matching: find.byType(Icon)))
          .size,
      PactaIconSizes.micro,
    );
    await tester.tap(note);
    await tester.pumpAndSettle();
    expect(find.textContaining('不影响国策检查点'), findsWidgets);
    expect(
      find.byType(TimePickerDialog),
      findsNothing,
      reason: '点说明不该顺带把时间选择器弹出来',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('注入 isAndroid 时开关走 Android 权限申请分支', (tester) async {
    final service = _StubNotificationService(
      const FocusDevicePreferences(
        notificationsEnabled: false,
        backgroundRunningEnabled: false,
        dailyOpenReminderMinutesAfterMidnight: 9 * 60,
        dailyOpenReminderTimeChosen: true,
      ),
    );
    await _pumpPage(
      tester,
      FocusNotificationSettingsPage(
        service: service,
        isAndroid: true,
        permissionGateway: _RecordingPermissionGateway(),
        batteryOptimizationGateway: _RecordingBatteryGateway(),
      ),
    );

    // 专注流程通知：桌面宿主也按注入的 Android 平台走申请分支。
    await tester.ensureVisible(find.text('专注流程通知'));
    await tester.tap(find.text('专注流程通知'));
    await tester.pumpAndSettle();
    expect(service.permissionRequests, 1);
    expect(
      service.preferences.notificationPermissionRequested,
      isTrue,
      reason: '只有 Android 分支才记录已请求系统通知权限',
    );
    expect(find.textContaining('未授予通知权限'), findsWidgets);

    // 每日打开提醒：首次开启同样先申请通知权限。
    await tester.ensureVisible(find.text('每天打开 Pacta'));
    await tester.tap(find.text('每天打开 Pacta'));
    await tester.pumpAndSettle();
    expect(service.permissionRequests, 2);
    expect(find.textContaining('系统未授予通知权限'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('国策提醒时间按账号时区表达，不再写死北京时间', (tester) async {
    final service = _StubNotificationService(
      const FocusDevicePreferences(
        notificationsEnabled: false,
        backgroundRunningEnabled: false,
        nationalFocusReminderEnabled: true,
        dailyOpenReminderMinutesAfterMidnight: 9 * 60,
        dailyOpenReminderTimeChosen: true,
      ),
    );
    await _pumpPage(
      tester,
      FocusNotificationSettingsPage(
        service: service,
        isAndroid: false,
        permissionGateway: _RecordingPermissionGateway(),
        batteryOptimizationGateway: _RecordingBatteryGateway(),
        accountTimeZoneIdLoader: () async => 'Asia/Shanghai',
      ),
    );

    // 文案整体改成账号时区口径：页面上不再出现固定「北京时间」的说法。
    expect(find.textContaining('北京时间'), findsNothing);
    expect(find.text('国策提醒时间（账号时区）'), findsOneWidget);

    final note = tester.widget<Tooltip>(
      find.byKey(const Key('national-focus-reminder-time-note')),
    );
    expect(note.message, contains('不影响国策检查点'));
    expect(note.message, contains('账号时区：北京'));
    expect(note.message, contains('每日结算'));
    expect(note.message, contains('04:00'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('两个时间行分别跟随父开关启用/禁用，可点时打开时间选择器', (tester) async {
    final service = _StubNotificationService(
      const FocusDevicePreferences(
        notificationsEnabled: false,
        backgroundRunningEnabled: false,
        nationalFocusReminderEnabled: false,
        dailyOpenReminderEnabled: false,
        dailyOpenReminderTimeChosen: true,
      ),
    );
    final picks = <String>[];
    await _pumpPage(
      tester,
      FocusNotificationSettingsPage(
        service: service,
        isAndroid: false,
        timePicker: (minutes, helpText) async {
          picks.add(helpText);
          return null;
        },
      ),
    );

    // 时间行标题直接写明归属提醒。
    expect(find.text('国策提醒时间（账号时区）'), findsOneWidget);
    expect(find.text('每日提醒时间（本机时间）'), findsOneWidget);

    // 两个父开关都关闭：时间行置灰不可点，点按不弹时间选择器。
    expect(
      tester
          .widget<ListTile>(
            find.byKey(const Key('national-focus-reminder-time')),
          )
          .enabled,
      isFalse,
      reason: '国策待确认提醒关闭时，时间行不可点',
    );
    expect(
      tester
          .widget<ListTile>(find.byKey(const Key('daily-open-reminder-time')))
          .enabled,
      isFalse,
      reason: '每天打开 Pacta 关闭时，时间行不可点',
    );
    await tester.tap(find.byKey(const Key('national-focus-reminder-time')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('daily-open-reminder-time')));
    await tester.pumpAndSettle();
    expect(picks, isEmpty, reason: '禁用状态点按不得打开时间选择器');
    expect(find.byType(TimePickerDialog), findsNothing);

    // 打开国策待确认提醒：对应时间行恢复可点，点按仍打开时间选择器。
    await tester.tap(find.byKey(const Key('national-focus-reminder-enabled')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<ListTile>(
            find.byKey(const Key('national-focus-reminder-time')),
          )
          .enabled,
      isTrue,
    );
    await tester.tap(find.byKey(const Key('national-focus-reminder-time')));
    await tester.pumpAndSettle();
    expect(picks, ['选择提醒时间（账号时区）']);

    // 打开每天打开 Pacta：已选过时间，开启不再先弹选择器；时间行同样恢复可点。
    await tester.tap(find.byKey(const Key('daily-open-reminder-enabled')));
    await tester.pumpAndSettle();
    expect(picks, hasLength(1), reason: '已选过时间时开启不再打扰用户');
    expect(
      tester
          .widget<ListTile>(find.byKey(const Key('daily-open-reminder-time')))
          .enabled,
      isTrue,
    );
    await tester.tap(find.byKey(const Key('daily-open-reminder-time')));
    await tester.pumpAndSettle();
    expect(picks.last, '选择每日提醒时间（本机时间）');
    expect(tester.takeException(), isNull);
  });

  testWidgets('360dp 与 2.0 倍字号下定时提醒 5 行可读且不溢出', (tester) async {
    final service = _StubNotificationService(
      const FocusDevicePreferences(
        notificationsEnabled: false,
        backgroundRunningEnabled: false,
        dailyOpenReminderTimeChosen: true,
      ),
    );
    tester.view.physicalSize = const Size(360, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: FocusNotificationSettingsPage(
          service: service,
          isAndroid: true,
          permissionGateway: _RecordingPermissionGateway(),
          batteryOptimizationGateway: _RecordingBatteryGateway(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    for (final row in <String>[
      '日程提醒',
      '国策待确认提醒',
      '国策提醒时间（账号时区）',
      '每天打开 Pacta',
      '每日提醒时间（本机时间）',
    ]) {
      expect(find.text(row), findsOneWidget, reason: row);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('360dp 默认字号下两个提醒时间标题都落在单行', (tester) async {
    final service = _StubNotificationService(
      const FocusDevicePreferences(
        notificationsEnabled: false,
        backgroundRunningEnabled: false,
        dailyOpenReminderTimeChosen: true,
      ),
    );
    tester.view.physicalSize = const Size(360, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    // 360dp 单行证明必须使用生产字体 MiSans：test font 会把每个字形都排成
    // 一个全角方块，放大行尾时间值，制造真实字体下不存在的折行。
    final fontLoader = FontLoader('MiSans')
      ..addFont(rootBundle.load('assets/fonts/MiSans-Regular.ttf'));
    await fontLoader.load();
    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.light),
        home: FocusNotificationSettingsPage(
          service: service,
          isAndroid: true,
          permissionGateway: _RecordingPermissionGateway(),
          batteryOptimizationGateway: _RecordingBatteryGateway(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 行标题不能只证明“控件存在”：用实际排版盒证明默认字号下每个标题
    // 恰好一行，末字不会被挤成孤行。
    for (final title in <String>['国策提醒时间（账号时区）', '每日提醒时间（本机时间）']) {
      final paragraph = tester.renderObject<RenderParagraph>(find.text(title));
      final boxes = paragraph.getBoxesForSelection(
        TextSelection(baseOffset: 0, extentOffset: title.length),
      );
      expect(boxes, hasLength(1), reason: '$title 在 360dp 默认字号下必须单行');
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('桌面端在权限组内说明无需电池优化白名单', (tester) async {
    final service = FocusNotificationService(
      preferencesStore: FocusDevicePreferencesStore(
        await SharedPreferences.getInstance(),
      ),
      windowsChannel: const MethodChannel('sections_test/desktop'),
    );
    addTearDown(service.dispose);

    await _pumpPage(
      tester,
      FocusNotificationSettingsPage(
        service: service,
        isAndroid: false,
        permissionGateway: _RecordingPermissionGateway(),
        batteryOptimizationGateway: _RecordingBatteryGateway(),
      ),
    );

    expect(find.text('后台运行与系统权限'), findsOneWidget);
    expect(find.text('桌面端保活运行，无需电池优化'), findsOneWidget);
    expect(find.text('精确提醒（闹钟）'), findsNothing, reason: 'Android 专属能力');
    expect(
      find.byKey(const Key('open-battery-optimization-settings')),
      findsNothing,
    );
    // 没有注入来源页构建器时入口保留但整行禁用，不会假装已接入。
    expect(
      tester
          .widget<ListTile>(find.byKey(const Key('open-calendar-sources')))
          .enabled,
      isFalse,
    );
    expect(tester.takeException(), isNull);
  });

  test('电池优化网关透传方法名，读取失败按未放行处理', () async {
    const channel = MethodChannel('sections_test/device_permissions');
    final calls = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call.method);
          if (call.method == 'isIgnoringBatteryOptimizations') return true;
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );

    const gateway = MethodChannelDevicePermissionGateway(channel: channel);
    expect(await gateway.isIgnoringBatteryOptimizations(), isTrue);
    await gateway.openBatteryOptimizationSettings();
    expect(calls, [
      'isIgnoringBatteryOptimizations',
      'openBatteryOptimizationSettings',
    ]);

    // 宿主没有实现该能力时不得抛出，也不能谎称已经放行。
    const missing = MethodChannel('sections_test/missing_permissions');
    const missingGateway = MethodChannelDevicePermissionGateway(
      channel: missing,
    );
    expect(await missingGateway.isIgnoringBatteryOptimizations(), isFalse);
  });

  test('非 Android 平台的默认网关声明无需放行', () async {
    const gateway = UnsupportedDevicePermissionGateway();
    expect(await gateway.isIgnoringBatteryOptimizations(), isTrue);
    await gateway.openBatteryOptimizationSettings();
    expect(Platform.isAndroid, isFalse, reason: '测试运行在桌面宿主');
  });
}

Future<void> _pumpPage(WidgetTester tester, Widget page) async {
  tester.view.physicalSize = const Size(800, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  await tester.pumpWidget(MaterialApp(home: page));
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

/// 只记录权限申请次数：让注入 isAndroid 的分支在桌面宿主上真实执行。
class _StubNotificationService extends FocusNotificationService {
  _StubNotificationService(this.preferences)
    : super(windowsChannel: const MethodChannel('sections_test/stub'));

  FocusDevicePreferences preferences;
  int permissionRequests = 0;

  @override
  Future<FocusDevicePreferences> getPreferences() async => preferences;

  @override
  Future<void> updatePreferences(FocusDevicePreferences value) async {
    preferences = value;
  }

  @override
  Future<bool> notificationsAllowed() async => false;

  @override
  Future<bool> exactAlarmsAllowed() async => true;

  @override
  Future<bool> requestNotificationPermission() async {
    permissionRequests++;
    return false;
  }

  @override
  Future<bool> requestExactAlarmPermission() async => false;

  @override
  Future<void> dispose() async {}
}

class _RecordingPermissionGateway implements DevicePermissionGateway {
  int settingsOpened = 0;
  int appSettingsOpened = 0;

  @override
  Future<void> openNotificationSettings() async {
    settingsOpened++;
  }

  @override
  Future<void> openAppSettings() async {
    appSettingsOpened++;
  }
}

class _RecordingBatteryGateway implements BatteryOptimizationGateway {
  bool ignoring = false;
  int opens = 0;

  @override
  Future<bool> isIgnoringBatteryOptimizations() async => ignoring;

  @override
  Future<void> openBatteryOptimizationSettings() async {
    opens++;
    // 模拟用户在系统白名单里放行后返回应用。
    ignoring = true;
  }
}
