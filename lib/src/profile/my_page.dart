import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/app_providers.dart';
import '../app/pacta_destinations.dart';
import '../focus/focus_repository.dart';
import '../notifications/focus_notification_settings_page.dart';
import '../open_capabilities/open_capabilities_access.dart';
import '../open_capabilities/open_capabilities_page.dart';
import '../personal_memory/personal_memory_page.dart';
import '../schedules/schedule_models.dart';
import '../schedules/system_calendar/system_calendar_import_page.dart';
import '../sync/cloud_auto_upload.dart';
import '../sync/cloud_snapshot_repository.dart';
import '../sync/cloud_sync_flow.dart';
import '../sync/cloud_version_check.dart';
import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../ui/pacta_grouped_list.dart';
import '../ui/pacta_page_header.dart';
import 'about_pacta_page.dart';
import 'account_preferences_page.dart';
import 'profile_card.dart';
import 'profile_models.dart';

/// 「我的」：纯身份卡 + 三个分组（数据与同步 / AI 与扩展 / 设备与账号）。
///
/// 国策与专注统计已迁到 `数据`；时区、启动页、密码、登出与重置收进
/// `账号与偏好`。本页只负责入口与同步状态摘要，不再内嵌任何统计数字。
class MyPage extends ConsumerWidget {
  const MyPage({
    super.key,
    this.startupDestination = PactaDestination.plan,
    this.onStartupDestinationChanged,
  });

  /// 当前设备启动页；`账号与偏好` 用它作为分段初始选中。
  final PactaDestination startupDestination;

