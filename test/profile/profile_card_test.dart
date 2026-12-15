import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/app/pacta_destinations.dart';
import 'package:pacta/src/app/startup_destination.dart';
import 'package:pacta/src/profile/account_preferences_page.dart';
import 'package:pacta/src/profile/avatar_image.dart';
import 'package:pacta/src/profile/avatar_picker.dart';
import 'package:pacta/src/profile/change_password_page.dart';
import 'package:pacta/src/profile/profile_card.dart';
import 'package:pacta/src/profile/profile_edit_page.dart';
import 'package:pacta/src/profile/profile_models.dart';
import 'package:pacta/src/profile/profile_repository.dart';
import 'package:pacta/src/theme/pacta_theme.dart';
import 'package:pacta/src/time/account_time_zone.dart';
import 'package:pacta/src/ui/pacta_grouped_list.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/disabled_notifications.dart';
import '../support/fake_auth_repository.dart';

class _FakeProfileRepository implements ProfileRepository {
  _FakeProfileRepository({ProfileAccount? account})
    : _account = account ?? ProfileAccount(userId: 'user-a');

  final StreamController<ProfileAccount> _updates =
      StreamController<ProfileAccount>.broadcast(sync: true);
  ProfileAccount _account;
  String? saveErrorMessage;

  /// 首次读取失败：仓储只在内存里报告错误，不写本机版本。
  String? syncErrorMessage;

  /// 同步直接抛出（错误甚至没能写入缓存行）。
  Object? syncThrownError;

  /// 让同步停在请求中，测试可在此期间触发另一入口的保存。
  Completer<void>? syncGate;

  /// 重试成功时账号存储返回的资料（例如另一台设备刚写入的时区）。
  ProfileAccount? syncResultOverride;
  int saveCalls = 0;
  int syncCalls = 0;
  ProfileAvatar? lastSavedAvatar;
  bool? lastClearAvatar;
  String? lastTimeZoneId;
  String? lastPersonalSignature;
  String? lastDeviceTimeZoneId;
  int ensureTimeZoneCalls = 0;

  @override
  Stream<ProfileAccount> watchProfile() async* {
    yield _account;
    yield* _updates.stream;
  }

  @override
  Future<ProfileAccount> getProfile() async => _account;

  @override
  Future<ProfileAccount> saveProfile({
    required String displayName,
    ProfileAvatar? avatar,
    bool clearAvatar = false,
    String? timeZoneId,
    String? personalSignature,
  }) async {
    saveCalls++;
    lastSavedAvatar = avatar;
    lastClearAvatar = clearAvatar;
    lastTimeZoneId = timeZoneId;
    lastPersonalSignature = personalSignature;
    final failure = saveErrorMessage;
    _account = _account.copyWith(
      displayName: displayName,
      avatar: avatar,
      clearAvatar: clearAvatar,
      // null 表示"保留账号时区"，与本仓储契约一致；只有显式选择才改写。
      displayTimeZoneId: timeZoneId ?? _account.displayTimeZoneId,
      personalSignature: personalSignature ?? _account.personalSignature,
      updatedAt: DateTime.utc(2026, 11, 13),
      hasPendingSave: failure != null,
      clearSyncError: true,
    );
    _updates.add(_account);
    // 与真实仓储一致：编辑保存失败只回给本次调用（编辑页），不写进对外只读
    // 状态，退出编辑页后名片不会再看到这条报错。
    return failure == null ? _account : _account.copyWith(syncError: failure);
  }

  @override
  Future<ProfileAccount> ensureDisplayTimeZone({
    String? deviceTimeZoneId,
  }) async {
    ensureTimeZoneCalls++;
    lastDeviceTimeZoneId = deviceTimeZoneId;
    return _account;
  }

  @override
  Future<ProfileAccount> syncProfile() async {
    syncCalls++;
    final gate = syncGate;
    if (gate != null) await gate.future;
    final thrown = syncThrownError;
    if (thrown != null) throw thrown;
    final override = syncResultOverride;
    if (override != null) {
      _account = override;
      _updates.add(_account);
      return override;
    }
    if (syncErrorMessage != null) {
      // 与真实仓储一致：没有缓存行时只返回内存错误，不产生本机资料版本。
      return _account.copyWith(syncError: syncErrorMessage);
    }
    if (saveErrorMessage != null) {
      // 待上传的重试仍然失败：错误只回给本次调用，缓存行保持干净。
      return _account.copyWith(syncError: saveErrorMessage);
    }
    _account = _account.copyWith(hasPendingSave: false, clearSyncError: true);
    _updates.add(_account);
    return _account;
  }

