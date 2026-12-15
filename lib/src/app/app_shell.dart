import 'dart:async';
import 'dart:typed_data';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/user_lifecycle_models.dart';
import '../data/data_page.dart';
import '../focus/focus_chain_page.dart';
import '../focus/focus_flow_helpers.dart';
import '../focus/focus_models.dart';
import '../focus/focus_repository.dart';
import '../focus/focus_session_pages.dart';
import '../national_focus/national_focus_checkpoint_scheduler.dart';
import '../national_focus/national_focus_models.dart';
import '../national_focus/national_focus_repository.dart';
import '../national_focus/national_focus_tree_page.dart';
import '../notifications/focus_notification_service.dart';
import '../notifications/schedule_reminder_plan.dart';
import '../notifications/schedule_reminder_sync.dart';
import '../plan/plan_page.dart';
import '../plan/plan_target.dart';
import '../practice/practice_page.dart';
import '../profile/my_page.dart';
import '../profile/profile_models.dart';
import '../schedules/schedule_models.dart';
import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../theme/pacta_surfaces.dart';
import '../time/account_time_zone.dart';
import '../update/update_controller.dart';
import '../update/update_forced_overlay.dart';
import '../update/update_sheets.dart';
import 'app_providers.dart';
import 'pacta_destinations.dart';
import 'pacta_floating_nav_bar.dart';
import 'pacta_startup_alerts.dart';

