import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_timezone/flutter_timezone.dart';

import '../auth/auth_repository.dart';
import '../auth/supabase_auth_repository.dart';
import '../auth/user_lifecycle.dart';
import '../focus/chain_signals_repository.dart';
import '../focus/focus_repository.dart';
import '../national_focus/national_focus_lighting_log_repository.dart';
import '../national_focus/national_focus_repository.dart';
import '../notifications/focus_notification_service.dart';
import '../notifications/notification_delivery.dart';
import '../notifications/schedule_reminder_plan.dart';
import '../open_capabilities/open_capabilities_access.dart';
import '../personal_memory/personal_memory_repository.dart';
import '../profile/avatar_picker.dart';
import '../profile/profile_overview.dart';
import '../profile/profile_repository.dart';
import '../quick_notes/quick_note_repository.dart';
import '../schedules/schedule_repository.dart';
import '../schedules/system_calendar/system_calendar_repository.dart';
import '../sync/cloud_auto_upload.dart';
import '../sync/cloud_auto_upload_preference.dart';
import '../sync/cloud_auto_upload_queue.dart';
import '../sync/cloud_auto_upload_signal.dart';
import '../sync/cloud_snapshot_repository.dart';
import '../sync/cloud_version_check.dart';
import '../tasks/task_repository.dart';
import '../time/account_time_zone.dart';
import '../time/pacta_time_zones.dart';
import '../update/update_controller.dart';
import 'focus_flow_routes.dart';
import 'startup_destination.dart';

final _authUserIdChangesProvider = StreamProvider<String?>((ref) {
  final auth = ref.watch(authRepositoryProvider);
  return auth.authState.map((_) => auth.currentUserId).distinct();
});
final authUserIdProvider = Provider<String?>((ref) {
  final auth = ref.watch(authRepositoryProvider);
  return ref
      .watch(_authUserIdChangesProvider)
      .when(
        data: (userId) => userId,
        loading: () => auth.currentUserId,
        error: (_, _) => auth.currentUserId,
      );
});

final cloudSnapshotRepositoryFactoryProvider =
    Provider<CloudSnapshotRepository Function(String userId)?>((ref) => null);

/// 自更新编排器；宿主未注入时为 null，界面入口仍在但只能提示稍后再试。
final updateControllerProvider = Provider<UpdateController?>((ref) => null);

final cloudSnapshotRepositoryProvider =
    Provider.autoDispose<CloudSnapshotRepository?>((ref) {
      final userId = ref.watch(authUserIdProvider);
      final factory = ref.watch(cloudSnapshotRepositoryFactoryProvider);
      return userId == null || factory == null ? null : factory(userId);
    });

final cloudCheckClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

/// Wall clock used by countdown surfaces. Production defaults to the system
/// clock; tests override it with the same mutable clock as their repository.
final displayClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

/// 根 Navigator 的路由追踪器：专注流程路由带名称入栈，通知重复点击时
/// 回到已有页面而不是再叠一层相同页面。
final focusFlowRouteTrackerProvider = Provider<FocusFlowRouteTracker>(
  (ref) => FocusFlowRouteTracker(),
);
final cloudVersionCheckProvider = Provider.autoDispose<CloudVersionCheck?>((
  ref,
) {
  final repository = ref.watch(cloudSnapshotRepositoryProvider);
  if (repository == null) return null;
  final lifecycle = ref.watch(userLifecycleStatusRepositoryProvider);
  final auth = ref.watch(authRepositoryProvider);
  final userId = repository.userId;
  final gate = CloudAccessGate(
    userId: userId,
    auth: auth,
    lifecycle: lifecycle,
  );
  final check = CloudVersionCheck(
    repository: repository,
    now: ref.watch(cloudCheckClockProvider),
    canAccess: gate.canAccess,
    isAccessible: gate.isAccessible,
  );
  ref.onDispose(check.dispose);
  return check;
});

final cloudAutoUploadPreferenceProvider = Provider<CloudAutoUploadPreference>(
  (ref) => const CloudAutoUploadPreference(),
);
final cloudAutoUploadQueueStoreProvider = Provider<CloudAutoUploadQueueStore>(
  (ref) => const SharedPreferencesCloudAutoUploadQueueStore(),
);

/// 自动上传的合并去抖窗口；应用测试可覆盖为零以跳过真实计时器。
final cloudAutoUploadDebounceProvider = Provider<Duration>(
  (ref) => CloudAutoUploadCoordinator.defaultDebounceDuration,
);

