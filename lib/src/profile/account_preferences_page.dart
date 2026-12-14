import 'dart:async';

import 'package:flutter/material.dart';

import '../app/pacta_destinations.dart';
import '../app/startup_destination.dart';
import '../auth/auth_repository.dart';
import '../auth/user_lifecycle.dart';
import '../notifications/focus_notification_service.dart';
import '../sync/cloud_snapshot_repository.dart';
import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../theme/pacta_surfaces.dart';
import '../time/account_time_zone.dart';
import '../ui/pacta_circle_icon_button.dart';
import '../ui/pacta_error_text.dart';
import '../ui/pacta_grouped_list.dart';
import '../ui/pacta_modal_sheet.dart';
import 'change_password_page.dart';
import 'profile_models.dart';
import 'profile_repository.dart';
import 'profile_time_zone_page.dart';
import 'profile_time_zone_section.dart';

part 'account_preferences_reset_part.dart';

const Key _resetRecordsKey = ValueKey('profile-reset-records-entry');

/// `账号与偏好`：账号级显示时区、设备级默认启动页、密码、登出与重置。
///
/// 与 `编辑资料` 拆开：资料页只管头像、昵称与个性签名；这里承载会改变
/// 账号行为或本机状态的设置。时区选择立即保存，因为它决定统计与结算的
/// 时区边界；启动页只影响本机下一次冷启动。
class AccountPreferencesPage extends StatefulWidget {
  const AccountPreferencesPage({
    super.key,
    required this.repository,
    required this.startupDestinationPreference,
    this.authRepository,
    this.lifecycleRepository,
    this.notificationService,
    this.cloudSnapshotRepository,
    this.onCancelPendingUpload,
    this.onRecordsReset,
    this.onStartupDestinationChanged,
    this.initialStartupDestination,
    this.initialDisplayTimeZoneId,
    this.deviceOffsetOverride,
  });

  final ProfileRepository repository;
  final StartupDestinationPreference startupDestinationPreference;

  /// 宿主已知的当前启动页：首帧即以正确选中项渲染，避免转场中跳变。
  final PactaDestination? initialStartupDestination;

  /// 宿主资料流中的当前显示时区：首帧即显示正确值，转场后再静默校正。
  final String? initialDisplayTimeZoneId;

  /// 账号自助动作的依赖。未注入时（隔离组件测试、无 Supabase 环境）不渲染
  /// 「账号安全」分组：修改密码必须有可用的登录会话。
  final AuthRepository? authRepository;
  final UserLifecycleStatusRepository? lifecycleRepository;

  /// 明确退出登录时先取消本机已登记的提醒；未注入时只清登录状态。
  final FocusNotificationService? notificationService;

  /// 「重置所有记录」的依赖。未注入时不渲染危险操作区。
  final CloudSnapshotRepository? cloudSnapshotRepository;
  final Future<void> Function()? onCancelPendingUpload;
  final Future<void> Function()? onRecordsReset;

  /// 启动页保存成功后通知外壳立即切换。
  final ValueChanged<PactaDestination>? onStartupDestinationChanged;

  /// 测试用设备时区偏移覆盖；生产环境为 null，沿用本机时区偏移。
  final Duration? deviceOffsetOverride;

  @override
  State<AccountPreferencesPage> createState() => _AccountPreferencesPageState();
}

class _AccountPreferencesPageState extends State<AccountPreferencesPage> {
  ProfileAccount? _profile;
  late PactaDestination _startupDestination;
  String? _displayTimeZoneId;
  bool _loading = true;
  bool _loadStarted = false;
  bool _startupEdited = false;
  bool _timeZoneSaving = false;
  bool _signingOut = false;
  bool _resetting = false;
  bool _hasUnfinishedFlow = false;
  String? _error;
  Animation<double>? _routeAnimation;

  @override
  void initState() {
    super.initState();
    _startupDestination =
        widget.initialStartupDestination ?? PactaDestination.plan;
    _displayTimeZoneId = widget.initialDisplayTimeZoneId;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final animation = ModalRoute.of(context)?.animation;
    if (!identical(animation, _routeAnimation)) {
      _routeAnimation?.removeStatusListener(_onRouteAnimationChanged);
      _routeAnimation = animation;
      _routeAnimation?.addStatusListener(_onRouteAnimationChanged);
    }
    _onRouteAnimationChanged();
  }