part 'app_shell_chrome_part.dart';
part 'app_shell_destinations_part.dart';
part 'app_shell_notifications_part.dart';
part 'app_shell_update_part.dart';

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell>
    with WidgetsBindingObserver {
  /// 当前目的地；启动时按设备偏好落位。
  var _destination = PactaDestination.plan;
  var _practiceView = PracticeView.tree;

  /// 践行国策树的沉浸画布：由外壳持有，底栏与恢复浮钮据此联动。
  final ValueNotifier<bool> _canvasImmersive = ValueNotifier<bool>(false);

  /// 设备偏好里的启动目的地：提醒只出现在这一站的首屏顶部。
  var _startupDestination = PactaDestination.plan;

  /// 冷启动读取设备偏好前保持 `计划`，避免首帧闪到错误目的地。
  var _startupResolved = false;

  PlanTarget? _planTarget;

  /// 每次主动跳转计划页都递增的请求序号。
  ///
  /// 同一天重复点「当日安排」、或从通知再次打开同一条安排时，仅比较日期与
  /// scheduleId 会被判重忽略；序号随 PlanTarget 一起传入，保证每次点击都
  /// 真正切回日历并定位到目标日期。
  int _planNavigationRequest = 0;
  late final FocusNotificationService _focusNotificationService;
  late final String? _reminderOwnerUserId;
  late final StreamSubscription<List<ConnectivityResult>>
  _connectivitySubscription;
  late final StreamSubscription<String> _notificationOpenSubscription;
  StreamSubscription<void>? _updateReadySubscription;
  late final StreamSubscription<ScheduleReminderRequest>
  _scheduleOpenSubscription;
  late final ScheduleReminderSync _scheduleReminderSync;
  StreamSubscription<ProfileAccount>? _profileReminderSubscription;
  String? _reminderTimeZoneId;
  Uint8List? _profileAvatarBytes;
  late StreamSubscription<List<NationalFocusCard>>
  _nationalFocusReminderSubscription;
  StreamSubscription<List<FocusSession>>? _focusStatusSubscription;
  StreamSubscription<AppointmentPreparation?>? _appointmentStatusSubscription;
  late final NationalFocusCheckpointScheduler _nationalFocusCheckpointScheduler;

  /// 自更新编排器；未注入时整条更新流程静默跳过。
  UpdateController? _updateController;
  bool _updatePromptShown = false;
  bool _whatsNewShown = false;
  bool _forcedDialogOpen = false;
  bool _updateUiScheduled = false;
  String _lastUpdateSignature = '';

  @override
  void initState() {
    super.initState();
    _focusNotificationService = ref.read(focusNotificationServiceProvider);
    // Reminder settings belong to this installation's current user, so the
    // owner is bound before any reconciliation runs. The identifier is kept in
    // a field because dispose() must not read providers.
    _reminderOwnerUserId = ref.read(authRepositoryProvider).currentUserId;
    unawaited(_focusNotificationService.setUserId(_reminderOwnerUserId));
    _nationalFocusCheckpointScheduler = NationalFocusCheckpointScheduler(
      settleDueCheckpoints: () =>
          ref.read(nationalFocusRepositoryProvider).settleDueCheckpoints(),
      timeZoneIdReader: () async {
        final profile = await ref.read(profileRepositoryProvider).getProfile();
        return AccountTimeZones.checkpointTimeZoneId(profile.displayTimeZoneId);
      },
    )..start();
    WidgetsBinding.instance.addObserver(this);
    _connectivitySubscription = Connectivity().onConnectivityChanged.listen((
      _,
    ) {
      unawaited(_refreshLocalState());
    });
    _notificationOpenSubscription = _focusNotificationService.openFlowRequests
        .listen((payload) {
          _focusNotificationService.takePendingOpenRequest();
          unawaited(_openFocusFlow(payload));
        });
    // 点击「下载完成」通知：Windows 走系统通知激活，直接安装已校验的更新。
    _updateReadySubscription = _focusNotificationService.updateReadyRequests
        .listen((_) => unawaited(_installReadyUpdate()));
    _scheduleReminderSync = ScheduleReminderSync(
      notificationService: _focusNotificationService,
      accountTimeZoneId: () =>
          resolveAccountDisplayTimeZoneId(ref.read(profileRepositoryProvider)),
      // The reminder query window is anchored to the same injected clock the
      // calendar uses, so the system clock cannot drift the window past a
      // schedule that the display clock still considers upcoming.
      now: ref.read(displayClockProvider),
    );
    _scheduleOpenSubscription = _focusNotificationService.openScheduleRequests
        .listen((request) => unawaited(_openScheduleReminder(request)));
    _nationalFocusReminderSubscription = ref
        .read(nationalFocusRepositoryProvider)
        .watchTreeCards()
        .listen(
          (cards) => unawaited(_syncNationalFocusReminder(cards)),
          onError: (Object _) {
            // Notification reconciliation never changes National Focus state.
          },
        );
    _listenFocusStatus(ref.read(focusRepositoryProvider));
    unawaited(_resolveStartupDestination());
    _updateController = ref.read(updateControllerProvider)
      ?..addListener(_onUpdateChanged);
    unawaited(_startUpdateFlow());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_refreshLocalState(checkCloud: true));
      // The daily reminder belongs to this device, so it is reconciled on
      // every start instead of relying on a business data change.
      unawaited(_focusNotificationService.syncDailyOpenReminder());
      final request = _focusNotificationService.takePendingOpenRequest();
      if (request != null) unawaited(_openFocusFlow(request));
      unawaited(
        _scheduleReminderSync.attach(ref.read(scheduleRepositoryProvider)),
      );
      _watchProfileTimeZone();
      // A cold-start reminder activation must be drained once the shell is
      // ready; the stream only covers clicks that arrive while it is listening.
      final scheduleRequest = _focusNotificationService
          .takePendingScheduleRequest();
      if (scheduleRequest != null) {
        unawaited(_openScheduleReminder(scheduleRequest));
      }
    });
  }

  Future<void> _resolveStartupDestination() async {
    final destination = await ref
        .read(startupDestinationPreferenceProvider)
        .load();
    if (!mounted) return;
    setState(() {
      _destination = destination;
      _startupDestination = destination;
      _startupResolved = true;
    });
  }

  /// 更新器可见状态变化时的外壳重建入口（extension 不能直接调用 setState）。
  void _onUpdateVisibilityChanged() {
    if (mounted) setState(() {});
  }

  /// 账号与偏好里改过默认启动页后，本进程下一次进入外壳时立即生效。
  void _applyStartupDestination(PactaDestination destination) {
    if (!mounted) return;
    setState(() {
      _destination = destination;
      _startupDestination = destination;
      _startupResolved = true;
    });
  }

  void _selectDestination(PactaDestination destination) {
    if (_destination == destination) return;
    _canvasImmersive.value = false;
    setState(() => _destination = destination);
  }

  void _selectPracticeView(PracticeView view) {
    if (_practiceView == view) return;
    _canvasImmersive.value = false;
    setState(() => _practiceView = view);
  }

  /// 打开践行并切到国策树（启动告警与国策状态卡共用）。
  void _openNationalFocus() {
    if (!mounted) return;
    _canvasImmersive.value = false;
    setState(() {
      _destination = PactaDestination.practice;
      _practiceView = PracticeView.tree;
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshLocalState(checkCloud: true));
      // A resume can cross the bounded window; reconcile without replaying.
      unawaited(_scheduleReminderSync.reconcileOnce());
      final controller = _updateController;
      if (controller != null) {
        unawaited(controller.refreshCloudPolicy());
        unawaited(controller.check());
        unawaited(_consumePendingInstall());
      }
      return;
    }
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden) {
      // 退到后台时跳过剩余去抖等待，尝试把已合并的改动补传一次；失败仍保留
      // 轻量待传标记，回前台或联网后继续。
      unawaited(
        ref.read(cloudAutoUploadCoordinatorProvider)?.flushOnBackground() ??
            Future<void>.value(),
      );
    }
  }

  Future<void> _refreshLocalState({bool checkCloud = false}) async {
    final userId = ref.read(authRepositoryProvider).currentUserId;
    try {
      await ref.read(userLifecycleStatusRepositoryProvider).refresh();
    } catch (_) {
      // Local use remains available when lifecycle refresh is offline.
    }
    if (!mounted || ref.read(authRepositoryProvider).currentUserId != userId) {
      return;
    }
    if (checkCloud) {
      unawaited(
        ref.read(cloudVersionCheckProvider)?.check() ?? Future<void>.value(),
      );
    }
    // 登录、联网或生命周期恢复后重试待上传请求；访问判定在协调器内完成。
    unawaited(
      ref.read(cloudAutoUploadCoordinatorProvider)?.trigger() ??
          Future<void>.value(),
    );
    // Lifecycle and local notification refresh never transfer business records.
    try {
      await ref.read(focusRepositoryProvider).settleDueSessions();
      await ref.read(nationalFocusRepositoryProvider).settleDueCheckpoints();
    } catch (_) {
      // Local recovery can be retried without uploading or discarding records.
    }
    await _syncFocusStatus();
    // 账号时区迁移：已有账号值优先；没有时由本轮启动只写入一次原子初始化，
    // 失败就保持统一 fallback 并在下次启动/恢复重试。
    await _ensureAccountDisplayTimeZone();
    // A resume can cross midnight or a device time zone change; the reminder is
    // replanned from the current local wall clock without replaying old days.
    unawaited(_focusNotificationService.syncDailyOpenReminder());
  }

  Future<void> _ensureAccountDisplayTimeZone() async {
    final userId = ref.read(authRepositoryProvider).currentUserId;
    try {
      final deviceTimeZoneId = await ref.read(deviceTimeZoneIdReaderProvider)();
      if (!mounted ||
          ref.read(authRepositoryProvider).currentUserId != userId) {
        return;
      }
      await ref
          .read(profileRepositoryProvider)
          .ensureDisplayTimeZone(deviceTimeZoneId: deviceTimeZoneId);
    } catch (_) {
      // 迁移失败不阻塞启动：显示使用统一 fallback，稍后重试同一条路径。
    }
  }

  /// 专注/预约状态流：会话在应用内结算的同一拍对账强制更新门。
  ///
  /// 冷启、回前台与联网恢复都会重新读一次状态；这里补齐运行中结算的路径，
  /// 否则 deferred 要等到下一次恢复才升级为 locked。
  void _listenFocusStatus(FocusRepository repository) {
    unawaited(_focusStatusSubscription?.cancel());
    unawaited(_appointmentStatusSubscription?.cancel());
    _focusStatusSubscription = repository.watchSessions().listen(
      (_) => unawaited(_syncFocusStatus()),
      onError: (Object _) {
        // 状态流失败时保留现有门禁判定；下一次恢复会重新对账。
      },
    );
    _appointmentStatusSubscription = repository.watchActiveAppointment().listen(
      (_) => unawaited(_syncFocusStatus()),
      onError: (Object _) {},
    );
  }

  Future<void> _syncFocusStatus() async {
    try {
      final focusRepository = ref.read(focusRepositoryProvider);
      final activeSession = await focusRepository.getActiveSession();
      final activeAppointment = activeSession == null
          ? await focusRepository.getActiveAppointment()
          : null;
      final taskId = activeSession?.taskId ?? activeAppointment?.taskId;
      // 有未完成的专注或预约倒计时时，强制更新先只冻结同步，不打断会话。
      _updateController?.setFocusActive(
        activeSession != null || activeAppointment != null,
      );
      final goals = await ref.read(taskRepositoryProvider).getGoals();
      await _focusNotificationService.sync(
        appointment: activeAppointment,
        session: activeSession,
        taskTitle: taskId == null
            ? '当前任务'
            : findTaskTitle(goals, taskId) ?? '当前任务',
      );
    } catch (_) {
      // A local focus flow stays usable when the notification adapter is unavailable.
    }
  }

  Future<void> _syncNationalFocusReminder(List<NationalFocusCard> cards) async {
    try {
      await _focusNotificationService.syncNationalFocusReminder(
        hasPendingConfirmations: cards.any(
          (card) =>
              card.state == NationalFocusCardState.pendingTodayConfirmation,
        ),
      );
    } catch (_) {
      // Reminder delivery is optional and cannot block National Focus actions.
    }
  }

  /// Watches the account time zone so all-day reminders follow a change.
  ///
  /// The profile stream is the only notification a time zone edit produces, so
  /// an existing plan must be rebuilt without waiting for a schedule edit.
  void _watchProfileTimeZone() {
    unawaited(_profileReminderSubscription?.cancel());
    _profileReminderSubscription = ref
        .read(profileRepositoryProvider)
        .watchProfile()
        .listen(
          (profile) {
            final avatarBytes = profile.avatar?.bytes;
            if (!identical(avatarBytes, _profileAvatarBytes) && mounted) {
              setState(() => _profileAvatarBytes = avatarBytes);
            }
            final zone = AccountTimeZones.effectiveId(
              profile.displayTimeZoneId,
            );
            final previous = _reminderTimeZoneId;
            _reminderTimeZoneId = zone;
            if (previous != null && previous != zone) {
              unawaited(_scheduleReminderSync.reconcileOnce());
              _nationalFocusCheckpointScheduler.reschedule();
              unawaited(
                ref
                    .read(nationalFocusRepositoryProvider)
                    .watchTreeCards()
                    .first
                    .then(_syncNationalFocusReminder, onError: (Object _) {}),
              );
            }
          },
          onError: (Object _) {
            // An unreadable profile keeps the current plan; the next edit or
            // resume reconciles again.
          },
        );
  }

  /// 打开计划目的地并带上本次跳转请求序号（每次点击都生效）。
  void _openPlanTarget(PlanTarget target) {
    if (!mounted) return;
    setState(() {
      _destination = PactaDestination.plan;
      _planTarget = target.withRequestId(++_planNavigationRequest);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _updateController?.removeListener(_onUpdateChanged);
    _connectivitySubscription.cancel();
    _notificationOpenSubscription.cancel();
    _updateReadySubscription?.cancel();
    _scheduleOpenSubscription.cancel();
    unawaited(_profileReminderSubscription?.cancel());
    _nationalFocusReminderSubscription.cancel();
    unawaited(_focusStatusSubscription?.cancel());
    unawaited(_appointmentStatusSubscription?.cancel());
    _nationalFocusCheckpointScheduler.dispose();
    _canvasImmersive.dispose();
    unawaited(_scheduleReminderSync.detach());
    // 正常退出只停止本进程监听，未来 OS 提醒继续排队；登出/切号走 releaseUser。
    unawaited(_focusNotificationService.detachForProcessExit());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(nationalFocusRepositoryProvider, (previous, next) {
      unawaited(_nationalFocusReminderSubscription.cancel());
      _nationalFocusReminderSubscription = next.watchTreeCards().listen(
        (cards) => unawaited(_syncNationalFocusReminder(cards)),
        onError: (Object _) {},
      );
    });
    ref.listen(focusRepositoryProvider, (previous, next) {
      _listenFocusStatus(next);
      unawaited(_syncFocusStatus());
    });
    ref.watch(scheduleRepositoryProvider);
    ref.listen(scheduleRepositoryProvider, (previous, next) {
      unawaited(_scheduleReminderSync.attach(next));
    });
    ref.watch(profileRepositoryProvider);
    ref.listen(profileRepositoryProvider, (previous, next) {
      _watchProfileTimeZone();
    });
    ref.listen(authUserIdProvider, (previous, next) {
      if (previous != null && previous != next) {
        // 切换账号作废旧用户的待上传请求，避免随后按错误身份继续。
        unawaited(ref.read(cloudAutoUploadQueueStoreProvider).clear(previous));
        // 登出/切号时取消旧账号已登记的提醒；正常退出不会走到这里。
        unawaited(_focusNotificationService.releaseUser(previous));
      }
      if (next != null) {
        // 登录后立即评估一次云端兼容性策略。
        unawaited(_updateController?.refreshCloudPolicy() ?? Future.value());
      }
    });
    ref.watch(cloudVersionCheckProvider);
    // 常驻监听协调器：它在创建时把业务仓储的信号总线绑定到本账号。
    ref.watch(cloudAutoUploadCoordinatorProvider);
    final nationalFocusRepository = ref.watch(nationalFocusRepositoryProvider);
    final lifecycleStatusRepository = ref.watch(
      userLifecycleStatusRepositoryProvider,
    );
    final pages = _buildDestinationPages(
      nationalFocusRepository: nationalFocusRepository,
    );
    final wide =
        MediaQuery.sizeOf(context).width >=
        PactaSpacing.navigationRailBreakpoint;
    // 底部安全区/悬浮胶囊的留白只由 Scaffold 的 `extendBody` 注入一次：
    // 这里只让出顶部与左右，底部 `MediaQuery.padding` 原样留给页面，可滚动
    // 页面按需补最后一行的滚动留白，全幅画布则直接透到胶囊下方。
    final content = SafeArea(
      bottom: false,
      child: StreamBuilder<UserLifecycleStatus?>(
        stream: lifecycleStatusRepository.watchStatus(),
        builder: (context, snapshot) => Column(
          children: [
            // 强制更新已到但专注/预约仍在进行：只冻结同步，顶部给一句提示。
            if (_updateController?.isForcedDeferred == true)
              DeferredUpdateBanner(controller: _updateController!),
            if (snapshot.data?.isSuspended == true)
              Material(
                color: Theme.of(context).colorScheme.errorContainer,
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: PactaSpacing.gutterFor(
                      MediaQuery.sizeOf(context).width,
                    ),
                    vertical: PactaSpacing.md,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.pause_circle_outline,
                        color: Theme.of(context).colorScheme.onErrorContainer,
                      ),
                      const SizedBox(width: PactaSpacing.md),
                      Expanded(
                        child: Text(
                          '此用户已停用。新业务操作和同步已暂停；本机保留的流程仍按原时间线继续，恢复后再同步。',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onErrorContainer,
                              ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            Expanded(
              child: IndexedStack(
                key: const ValueKey('app-shell-destinations'),
                index: _destination.index,
                children: pages,
              ),
            ),
          ],
        ),
      ),
    );
    final body = _buildShellBody(context, wide: wide, content: content);
    return ValueListenableBuilder<bool>(
      valueListenable: _canvasImmersive,
      builder: (context, immersive, _) {
        final media = MediaQuery.of(context);
        final surfaces = PactaSurfaces.of(context);
        final treeCanvas =
            _destination == PactaDestination.practice &&
            _practiceView == PracticeView.tree;
        final hideChrome = !wide && immersive && treeCanvas;
        final showBottomScrim = !wide && !treeCanvas;
        return Scaffold(
          // 移动端把胶囊放进 `bottomNavigationBar` 槽并让正文铺到它下面：
          // 全幅画布仍然通到屏幕底缘，而 SnackBar 会停在胶囊上方，不会被
          // 悬浮底栏盖住，也不会挡住底栏的点击。
          extendBody: !wide,
          body: Stack(
            fit: StackFit.expand,
            children: [
              body,
              if (showBottomScrim)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height:
                      media.viewPadding.bottom +
                      PactaFloatingNavBar.height +
                      PactaFloatingNavBar.bottomMargin +
                      PactaSpacing.xxl,
                  child: _BottomNavScrim(color: surfaces.page),
                ),
              if (hideChrome)
                Positioned(
                  right: PactaSpacing.gutterFor(media.size.width),
                  bottom: media.viewPadding.bottom + PactaSpacing.lg,
                  child: _ImmersiveRestoreButton(
                    onPressed: () => _canvasImmersive.value = false,
                  ),
                ),
            ],
          ),
          bottomNavigationBar: wide
              ? null
              : IgnorePointer(
                  ignoring: hideChrome,
                  child: AnimatedSlide(
                    offset: hideChrome ? const Offset(0, 1.4) : Offset.zero,
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOutCubic,
                    child: AnimatedOpacity(
                      opacity: hideChrome ? 0 : 1,
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOutCubic,
                      child: SafeArea(
                        top: false,
                        child: PactaFloatingNavBar(
                          selected: _destination,
                          onSelected: _selectDestination,
                          profileAvatarBytes: _profileAvatarBytes,
                        ),
                      ),
                    ),
                  ),
                ),
        );
      },
    );
  }
}
