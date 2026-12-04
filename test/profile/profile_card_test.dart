import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/app/app_providers.dart';
import 'package:pacta/src/focus/focus_chain_page.dart';
import 'package:pacta/src/focus/focus_models.dart';
import 'package:pacta/src/focus/focus_repository.dart';
import 'package:pacta/src/national_focus/national_focus_models.dart';
import 'package:pacta/src/notifications/focus_notification_service.dart';
import 'package:pacta/src/profile/account_time_zone.dart';
import 'package:pacta/src/profile/avatar_image.dart';
import 'package:pacta/src/profile/avatar_picker.dart';
import 'package:pacta/src/profile/change_password_page.dart';
import 'package:pacta/src/profile/profile_card.dart';
import 'package:pacta/src/profile/profile_edit_page.dart';
import 'package:pacta/src/profile/profile_models.dart';
import 'package:pacta/src/profile/profile_overview.dart';
import 'package:pacta/src/profile/profile_repository.dart';
import 'package:pacta/src/tasks/task_models.dart';
import 'package:pacta/src/tasks/task_repository.dart';
import 'package:pacta/src/theme/pacta_theme.dart';
import 'package:pacta/src/ui/pacta_grouped_list.dart';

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

class _FakeOverviewSource implements ProfileOverviewSource {
  final StreamController<List<NationalFocusCard>> cards =
      StreamController<List<NationalFocusCard>>.broadcast(sync: true);
  final StreamController<List<FocusSession>> sessions =
      StreamController<List<FocusSession>>.broadcast(sync: true);

  List<NationalFocusCard>? lastCards;
  List<FocusSession>? lastSessions;

  // 明细页在卡片之后才订阅，因此像 Drift 的 watch 流一样重放最近一次结果。
  @override
  Stream<List<NationalFocusCard>> watchCards() async* {
    if (lastCards != null) yield lastCards!;
    yield* cards.stream;
  }

  @override
  Stream<List<FocusSession>> watchSessions() async* {
    if (lastSessions != null) yield lastSessions!;
    yield* sessions.stream;
  }

  Future<void> emit({
    List<NationalFocusCard> cards = const [],
    List<FocusSession> sessions = const [],
  }) async {
    lastCards = cards;
    lastSessions = sessions;
    this.cards.add(cards);
    this.sessions.add(sessions);
  }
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

NationalFocusCard _card(
  String name, {
  required bool isInTree,
  NationalFocusCardState state = NationalFocusCardState.extinguished,
  int successfulDays = 0,
}) => NationalFocusCard(
  id: name,
  name: name,
  triggerCondition: '触发',
  action: '行动',
  isInTree: isInTree,
  state: state,
  createdAt: DateTime.utc(2026, 1, 1),
  updatedAt: DateTime.utc(2026, 1, 1),
  successfulDays: successfulDays,
  currentConsecutiveDays: 4,
);

FocusSession _completedSession(int effectiveSeconds) {
  final startedAt = DateTime.utc(2026, 11, 12, 9);
  return FocusSession(
    id: 'session',
    taskId: 'task',
    mode: FocusChainMode.regular,
    durationSeconds: effectiveSeconds,
    startedAt: startedAt,
    endsAt: startedAt.add(Duration(seconds: effectiveSeconds)),
    status: FocusSessionStatus.completed,
    completedAt: startedAt.add(Duration(seconds: effectiveSeconds)),
    effectiveSeconds: effectiveSeconds,
  );
}

/// 专注历史页自己读专注与任务仓储：名片这一层只看 [ProfileOverviewSource]。
/// 这里给出与名片相同的完成记录，另有承载它的任务，页面因此有可展示节点。
class _HistoryFocusRepository extends UnavailableFocusRepository {
  @override
  Stream<List<FocusSession>> watchSessions() =>
      Stream.value([_completedSession(900)]);