  /// 非关键读取等入场动画结束后再开始：转场期间不再读取资料行（含头像
  /// BLOB）与启动页偏好，也不会在动画中途插入两次 setState 跳变。
  void _onRouteAnimationChanged([AnimationStatus? _]) {
    if (_loadStarted) return;
    final animation = _routeAnimation;
    if (animation != null && animation.status != AnimationStatus.completed) {
      return;
    }
    _loadStarted = true;
    _routeAnimation?.removeStatusListener(_onRouteAnimationChanged);
    unawaited(_load());
  }

  @override
  void dispose() {
    _routeAnimation?.removeStatusListener(_onRouteAnimationChanged);
    super.dispose();
  }

  Future<void> _load() async {
    ProfileAccount? profile;
    var startup = _startupDestination;
    String? error;
    try {
      profile = await widget.repository.getProfile();
    } catch (failure) {
      error = formatUserError(failure, fallback: '资料暂时无法读取，请稍后重试。');
    }
    try {
      startup = await widget.startupDestinationPreference.load();
    } catch (_) {
      // 读取失败保持当前值（宿主预传或默认 `计划`）。
    }
    if (!mounted) return;
    setState(() {
      if (profile != null) {
        _profile = profile;
        _displayTimeZoneId = profile.displayTimeZoneId;
      }
      if (!_startupEdited) _startupDestination = startup;
      _error = error;
      _loading = false;
    });
    await _preflightUnfinishedFlow();
  }

  /// 载入时预检本机是否有未结束的专注或预约。
  ///
  /// 只查两处 `LIMIT 1` 的轻量预检，不生成整库快照；有进行中的流程时
  /// 「重置所有记录」从一开始就禁用，用户不必先点一次才看到拒绝。
  Future<void> _preflightUnfinishedFlow() async {
    final repository = widget.cloudSnapshotRepository;
    if (repository == null) return;
    try {
      final unfinished = await repository.hasUnfinishedFlow();
      if (!mounted) return;
      setState(() => _hasUnfinishedFlow = unfinished);
    } on Object {
      // 保持入口可用；真正的安全检查在点击时仍会执行。
    }
  }

