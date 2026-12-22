import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'src/app/app_providers.dart';
import 'src/app/pacta_locales.dart';
import 'src/app/pacta_splash_gate.dart';
import 'src/auth/auth_repository.dart';
import 'src/auth/auth_screen.dart';
import 'src/auth/supabase_auth_repository.dart';
import 'src/auth/user_lifecycle.dart';
import 'src/focus/chain_signals_repository.dart';
import 'src/focus/focus_repository.dart';
import 'src/national_focus/national_focus_lighting_log_repository.dart';
import 'src/national_focus/national_focus_repository.dart';
import 'src/notifications/focus_notification_service.dart';
import 'src/notifications/notification_delivery.dart';
import 'src/notifications/schedule_reminder_plan.dart';
import 'src/open_capabilities/open_capabilities_access.dart';
import 'src/personal_memory/personal_memory_repository.dart';
import 'src/profile/about_pacta_page.dart' show pactaAppVersion;
import 'src/profile/profile_remote.dart';
import 'src/profile/profile_repository.dart';
import 'src/quick_notes/quick_note_repository.dart';
import 'src/schedules/schedule_repository.dart';
import 'src/schedules/system_calendar/system_calendar_provider.dart';
import 'src/schedules/system_calendar/system_calendar_repository.dart';
import 'src/sync/cloud_auto_upload_signal.dart';
import 'src/sync/cloud_snapshot_repository.dart';
import 'src/sync/source_device_info.dart';
import 'src/tasks/task_database.dart';
import 'src/tasks/task_repository.dart';
import 'src/theme/pacta_theme.dart';
import 'src/ui/pacta_keyboard_dismissal.dart';
import 'src/update/android_update_installer.dart';
import 'src/update/business_write_gate.dart';
import 'src/update/http_update_client.dart';
import 'src/update/supabase_compatibility_policy_source.dart';
import 'src/update/update_controller.dart';
import 'src/update/update_download_service.dart';
import 'src/update/update_http_client.dart';
import 'src/update/update_installer.dart';
import 'src/update/windows_update_installer.dart';

export 'src/app/app_providers.dart';
export 'src/app/app_shell.dart';
export 'src/app/pacta_splash_gate.dart';
export 'src/auth/auth_screen.dart';
export 'src/board/board_page.dart';
export 'src/data/data_page.dart';
export 'src/focus/focus_chain_page.dart';
export 'src/focus/focus_flow_helpers.dart';
export 'src/focus/focus_session_pages.dart';
export 'src/focus/focus_setup_dialog.dart';
export 'src/plan/goal_task_cards.dart';
export 'src/plan/plan_page.dart';
export 'src/plan/task_dialogs.dart';
export 'src/profile/my_page.dart';
export 'src/theme/pacta_theme.dart';
export 'src/ui/pacta_card_header.dart';
export 'src/ui/pacta_date_format.dart';
export 'src/ui/pacta_error_text.dart';
export 'src/ui/pacta_hold_action_reorder.dart';