/// 业务仓储向自动上传协调器报告用户变动的信号总线。
///
/// 生产组合层在 `main.dart` 创建同一个总线并注入各仓储；测试可覆盖或
/// 直接自建总线。
final cloudAutoUploadSignalProvider = Provider<CloudAutoUploadSignalBus>(
  (ref) => CloudAutoUploadSignalBus(),
);

/// 设备级默认启动页偏好；不随账号或云端快照迁移。
final startupDestinationPreferenceProvider =
    Provider<StartupDestinationPreference>(
      (ref) => const StartupDestinationPreference(),
    );

/// 三条自动上传通道的协调器。它与版本检查共用同一仓储、访问判定与时钟，
/// 因此自动上传和手动同步看到的是同一份云端状态。
final cloudAutoUploadCoordinatorProvider =
    Provider.autoDispose<CloudAutoUploadCoordinator?>((ref) {
      final repository = ref.watch(cloudSnapshotRepositoryProvider);
      if (repository == null) return null;
      final lifecycle = ref.watch(userLifecycleStatusRepositoryProvider);
      final auth = ref.watch(authRepositoryProvider);
      final userId = repository.userId;
      final gate = CloudAccessGate(
        userId: userId,
        auth: auth,
        lifecycle: lifecycle,
      );
      final coordinator = CloudAutoUploadCoordinator(
        userId: userId,
        repository: repository,
        preference: ref.watch(cloudAutoUploadPreferenceProvider),
        queueStore: ref.watch(cloudAutoUploadQueueStoreProvider),
        versionCheck: ref.watch(cloudVersionCheckProvider),
        now: ref.watch(cloudCheckClockProvider),
        debounceDuration: ref.watch(cloudAutoUploadDebounceProvider),
        // 强制更新期间冻结自动上传：与访问判定同一条路径，后台去抖重试也
        // 不会在锁定期偷偷把数据传上云端。上传前先重读一次云端策略，
        // 避免离线期间缓存的放行判定让本应冻结的自动上传继续执行。
        canAccess: () async {
          await ref.read(updateControllerProvider)?.refreshCloudPolicy();
          return await gate.canAccess() &&
              (ref.read(updateControllerProvider)?.allowsCloudSync ?? true);
        },
        isAccessible: gate.isAccessible,
      );
      final signals = ref.watch(cloudAutoUploadSignalProvider);
      final target = coordinator.enqueue;
      signals.bind(target);
      ref.onDispose(() {
        signals.unbind(target);
        coordinator.dispose();
      });
      return coordinator;
    });

final chainSignalsRepositoryFactoryProvider =
    Provider<ChainSignalsRepository Function(String userId)?>((ref) => null);
final chainSignalsRepositoryProvider =
    Provider.autoDispose<ChainSignalsRepository?>((ref) {
      final userId = ref.watch(authUserIdProvider);
      final factory = ref.watch(chainSignalsRepositoryFactoryProvider);
      return userId == null || factory == null ? null : factory(userId);
    });

final profileRepositoryFactoryProvider =
    Provider<ProfileRepository Function(String userId)?>((ref) => null);

final profileRepositoryProvider = Provider.autoDispose<ProfileRepository>((
  ref,
) {
  final userId = ref.watch(authUserIdProvider);
  final factory = ref.watch(profileRepositoryFactoryProvider);
  if (userId == null || factory == null) {
    return const UnavailableProfileRepository();
  }
  final repository = factory(userId);
  ref.onDispose(repository.dispose);
  return repository;
});

/// 设备 IANA 时区，只作为账号显示时区的一次性迁移输入。
///
/// 显示路径不读它：账号没有值时用 [AccountTimeZones.fallbackId]，切换设备或
/// 设备时区变化都不会改变已有账号值的显示。
final deviceTimeZoneIdReaderProvider = Provider<Future<String?> Function()>(
  (ref) => readDeviceTimeZoneId,
);

/// 读取设备时区；读不到时返回 null（本次不迁移，稍后重试）。
Future<String?> readDeviceTimeZoneId() async {
  try {
    final zone = await FlutterTimezone.getLocalTimezone();
    return PactaTimeZones.contains(zone.identifier) ? zone.identifier : null;
  } catch (_) {
    return null;
  }
}

final avatarPickerProvider = Provider<AvatarPicker>(
  (ref) => const SystemAvatarPicker(),
);

final profileOverviewSourceProvider =
    Provider.autoDispose<ProfileOverviewSource>(
      (ref) => RepositoryProfileOverviewSource(
        nationalFocusRepository: ref.watch(nationalFocusRepositoryProvider),
        focusRepository: ref.watch(focusRepositoryProvider),
      ),
    );

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return const UnavailableAuthRepository();
});