  /// 启动页保存成功后通知外壳立即切换。
  final ValueChanged<PactaDestination>? onStartupDestinationChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAndroid = defaultTargetPlatform == TargetPlatform.android;
    final repository = ref.watch(authRepositoryProvider);
    final calendarRepository = ref.watch(calendarRepositoryProvider);
    final scheduleRepository = ref.watch(scheduleRepositoryProvider);
    final profileRepository = ref.watch(profileRepositoryProvider);
    return StreamBuilder<ProfileAccount>(
      stream: profileRepository.watchProfile(),
      builder: (context, profileSnapshot) {
        final displayTimeZoneId = profileSnapshot.data?.displayTimeZoneId;
        return ListView(
          key: const ValueKey('my-page'),
          // 悬浮底栏叠在页面底部：列表补一档底部留白，最后一行能滚到胶囊上方。
          // 这一档只来自外壳 `extendBody` 注入的底部内边距（胶囊高度加安全区），
          // 页面不再叠加固定常量。桌面侧栏布局下它等于系统安全区。
          padding: PactaSpacing.pageInsets(
            context,
            bottom: PactaSpacing.xl + PactaSpacing.bottomBarInset(context),
          ),
          children: [
            const PactaPageHeader(title: '我的'),
            MyProfileCard(
              repository: profileRepository,
              avatarPicker: ref.watch(avatarPickerProvider),
              accountIdentifier: repository.currentUserIdentifier,
            ),
            const PactaSectionHeader(title: '数据与同步'),
            _CloudSyncTile(
              repository: ref.watch(cloudSnapshotRepositoryProvider),
              versionCheck: ref.watch(cloudVersionCheckProvider),
              autoUpload: ref.watch(cloudAutoUploadCoordinatorProvider),
              focusRepository: ref.watch(focusRepositoryProvider),
              now: ref.watch(displayClockProvider),
              // 强制更新锁定期冻结手动云端上传与下载。
              canSync: () =>
                  ref.read(updateControllerProvider)?.allowsCloudSync ?? true,
              // 每次同步前重新读取云端兼容性策略，避免离线期间缓存的放行判定
              // 让一次已经该被拦下的同步继续执行。
              refreshPolicy: () async =>
                  ref.read(updateControllerProvider)?.refreshCloudPolicy() ??
                  Future<void>.value(),
              // 摘要里的相对时间按账号显示时区呈现，与常驻同步卡片一致。
              accountTimeZoneIdLoader: () async =>
                  (await ref.read(profileRepositoryProvider).getProfile())
                      .displayTimeZoneId,
              onDownloaded: () => invalidateAfterCloudDownload(ref),
            ),
            const PactaSectionHeader(title: 'AI 与扩展'),
            PactaGroupedList(
              children: [
                PactaSettingsTile(
                  tileKey: const ValueKey('national-focus-ai-entry'),
                  leadingIcon: Icons.auto_awesome_outlined,
                  title: '开放能力',
                  subtitle: '连接外部 AI 工具与服务，管理访问权限与记录',
                  onTap: () => Navigator.of(context).push<void>(
                    MaterialPageRoute<void>(
                      builder: (_) => NationalFocusAiAnalysisPage(
                        mcpUrl: ref.read(nationalFocusMcpUrlProvider),
                        repository: ref.read(
                          nationalFocusAiGrantRepositoryProvider,
                        ),
                        cloudSyncRepository: ref.read(
                          cloudSnapshotRepositoryProvider,
                        ),
                        cloudSyncVersionCheck: ref.read(
                          cloudVersionCheckProvider,
                        ),
                        cloudSyncAutoUpload: ref.read(
                          cloudAutoUploadCoordinatorProvider,
                        ),
                        cloudSyncFocusRepository: ref.read(
                          focusRepositoryProvider,
                        ),
                        cloudSyncOnDownloaded: () =>
                            invalidateAfterCloudDownload(ref),
                        cloudSyncCanSync: () =>
                            ref
                                .read(updateControllerProvider)
                                ?.allowsCloudSync ??
                            true,
                        cloudSyncRefreshPolicy: () async =>
                            ref
                                .read(updateControllerProvider)
                                ?.refreshCloudPolicy() ??
                            Future<void>.value(),
                        personalMemoryRepository: ref.read(
                          personalMemoryRepositoryProvider,
                        ),
                        accountTimeZoneIdLoader: () async =>
                            (await ref
                                    .read(profileRepositoryProvider)
                                    .getProfile())
                                .displayTimeZoneId,
                      ),
                    ),
                  ),
                ),
                PactaSettingsTile(
                  tileKey: const ValueKey('personal-memory-entry'),
                  leadingIcon: Icons.psychology_outlined,
                  title: '个人记忆',
                  subtitle: '核心摘要与主题记忆，按连接授权给外部 AI',
                  onTap: () => Navigator.of(context).push<void>(
                    MaterialPageRoute<void>(
                      builder: (_) => PersonalMemoryPage(
                        repository: ref.read(personalMemoryRepositoryProvider),
                        accountTimeZoneIdLoader: () async =>
                            (await ref
                                    .read(profileRepositoryProvider)
                                    .getProfile())
                                .displayTimeZoneId,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const PactaSectionHeader(title: '设备与账号'),
            PactaGroupedList(
              children: [
                PactaSettingsTile(
                  leadingIcon: Icons.tune_outlined,
                  title: '通知与设备权限',
                  // 16 字版本（「后台运行、通知与系统日历只读导入」）在 360dp 下
                  // 仍会把末字「入」折成孤行，按票据约定退回 14 字版本。
                  subtitle: isAndroid ? '后台运行、通知与日历只读导入' : '通知提醒与系统日历只读导入',
                  onTap: () => Navigator.of(context).push<void>(
                    MaterialPageRoute<void>(
                      builder: (_) => FocusNotificationSettingsPage(
                        service: ref.read(focusNotificationServiceProvider),
                        // 提醒时间与结算点说明保留账号原始可空时区：未配置时按
                        // 默认国策时区（Asia/Shanghai）展示对照，不写死北京时间。
                        accountTimeZoneIdLoader: () async =>
                            (await ref
                                    .read(profileRepositoryProvider)
                                    .getProfile())
                                .displayTimeZoneId,
                        calendarSourcesBuilder: (_) => SystemCalendarImportPage(
                          repository: calendarRepository,
                          isAndroid: isAndroid,
                          scheduleRepository: scheduleRepository,
                          displayTimeZoneIdLoader: () =>
                              resolveAccountDisplayTimeZoneId(
                                ref.read(profileRepositoryProvider),
                              ),
                        ),
                      ),
                    ),
                  ),
                ),
                PactaSettingsTile(
                  tileKey: const ValueKey('my-account-preferences-entry'),
                  leadingIcon: Icons.shield_outlined,
                  title: '账号与偏好',
                  subtitle: '默认启动页、显示时区、密码、登出与重置',
                  onTap: () => showAccountPreferencesPage(
                    context,
                    repository: ref.read(profileRepositoryProvider),
                    startupDestinationPreference: ref.read(
                      startupDestinationPreferenceProvider,
                    ),
                    authRepository: repository,
                    lifecycleRepository: ref.read(
                      userLifecycleStatusRepositoryProvider,
                    ),
                    notificationService: ref.read(
                      focusNotificationServiceProvider,
                    ),
                    cloudSnapshotRepository: ref.read(
                      cloudSnapshotRepositoryProvider,
                    ),
                    onCancelPendingUpload: ref
                        .read(cloudAutoUploadCoordinatorProvider)
                        ?.cancelPending,
                    onRecordsReset: () => _afterRecordsReset(ref),
                    onStartupDestinationChanged: onStartupDestinationChanged,
                    initialStartupDestination: startupDestination,
                    initialDisplayTimeZoneId: displayTimeZoneId,
                  ),
                ),
                _aboutTile(context, ref),
              ],
            ),
            const SizedBox(height: PactaSpacing.xl),
          ],
        );
      },
    );
  }

  /// 「关于 Pacta」入口：有新版时行尾亮出状态胶囊。
  Widget _aboutTile(BuildContext context, WidgetRef ref) {
    final controller = ref.watch(updateControllerProvider);
    Widget tile(bool hasUpdate) => PactaSettingsTile(
      tileKey: const ValueKey('my-about-entry'),
      leadingIcon: Icons.info_outline,
      title: '关于 Pacta',
      subtitle: '版本 v$pactaAppVersion',
      statusBadge: hasUpdate
          ? const PactaStatusBadge(
              label: '有新版',
              tone: PactaStatusBadgeTone.primary,
            )
          : null,
      showChevron: true,
      onTap: () => Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => AboutPactaPage(updateController: controller),
        ),
      ),
    );
    if (controller == null) return tile(false);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => tile(controller.updateAvailable),
    );
  }

  /// 重置记录之后：让受影响的仓储重新读表，并清掉已经不再成立的待发提醒。
  ///
  /// 仓储都是 autoDispose 的读表入口：invalidate 之后列表与统计重新订阅，
  /// 页面上不会残留刚刚被清空的旧行。提醒必须先取消，否则国策提醒会在没有
  /// 任何待确认卡片、日程也已经清空的情况下照常弹出。
  Future<void> _afterRecordsReset(WidgetRef ref) async {
    ref.invalidate(taskRepositoryProvider);
    ref.invalidate(focusRepositoryProvider);
    ref.invalidate(nationalFocusRepositoryProvider);
    ref.invalidate(calendarRepositoryProvider);
    ref.invalidate(scheduleRepositoryProvider);
    ref.invalidate(quickNoteRepositoryProvider);
    ref.invalidate(lightingLogRepositoryProvider);
    final notificationService = ref.read(focusNotificationServiceProvider);
    try {
      await notificationService.syncNationalFocusReminder(
        hasPendingConfirmations: false,
      );
      await notificationService.syncScheduleReminders(
        schedules: const <Schedule>[],
        timeZoneId: await resolveAccountDisplayTimeZoneId(
          ref.read(profileRepositoryProvider),
        ),
      );
    } catch (_) {
      // 取消提醒是尽力而为：记录已经清空，下一次对账会再取消一次。
    }
  }
}

/// `数据与同步` 分组里的单行：状态摘要、冲突徽标与后台进度环。
///
/// 整行直接打开 [CloudSyncOperationsModal]；没有二级页。状态文字与常驻
/// 同步卡片同源（相对时间、阶段名），因此两处不会给出不同结论。
class _CloudSyncTile extends StatefulWidget {
  const _CloudSyncTile({
    required this.repository,
    required this.versionCheck,
    required this.autoUpload,
    required this.focusRepository,
    required this.now,
    required this.canSync,
    required this.refreshPolicy,
    required this.accountTimeZoneIdLoader,
    required this.onDownloaded,
  });

  final CloudSnapshotRepository? repository;
  final CloudVersionCheck? versionCheck;
  final CloudAutoUploadCoordinator? autoUpload;
  final FocusRepository? focusRepository;
  final DateTime Function() now;

  /// 强制更新锁定期返回 false，同步入口直接给出一句提示。
  final bool Function() canSync;

  /// 同步前重新读取云端兼容性策略。
  final Future<void> Function() refreshPolicy;

  /// 账号显示时区；摘要相对时间按它呈现，未配置时回落设备时区。
  final Future<String?> Function() accountTimeZoneIdLoader;
  final Future<void> Function() onDownloaded;

  @override
  State<_CloudSyncTile> createState() => _CloudSyncTileState();
}

class _CloudSyncTileState extends State<_CloudSyncTile> {
  late CloudSyncFlow _flow;

  @override
  void initState() {
    super.initState();
    _flow = _createFlow();
  }

  CloudSyncFlow _createFlow() {
    final flow = CloudSyncFlow(
      repository: widget.repository,
      versionCheck: widget.versionCheck,
      autoUpload: widget.autoUpload,
      focusRepository: widget.focusRepository,
      onDownloaded: widget.onDownloaded,
      now: widget.now,
      canSync: widget.canSync,
      refreshPolicyBeforeSync: widget.refreshPolicy,
      accountTimeZoneIdLoader: widget.accountTimeZoneIdLoader,
      // 发现云端新版本时自动弹出覆盖确认：这枚入口随外壳常驻（我的页在
      // IndexedStack 里始终挂载），与原先常驻同步卡片的提示行为一致。
      automaticPrompts: true,
    );
    flow.addListener(_flowChanged);
    return flow;
  }

  void _flowChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(covariant _CloudSyncTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.repository != widget.repository) {
      final previous = _flow;
      _flow = _createFlow();
      previous.removeListener(_flowChanged);
      previous.dispose();
      return;
    }
    // 仓储身份不变时只换依赖：收尾中的传输与待弹的完成提示不能被拆掉。
    _flow.updateDependencies(
      onDownloaded: widget.onDownloaded,
      accountTimeZoneIdLoader: widget.accountTimeZoneIdLoader,
      refreshPolicyBeforeSync: widget.refreshPolicy,
    );
  }

  @override
  void dispose() {
    _flow.removeListener(_flowChanged);
    _flow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 自动版本提示可能在任何手动入口之前到达：每次构建都把当前 context
    // 交给编排，提示因此能在「我的」页里直接弹出。
    _flow.attachContext(context);
    final transfer = _flow.activeTransfer;
    final running = _flow.backgroundRunning && transfer != null;
    final pending = _flow.hasPendingVersion;
    final failed = _flow.failed;
    final chevron = Icon(
      Icons.chevron_right,
      size: PactaIconSizes.compact,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    return PactaGroupedList(
      children: [
        PactaSettingsTile(
          tileKey: const ValueKey('my-cloud-sync-entry'),
          leadingIcon: Icons.cloud_sync_outlined,
          title: '云端数据同步',
          subtitle: _flow.summary,
          subtitleMaxLines: 1,
          statusBadge: pending
              ? const PactaStatusBadge(
                  label: '有更新',
                  tone: PactaStatusBadgeTone.warning,
                )
              : null,
          // 版本检查失败时行尾换成重试图标：点击走同一条「重试检查」路径
          // （整行 onTap 在失败态就是强制重查）；后台传输时显示进度环。
          trailing: failed
              ? Tooltip(
                  message: '重试云端检查',
                  child: Icon(
                    Icons.refresh,
                    size: PactaIconSizes.compact,
                    color: Theme.of(context).colorScheme.error,
                  ),
                )
              : running
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: PactaIconSizes.compact,
                      height: PactaIconSizes.compact,
                      child: CircularProgressIndicator(
                        value: transfer.progress.fraction.clamp(0.05, 1.0),
                        strokeWidth: 2.5,
                      ),
                    ),
                    const SizedBox(width: PactaSpacing.xs),
                    chevron,
                  ],
                )
              : null,
          enabled: _flow.repository != null && !_flow.busy,
          onTap: () => _flow.open(context),
        ),
      ],
    );
  }
}