Future<void> main() async {
  // 让 release 的图标精简器给 Lucide 实际用到的字形做子集；不调用时
  // lucide_icons_flutter 会把整套字重字体原样打包（约 3 MB）。
  LucideIcons.forceCompileTimeTreeShaking();
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final sourceDevice = await SourceDeviceInfo.load();
  final database = PactaDatabase.open();
  late final FocusNotificationService focusNotificationService;
  focusNotificationService = FocusNotificationService(
    accountTimeZoneReader: () => readAccountCheckpointTimeZoneId(
      database,
      focusNotificationService.ownerUserId,
    ),
  );
  await focusNotificationService.initialize();
  final url = const String.fromEnvironment('SUPABASE_URL');
  final key = const String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
  AuthRepository repository = const UnavailableAuthRepository();
  CloudSnapshotRemote? cloudRemote;
  ProfileRemote profileRemote = const UnavailableProfileRemote();
  NationalFocusAiGrantRepository Function(String userId)?
  nationalFocusAiGrantRepositoryFactory;
  PersonalMemoryRepository Function(String userId)?
  personalMemoryRepositoryFactory;
  if (url.isNotEmpty && key.isNotEmpty) {
    await Supabase.initialize(url: url, publishableKey: key);
    repository = SupabaseAuthRepository(Supabase.instance.client);
    cloudRemote = SupabaseCloudSnapshotRemote(Supabase.instance.client);
    profileRemote = SupabaseProfileRemote(Supabase.instance.client);
    nationalFocusAiGrantRepositoryFactory = (userId) =>
        SupabaseNationalFocusAiGrantRepository(
          client: Supabase.instance.client,
          userId: userId,
        );
    personalMemoryRepositoryFactory = (userId) => LocalPersonalMemoryRepository(
      userId: userId,
      remote: SupabasePersonalMemoryRemote(
        client: Supabase.instance.client,
        userId: userId,
      ),
      cacheStore: const SharedPreferencesPersonalMemoryCacheStore(),
    );
  }
  final purgeCleanupRepository = UserPurgeCleanupRepository(
    authRepository: repository,
    database: database,
  );
  // 业务仓储与自动上传协调器共用同一个信号总线：仓储只报告用户操作，
  // 协调器按三条开关决定是否排队。
  final autoUploadSignal = CloudAutoUploadSignalBus();
  // 自更新：平台安装交接与通知都只在对应平台上有实现；其余宿主保留入口
  // 但不会真的下载安装。
  final updateInstaller = Platform.isAndroid
      ? AndroidUpdateInstaller()
      : Platform.isWindows
      ? WindowsUpdateInstaller()
      : const UnsupportedUpdateInstaller();
  final updateNotifier = Platform.isAndroid
      ? AndroidUpdateNotifier()
      : Platform.isWindows
      ? WindowsUpdateNotifier()
      : const NoopUpdateNotifier();
  final updateController = UpdateController(
    currentVersion: pactaAppVersion,
    platformKey: Platform.isAndroid ? 'android-arm64' : 'windows-x64-setup',
    localSnapshotSchemaVersion: cloudSnapshotSchemaVersion,
    client: url.isNotEmpty
        ? GitHubReleaseClient(http: HttpUpdateHttpClient())
        : null,
    policySource: url.isNotEmpty && key.isNotEmpty
        ? SupabaseCompatibilityPolicySource(Supabase.instance.client)
        : null,
    notifier: updateNotifier,
    installer: updateInstaller,
    downloader: UpdateDownloadService(
      fetcher: HttpUpdateAssetFetcher(),
      installer: updateInstaller,
    ),
  );
  // 强制更新锁定期间，仓储在决定性写入入口查询同一闸门；deferred 阶段
  // 仍放行当前专注/预约自然结算。
  final businessWriteGate = BusinessWriteGate(
    () => updateController.allowsBusinessWrites,
  );
  runApp(
    PactaApp(
      updateController: updateController,
      authRepository: repository,
      cloudAutoUploadSignal: autoUploadSignal,
      nationalFocusMcpUrl: _nationalFocusMcpUrl(url),
      nationalFocusAiGrantRepositoryFactory:
          nationalFocusAiGrantRepositoryFactory,
      personalMemoryRepositoryFactory: personalMemoryRepositoryFactory,
      userPurgeCleanupRepository: purgeCleanupRepository,
      focusNotificationService: focusNotificationService,
      taskRepositoryFactory: (userId) => LocalTaskRepository(
        database: database,
        userId: userId,
        lifecycleAccess: LocalUserLifecycleAccess(
          database: database,
          userId: userId,
        ),
        autoUploadSignal: autoUploadSignal.notify,
        writeGate: businessWriteGate,
      ),
      focusRepositoryFactory: (userId) => LocalFocusRepository(
        database: database,
        userId: userId,
        lifecycleAccess: LocalUserLifecycleAccess(
          database: database,
          userId: userId,
        ),
        autoUploadSignal: autoUploadSignal.notify,
        writeGate: businessWriteGate,
      ),
      nationalFocusRepositoryFactory: (userId) => LocalNationalFocusRepository(
        database: database,
        userId: userId,
        lifecycleAccess: LocalUserLifecycleAccess(
          database: database,
          userId: userId,
        ),
        autoUploadSignal: autoUploadSignal.notify,
        writeGate: businessWriteGate,
      ),
      calendarRepositoryFactory: (userId) =>
          LocalSystemCalendarImportRepository(
            provider: Platform.isAndroid
                ? const AndroidCalendarProvider()
                : const UnsupportedCalendarProvider(),
            lifecycleAccess: LocalUserLifecycleAccess(
              database: database,
              userId: userId,
            ),
          ),
      scheduleRepositoryFactory: (userId) => LocalScheduleRepository(
        database: database,
        userId: userId,
        lifecycleAccess: LocalUserLifecycleAccess(
          database: database,
          userId: userId,
        ),
        autoUploadSignal: autoUploadSignal.notify,
        writeGate: businessWriteGate,
      ),
      quickNoteRepositoryFactory: (userId) => LocalQuickNoteRepository(
        database: database,
        userId: userId,
        lifecycleAccess: LocalUserLifecycleAccess(
          database: database,
          userId: userId,
        ),
        autoUploadSignal: autoUploadSignal.notify,
        writeGate: businessWriteGate,
      ),
      lightingLogRepositoryFactory: (userId) =>
          LocalNationalFocusLightingLogRepository(
            database: database,
            userId: userId,
            lifecycleAccess: LocalUserLifecycleAccess(
              database: database,
              userId: userId,
            ),
            writeGate: businessWriteGate,
          ),
      chainSignalsRepositoryFactory: (userId) => ChainSignalsRepository(
        database: database,
        userId: userId,
        lifecycleAccess: LocalUserLifecycleAccess(
          database: database,
          userId: userId,
        ),
      ),
      profileRepositoryFactory: (userId) => LocalProfileRepository(
        database: database,
        userId: userId,
        remote: profileRemote,
      ),
      cloudSnapshotRepositoryFactory: cloudRemote == null
          ? null
          : (userId) => CloudSnapshotRepository(
              database: database,
              remote: cloudRemote!,
              userId: userId,
              deviceName: sourceDevice.sourceLabel,
              deviceManufacturer: sourceDevice.manufacturer,
              deviceModel: sourceDevice.model,
            ),
      userLifecycleRepositoryFactory: (userId) => UserLifecycleRepository(
        authRepository: repository,
        localAccess: LocalUserLifecycleAccess(
          database: database,
          userId: userId,
        ),
      ),
    ),
  );
}

