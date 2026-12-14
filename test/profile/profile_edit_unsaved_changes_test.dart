import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/profile/avatar_image.dart';
import 'package:pacta/src/profile/avatar_picker.dart';
import 'package:pacta/src/profile/profile_edit_page.dart';
import 'package:pacta/src/profile/profile_models.dart';
import 'package:pacta/src/profile/profile_repository.dart';
import 'package:pacta/src/theme/pacta_theme.dart';
import 'package:pacta/src/ui/pacta_circle_icon_button.dart';

/// 编辑页的退出保护：有未保存改动时先问「放弃 / 保存 / 取消」。
///
/// 这里的重点不是弹窗长什么样，而是三条出口各自的后果必须与按钮文案一致：
/// 放弃丢掉改动、保存提交后退出、取消留在本页继续改。
class _FakeRepository implements ProfileRepository {
  _FakeRepository({ProfileAccount? account})
    : _account = account ?? const ProfileAccount(userId: 'user-a');

  ProfileAccount _account;
  int saveCalls = 0;
  String? lastSavedSignature;

  @override
  Stream<ProfileAccount> watchProfile() => Stream.value(_account);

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
    lastSavedSignature = personalSignature;
    _account = _account.copyWith(
      displayName: displayName,
      personalSignature: personalSignature ?? _account.personalSignature,
      clearAvatar: clearAvatar,
      avatar: avatar,
      displayTimeZoneId: timeZoneId ?? _account.displayTimeZoneId,
    );
    return _account;
  }

  @override
  Future<ProfileAccount> syncProfile() async => _account;

  @override
  Future<ProfileAccount> ensureDisplayTimeZone({
    String? deviceTimeZoneId,
  }) async => _account;

  @override
  Future<void> dispose() async {}
}

class _NoPicker implements AvatarPicker {
  const _NoPicker();

  @override
  Future<Uint8List?> pickSingleImage() async => null;
}

/// 一个把自己 push 到导航栈上的宿主，好让「返回」有地方可退。
class _Host extends StatelessWidget {
  const _Host({required this.repository});

  final ProfileRepository repository;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Builder(
        builder: (context) => Center(
          child: ElevatedButton(
            key: const ValueKey('open-editor'),
            onPressed: () => Navigator.of(context).push<void>(
              MaterialPageRoute<void>(
                builder: (_) => ProfileEditPage(
                  repository: repository,
                  avatarPicker: const _NoPicker(),
                ),
              ),
            ),
            child: const Text('打开编辑页'),
          ),
        ),
      ),
    );
  }
}

Future<void> _openEditor(WidgetTester tester, ProfileRepository repo) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: pactaTheme(Brightness.light),
      home: _Host(repository: repo),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('open-editor')));
  await tester.pumpAndSettle();
}

Future<void> _leave(WidgetTester tester) async {
  // 走左上角返回：与系统返回键共用同一条判定。
  await tester.tap(find.byType(PactaBackButton));
  await tester.pumpAndSettle();
}