  @override
  Future<void> dispose() async {}
}

class _FakeAvatarPicker implements AvatarPicker {
  _FakeAvatarPicker(this.bytes);

  Uint8List? bytes;
  int calls = 0;

  @override
  Future<Uint8List?> pickSingleImage() async {
    calls++;
    return bytes;
  }
}

final Uint8List _onePixelPng = Uint8List.fromList(const [
  0x89,
  0x50,
  0x4E,
  0x47,
  0x0D,
  0x0A,
  0x1A,
  0x0A,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x48,
  0x44,
  0x52,
  0x00,
  0x00,
  0x00,
  0x01,
  0x00,
  0x00,
  0x00,
  0x01,
  0x08,
  0x06,
  0x00,
  0x00,
  0x00,
  0x1F,
  0x15,
  0xC4,
  0x89,
  0x00,
  0x00,
  0x00,
  0x0A,
  0x49,
  0x44,
  0x41,
  0x54,
  0x78,
  0x9C,
  0x63,
  0x00,
  0x01,
  0x00,
  0x00,
  0x05,
  0x00,
  0x01,
  0x0D,
  0x0A,
  0x2D,
  0xB4,
  0x00,
  0x00,
  0x00,
  0x00,
  0x49,
  0x45,
  0x4E,
  0x44,
  0xAE,
  0x42,
  0x60,
  0x82,
]);