String? _nationalFocusMcpUrl(String supabaseUrl) {
  final baseUrl = supabaseUrl.trim().replaceFirst(RegExp(r'/+$'), '');
  if (baseUrl.isEmpty) return null;
  return '$baseUrl/functions/v1/national-focus-mcp/mcp';
}

class PactaApp extends StatelessWidget {
  const PactaApp({
    super.key,
    this.locale,
    required this.authRepository,
    this.nationalFocusMcpUrl,
    this.nationalFocusAiGrantRepositoryFactory,
    this.personalMemoryRepositoryFactory,
    this.userPurgeCleanupRepository,
    this.focusNotificationService,
    this.taskRepositoryFactory,
    this.focusRepositoryFactory,
    this.nationalFocusRepositoryFactory,
    this.calendarRepositoryFactory,
    this.scheduleRepositoryFactory,
    this.quickNoteRepositoryFactory,
    this.lightingLogRepositoryFactory,
    this.scheduleReminderOpenHandler,
    this.userLifecycleRepositoryFactory,
    this.cloudSnapshotRepositoryFactory,
    this.cloudAutoUploadSignal,
    this.cloudAutoUploadDebounce,
    this.cloudCheckClock = DateTime.now,
    this.displayClock = DateTime.now,
    this.chainSignalsRepositoryFactory,
    this.profileRepositoryFactory,
    this.deviceTimeZoneIdReader = readDeviceTimeZoneId,
    this.enableSplash,
    this.updateController,
  });