final nationalFocusAiGrantRepositoryProvider =
    Provider.autoDispose<NationalFocusAiGrantRepository?>((ref) {
      final userId = ref.watch(authUserIdProvider);
      final factory = ref.watch(nationalFocusAiGrantRepositoryFactoryProvider);
      return userId == null || factory == null ? null : factory(userId);
    });

final personalMemoryRepositoryFactoryProvider =
    Provider<PersonalMemoryRepository Function(String userId)?>((ref) => null);

final personalMemoryRepositoryProvider =
    Provider.autoDispose<PersonalMemoryRepository?>((ref) {
      final userId = ref.watch(authUserIdProvider);
      final factory = ref.watch(personalMemoryRepositoryFactoryProvider);
      return userId == null || factory == null ? null : factory(userId);
    });

final userPurgeCleanupRepositoryProvider =
    Provider<UserPurgeCleanupRepository?>((ref) => null);

/// The real service; a fixture overrides it. The default has no platform behind
/// it, so every notification action is a safe no-op instead of a second class.
final focusNotificationServiceProvider = Provider<FocusNotificationService>((
  ref,
) {
  return FocusNotificationService(
    deliveryAdapter: const NoopNotificationDeliveryAdapter(),
  );
});

/// Opens one ordinary schedule reminder.
///
/// The Plan destination owns this navigation; the provider only exists so a
/// fixture or a test can observe the request instead of driving the real page.
final scheduleReminderOpenHandlerProvider =
    Provider<Future<void> Function(ScheduleReminderRequest)?>((ref) => null);

final taskRepositoryFactoryProvider =
    Provider<TaskRepository Function(String userId)>((ref) {
      return (_) => const UnavailableTaskRepository();
    });

final focusRepositoryFactoryProvider =
    Provider<FocusRepository Function(String userId)>((ref) {
      return (_) => const UnavailableFocusRepository();
    });

final taskRepositoryProvider = Provider.autoDispose<TaskRepository>((ref) {
  final userId = ref.watch(authUserIdProvider);
  if (userId == null) return const UnavailableTaskRepository();
  final repository = ref.watch(taskRepositoryFactoryProvider)(userId);
  ref.onDispose(repository.dispose);
  return repository;
});

final focusRepositoryProvider = Provider.autoDispose<FocusRepository>((ref) {
  final userId = ref.watch(authUserIdProvider);
  if (userId == null) return const UnavailableFocusRepository();
  final repository = ref.watch(focusRepositoryFactoryProvider)(userId);
  ref.onDispose(repository.dispose);
  return repository;
});

final nationalFocusRepositoryFactoryProvider =
    Provider<NationalFocusRepository Function(String userId)>((ref) {
      return (_) => const UnavailableNationalFocusRepository();
    });

final nationalFocusRepositoryProvider =
    Provider.autoDispose<NationalFocusRepository>((ref) {
      final userId = ref.watch(authUserIdProvider);
      if (userId == null) return const UnavailableNationalFocusRepository();
      final repository = ref.watch(nationalFocusRepositoryFactoryProvider)(
        userId,
      );
      ref.onDispose(repository.dispose);
      return repository;
    });

/// 随手记仓储（R2）；没有登录账号或未装配本机数据库时为空。
///
/// 计划日历据此决定是否显示随手记区与蓝色微点，以及是否发起任何读取。
final quickNoteRepositoryFactoryProvider =
    Provider<QuickNoteRepository Function(String userId)?>((ref) => null);

final quickNoteRepositoryProvider = Provider.autoDispose<QuickNoteRepository?>((
  ref,
) {
  final userId = ref.watch(authUserIdProvider);
  final factory = ref.watch(quickNoteRepositoryFactoryProvider);
  return userId == null || factory == null ? null : factory(userId);
});

/// 国策手动点亮日志仓储（R7）；数据页据此画金点，树页据此追加事件。
final lightingLogRepositoryFactoryProvider =
    Provider<NationalFocusLightingLogRepository Function(String userId)?>(
      (ref) => null,
    );

final lightingLogRepositoryProvider =
    Provider.autoDispose<NationalFocusLightingLogRepository?>((ref) {
      final userId = ref.watch(authUserIdProvider);
      final factory = ref.watch(lightingLogRepositoryFactoryProvider);
      return userId == null || factory == null ? null : factory(userId);
    });

final calendarRepositoryFactoryProvider =
    Provider<SystemCalendarImportRepository Function(String userId)>((ref) {
      return (_) => const UnavailableSystemCalendarImportRepository();
    });