  @override
  Future<List<AppointmentPreparation>> getAppointments() async => const [];
}

class _HistoryTaskRepository extends UnavailableTaskRepository {
  @override
  Stream<List<Goal>> watchGoals({bool includeDeleted = false}) => Stream.value([
    Goal(
      id: 'goal',
      title: '目标',
      classification: TaskClassification.both,
      createdAt: DateTime.utc(2026, 11, 1),
      updatedAt: DateTime.utc(2026, 11, 1),
      tasks: [
        Task(
          id: 'task',
          goalId: 'goal',
          title: '专注任务',
          classification: TaskClassification.both,
          estimatedMinutes: 25,
          deadline: null,
          isComplete: false,
          createdAt: DateTime.utc(2026, 11, 1),
          updatedAt: DateTime.utc(2026, 11, 1),
        ),
      ],
    ),
  ]);
}

Finder _editPageScrollable() => find
    .descendant(
      of: find.byType(ProfileEditPage),
      matching: find.byType(Scrollable),
    )
    .first;

void main() {
  Future<void> pumpCard(
    WidgetTester tester, {
    required _FakeProfileRepository repository,
    required _FakeOverviewSource overview,
    List<Override> overrides = const [],
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: overrides,
        child: MaterialApp(
          theme: pactaTheme(Brightness.light),
          home: Scaffold(
            body: MyProfileCard(
              repository: repository,
              overview: overview,
              avatarPicker: _FakeAvatarPicker(_onePixelPng),
              accountIdentifier: 'person@example.com',
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('空资料显示占位昵称与 0 统计', (tester) async {
    final repository = _FakeProfileRepository();
    final overview = _FakeOverviewSource();
    await pumpCard(tester, repository: repository, overview: overview);
    await overview.emit();
    await tester.pump();

    expect(find.text('当前用户'), findsOneWidget);
    expect(find.text('点亮 0'), findsOneWidget);
    expect(find.text('已内化 0'), findsOneWidget);
    expect(find.text('完成 0 次'), findsOneWidget);
    expect(find.text('累计 0 分钟'), findsOneWidget);
  });

  testWidgets('名片显示未删除卡片的统计与专注累计时间', (tester) async {
    final repository = _FakeProfileRepository(
      account: ProfileAccount(userId: 'user-a', displayName: '小林'),
    );
    final overview = _FakeOverviewSource();
    await pumpCard(tester, repository: repository, overview: overview);
    await overview.emit(
      cards: [
        _card('晨光', isInTree: true, state: NationalFocusCardState.lit),
        _card('已内化一', isInTree: true, successfulDays: 180),
        _card('已内化二', isInTree: false, successfulDays: 200),
      ],
      sessions: [_completedSession(900)],
    );
    await tester.pump();

    expect(find.text('小林'), findsOneWidget);
    expect(find.text('点亮 1'), findsOneWidget);
    expect(find.text('已内化 2'), findsOneWidget);
    expect(find.text('完成 1 次'), findsOneWidget);
    expect(find.text('累计 15 分钟'), findsOneWidget);
  });

  testWidgets('首次资料读取失败在名片显示原因并可重试，且不编造本机资料', (tester) async {
    final repository = _FakeProfileRepository();
    repository.syncErrorMessage = '保存失败：云端暂不可用';
    final overview = _FakeOverviewSource();
    await pumpCard(tester, repository: repository, overview: overview);
    await overview.emit();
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
    final overview = _FakeOverviewSource();
    await pumpCard(tester, repository: repository, overview: overview);
    await overview.emit();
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
    final overview = _FakeOverviewSource();
    await pumpCard(tester, repository: repository, overview: overview);
    await overview.emit();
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

  testWidgets('统计尚未读到记录时显示加载状态而不是零', (tester) async {
    final repository = _FakeProfileRepository();
    final overview = _FakeOverviewSource();
    await pumpCard(tester, repository: repository, overview: overview);

    expect(find.text('点亮 0'), findsNothing);
    expect(find.text('已内化 0'), findsNothing);
    expect(find.text('完成 0 次'), findsNothing);
    expect(find.text('累计 0 分钟'), findsNothing);
    expect(find.text('正在读取…'), findsNWidgets(2));
  });

  testWidgets('统计读取失败显示失败与重试，不把不可读记录当成零', (tester) async {
    final repository = _FakeProfileRepository();
    final overview = _FakeOverviewSource();
    await pumpCard(tester, repository: repository, overview: overview);
    await overview.emit(
      cards: [_card('晨光', isInTree: true, state: NationalFocusCardState.lit)],
      sessions: [_completedSession(900)],
    );
    await tester.pump();

    overview.cards.addError(StateError('国策记录暂时不可读'));
    await tester.pump();

    expect(find.text('点亮 0'), findsNothing);
    expect(find.text('统计暂时无法读取'), findsOneWidget);
    expect(find.text('完成 1 次'), findsOneWidget, reason: '另一组可读时照常显示');

    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();

    expect(find.text('统计暂时无法读取'), findsNothing);
    expect(find.text('点亮 1'), findsOneWidget);
  });

  testWidgets('点击国策统计组进入可读的详细记录', (tester) async {
    final repository = _FakeProfileRepository();
    final overview = _FakeOverviewSource();
    await pumpCard(tester, repository: repository, overview: overview);
    await overview.emit(
      cards: [
        _card('晨光', isInTree: true, state: NationalFocusCardState.lit),
        _card('已内化一', isInTree: true, successfulDays: 180),
      ],
    );
    await tester.pump();

    await tester.tap(find.text('点亮 1'));
    await tester.pumpAndSettle();

    expect(find.text('国策统计明细'), findsOneWidget);
    expect(find.text('晨光'), findsOneWidget);
    expect(find.text('已内化一'), findsOneWidget);
  });

  testWidgets('点击专注统计组进入专注历史', (tester) async {
    final repository = _FakeProfileRepository();
    final overview = _FakeOverviewSource();
    await pumpCard(
      tester,
      repository: repository,
      overview: overview,
      overrides: [
        focusRepositoryProvider.overrideWithValue(_HistoryFocusRepository()),
        taskRepositoryProvider.overrideWithValue(_HistoryTaskRepository()),
      ],
    );
    await overview.emit(sessions: [_completedSession(900)]);
    await tester.pump();

    // 规范的常规链记录才让名片显示完成次数；统计明细页已彻底删除，
    // 分组语义与跳转目标一起改成「专注历史」。
    await tester.tap(find.text('完成 1 次'));
    await tester.pumpAndSettle();

    expect(find.byType(FocusHistoryPage), findsOneWidget);
    expect(find.text('专注历史'), findsOneWidget);
    expect(find.text('专注统计明细'), findsNothing);
    expect(find.text('专注任务'), findsWidgets);
  });

  testWidgets('编辑保存失败只属于编辑页，只读名片继续显示本机资料', (tester) async {
    final repository = _FakeProfileRepository();
    repository.saveErrorMessage = '保存失败：网络不可用';
    final overview = _FakeOverviewSource();
    await pumpCard(tester, repository: repository, overview: overview);
    await overview.emit();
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
    final overview = _FakeOverviewSource();
    await pumpCard(tester, repository: repository, overview: overview);
    await overview.emit();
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
  });

  testWidgets('编辑页保存失败退出后名片不继承保存报错', (tester) async {
    final repository = _FakeProfileRepository(
      account: ProfileAccount(userId: 'user-a', displayName: '小林'),
    );
    repository.saveErrorMessage = '保存失败：云端暂不可用';
    final overview = _FakeOverviewSource();
    await pumpCard(tester, repository: repository, overview: overview);
    await overview.emit();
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

    // 旧的三个平铺按钮已经收成一个入口：页面上只有「更换头像」。
    expect(find.text('更换头像'), findsOneWidget);
    expect(find.text('重新裁剪'), findsNothing);
    expect(find.text('移除头像'), findsNothing);

    await tester.tap(find.text('更换头像'));
    await tester.pumpAndSettle();
    expect(find.text('选择新图片'), findsOneWidget);
    expect(find.text('重新裁剪'), findsOneWidget);
    expect(find.text('移除头像'), findsOneWidget);

    await tester.tap(find.text('移除头像'));
    await tester.pumpAndSettle();
    expect(find.text('选择头像'), findsOneWidget, reason: '移除后入口回到选择态');

    await tapSaveButton(tester);

    expect(repository.saveCalls, 1);
    expect(repository.lastClearAvatar, isTrue);
    expect(repository.lastSavedAvatar, isNull);
    expect((await repository.getProfile()).avatar, isNull);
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

  testWidgets('重试保存成功但账号时区被覆盖时采用新值并提示', (tester) async {
    final repository = _FakeProfileRepository(
      account: const ProfileAccount(
        userId: 'user-a',
        displayName: '小林',
        displayTimeZoneId: 'Asia/Shanghai',
      ),
    );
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

    // 选择东京后保存失败：停留在编辑页，等待就地重试。
    await pickProfileTimeZone(tester, '东京');
    await tester.enterText(
      find.byKey(const ValueKey('profile-nickname-field')),
      '小林',
    );
    await tapSaveButton(tester);
    expect(find.text('保存失败：云端暂不可用'), findsOneWidget);
    expect(find.text('重试同步'), findsOneWidget);

    // 重试成功，但账号存储按修订号保留了另一台设备写入的伦敦。
    repository.saveErrorMessage = null;
    repository.syncResultOverride = ProfileAccount(
      userId: 'user-a',
      displayName: '小林',
      displayTimeZoneId: 'Europe/London',
      updatedAt: DateTime.utc(2026, 11, 18),
    );
    await tester.tap(find.text('重试同步'));
    await tester.pumpAndSettle();

    expect(find.text('保存失败：云端暂不可用'), findsNothing);
    expect(find.text('重试同步'), findsNothing, reason: '重试成功不再是失败状态');
    expect(find.textContaining('账号时区已被其他设备更新'), findsOneWidget);
    expect(find.textContaining('已采用最新值：Europe/London'), findsOneWidget);
    // 页面不再停留在旧选择上：摘要与已加载值都指向账号最新值。
    expect(find.textContaining('伦敦（Europe/London）'), findsOneWidget);
  });

  testWidgets('编辑资料页提供七个城市时区并保存为账号值', (tester) async {
    final repository = _FakeProfileRepository(
      account: const ProfileAccount(
        userId: 'user-a',
        displayTimeZoneId: 'Asia/Shanghai',
      ),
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

    // 编辑页只保留一行摘要，17 个城市在「显示时区」二级页里才展开。
    // 这里改为进入二级页逐个核对，避免断言内联平铺的旧结构。
    expect(find.textContaining('跟随设备'), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('profile-timezone-entry')),
        matching: find.textContaining('北京（Asia/Shanghai）'),
      ),
      findsOneWidget,
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('profile-timezone-entry')),
    );
    await tester.pumpAndSettle();
    final summaryText = tester.widget<Text>(
      find.descendant(
        of: find.byKey(const ValueKey('profile-timezone-entry')),
        matching: find.text('北京（Asia/Shanghai）'),
      ),
    );
    expect(summaryText.maxLines, 1, reason: '摘要不得折成两行');
    final zoneTooltip = tester.widget<Tooltip>(
      find.ancestor(
        of: find.byIcon(Icons.info_outline),
        matching: find.byType(Tooltip),
      ),
    );
    expect(zoneTooltip.triggerMode, TooltipTriggerMode.tap);
    expect(zoneTooltip.message, contains('Asia/Shanghai'));
    expect(zoneTooltip.message, contains('04:00'));
    expect(
      zoneTooltip.message,
      contains('账号时区'),
      reason: '结算点按账号时区表达，不再写死北京时间',
    );

    // 进二级页核对 17 个城市与大区分组。
    await tester.tap(find.byKey(const ValueKey('profile-timezone-entry')));
    await tester.pumpAndSettle();
    for (final city in AccountTimeZones.cities) {
      expect(
        find.byKey(ValueKey('profile-timezone-chip-${city.timeZoneId}')),
        findsOneWidget,
        reason: '二级页必须列出 ${city.label}',
      );
    }
    // 每个大区分组都在，且不再靠 Wrap 自然换行把短名挤成孤行。
    for (final label in ['亚太', '澳新', '欧洲与 UTC', '北美']) {
      expect(find.text(label), findsOneWidget, reason: '二级页要有「$label」分组');
    }
    await tester.pageBack();
    await tester.pumpAndSettle();

    await pickProfileTimeZone(tester, '东京');
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('profile-timezone-entry')),
        matching: find.textContaining('东京（Asia/Tokyo）'),
      ),
      findsOneWidget,
      reason: '二级页确定后，编辑页的摘要要跟着更新',
    );

    await tester.enterText(
      find.byKey(const ValueKey('profile-nickname-field')),
      '小林',
    );
    await tapSaveButton(tester);

    expect(repository.lastTimeZoneId, 'Asia/Tokyo');
    expect((await repository.getProfile()).displayTimeZoneId, 'Asia/Tokyo');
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
    await tester.pumpWidget(
      MaterialApp(
        home: ProfileEditPage(
          repository: repository,
          avatarPicker: _FakeAvatarPicker(null),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 名单外的合法时区不被静默改写：编辑页摘要原样显示，二级页把它列成
    // 一颗「当前时区」胶囊，用户能看见并保留自己的当前值。
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('profile-timezone-entry')),
        matching: find.text('Asia/Kathmandu'),
      ),
      findsOneWidget,
      reason: '名单外时区按原 ID 显示，不退化成「未设置」',
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('profile-timezone-entry')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('profile-timezone-entry')));
    await tester.pumpAndSettle();
    expect(
      find.text('显示时区').evaluate().length,
      greaterThanOrEqualTo(1),
      reason: 'tile 必须能打开时区选择页',
    );
    // 名单外的时区在二级页里以「其他时区」一组呈现（该类城市没有中文短名，
    // 因此按原始 IANA ID 显示），用户能看见并保留自己的当前值。
    expect(find.text('其他时区'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('profile-nickname-field')),
      '小林',
    );
    await tapSaveButton(tester);

    // 没有改动时区时，保存请求会省略时区（null=保留），因此断言账号最终值
    // 保持 Kathmandu，而不是要求一个可选参数被重新发送。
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
    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.light),
        home: ProfileEditPage(
          repository: repository,
          avatarPicker: _FakeAvatarPicker(null),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await pickProfileTimeZone(tester, '洛杉矶');

    // 摘要现在由那一行的副标题承担（标题右侧只留 ⓘ），因此定位到 entry
    // 内部，并确认它仍严格单行、360dp 下完整显示。
    const summary = '洛杉矶（America/Los_Angeles）';
    final summaryFinder = find.descendant(
      of: find.byKey(const ValueKey('profile-timezone-entry')),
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

  testWidgets('注入 auth 时资料编辑页底部提供账号安全与修改密码入口', (tester) async {
    final repository = _FakeProfileRepository(
      account: ProfileAccount(userId: 'user-a', displayName: '小林'),
    );
    final auth = FakeAuthRepository()..signedInUser = 'user-a';
    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.light),
        home: ProfileEditPage(
          repository: repository,
          avatarPicker: _FakeAvatarPicker(null),
          authRepository: auth,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final entry = find.byKey(const ValueKey('profile-change-password-entry'));
    // 名单扩到 17 城后「账号安全」被推到 800×600 首屏之外：先滚到入口，
    // 再断言分组标题与两条入口都在同一段列表里。
    await tester.scrollUntilVisible(
      entry,
      160,
      scrollable: _editPageScrollable(),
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

  testWidgets('未注入 auth 时资料编辑页不显示账号安全分组', (tester) async {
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
    await tester.pumpAndSettle();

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
    expect(find.byType(PactaSectionHeader), findsOneWidget);
  });

  testWidgets('退出登录移入编辑资料底部的账号安全分组，先取消提醒再清登录状态', (tester) async {
    final repository = _FakeProfileRepository(
      account: ProfileAccount(userId: 'user-a', displayName: '小林'),
    );
    final auth = FakeAuthRepository()..signedInUser = 'user-a';
    final notifications = _RecordingNotificationService();
    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.light),
        home: ProfileEditPage(
          repository: repository,
          avatarPicker: _FakeAvatarPicker(null),
          authRepository: auth,
          notificationService: notifications,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final entry = find.byKey(const ValueKey('profile-sign-out-entry'));
    await tester.scrollUntilVisible(
      entry,
      160,
      scrollable: _editPageScrollable(),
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
    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.light),
        home: ProfileEditPage(
          repository: repository,
          avatarPicker: _FakeAvatarPicker(null),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 对照行随二级页走：进页先核对账号结算点，再选城市看它实时换算。
    await tester.ensureVisible(
      find.byKey(const ValueKey('profile-timezone-entry')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('profile-timezone-entry')));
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

    // 确定后回到编辑页；此时仍没有保存，账号值与「保存」按钮都未被触碰。
    await tester.tap(find.byKey(const ValueKey('profile-timezone-confirm')));
    await tester.pumpAndSettle();
    expect(repository.saveCalls, 0, reason: '预览不写账号');
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('profile-timezone-entry')),
        matching: find.textContaining('纽约'),
      ),
      findsOneWidget,
      reason: '确定后编辑页摘要显示新选择，但尚未提交',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('名片有个性签名时在昵称下方渲染签名文本', (tester) async {
    final repository = _FakeProfileRepository(
      account: ProfileAccount(
        userId: 'user-a',
        displayName: '小林',
        personalSignature: '每天进步一点点',
      ),
    );
    final overview = _FakeOverviewSource();
    await pumpCard(tester, repository: repository, overview: overview);
    await overview.emit();
    await tester.pump();

    expect(find.text('每天进步一点点'), findsOneWidget);
  });

  testWidgets('名片无个性签名时不渲染签名文本', (tester) async {
    final repository = _FakeProfileRepository(
      account: ProfileAccount(userId: 'user-a', displayName: '小林'),
    );
    final overview = _FakeOverviewSource();
    await pumpCard(tester, repository: repository, overview: overview);
    await overview.emit();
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

/// 只记录显式登出时释放了哪个账号的提醒绑定。
class _RecordingNotificationService extends DisabledFocusNotificationService {
  final releasedUserIds = <String?>[];

  @override
  Future<void> releaseUser(String? userId) async {
    releasedUserIds.add(userId);
  }
}

/// 从编辑页进入「显示时区」二级页并选中一颗城市胶囊。
///
/// 时区选择已收成二级页：编辑页只剩一行摘要，不再内联 17 个胶囊。选择本身
/// 不写库，仍要点「保存」才提交，所以这里只负责「进去、点、确定」。
Future<void> pickProfileTimeZone(WidgetTester tester, String city) async {
  await tester.ensureVisible(
    find.byKey(const ValueKey('profile-timezone-entry')),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('profile-timezone-entry')));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text(city));
  await tester.pumpAndSettle();
  await tester.tap(find.text(city));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('profile-timezone-confirm')));
  await tester.pumpAndSettle();
}