  /// 覆盖系统语言；为空时按设备首选语言在简体中文、繁体中文、英文之间解析。
  final Locale? locale;

  final ProfileRepository Function(String userId)? profileRepositoryFactory;

  /// Reads this device's IANA zone. It is only a one-time migration input for
  /// the account display time zone, never a display value.
  final Future<String?> Function() deviceTimeZoneIdReader;

  /// 开屏过渡开关：为空时只有真实 app 绑定播放动画，测试绑定直接渲染首屏。
  final bool? enableSplash;

  final CloudSnapshotRepository Function(String userId)?
  cloudSnapshotRepositoryFactory;

  /// 生产组合层注入的信号总线；未提供时由 Provider 自建（测试替身不报告）。
  final CloudAutoUploadSignalBus? cloudAutoUploadSignal;

  /// 测试可覆盖的自动上传去抖窗口；为空时用协调器默认值。
  final Duration? cloudAutoUploadDebounce;

  final ChainSignalsRepository Function(String userId)?
  chainSignalsRepositoryFactory;

  final DateTime Function() cloudCheckClock;

  /// Wall clock used by countdown surfaces; tests pass the same mutable clock
  /// as their repository so display and persistence agree.
  final DateTime Function() displayClock;

  final AuthRepository authRepository;
  final String? nationalFocusMcpUrl;
  final NationalFocusAiGrantRepository Function(String userId)?
  nationalFocusAiGrantRepositoryFactory;
  final PersonalMemoryRepository Function(String userId)?
  personalMemoryRepositoryFactory;
  final UserPurgeCleanupRepository? userPurgeCleanupRepository;
  final FocusNotificationService? focusNotificationService;
  final TaskRepository Function(String userId)? taskRepositoryFactory;
  final FocusRepository Function(String userId)? focusRepositoryFactory;
  final NationalFocusRepository Function(String userId)?
  nationalFocusRepositoryFactory;
  final SystemCalendarImportRepository Function(String userId)?
  calendarRepositoryFactory;
  final ScheduleRepository Function(String userId)? scheduleRepositoryFactory;
  final QuickNoteRepository Function(String userId)? quickNoteRepositoryFactory;
  final NationalFocusLightingLogRepository Function(String userId)?
  lightingLogRepositoryFactory;

  /// Opens an ordinary schedule reminder once the Plan destination is wired.
  final Future<void> Function(ScheduleReminderRequest)?
  scheduleReminderOpenHandler;
  final UserLifecycleStatusRepository Function(String userId)?
  userLifecycleRepositoryFactory;

  /// 自更新编排器；测试或未注入时为 null。
  final UpdateController? updateController;