final calendarRepositoryProvider =
    Provider.autoDispose<SystemCalendarImportRepository>((ref) {
      final userId = ref.watch(authUserIdProvider);
      if (userId == null) {
        return const UnavailableSystemCalendarImportRepository();
      }
      return ref.watch(calendarRepositoryFactoryProvider)(userId);
    });

final scheduleRepositoryFactoryProvider =
    Provider<ScheduleRepository Function(String userId)>((ref) {
      return (_) => const UnavailableScheduleRepository();
    });

final scheduleRepositoryProvider = Provider.autoDispose<ScheduleRepository>((
  ref,
) {
  final userId = ref.watch(authUserIdProvider);
  if (userId == null) return const UnavailableScheduleRepository();
  final repository = ref.watch(scheduleRepositoryFactoryProvider)(userId);
  ref.onDispose(repository.dispose);
  return repository;
});

final userLifecycleRepositoryFactoryProvider =
    Provider<UserLifecycleStatusRepository Function(String userId)>((ref) {
      return (_) => const UnavailableUserLifecycleStatusRepository();
    });

final userLifecycleStatusRepositoryProvider =
    Provider.autoDispose<UserLifecycleStatusRepository>((ref) {
      final userId = ref.watch(authUserIdProvider);
      if (userId == null) {
        return const UnavailableUserLifecycleStatusRepository();
      }
      return ref.watch(userLifecycleRepositoryFactoryProvider)(userId);
    });

/// 账号显示时区（02 合并前的窄适配器）。
///
/// 账号显示时区（02 合入后由账号资料提供）。
///
/// 保留这个窄入口：计划页只关心"显示用哪个时区"，不必知道来源。账号还没有
/// 有效值时用统一 fallback 常量，不退回本设备时区，也不写入任何偏好。
Future<String> resolveAccountDisplayTimeZoneId(
  ProfileRepository profileRepository,
) async {
  final profile = await profileRepository.getProfile();
  return AccountTimeZones.effectiveId(profile.displayTimeZoneId);
}

/// 下载覆盖本机数据后的统一失效：让受影响的仓储重新读表，并把已经不再
/// 成立的国策检查点结算掉。
///
/// 我的页同步入口、开放能力内的手动同步与通知入口共用这一段，避免三处
/// 各写一份、漏掉某张表。
Future<void> invalidateAfterCloudDownload(WidgetRef ref) async {
  ref.invalidate(taskRepositoryProvider);
  ref.invalidate(focusRepositoryProvider);
  ref.invalidate(nationalFocusRepositoryProvider);
  ref.invalidate(calendarRepositoryProvider);
  ref.invalidate(scheduleRepositoryProvider);
  ref.invalidate(quickNoteRepositoryProvider);
  ref.invalidate(lightingLogRepositoryProvider);
  await ref.read(nationalFocusRepositoryProvider).settleDueCheckpoints();
}

/// 当前账号的显示时区；未设置或读不到时为 null，调用方回退设备本地时间。
///
/// 纯显示层：不参与倒计时计算，也不写回任何偏好。
Future<String?> readAccountDisplayTimeZone(WidgetRef ref) async {
  try {
    final zoneId = (await ref.read(profileRepositoryProvider).getProfile())
        .displayTimeZoneId;
    return zoneId != null && AccountTimeZones.isKnown(zoneId) ? zoneId : null;
  } catch (_) {
    return null;
  }
}

/// Decides whether a cloud module may still act for [userId].
///
/// One gate serves version inspection, automatic upload and manual transfer, so
/// every path agrees on what "the account may touch the cloud" means. Both
/// checks re-read the account identity after the lifecycle read: an account
/// switch that lands mid-read denies access instead of letting the previous
/// account's work continue.
///
/// [canAccess] refreshes lifecycle state before work that writes or reads cloud
/// data; [isAccessible] trusts the cached state for background scheduling that
/// must not wait on the network.
class CloudAccessGate {
  const CloudAccessGate({
    required this.userId,
    required this.auth,
    required this.lifecycle,
  });

  final String userId;
  final AuthRepository auth;
  final UserLifecycleStatusRepository lifecycle;

  Future<bool> canAccess() async {
    if (auth.currentUserId != userId) return false;
    final status = await lifecycle.refresh();
    return auth.currentUserId == userId && !status.isSuspended;
  }

  Future<bool> isAccessible() async {
    if (auth.currentUserId != userId) return false;
    final status = await lifecycle.readCachedStatus();
    return auth.currentUserId == userId &&
        status != null &&
        !status.isSuspended;
  }
}
