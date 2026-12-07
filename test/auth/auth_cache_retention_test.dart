import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pacta/main.dart';
import 'package:pacta/src/auth/supabase_auth_repository.dart';
import 'package:pacta/src/tasks/task_models.dart';
import 'package:pacta/src/tasks/task_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../support/fake_auth_repository.dart';
import '../support/test_database.dart';

const _jsonHeaders = {'content-type': 'application/json'};

const _sessionBody = {
  'access_token': 'access-token',
  'token_type': 'bearer',
  'expires_in': 3600,
  'refresh_token': 'refresh-token',
  'user': {
    'id': 'user-id',
    'email': 'user@example.com',
    'created_at': '2026-01-01T00:00:00Z',
  },
};

http.Response _json(Object body, int status, http.BaseRequest request) =>
    http.Response(
      body is String ? body : jsonEncode(body),
      status,
      headers: _jsonHeaders,
      request: request,
    );

SupabaseClient _client({
  bool failLogout = false,
  bool signUpWithoutSession = false,
}) {
  final client = SupabaseClient(
    'https://pacta-test.supabase.co',
    'publishable-test-key',
    authOptions: const AuthClientOptions(
      authFlowType: AuthFlowType.implicit,
      autoRefreshToken: false,
    ),
    httpClient: MockClient((request) async {
      if (request.url.path == '/auth/v1/token') {
        return _json(_sessionBody, 200, request);
      }
      if (request.url.path == '/auth/v1/signup') {
        return _json(
          signUpWithoutSession ? {'user': _sessionBody['user']} : _sessionBody,
          200,
          request,
        );
      }
      if (request.url.path == '/auth/v1/logout') {
        if (failLogout) {
          return _json({'message': 'server unavailable'}, 503, request);
        }
        return http.Response('', 204, request: request);
      }
      return _json('{"message":"unexpected path"}', 404, request);
    }),
  );
  addTearDown(client.dispose);
  return client;
}

({
  SupabaseAuthRepository repository,
  StreamController<AuthSessionSignal> signals,
  List<String?> emissions,
})
_harness({
  SupabaseClient? client,
  String? retainedEmail,
  String? retainedUserId,
}) {
  final signals = StreamController<AuthSessionSignal>.broadcast();
  addTearDown(signals.close);
  final repository = SupabaseAuthRepository.withSignals(
    client ?? _client(),
    signals.stream,
    retainedEmail: retainedEmail,
    retainedUserId: retainedUserId,
  );
  addTearDown(repository.dispose);
  final emissions = <String?>[];
  final subscription = repository.authState.listen(emissions.add);
  addTearDown(subscription.cancel);
  return (repository: repository, signals: signals, emissions: emissions);
}

const _signedIn = AuthSessionSignal(
  email: 'user@example.com',
  userId: 'user-id',
);

