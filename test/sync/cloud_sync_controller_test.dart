import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/focus/focus_models.dart';
import 'package:pacta/src/focus/focus_repository.dart';
import 'package:pacta/src/sync/cloud_auto_upload.dart';
import 'package:pacta/src/sync/cloud_auto_upload_preference.dart';
import 'package:pacta/src/sync/cloud_auto_upload_queue.dart';
import 'package:pacta/src/sync/cloud_snapshot_repository.dart';
import 'package:pacta/src/sync/cloud_sync_controller.dart';
import 'package:pacta/src/sync/cloud_sync_result.dart';
import 'package:pacta/src/sync/cloud_version_check.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/test_database.dart';

const _userId = 'user-a';

CloudSnapshotMetadata _metadata(int revision) => CloudSnapshotMetadata(
  revision: revision,
  deviceId: 'device-a',
  deviceName: '手机 A',
  dataUpdatedAt: DateTime.utc(2026, 12, 8, 3),
  uploadedAt: DateTime.utc(2026, 12, 8, 4),
  rowCount: 3,
);

CloudSnapshotLocalState _local({bool unfinishedFlow = false}) =>
    CloudSnapshotLocalState(
      fingerprint: 'v2:local',
      payload: const <String, dynamic>{},
      rowCount: 0,
      dataUpdatedAt: DateTime.utc(2026, 12, 8, 4),
      hasUnfinishedFlow: unfinishedFlow,
    );

class _ProbeVersionCheck extends CloudVersionCheck {
  _ProbeVersionCheck(CloudSnapshotRepository repository)
    : super(
        repository: repository,
        now: () => DateTime.utc(2026, 12, 8, 5),
        canAccess: () async => true,
        isAccessible: () async => true,
      );

  final checks = <bool>[];

  @override
  Future<void> check({bool force = false}) async {
    checks.add(force);
  }

  void emit() => notifyListeners();
}

class _ProbeRepository extends CloudSnapshotRepository {
  _ProbeRepository()
    : super(
        database: openTestDatabase(),
        remote: InMemoryCloudSnapshotRemote(),
        userId: _userId,
        deviceId: 'device-a',
        deviceName: '手机 A',
      );

  bool unfinishedFlow = false;

  @override
  Future<CloudSnapshotLocalState> captureLocalState() async =>
      _local(unfinishedFlow: unfinishedFlow);

  @override
  Future<CloudSyncResult?> loadSyncResult() async => null;
}

class _FakeFocusRepository extends UnavailableFocusRepository {
  final controller = StreamController<List<FocusSession>>.broadcast();

  @override
  Stream<List<FocusSession>> watchSessions() => controller.stream;
}

class _ProbeAutoUpload extends CloudAutoUploadCoordinator {
  _ProbeAutoUpload(CloudSnapshotRepository repository)
    : super(
        userId: _userId,
        repository: repository,
        preference: const CloudAutoUploadPreference(),
        queueStore: const SharedPreferencesCloudAutoUploadQueueStore(),
        canAccess: () async => true,
        isAccessible: () async => true,
      );

  String? blocked;

  @override
  String? get blockedReason => blocked;

  void emit() => notifyListeners();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('automatic version prompt', () {
    late _ProbeRepository repository;
    late _ProbeVersionCheck check;
    late _FakeFocusRepository focus;
    late CloudSyncController controller;

    setUp(() {
      repository = _ProbeRepository();
      check = _ProbeVersionCheck(repository)
        ..hasPendingVersion = true
        ..metadata = _metadata(3)
        ..completedChecks = 1;
      focus = _FakeFocusRepository();
      controller = CloudSyncController(
        repository: repository,
        versionCheck: check,
        autoUpload: null,
        focusRepository: focus,
        onDownloaded: () async {},
      );
    });

    tearDown(() async {
      controller.dispose();
      await focus.controller.close();
      await repository.database.close();
    });

    test('ready offer carries both ends and is presented only once', () async {
      final offer = await controller.evaluateAutomatic();

      expect(offer, isNotNull);
      expect(offer!.deferred, isFalse);
      expect(offer.local, isNotNull);
      expect(offer.cloud, same(check.metadata));
      expect(await controller.evaluateAutomatic(), isNull);
    });

    test(
      'defers while a focus flow runs, then re-checks after it ends',
      () async {
        repository.unfinishedFlow = true;

        final offer = await controller.evaluateAutomatic();

        expect(offer!.deferred, isTrue);
        expect(controller.waitingForFlow, isTrue);
        expect(check.checks, isEmpty);

        repository.unfinishedFlow = false;
        focus.controller.add(const <FocusSession>[]);
        await Future<void>.delayed(Duration.zero);
        await Future<void>.delayed(Duration.zero);

        expect(check.checks, <bool>[true]);
        expect(controller.waitingForFlow, isFalse);
      },
    );
  });