Finder _pageScrollable(Finder page) =>
    find.descendant(of: page, matching: find.byType(Scrollable)).first;

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> pumpCard(
    WidgetTester tester, {
    required _FakeProfileRepository repository,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: pactaTheme(Brightness.light),
          home: Scaffold(
            body: MyProfileCard(
              repository: repository,
              avatarPicker: _FakeAvatarPicker(_onePixelPng),
              accountIdentifier: 'person@example.com',
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  Future<void> pumpPreferences(
    WidgetTester tester, {
    required _FakeProfileRepository repository,
    FakeAuthRepository? auth,
    RecordingNotificationLifecycleService? notifications,
    Duration? deviceOffsetOverride,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.light),
        home: AccountPreferencesPage(
          repository: repository,
          startupDestinationPreference: const StartupDestinationPreference(),
          authRepository: auth,
          notificationService: notifications,
          deviceOffsetOverride: deviceOffsetOverride,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('身份卡头像与箭头使用主题令牌', (tester) async {
    final repository = _FakeProfileRepository(
      account: ProfileAccount(
        userId: 'user-a',
        displayName: '小林',
        updatedAt: DateTime.utc(2026, 11, 12),
      ),
    );
    await pumpCard(tester, repository: repository);
    await tester.pump();

    final colors = pactaTheme(Brightness.light).colorScheme;
    final avatar = tester.widget<CircleAvatar>(find.byType(CircleAvatar));
    expect(avatar.radius, MyProfileCard.avatarRadius);
    expect(avatar.backgroundColor, colors.primaryContainer);
    expect(avatar.foregroundColor, colors.onPrimaryContainer);
    final chevron = tester.widget<Icon>(find.byIcon(Icons.chevron_right));
    expect(chevron.size, PactaIconSizes.compact);
    expect(chevron.color, colors.onSurfaceVariant);
  });

  testWidgets('空资料显示占位昵称，不再内嵌统计数字', (tester) async {
    final repository = _FakeProfileRepository();
    await pumpCard(tester, repository: repository);
    await tester.pump();

    expect(find.text('当前用户'), findsOneWidget);
    expect(find.text('点亮 0'), findsNothing);
    expect(find.text('已内化 0'), findsNothing);
    expect(find.text('完成 0 次'), findsNothing);
    expect(find.text('累计 0 分钟'), findsNothing);
    expect(find.byType(Divider), findsNothing, reason: '纯身份卡没有统计分隔线');
  });

  testWidgets('首次资料读取失败在名片显示原因并可重试，且不编造本机资料', (tester) async {
    final repository = _FakeProfileRepository();
    repository.syncErrorMessage = '保存失败：云端暂不可用';
    await pumpCard(tester, repository: repository);
    await tester.pump();

    // 缓存里没有资料行，错误只存在于首次同步的返回值里；名片必须自己显示它。
    expect(find.text('保存失败：云端暂不可用'), findsOneWidget);
    expect(find.text('当前用户'), findsOneWidget);
    expect(repository.saveCalls, 0, reason: '读取失败不得写本机资料版本');

    repository.syncErrorMessage = null;
    await tester.tap(find.text('重试'));
    await tester.pump();

    expect(find.text('保存失败：云端暂不可用'), findsNothing);
    expect(repository.syncCalls, 2);
  });

  testWidgets('已有可展示资料时同步失败不把只读名片变成报错卡', (tester) async {
    final repository = _FakeProfileRepository(
      account: ProfileAccount(
        userId: 'user-a',
        displayName: '小林',
        updatedAt: DateTime.utc(2026, 11, 12),
      ),
    );
    repository.syncThrownError = StateError('资料服务暂时不可用');
    await pumpCard(tester, repository: repository);
    await tester.pump();

    // 名片有资料可展示：同步失败只在需要时由用户重试，不把整张名片变成
    // 报错（错误行只服务于"无可展示资料"的首次读取失败）。
    expect(find.text('资料服务暂时不可用'), findsNothing);
    expect(find.textContaining('资料服务暂时不可用'), findsNothing);
    expect(find.text('小林'), findsOneWidget);
    expect(repository.syncCalls, 1, reason: '重试只由用户触发');

    repository.syncThrownError = null;
    await repository.saveProfile(displayName: '小林二号');
    await tester.pump();
    expect(find.text('小林二号'), findsOneWidget);
  });

  testWidgets('同步期间并发保存成功后，这次尝试的失败不挂到新版本', (tester) async {
    final repository = _FakeProfileRepository(
      account: ProfileAccount(
        userId: 'user-a',
        displayName: '小林',
        updatedAt: DateTime.utc(2026, 11, 12),
      ),
    );
    final gate = Completer<void>();
    repository.syncGate = gate;
    repository.syncThrownError = StateError('资料服务暂时不可用');
    await pumpCard(tester, repository: repository);
    await tester.pump();

    // 请求仍在途中时另一入口保存成功：缓存行推进到新版本。
    await repository.saveProfile(displayName: '小林二号');
    await tester.pump();
    expect(find.text('小林二号'), findsOneWidget);
    expect(repository.syncThrownError, isA<StateError>());

    gate.complete();
    await tester.pumpAndSettle();

    expect(
      find.text('资料服务暂时不可用'),
      findsNothing,
      reason: '失败属于请求开始时的那一版缓存，不得挂到新版本',
    );
    expect(find.text('小林二号'), findsOneWidget);
  });

  testWidgets('编辑保存失败只属于编辑页，只读名片继续显示本机资料', (tester) async {
    final repository = _FakeProfileRepository();
    repository.saveErrorMessage = '保存失败：网络不可用';
    await pumpCard(tester, repository: repository);
    await tester.pump();

    await repository.saveProfile(displayName: '小林');
    await tester.pump();

    // 失败回给了编辑页的调用方，读到的缓存行仍然没有错误。
    expect(find.text('保存失败：网络不可用'), findsNothing);
    expect(find.text('小林'), findsOneWidget);
    final cached = await repository.getProfile();
    expect(cached.hasPendingSave, isTrue, reason: '待上传意图保留，重试路径不变');
    expect(cached.syncError, isNull, reason: '保存报错不得成为只读名片的永久错误');
  });

  testWidgets('名片身份整行是编辑入口，不再单列编辑按钮', (tester) async {
    final repository = _FakeProfileRepository(
      account: ProfileAccount(userId: 'user-a', displayName: '小林'),
    );
    await pumpCard(tester, repository: repository);
    await tester.pump();

    expect(find.text('数据仅供你使用'), findsNothing);
    expect(find.widgetWithText(TextButton, '编辑'), findsNothing);
    final entry = find.byTooltip('编辑资料');
    expect(entry, findsOneWidget);
    expect(
      tester.getSize(entry).height,
      greaterThanOrEqualTo(48),
      reason: '整行点击区至少 48dp',
    );

    await tester.tap(entry);
    await tester.pumpAndSettle();

    expect(find.byType(ProfileEditPage), findsOneWidget);
    expect(find.text('编辑资料'), findsOneWidget, reason: '编辑页标题');
    // 纯编辑页只保留资料字段：时区、账号安全与危险操作都归账号与偏好。
    expect(find.byKey(const ValueKey('profile-timezone-entry')), findsNothing);
    expect(find.byKey(const ValueKey('profile-sign-out-entry')), findsNothing);
    expect(find.text('重置所有记录'), findsNothing);
  });

  testWidgets('编辑页保存失败退出后名片不继承保存报错', (tester) async {
    final repository = _FakeProfileRepository(
      account: ProfileAccount(userId: 'user-a', displayName: '小林'),
    );
    repository.saveErrorMessage = '保存失败：云端暂不可用';
    await pumpCard(tester, repository: repository);
    await tester.pump();

    await tester.tap(find.byTooltip('编辑资料'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('profile-nickname-field')),
      '小林二号',
    );
    await tapSaveButton(tester);

    // 编辑页原地显示原因并提供就地重试。
    expect(find.text('保存失败：云端暂不可用'), findsOneWidget);
    expect(find.text('重试同步'), findsOneWidget);
    expect(find.byType(ProfileEditPage), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();

    // 保存失败后仍有未保存改动：返回会先问一次「放弃 / 保存 / 取消」。
    expect(find.text('要保存这次修改吗？'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('profile-discard-changes')));
    await tester.pumpAndSettle();

    expect(find.byType(MyProfileCard), findsOneWidget);
    expect(find.text('保存失败：云端暂不可用'), findsNothing);
    expect(find.text('小林二号'), findsOneWidget);
  });

  testWidgets('编辑页拒绝超限图片且不保存', (tester) async {
    final repository = _FakeProfileRepository();
    final picker = _FakeAvatarPicker(
      Uint8List.fromList(List<int>.filled(maxAvatarSourceBytes + 1, 0)),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: ProfileEditPage(repository: repository, avatarPicker: picker),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('选择头像'));
    await tester.pumpAndSettle();

    expect(find.textContaining('5 MB'), findsOneWidget);
    expect(repository.saveCalls, 0);
    expect(picker.calls, 1);
  });

  testWidgets('编辑页选择图片并保存账号资料', (tester) async {
    final repository = _FakeProfileRepository();
    final picker = _FakeAvatarPicker(_onePixelPng);
    await tester.pumpWidget(
      MaterialApp(
        home: ProfileEditPage(repository: repository, avatarPicker: picker),
      ),
    );
    await tester.pump();

    await tester.runAsync(() async {
      await tester.tap(find.text('选择头像'));
      await tester.pump();
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();

    expect(find.text('使用此头像'), findsOneWidget);
    await tester.ensureVisible(find.text('使用此头像'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text('使用此头像'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('profile-nickname-field')),
      '小林',
    );
    await tapSaveButton(tester);

    expect(repository.saveCalls, 1);
    expect(repository.lastSavedAvatar?.mimeType, 'image/png');
  });

  testWidgets('头像只留单入口，移除头像从同一操作面板完成', (tester) async {
    final repository = _FakeProfileRepository(
      account: ProfileAccount(
        userId: 'user-a',
        displayName: '小林',
        avatar: ProfileAvatar(bytes: _onePixelPng, mimeType: 'image/png'),
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: ProfileEditPage(
          repository: repository,
          avatarPicker: _FakeAvatarPicker(_onePixelPng),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('更换头像'));
    await tester.pumpAndSettle();
    expect(find.text('选择新图片'), findsOneWidget);
    expect(find.text('重新裁剪'), findsOneWidget);
    await tester.tap(find.text('移除头像'));
    await tester.pumpAndSettle();
    await tapSaveButton(tester);

    expect(repository.lastClearAvatar, isTrue);
  });

  testWidgets('保存失败停留在编辑页并可重试同步', (tester) async {
    final repository = _FakeProfileRepository();
    repository.saveErrorMessage = '保存失败：云端暂不可用';
    await tester.pumpWidget(
      MaterialApp(
        home: ProfileEditPage(
          repository: repository,
          avatarPicker: _FakeAvatarPicker(null),
        ),
      ),
    );
    await tester.pump();

    await tester.enterText(
      find.byKey(const ValueKey('profile-nickname-field')),
      '小林',
    );
    await tapSaveButton(tester);

    expect(find.text('保存失败：云端暂不可用'), findsOneWidget);
    expect(find.text('重试同步'), findsOneWidget);

    repository.saveErrorMessage = null;
    await tester.tap(find.text('重试同步'));
    await tester.pumpAndSettle();

    expect(find.text('保存失败：云端暂不可用'), findsNothing);
  });

  testWidgets('账号与偏好：显示时区立即保存，并采用账号最新值', (tester) async {
    final repository = _FakeProfileRepository(
      account: const ProfileAccount(
        userId: 'user-a',
        displayName: '小林',
        displayTimeZoneId: 'Asia/Shanghai',
      ),
    );
    await pumpPreferences(tester, repository: repository);

    // 时区属于账号资料：摘要行沿用原编辑资料的口径与 ⓘ 说明。
    final entry = find.byKey(const ValueKey('profile-timezone-entry'));
    await tester.ensureVisible(entry);
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: entry,
        matching: find.textContaining('北京（Asia/Shanghai）'),
      ),
      findsOneWidget,
    );

    // 二级页选中东京后直接保存，不需要另一颗「保存」按钮。
    await tester.tap(entry);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('东京'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('东京'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(repository.lastTimeZoneId, 'Asia/Tokyo');
    expect(find.text('显示时区已更新。'), findsOneWidget);
    expect(
      find.descendant(
        of: entry,
        matching: find.textContaining('东京（Asia/Tokyo）'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('城市名单外的合法账号时区不被静默改写', (tester) async {
    // Europe/Berlin 已进入 17 城可编辑名单，这里改用仍在名单外、但时区数据
    // 库认识的 IANA 值，继续覆盖「旧设备写入的合法时区不被改写」。
    final repository = _FakeProfileRepository(
      account: const ProfileAccount(
        userId: 'user-a',
        displayTimeZoneId: 'Asia/Kathmandu',
      ),
    );
    await pumpPreferences(tester, repository: repository);

    // 名单外的合法时区不被静默改写：摘要原样显示，二级页把它列成
    // 一颗「当前时区」胶囊，用户能看见并保留自己的当前值。
    final entry = find.byKey(const ValueKey('profile-timezone-entry'));
    expect(
      find.descendant(of: entry, matching: find.text('Asia/Kathmandu')),
      findsOneWidget,
      reason: '名单外时区按原 ID 显示，不退化成「未设置」',
    );
    await tester.ensureVisible(entry);
    await tester.pumpAndSettle();
    await tester.tap(entry);
    await tester.pumpAndSettle();
    expect(find.text('其他时区'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // 没有改动时区时不会发起保存，账号最终值保持 Kathmandu。
    expect(repository.saveCalls, 0);
    expect((await repository.getProfile()).displayTimeZoneId, 'Asia/Kathmandu');
  });

  testWidgets('360×800 下选择洛杉矶后摘要完整显示、贴右缘且无异常', (tester) async {
    // 组件测试默认字体每个字形都按 1em 渲染，量不出真实排版；先加载账号
    // 资料页真正使用的 MiSans，再按 360dp 真机宽度断言。
    await tester.runAsync(() async {
      final loader = FontLoader('MiSans')
        ..addFont(rootBundle.load('assets/fonts/MiSans-Regular.ttf'));
      await loader.load();
    });
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = _FakeProfileRepository(
      account: const ProfileAccount(
        userId: 'user-a',
        displayTimeZoneId: 'Asia/Shanghai',
      ),
    );
    await pumpPreferences(tester, repository: repository);

    final entry = find.byKey(const ValueKey('profile-timezone-entry'));
    await tester.ensureVisible(entry);
    await tester.pumpAndSettle();
    await tester.tap(entry);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('洛杉矶'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('洛杉矶'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    // 摘要由那一行的副标题承担（标题右侧只留 ⓘ），因此定位到 entry
    // 内部，并确认它仍严格单行、360dp 下完整显示。
    const summary = '洛杉矶（America/Los_Angeles）';
    final summaryFinder = find.descendant(
      of: entry,
      matching: find.text(summary),
    );
    expect(summaryFinder, findsOneWidget);
    final paragraph = tester.renderObject<RenderParagraph>(summaryFinder);
    // 360dp 下摘要仍要完整显示：副标题占满整行宽度（图标与 chevron 各占
    // 固定位），不再被 50%/50% 均分腰斩。
    expect(
      paragraph.size.width,
      greaterThan(150),
      reason: '摘要在副标题整行宽度内渲染，不再被 50%/50% 均分腰斩',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('账号与偏好注入 auth 时提供修改密码入口', (tester) async {
    final repository = _FakeProfileRepository(
      account: ProfileAccount(userId: 'user-a', displayName: '小林'),
    );
    final auth = FakeAuthRepository()..signedInUser = 'user-a';
    await pumpPreferences(tester, repository: repository, auth: auth);

    final entry = find.byKey(const ValueKey('profile-change-password-entry'));
    await tester.scrollUntilVisible(
      entry,
      160,
      scrollable: _pageScrollable(find.byType(AccountPreferencesPage)),
    );
    await tester.pumpAndSettle();

    expect(find.text('账号安全'), findsOneWidget);
    expect(find.text('修改密码'), findsOneWidget);
    expect(entry, findsOneWidget);

    await tester.tap(entry);
    await tester.pumpAndSettle();

    expect(find.byType(ChangePasswordPage), findsOneWidget);
    expect(find.text('修改密码'), findsOneWidget, reason: '修改密码页标题');
    expect(tester.takeException(), isNull);
  });

  testWidgets('未注入 auth 时账号与偏好不显示账号安全分组', (tester) async {
    final repository = _FakeProfileRepository(
      account: ProfileAccount(userId: 'user-a', displayName: '小林'),
    );
    await pumpPreferences(tester, repository: repository);

    expect(find.text('账号安全'), findsNothing);
    expect(
      find.byKey(const ValueKey('profile-change-password-entry')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('profile-sign-out-entry')),
      findsNothing,
      reason: '没有登录会话时退出登录入口同样不渲染',
    );
  });

  testWidgets('退出登录在账号与偏好里，先取消提醒再清登录状态', (tester) async {
    final repository = _FakeProfileRepository(
      account: ProfileAccount(userId: 'user-a', displayName: '小林'),
    );
    final auth = FakeAuthRepository()..signedInUser = 'user-a';
    final notifications = RecordingNotificationLifecycleService();
    await pumpPreferences(
      tester,
      repository: repository,
      auth: auth,
      notifications: notifications,
    );

    final entry = find.byKey(const ValueKey('profile-sign-out-entry'));
    await tester.scrollUntilVisible(
      entry,
      160,
      scrollable: _pageScrollable(find.byType(AccountPreferencesPage)),
    );
    await tester.pumpAndSettle();
    expect(entry, findsOneWidget);

    await tester.tap(entry);
    await tester.pumpAndSettle();

    expect(notifications.releasedUserIds, ['user-a']);
    expect(auth.signedInUser, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('时区对照展示账号结算点，并随未保存的城市选择实时换算', (tester) async {
    final repository = _FakeProfileRepository(
      account: const ProfileAccount(
        userId: 'user-a',
        displayTimeZoneId: 'Asia/Shanghai',
      ),
    );
    await pumpPreferences(tester, repository: repository);

    // 对照行随二级页走：进页先核对账号结算点，再选城市看它实时换算。
    final entry = find.byKey(const ValueKey('profile-timezone-entry'));
    await tester.ensureVisible(entry);
    await tester.pumpAndSettle();
    await tester.tap(entry);
    await tester.pumpAndSettle();

    final comparison = find.byKey(
      const ValueKey('profile-timezone-checkpoint-comparison'),
    );
    expect(comparison, findsOneWidget);
    // 账号结算点固定是账号当地的 04:00；偏移与设备不同时同一句话会补上本机
    // 时刻。设备时区随宿主变化，因此断言口径与生产实现保持一致。
    final shanghai = AccountTimeZones.formatCheckpointComparison(
      accountTimeZoneId: 'Asia/Shanghai',
      referenceUtc: DateTime.now().toUtc(),
    );
    expect(
      find.descendant(of: comparison, matching: find.text(shanghai)),
      findsOneWidget,
    );

    await tester.ensureVisible(find.text('纽约'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('纽约'));
    await tester.pumpAndSettle();

    final newYork = AccountTimeZones.formatCheckpointComparison(
      accountTimeZoneId: 'America/New_York',
      referenceUtc: DateTime.now().toUtc(),
    );
    expect(
      find.descendant(of: comparison, matching: find.text(newYork)),
      findsOneWidget,
      reason: '点选城市后对照行立即换算，不必先保存',
    );
    expect(find.textContaining('04:00'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('默认启动页默认计划，选择后保存到设备偏好', (tester) async {
    final repository = _FakeProfileRepository(
      account: ProfileAccount(userId: 'user-a', displayName: '小林'),
    );
    PactaDestination? changed;
    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.light),
        home: AccountPreferencesPage(
          repository: repository,
          startupDestinationPreference: const StartupDestinationPreference(),
          onStartupDestinationChanged: (value) => changed = value,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final segmented = tester.widget<SegmentedButton<PactaDestination>>(
      find.byKey(const ValueKey('startup-destination-segmented')),
    );
    expect(segmented.selected, {PactaDestination.plan});

    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('startup-destination-segmented')),
        matching: find.text('数据'),
      ),
    );
    await tester.pumpAndSettle();

    expect(changed, PactaDestination.data);
    expect(
      await const StartupDestinationPreference().load(),
      PactaDestination.data,
      reason: '选择立即落到设备偏好',
    );
    expect(find.text('默认启动页已设为「数据」'), findsOneWidget);
  });

  testWidgets('名片有个性签名时在昵称下方渲染签名文本', (tester) async {
    final repository = _FakeProfileRepository(
      account: ProfileAccount(
        userId: 'user-a',
        displayName: '小林',
        personalSignature: '每天进步一点点',
      ),
    );
    await pumpCard(tester, repository: repository);
    await tester.pump();

    expect(find.text('每天进步一点点'), findsOneWidget);
  });

  testWidgets('名片无个性签名时不渲染签名文本', (tester) async {
    final repository = _FakeProfileRepository(
      account: ProfileAccount(userId: 'user-a', displayName: '小林'),
    );
    await pumpCard(tester, repository: repository);
    await tester.pump();

    expect(find.text(''), findsNothing);
    // 确认名片整体结构正常
    expect(find.text('小林'), findsOneWidget);
  });

  testWidgets('编辑页通过仓储保存个性签名', (tester) async {
    final repository = _FakeProfileRepository(
      account: ProfileAccount(userId: 'user-a', displayName: '小林'),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: ProfileEditPage(
          repository: repository,
          avatarPicker: _FakeAvatarPicker(null),
        ),
      ),
    );
    await tester.pump();

    await tester.enterText(
      find.byKey(const ValueKey('profile-signature-field')),
      '不忘初心',
    );
    await tapSaveButton(tester);

    expect(repository.saveCalls, 1);
    expect(repository.lastPersonalSignature, '不忘初心');
  });

  testWidgets('账号与偏好是唯一的分组设置页：标题、时区与启动页同屏', (tester) async {
    final repository = _FakeProfileRepository(
      account: ProfileAccount(userId: 'user-a', displayName: '小林'),
    );
    await pumpPreferences(tester, repository: repository);

    expect(find.text('账号与偏好'), findsOneWidget);
    expect(find.text('启动与地区偏好'), findsOneWidget);
    expect(find.text('默认启动页'), findsOneWidget);
    // 「显示时区」既是分组标题也是那一行的标题。
    expect(find.text('显示时区'), findsWidgets);
    expect(find.byType(PactaSectionHeader), findsWidgets);
  });
}

/// 点击「保存」。
///
/// 个性签名输入框把保存按钮推到 600dp 测试视口之外；输入框仍持有焦点时
/// [WidgetTester.ensureVisible] 会被输入框的原生滚动锚点拉回去，点击落空。
/// 先收起焦点让滚动位置稳定，再滚到按钮处点击。
Future<void> tapSaveButton(WidgetTester tester) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  final save = find.widgetWithText(FilledButton, '保存');
  await tester.ensureVisible(save);
  await tester.pumpAndSettle();
  await tester.tap(save);
  await tester.pumpAndSettle();
}