void main() {
  group('登录失败与本地缓存保留', () {
    testWidgets('鉴权异常只显示 message，不把 statusCode/code 拼到屏上', (tester) async {
      final auth = FakeAuthRepository()
        ..signInError = const AuthException(
          'Invalid login credentials',
          statusCode: '400',
          code: 'invalid_credentials',
        );
      await tester.pumpWidget(PactaApp(authRepository: auth));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).at(0), 'user@example.com');
      await tester.enterText(
        find.byType(TextField).at(1),
        'incorrect-password',
      );
      await tester.tap(find.widgetWithText(FilledButton, '登录'));
      await tester.pumpAndSettle();

      expect(find.text('邮箱或密码错误，请核对后重试。'), findsOneWidget);
      expect(find.textContaining('statusCode'), findsNothing);
      expect(find.textContaining('invalid_credentials'), findsNothing);
      expect(auth.currentUserId, isNull);
    });

    testWidgets('failed login leaves the existing local task cache intact', (
      tester,
    ) async {
      final database = openTestDatabase();
      addTearDown(database.close);
      final remote = InMemoryTaskRemote();
      final cachedTasks = LocalTaskRepository(
        database: database,
        userId: 'user@example.com',
        remote: remote,
      );
      addTearDown(cachedTasks.dispose);
      await cachedTasks.createGoal(
        const GoalDraft(
          title: 'Existing cached goal',
          classification: TaskClassification.regular,
        ),
      );

      final auth = FakeAuthRepository()
        ..signInError = StateError('Invalid login credentials');
      final app = PactaApp(
        authRepository: auth,
        taskRepositoryFactory: (userId) => LocalTaskRepository(
          database: database,
          userId: userId,
          remote: remote,
        ),
      );
      await tester.pumpWidget(app);
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).at(0), 'user@example.com');
      await tester.enterText(
        find.byType(TextField).at(1),
        'incorrect-password',
      );
      await tester.tap(find.widgetWithText(FilledButton, '登录'));
      await tester.pumpAndSettle();

      expect(find.text('邮箱或密码错误，请核对后重试。'), findsOneWidget);
      expect(auth.currentUserId, isNull);

      auth.signInError = null;
      await auth.signIn(email: 'user@example.com', password: 'valid-password');
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(app);
      await tester.pumpAndSettle();
      await tester.tap(find.text('计划'));
      await tester.pumpAndSettle();

      expect(find.text('Existing cached goal'), findsOneWidget);
    });
  });

  group('SupabaseAuthRepository 离线会话保活', () {
    test('离线空会话（token 刷新失败）保留已登录身份，不发射 null', () async {
      final harness = _harness(
        retainedEmail: 'user@example.com',
        retainedUserId: 'user-id',
      );

      await pumpEventQueue();
      expect(harness.emissions, ['user@example.com']);

      harness.signals.add(const AuthSessionSignal.signedOut());
      await pumpEventQueue();

      expect(harness.repository.currentUserIdentifier, 'user@example.com');
      expect(harness.repository.currentUserId, 'user-id');
      expect(harness.emissions, [
        'user@example.com',
      ], reason: '离线刷新失败不是用户主动登出，界面必须留在原页面');
    });

    test('主动 signOut 后才回到未登录并清空本地保留身份', () async {
      final harness = _harness(
        retainedEmail: 'user@example.com',
        retainedUserId: 'user-id',
      );

      await harness.repository.signOut();
      await pumpEventQueue();

      expect(harness.repository.currentUserIdentifier, isNull);
      expect(harness.repository.currentUserId, isNull);
      expect(harness.emissions, ['user@example.com', null]);
    });

    test('离线时 signOut 请求失败也完成本地清理', () async {
      final harness = _harness(client: _client(failLogout: true));

      await harness.repository.signIn(
        email: 'user@example.com',
        password: 'current-secret',
      );
      expect(harness.repository.currentUserIdentifier, 'user@example.com');

      await expectLater(harness.repository.signOut(), completes);

      expect(harness.repository.currentUserIdentifier, isNull);
      expect(harness.repository.currentUserId, isNull);
      expect(harness.emissions.last, isNull);
    });

    test('同一身份重复事件只发射一次', () async {
      final harness = _harness(
        retainedEmail: 'user@example.com',
        retainedUserId: 'user-id',
      );

      harness.signals.add(_signedIn);
      await pumpEventQueue();
      expect(harness.emissions, ['user@example.com']);

      harness.signals.add(
        const AuthSessionSignal(email: 'other@example.com', userId: 'other-id'),
      );
      await pumpEventQueue();
      expect(harness.emissions, ['user@example.com', 'other@example.com']);
    });

    test('登录成功后重置主动登出标记，之后的空会话仍然保活', () async {
      final harness = _harness();

      await harness.repository.signOut();
      expect(harness.repository.currentUserIdentifier, isNull);

      await harness.repository.signIn(
        email: 'user@example.com',
        password: 'current-secret',
      );
      expect(harness.repository.currentUserIdentifier, 'user@example.com');

      harness.signals.add(const AuthSessionSignal.signedOut());
      await pumpEventQueue();

      expect(harness.repository.currentUserIdentifier, 'user@example.com');
      expect(harness.repository.currentUserId, 'user-id');
    });

    test('后到的订阅者先收到重放身份，再收到后续变化', () async {
      final harness = _harness(
        retainedEmail: 'user@example.com',
        retainedUserId: 'user-id',
      );
      final late = <String?>[];
      final subscription = harness.repository.authState.listen(late.add);
      addTearDown(subscription.cancel);
      await pumpEventQueue();

      expect(late, ['user@example.com']);

      await harness.repository.signOut();
      await pumpEventQueue();

      expect(late, ['user@example.com', null]);
    });

    test('signUp 返回会话时记录身份', () async {
      final harness = _harness();

      await harness.repository.signUp(
        email: 'user@example.com',
        password: 'current-secret',
      );
      await pumpEventQueue();

      expect(harness.repository.currentUserIdentifier, 'user@example.com');
      expect(harness.repository.currentUserId, 'user-id');
      expect(harness.emissions, [null, 'user@example.com']);
    });

    test('signUp 需要邮箱确认（无会话）时不提前认为已登录', () async {
      final harness = _harness(client: _client(signUpWithoutSession: true));

      await harness.repository.signUp(
        email: 'user@example.com',
        password: 'current-secret',
      );

      expect(harness.repository.currentUserIdentifier, isNull);
      expect(harness.repository.currentUserId, isNull);
    });
  });
}