  @override
  Widget build(BuildContext context) {
    return ProviderScope(
      overrides: [
        updateControllerProvider.overrideWithValue(updateController),
        cloudCheckClockProvider.overrideWithValue(cloudCheckClock),
        displayClockProvider.overrideWithValue(displayClock),
        chainSignalsRepositoryFactoryProvider.overrideWithValue(
          chainSignalsRepositoryFactory,
        ),
        profileRepositoryFactoryProvider.overrideWithValue(
          profileRepositoryFactory,
        ),
        deviceTimeZoneIdReaderProvider.overrideWithValue(
          deviceTimeZoneIdReader,
        ),
        cloudSnapshotRepositoryFactoryProvider.overrideWithValue(
          cloudSnapshotRepositoryFactory,
        ),
        if (cloudAutoUploadSignal case final signalBus?)
          cloudAutoUploadSignalProvider.overrideWithValue(signalBus),
        if (cloudAutoUploadDebounce case final debounce?)
          cloudAutoUploadDebounceProvider.overrideWithValue(debounce),
        authRepositoryProvider.overrideWithValue(authRepository),
        nationalFocusMcpUrlProvider.overrideWithValue(nationalFocusMcpUrl),
        nationalFocusAiGrantRepositoryFactoryProvider.overrideWithValue(
          nationalFocusAiGrantRepositoryFactory,
        ),
        personalMemoryRepositoryFactoryProvider.overrideWithValue(
          personalMemoryRepositoryFactory,
        ),
        userPurgeCleanupRepositoryProvider.overrideWithValue(
          userPurgeCleanupRepository,
        ),
        focusNotificationServiceProvider.overrideWithValue(
          focusNotificationService ??
              FocusNotificationService(
                deliveryAdapter: const NoopNotificationDeliveryAdapter(),
              ),
        ),
        taskRepositoryFactoryProvider.overrideWithValue(
          taskRepositoryFactory ?? (_) => const UnavailableTaskRepository(),
        ),
        focusRepositoryFactoryProvider.overrideWithValue(
          focusRepositoryFactory ?? (_) => const UnavailableFocusRepository(),
        ),
        nationalFocusRepositoryFactoryProvider.overrideWithValue(
          nationalFocusRepositoryFactory ??
              (_) => const UnavailableNationalFocusRepository(),
        ),
        calendarRepositoryFactoryProvider.overrideWithValue(
          calendarRepositoryFactory ??
              (_) => const UnavailableSystemCalendarImportRepository(),
        ),
        scheduleRepositoryFactoryProvider.overrideWithValue(
          scheduleRepositoryFactory ??
              (_) => const UnavailableScheduleRepository(),
        ),
        quickNoteRepositoryFactoryProvider.overrideWithValue(
          quickNoteRepositoryFactory,
        ),
        lightingLogRepositoryFactoryProvider.overrideWithValue(
          lightingLogRepositoryFactory,
        ),
        scheduleReminderOpenHandlerProvider.overrideWithValue(
          scheduleReminderOpenHandler,
        ),
        userLifecycleRepositoryFactoryProvider.overrideWithValue(
          userLifecycleRepositoryFactory ??
              (_) => const UnavailableUserLifecycleStatusRepository(),
        ),
      ],
      child: Consumer(
        builder: (context, ref, _) => MaterialApp(
          navigatorObservers: [ref.watch(focusFlowRouteTrackerProvider)],
          title: 'Pacta',
          locale: locale,
          localizationsDelegates: pactaLocalizationsDelegates,
          supportedLocales: pactaSupportedLocales,
          localeListResolutionCallback: resolvePactaLocaleList,
          scrollBehavior: const PactaScrollBehavior(),
          debugShowCheckedModeBanner: false,
          theme: pactaTheme(Brightness.light),
          darkTheme: pactaTheme(Brightness.dark),
          // 本地化会重写 textTheme，AppBar 主题必须在这里用本地化后的字阶补齐。
          // 键盘守卫同时挂在这里：软键盘被用户收起后清掉残留焦点，覆盖全部
          // 路由与弹层，且不触碰任何页面布局。
          builder: (context, child) {
            final theme = applyPactaPageTitle(Theme.of(context));
            final dark = theme.brightness == Brightness.dark;
            final iconBrightness = dark ? Brightness.light : Brightness.dark;
            return AnnotatedRegion<SystemUiOverlayStyle>(
              value: SystemUiOverlayStyle(
                statusBarColor: Colors.transparent,
                statusBarIconBrightness: iconBrightness,
                statusBarBrightness: theme.brightness,
                systemNavigationBarColor: Colors.transparent,
                systemNavigationBarDividerColor: Colors.transparent,
                systemNavigationBarIconBrightness: iconBrightness,
                systemNavigationBarContrastEnforced: false,
                systemStatusBarContrastEnforced: false,
              ),
              child: PactaKeyboardDismissal(
                child: Theme(
                  data: theme,
                  child: child ?? const SizedBox.shrink(),
                ),
              ),
            );
          },
          // 开屏层在最外层：冷启动后先看品牌动画，再露出清理观察器与首屏，
          // 动画结束即整块卸载，不会给首屏留一层透明拦截。
          home: PactaSplashGate(
            enableSplash: enableSplash,
            child: UserPurgeCleanupLifecycleObserver(
              cleanupRepository: userPurgeCleanupRepository,
              child: const AuthGate(),
            ),
          ),
        ),
      ),
    );
  }
}