  Future<void> _openTimeZonePicker() async {
    if (_timeZoneSaving) return;
    var profile = _profile;
    if (profile == null) {
      try {
        profile = await widget.repository.getProfile();
      } on Object catch (failure) {
        if (!mounted) return;
        setState(
          () => _error = formatUserError(failure, fallback: '资料暂时无法读取，请稍后重试。'),
        );
        return;
      }
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _displayTimeZoneId = profile!.displayTimeZoneId;
      });
    }
    final picked = await showProfileTimeZonePage(
      context,
      initialTimeZoneId: profile.displayTimeZoneId,
    );
    // 选择页返回当前选择（含直接返回）：未改动时不发起保存，用户只是查看
    // 一遍时区不会产生一次多余的账号写入。
    if (!mounted || picked == null || picked == _profile?.displayTimeZoneId) {
      return;
    }
    await _saveTimeZone(picked);
  }

  Future<void> _saveTimeZone(String timeZoneId) async {
    final current = _profile;
    if (current == null || _timeZoneSaving) return;
    setState(() {
      _timeZoneSaving = true;
      _error = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    try {
      final saved = await widget.repository.saveProfile(
        displayName: current.displayName,
        timeZoneId: timeZoneId,
      );
      if (!mounted) return;
      setState(() {
        _profile = saved;
        _displayTimeZoneId = saved.displayTimeZoneId;
      });
      final replaced =
          saved.syncError == null && saved.displayTimeZoneId != timeZoneId;
      final effective = AccountTimeZones.effectiveId(saved.displayTimeZoneId);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            replaced ? '账号时区已被其他设备更新，已采用最新值：$effective。' : '显示时区已更新。',
          ),
        ),
      );
    } on Object catch (failure) {
      if (!mounted) return;
      setState(
        () => _error = formatUserError(failure, fallback: '时区未保存，请稍后重试。'),
      );
    } finally {
      if (mounted) setState(() => _timeZoneSaving = false);
    }
  }

  Future<void> _selectStartupDestination(PactaDestination destination) async {
    if (destination == _startupDestination) return;
    final previous = _startupDestination;
    _startupEdited = true;
    setState(() {
      _startupDestination = destination;
      _error = null;
    });
    try {
      await widget.startupDestinationPreference.save(destination);
      if (!mounted) return;
      widget.onStartupDestinationChanged?.call(destination);
      final messenger = ScaffoldMessenger.of(context);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(content: Text('默认启动页已设为「${destination.label}」')),
      );
    } on Object catch (failure) {
      if (!mounted) return;
      setState(() {
        _startupDestination = previous;
        _error = formatUserError(failure, fallback: '默认启动页未保存，请重试。');
      });
    }
  }

  /// 修改密码是独立二级页：它有自己的表单与本页无关的失败原因。
  Future<void> _openChangePassword() async {
    final authRepository = widget.authRepository;
    if (authRepository == null) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ChangePasswordPage(
          authRepository: authRepository,
          lifecycleRepository: widget.lifecycleRepository,
        ),
      ),
    );
  }

  /// 退出登录：先取消本机已登记的提醒，再清登录状态，最后回根路由。
  Future<void> _signOut() async {
    final authRepository = widget.authRepository;
    if (authRepository == null || _signingOut) return;
    setState(() {
      _signingOut = true;
      _error = null;
    });
    final navigator = Navigator.of(context);
    try {
      await widget.notificationService?.releaseUser(
        authRepository.currentUserId,
      );
      await authRepository.signOut();
      if (!mounted) return;
      navigator.popUntil((route) => route.isFirst);
    } on Object catch (error) {
      if (mounted) {
        setState(
          () => _error = formatUserError(error, fallback: '退出登录未完成，请稍后重试。'),
        );
      }
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }

  bool get _resetEnabled =>
      !_loading && !_signingOut && !_resetting && !_hasUnfinishedFlow;

  /// 「重置所有记录」：先按确认前的本机状态预检，再二次强确认，最后才动数据。
  Future<void> _resetAllRecords() async {
    final repository = widget.cloudSnapshotRepository;
    if (repository == null || _resetting) return;
    final messenger = ScaffoldMessenger.of(context);
    // 不碰 _error：它属于时区保存；重置自己的失败走 SnackBar，两类原因不会混。
    setState(() => _resetting = true);
    try {
      final state = await repository.captureLocalState();
      if (!mounted) return;
      if (state.hasUnfinishedFlow) {
        setState(() => _hasUnfinishedFlow = true);
        messenger.showSnackBar(
          const SnackBar(content: Text('预约或专注尚未结束，请先结束当前专注或预约，再重置数据。')),
        );
        return;
      }
      if (!await showResetRecordsConfirmDialog(context)) return;
      if (!mounted) return;
      // 先取消待传队列：否则重置后的本机会被队列悄悄传成新的云端版本。
      await widget.onCancelPendingUpload?.call();
      await repository.resetAllRecords(expectedFingerprint: state.fingerprint);
      await widget.onRecordsReset?.call();
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(content: Text('已重置所有记录；卡片、规则与任务已保留。')),
      );
    } on Object catch (error) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(formatUserError(error, fallback: '重置未完成，请稍后重试。')),
        ),
      );
    } finally {
      if (mounted) setState(() => _resetting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return PactaSurfaces.wrapIfMissing(
      context,
      Scaffold(
        appBar: AppBar(
          leading: const PactaBackButton(),
          title: const Text('账号与偏好'),
        ),
        body: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              key: const ValueKey('account-preferences-page'),
              padding: PactaSpacing.pageInsets(context),
              children: [
                PactaSectionHeader(
                  title: '启动与地区偏好',
                  padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                ),
                PactaGroupedList(children: [_startupDestinationTile(context)]),
                ProfileTimeZoneSection(
                  selectedTimeZoneId: _displayTimeZoneId,
                  enabled: !_timeZoneSaving,
                  onPick: _openTimeZonePicker,
                  deviceOffsetOverride: widget.deviceOffsetOverride,
                  saving: _timeZoneSaving,
                ),
                if (_error != null) ...[
                  const SizedBox(height: PactaSpacing.md),
                  Text(
                    _error!,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.error,
                    ),
                  ),
                ],
                if (widget.authRepository != null) ...[
                  const PactaSectionHeader(title: '账号安全'),
                  PactaGroupedList(
                    children: [
                      PactaSettingsTile(
                        tileKey: const ValueKey(
                          'profile-change-password-entry',
                        ),
                        leadingIcon: Icons.lock_outline,
                        title: '修改密码',
                        subtitle: '验证当前密码后更新登录密码',
                        onTap: _signingOut ? null : _openChangePassword,
                      ),
                      PactaSettingsTile(
                        tileKey: const ValueKey('profile-sign-out-entry'),
                        leadingIcon: Icons.logout,
                        title: '退出登录',
                        subtitle: '取消本机提醒并清空本机的登录状态',
                        showChevron: false,
                        enabled: !_signingOut,
                        onTap: _signOut,
                      ),
                    ],
                  ),
                ],
                if (widget.cloudSnapshotRepository != null) ...[
                  PactaSectionHeader(title: '危险操作', titleColor: colors.error),
                  PactaGroupedList(
                    children: [
                      PactaSettingsTile(
                        tileKey: _resetRecordsKey,
                        leading: Icon(
                          Icons.restart_alt_outlined,
                          size: PactaIconSizes.md,
                          color: _resetEnabled ? colors.error : null,
                        ),
                        title: '重置所有记录',
                        subtitle: _hasUnfinishedFlow
                            ? '请先结束当前专注或预约，再重置记录'
                            : '清空记录与进度，保留卡片、规则与任务',
                        showChevron: false,
                        enabled: _resetEnabled,
                        onTap: _resetAllRecords,
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: PactaSpacing.xl),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 默认启动页：三档分段，选完即保存到本机。
  Widget _startupDestinationTile(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(
                Icons.home_outlined,
                size: PactaIconSizes.md,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: PactaSpacing.md),
              Expanded(
                child: Text('默认启动页', style: theme.textTheme.titleMedium),
              ),
            ],
          ),
          const SizedBox(height: PactaSpacing.sm),
          Align(
            alignment: Alignment.centerLeft,
            child: SegmentedButton<PactaDestination>(
              key: const ValueKey('startup-destination-segmented'),
              showSelectedIcon: false,
              segments: [
                for (final destination in pactaStartupChoices)
                  ButtonSegment(
                    value: destination,
                    label: Text(destination.label),
                  ),
              ],
              selected: {_startupDestination},
              onSelectionChanged: (selection) =>
                  unawaited(_selectStartupDestination(selection.first)),
            ),
          ),
        ],
      ),
    );
  }
}

/// 打开账号与偏好页；`编辑资料` 与 `我的` 共用这个入口。
Future<void> showAccountPreferencesPage(
  BuildContext context, {
  required ProfileRepository repository,
  required StartupDestinationPreference startupDestinationPreference,
  AuthRepository? authRepository,
  UserLifecycleStatusRepository? lifecycleRepository,
  FocusNotificationService? notificationService,
  CloudSnapshotRepository? cloudSnapshotRepository,
  Future<void> Function()? onCancelPendingUpload,
  Future<void> Function()? onRecordsReset,
  ValueChanged<PactaDestination>? onStartupDestinationChanged,
  PactaDestination? initialStartupDestination,
  String? initialDisplayTimeZoneId,
  Duration? deviceOffsetOverride,
}) {
  return Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (_) => AccountPreferencesPage(
        repository: repository,
        startupDestinationPreference: startupDestinationPreference,
        authRepository: authRepository,
        lifecycleRepository: lifecycleRepository,
        notificationService: notificationService,
        cloudSnapshotRepository: cloudSnapshotRepository,
        onCancelPendingUpload: onCancelPendingUpload,
        onRecordsReset: onRecordsReset,
        onStartupDestinationChanged: onStartupDestinationChanged,
        initialStartupDestination: initialStartupDestination,
        initialDisplayTimeZoneId: initialDisplayTimeZoneId,
        deviceOffsetOverride: deviceOffsetOverride,
      ),
    ),
  );
}
