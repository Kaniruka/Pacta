import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/auth/user_lifecycle.dart';
import 'package:pacta/src/auth/user_lifecycle_models.dart';
import 'package:pacta/src/sync/cloud_access_gate.dart';

import '../support/fake_auth_repository.dart';

class _FakeLifecycle implements UserLifecycleStatusRepository {
  UserLifecycleStatus? cached = _status();
  UserLifecycleStatus refreshed = _status();
  Completer<void>? refreshGate;
  int cachedReads = 0;
  int refreshes = 0;

  @override
  Stream<UserLifecycleStatus?> watchStatus() => const Stream.empty();

  @override
  Future<UserLifecycleStatus?> readCachedStatus() async {
    cachedReads++;
    return cached;
  }

  @override
  Future<UserLifecycleStatus> refresh() async {
    refreshes++;
    final gate = refreshGate;
    if (gate != null) await gate.future;
    return refreshed;
  }

  static UserLifecycleStatus _status({bool isSuspended = false}) =>
      UserLifecycleStatus(
        isSuspended: isSuspended,
        checkedAt: DateTime.utc(2026, 12, 8),
      );
}

void main() {
  group('CloudAccessGate', () {
    test(
      'allows an active signed-in account after a fresh lifecycle read',
      () async {
        final auth = FakeAuthRepository()..signedInUser = 'user-1';
        final lifecycle = _FakeLifecycle();
        final gate = CloudAccessGate(
          userId: 'user-1',
          auth: auth,
          lifecycle: lifecycle,
        );

        expect(await gate.canAccess(), isTrue);
        expect(lifecycle.refreshes, 1);
      },
    );

    test(
      'denies without reading lifecycle when the account already changed',
      () async {
        final auth = FakeAuthRepository()..signedInUser = 'user-2';
        final lifecycle = _FakeLifecycle();
        final gate = CloudAccessGate(
          userId: 'user-1',
          auth: auth,
          lifecycle: lifecycle,
        );

        expect(await gate.canAccess(), isFalse);
        expect(lifecycle.refreshes, 0);
      },
    );

    test(
      'denies when the account switches while the lifecycle read is pending',
      () async {
        final auth = FakeAuthRepository()..signedInUser = 'user-1';
        final lifecycle = _FakeLifecycle()..refreshGate = Completer<void>();
        final gate = CloudAccessGate(
          userId: 'user-1',
          auth: auth,
          lifecycle: lifecycle,
        );

        final result = gate.canAccess();
        auth.signedInUser = 'user-2';
        lifecycle.refreshGate!.complete();

        expect(await result, isFalse);
      },
    );

    test('denies a suspended account', () async {
      final auth = FakeAuthRepository()..signedInUser = 'user-1';
      final lifecycle = _FakeLifecycle()
        ..refreshed = _FakeLifecycle._status(isSuspended: true);
      final gate = CloudAccessGate(
        userId: 'user-1',
        auth: auth,
        lifecycle: lifecycle,
      );

      expect(await gate.canAccess(), isFalse);
    });

    test('cached check allows an active account without refreshing', () async {
      final auth = FakeAuthRepository()..signedInUser = 'user-1';
      final lifecycle = _FakeLifecycle();
      final gate = CloudAccessGate(
        userId: 'user-1',
        auth: auth,
        lifecycle: lifecycle,
      );

      expect(await gate.isAccessible(), isTrue);
      expect(lifecycle.cachedReads, 1);
      expect(lifecycle.refreshes, 0);
    });

    test('cached check denies when no status has been read yet', () async {
      final auth = FakeAuthRepository()..signedInUser = 'user-1';
      final lifecycle = _FakeLifecycle()..cached = null;
      final gate = CloudAccessGate(
        userId: 'user-1',
        auth: auth,
        lifecycle: lifecycle,
      );

      expect(await gate.isAccessible(), isFalse);
    });

    test('cached check denies a suspended account', () async {
      final auth = FakeAuthRepository()..signedInUser = 'user-1';
      final lifecycle = _FakeLifecycle()
        ..cached = _FakeLifecycle._status(isSuspended: true);
      final gate = CloudAccessGate(
        userId: 'user-1',
        auth: auth,
        lifecycle: lifecycle,
      );

      expect(await gate.isAccessible(), isFalse);
    });
  });
}