void main() {
  group('无改动时直接退出', () {
    testWidgets('什么都不改，返回不弹窗', (tester) async {
      final repo = _FakeRepository(
        account: const ProfileAccount(userId: 'user-a', displayName: '小林'),
      );
      await _openEditor(tester, repo);
      await _leave(tester);

      expect(find.text('要保存这次修改吗？'), findsNothing);
      expect(find.byType(ProfileEditPage), findsNothing, reason: '正常退出');
    });
  });

  group('有改动时三选', () {
    testWidgets('只多打一个空格不算改动', (tester) async {
      final repo = _FakeRepository(
        account: const ProfileAccount(userId: 'user-a', displayName: '小林'),
      );
      await _openEditor(tester, repo);
      await tester.enterText(
        find.byKey(const ValueKey('profile-nickname-field')),
        '小林 ',
      );
      await tester.pumpAndSettle();
      await _leave(tester);

      expect(find.text('要保存这次修改吗？'), findsNothing, reason: '首尾空白不算改动');
      expect(find.byType(ProfileEditPage), findsNothing);
    });

    testWidgets('取消：留在编辑页，改动还在', (tester) async {
      final repo = _FakeRepository(
        account: const ProfileAccount(userId: 'user-a', displayName: '小林'),
      );
      await _openEditor(tester, repo);
      await tester.enterText(
        find.byKey(const ValueKey('profile-signature-field')),
        '新的签名',
      );
      await tester.pumpAndSettle();
      await _leave(tester);

      expect(find.text('要保存这次修改吗？'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('profile-cancel-leave')));
      await tester.pumpAndSettle();

      expect(repo.saveCalls, 0, reason: '取消不得提交');
      expect(find.byType(ProfileEditPage), findsOneWidget, reason: '仍在本页');
      expect(find.text('新的签名'), findsOneWidget, reason: '改动未被丢弃');
    });

    testWidgets('放弃：退出且不提交，改动丢掉', (tester) async {
      final repo = _FakeRepository(
        account: const ProfileAccount(userId: 'user-a', displayName: '小林'),
      );
      await _openEditor(tester, repo);
      await tester.enterText(
        find.byKey(const ValueKey('profile-signature-field')),
        '会被放弃的签名',
      );
      await tester.pumpAndSettle();
      await _leave(tester);

      await tester.tap(find.byKey(const ValueKey('profile-discard-changes')));
      await tester.pumpAndSettle();

      expect(repo.saveCalls, 0, reason: '放弃不得提交');
      expect(find.byType(ProfileEditPage), findsNothing, reason: '已退出');
      expect((await repo.getProfile()).personalSignature, isNot('会被放弃的签名'));
    });

    testWidgets('保存：提交后退出', (tester) async {
      final repo = _FakeRepository(
        account: const ProfileAccount(userId: 'user-a', displayName: '小林'),
      );
      await _openEditor(tester, repo);
      await tester.enterText(
        find.byKey(const ValueKey('profile-signature-field')),
        '要保存的签名',
      );
      await tester.pumpAndSettle();
      await _leave(tester);

      await tester.tap(find.byKey(const ValueKey('profile-save-and-leave')));
      await tester.pumpAndSettle();

      expect(repo.saveCalls, 1, reason: '点保存就只提交一次');
      expect(repo.lastSavedSignature, '要保存的签名');
      expect(find.byType(ProfileEditPage), findsNothing, reason: '保存成功即退出');
    });

    testWidgets('保存失败留在编辑页，报错可见', (tester) async {
      final repo = _FailingRepository(
        account: const ProfileAccount(userId: 'user-a', displayName: '小林'),
      );
      await _openEditor(tester, repo);
      await tester.enterText(
        find.byKey(const ValueKey('profile-signature-field')),
        '存不上的签名',
      );
      await tester.pumpAndSettle();
      await _leave(tester);

      await tester.tap(find.byKey(const ValueKey('profile-save-and-leave')));
      await tester.pumpAndSettle();

      expect(
        find.byType(ProfileEditPage),
        findsOneWidget,
        reason: '保存失败不得假装退出',
      );
      expect(repo.saveCalls, 1);
    });

    testWidgets('系统返回键与左上角返回走同一条判定', (tester) async {
      final repo = _FakeRepository(
        account: const ProfileAccount(userId: 'user-a', displayName: '小林'),
      );
      await _openEditor(tester, repo);
      await tester.enterText(
        find.byKey(const ValueKey('profile-nickname-field')),
        '小林二号',
      );
      await tester.pumpAndSettle();

      // 模拟 Android 系统返回。
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.text('要保存这次修改吗？'), findsOneWidget, reason: '系统返回同样要被拦一次');
      await tester.tap(find.byKey(const ValueKey('profile-cancel-leave')));
      await tester.pumpAndSettle();
      expect(find.byType(ProfileEditPage), findsOneWidget);
    });
  });
}

class _FailingRepository extends _FakeRepository {
  _FailingRepository({super.account});

  @override
  Future<ProfileAccount> saveProfile({
    required String displayName,
    ProfileAvatar? avatar,
    bool clearAvatar = false,
    String? timeZoneId,
    String? personalSignature,
  }) async {
    saveCalls++;
    throw StateError('保存失败：云端暂不可用');
  }
}