  group('announcements', () {
    late _ProbeRepository repository;
    late _ProbeVersionCheck check;
    late _ProbeAutoUpload autoUpload;
    late CloudSyncController controller;

    setUp(() {
      repository = _ProbeRepository();
      check = _ProbeVersionCheck(repository);
      autoUpload = _ProbeAutoUpload(repository);
      controller = CloudSyncController(
        repository: repository,
        versionCheck: check,
        autoUpload: autoUpload,
        focusRepository: null,
        onDownloaded: () async {},
      );
    });

    tearDown(() async {
      controller.dispose();
      await repository.database.close();
    });

    test('reports a cloud check failure once until it clears', () async {
      check.failed = true;
      check.emit();
      await Future<void>.delayed(Duration.zero);

      expect(controller.takeMessages(), <String>['云端检查失败，稍后可重试。']);

      check.emit();
      expect(controller.takeMessages(), isEmpty);

      check.failed = false;
      check.emit();
      expect(controller.takeMessages(), isEmpty);

      check.failed = true;
      check.emit();
      expect(controller.takeMessages(), <String>['云端检查失败，稍后可重试。']);
    });

    test('reports a changed auto-upload stop reason once', () async {
      autoUpload.blocked = '云端有待处理更新';
      autoUpload.emit();

      expect(controller.takeMessages(), <String>['自动上传已停止：云端有待处理更新']);

      autoUpload.emit();
      expect(controller.takeMessages(), isEmpty);

      autoUpload.blocked = '账号已停用';
      autoUpload.emit();
      expect(controller.takeMessages(), <String>['自动上传已停止：账号已停用']);
    });
  });

  group('transfer', () {
    test(
      'background upload completes, announces once and clears the slot',
      () async {
        final database = openTestDatabase();
        final remote = InMemoryCloudSnapshotRemote();
        final repository = CloudSnapshotRepository(
          database: database,
          remote: remote,
          userId: _userId,
          deviceId: 'device-a',
          deviceName: '手机 A',
        );
        final controller = CloudSyncController(
          repository: repository,
          versionCheck: null,
          autoUpload: null,
          focusRepository: null,
          onDownloaded: () async {},
        );
        addTearDown(() async {
          controller.dispose();
          await database.close();
        });

        final local = await repository.captureLocalState();
        final transfer = controller.beginTransfer(upload: true, local: local)!;
        await transfer.start();
        await Future<void>.delayed(Duration.zero);

        expect(transfer.succeeded, isTrue);
        expect(controller.activeTransfer, isNull);
        expect(controller.takeMessages(), <String>['上传完成，已覆盖云端数据。']);
        expect(await remote.inspect(userId: _userId), isNotNull);
      },
    );

    test(
      'foreground upload keeps the finished transfer until cleared',
      () async {
        final database = openTestDatabase();
        final remote = InMemoryCloudSnapshotRemote();
        final repository = CloudSnapshotRepository(
          database: database,
          remote: remote,
          userId: _userId,
          deviceId: 'device-a',
          deviceName: '手机 A',
        );
        final controller = CloudSyncController(
          repository: repository,
          versionCheck: null,
          autoUpload: null,
          focusRepository: null,
          onDownloaded: () async {},
        );
        addTearDown(() async {
          controller.dispose();
          await database.close();
        });

        final local = await repository.captureLocalState();
        final transfer = controller.beginTransfer(upload: true, local: local)!;
        controller.attachTransferModal();
        await transfer.start();

        expect(transfer.succeeded, isTrue);
        expect(controller.activeTransfer, same(transfer));
        expect(controller.takeMessages(), isEmpty);

        controller.clearTransfer();
        expect(controller.activeTransfer, isNull);
      },
    );
  });
}
