import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../auth/auth_repository.dart';
import '../auth/user_lifecycle.dart';
import '../notifications/focus_notification_service.dart';
import '../sync/cloud_snapshot_repository.dart';
import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../theme/pacta_surfaces.dart';
import '../ui/pacta_error_text.dart';
import '../ui/pacta_grouped_list.dart';
import '../ui/pacta_hold_action_reorder.dart';
import 'account_time_zone.dart';
import 'avatar_crop_page.dart';
import 'avatar_image.dart';
import 'avatar_picker.dart';
import 'change_password_page.dart';
import 'profile_repository.dart';
import 'profile_time_zone_page.dart';

/// 有未保存改动时，退出编辑页的三个出口。
enum _LeaveAction { discard, save, cancel }

/// Edits the account display name, avatar and account-level display time zone.
///
/// 头像只有一个入口：可点的大圆头像 + 一颗「更换头像 / 选择头像」按钮，
/// 更换/重新裁剪/移除收进同一张操作面板；时区收成一行摘要，点进去是
/// [ProfileTimeZonePage] 二级页，规则说明折进行内 ⓘ。保存失败只在页内呈现
/// 并可就地重试。有未保存改动时返回会先问「放弃 / 保存 / 取消」。
class ProfileEditPage extends StatefulWidget {
  const ProfileEditPage({
    super.key,
    required this.repository,
    required this.avatarPicker,
    this.authRepository,
    this.lifecycleRepository,
    this.notificationService,
    this.cloudSnapshotRepository,
    this.onCancelPendingUpload,
    this.onRecordsReset,
  });

  final ProfileRepository repository;
  final AvatarPicker avatarPicker;

  /// 账号自助动作的依赖。未注入时（隔离组件测试、无 Supabase 环境）不渲染
  /// 「账号安全」分组：修改密码必须有可用的登录会话，入口缺省比点开再报错好。
  final AuthRepository? authRepository;
  final UserLifecycleStatusRepository? lifecycleRepository;

  /// 明确退出登录时先取消本机已登记的提醒；未注入时只清登录状态。
  final FocusNotificationService? notificationService;

  /// 「重置所有记录」的依赖。未注入时（隔离组件测试、未登录环境）不渲染
  /// 危险操作区：重置必须由《我的》提供仓储与既存数据的失效回调。
  final CloudSnapshotRepository? cloudSnapshotRepository;

  /// 重置前取消待传的自动上传：刚清空的记录不能再被队列送回云端。
  final Future<void> Function()? onCancelPendingUpload;

  /// 重置成功后由宿主失效受影响的仓储并清掉待发提醒。
  final Future<void> Function()? onRecordsReset;

  @override
  State<ProfileEditPage> createState() => _ProfileEditPageState();
}

class _ProfileEditPageState extends State<ProfileEditPage> {
  final TextEditingController _nameController = TextEditingController();
  // 个性签名控制器在 _load 完成后以账号当前值覆盖文本；首帧只作为空输入
  // 存在，避免 late 字段在异步加载完成前被 build 访问。
  final TextEditingController _signatureController = TextEditingController();
  Uint8List? _pickedAvatar;
  Uint8List? _cropSource;
  Uint8List? _storedAvatar;
  bool _clearAvatar = false;
  bool _busy = false;
  bool _picking = false;
  bool _syncFailed = false;
  bool _nameEdited = false;
  String? _timeZoneId;
  String? _loadedTimeZoneId;

  /// 载入时的昵称与签名原文，用于判断「有没有未保存的改动」。
  ///
  /// 只比文本：头像改动由 [_pickedAvatar] / [_clearAvatar] 单独跟踪，时区由
  /// [_timeZoneId] 与 [_loadedTimeZoneId] 比对。三处合成 [_hasUnsavedChanges]。
  String _loadedName = '';
  String _loadedSignature = '';
  String? _error;
  bool _signingOut = false;
  bool _resetting = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _signatureController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final profile = await widget.repository.getProfile();
    if (!mounted) return;
    // 个性签名随账号同步：本页不区分「未改过」与「改回原值」，始终用账号
    // 当前值做编辑起点；保存时一并提交归一化后的文本。
    _signatureController.text = profile.personalSignature;
    _loadedSignature = normalizePersonalSignature(profile.personalSignature);
    setState(() {
      if (!_nameEdited) _nameController.text = profile.displayName;
      _loadedName = profile.displayName;
      _storedAvatar = profile.avatar?.bytes;
      _timeZoneId = profile.displayTimeZoneId;
      _loadedTimeZoneId = profile.displayTimeZoneId;
    });
  }

  Uint8List? get _visibleAvatar =>
      _clearAvatar ? null : (_pickedAvatar ?? _storedAvatar);

  /// 本页是否有尚未提交的改动。
  ///
  /// 昵称与签名按归一化后的文本比对：多打一个空格又删掉不算改动，用户不会
  /// 因此被拦一次。时区比对当前选择与载入值。头像只要选过或标记清除就算改动。
  bool get _hasUnsavedChanges {
    if (_pickedAvatar != null || _clearAvatar) return true;
    if (_timeZoneId != _loadedTimeZoneId) return true;
    if (_nameController.text.trim() != _loadedName.trim()) return true;
    return normalizePersonalSignature(_signatureController.text) !=
        _loadedSignature;
  }

  /// 头像与「更换头像」共用这一个入口：没有头像时直接选图，已有头像时先
  /// 让用户在更换、重新裁剪和移除之间做一次明确选择。
  Future<void> _handleAvatarTap() async {
    if (_busy || _picking) return;
    if (_visibleAvatar == null) {
      await _pickAvatar();
      return;
    }
    await _showAvatarActions();
  }

  Future<void> _showAvatarActions() async {
    final hasAvatar = _visibleAvatar != null;
    await showPactaActionSheet(
      context,
      title: '头像',
      subtitle: hasAvatar ? '更换、重新裁剪或移除当前头像' : null,
      actions: [
        PactaActionItem(
          id: 'pick-avatar',
          label: '选择新图片',
          icon: Icons.photo_library_outlined,
          onTap: _pickAvatar,
        ),
        if (hasAvatar)
          PactaActionItem(
            id: 'recrop-avatar',
            label: '重新裁剪',
            icon: Icons.crop_outlined,
            onTap: _recropAvatar,
          ),
        if (hasAvatar)
          PactaActionItem(
            id: 'remove-avatar',
            label: '移除头像',
            icon: Icons.delete_outline,
            destructive: true,
            onTap: _removeAvatar,
          ),
      ],
    );
  }

  void _removeAvatar() {
    setState(() {
      _pickedAvatar = null;
      _cropSource = null;
      _clearAvatar = true;
    });
  }

  Future<void> _pickAvatar() async {
    setState(() {
      _picking = true;
      _error = null;
    });
    try {
      final bytes = await widget.avatarPicker.pickSingleImage();
      if (bytes == null || !mounted) return;
      await _cropAvatar(bytes);
    } on AvatarValidationException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on AvatarPickException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on Object catch (error) {
      if (mounted) {
        setState(
          () => _error = formatUserError(error, fallback: '这张图片无法读取，请重新选择。'),
        );
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _cropAvatar(Uint8List bytes) async {
    final image = await decodeAvatarForCrop(bytes);
    MaterialPageRoute<Uint8List>? route;
    try {
      if (!mounted) return;
      route = MaterialPageRoute<Uint8List>(
        builder: (_) => AvatarCropPage(image: image),
      );
      final cropped = await Navigator.of(context).push<Uint8List>(route);
      if (!mounted || cropped == null) return;
      setState(() {
        _pickedAvatar = cropped;
        _cropSource = bytes;
        _clearAvatar = false;
      });
    } finally {
      if (route == null) {
        image.dispose();
      } else {
        route.completed.then((_) => image.dispose());
      }
    }
  }

  Future<void> _recropAvatar() async {
    setState(() {
      _picking = true;
      _error = null;
    });
    try {
      await _cropAvatar(_cropSource ?? _visibleAvatar!);
    } catch (_) {
      if (mounted) setState(() => _error = '这张图片无法读取，请重新选择。');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _save() async {
    // 只有本页真正改过时才上传时区：仅改昵称/头像时省略，账号存储保留
    // 自己的值，避免把本机缓存的旧时区重新推成"最新选择"。
    final requestedTimeZoneId = _timeZoneId == _loadedTimeZoneId
        ? null
        : _timeZoneId;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final saved = await widget.repository.saveProfile(
        displayName: _nameController.text,
        avatar: _pickedAvatar == null
            ? null
            : ProfileAvatar(
                bytes: _pickedAvatar!,
                mimeType: AvatarImageFormat.png.mimeType,
              ),
        clearAvatar: _clearAvatar,
        timeZoneId: requestedTimeZoneId,
        personalSignature: normalizePersonalSignature(
          _signatureController.text,
        ),
      );
      if (!mounted) return;
      // 账号时区可能已被另一台设备更新。账号存储按修订号保留了最新接受值，
      // 这里必须如实说明"采用的是账号最新值"，不能把本次点击说成已生效。
      final timeZoneReplaced =
          requestedTimeZoneId != null &&
          saved.syncError == null &&
          saved.displayTimeZoneId != requestedTimeZoneId;
      final saveError = saved.syncError;
      final effectiveZoneId = AccountTimeZones.effectiveId(
        saved.displayTimeZoneId,
      );
      setState(() {
        _storedAvatar = saved.avatar?.bytes;
        _pickedAvatar = null;
        _timeZoneId = saved.displayTimeZoneId;
        _loadedTimeZoneId = saved.displayTimeZoneId;
        _error =
            (saveError == null
                ? null
                : formatUserError(saveError, fallback: '保存未完成，请稍后重试。')) ??
            (timeZoneReplaced
                ? '账号时区已被其他设备更新，已采用最新值：$effectiveZoneId。'
                      '如仍想使用刚才的选择，请重新选择后再保存。'
                : null);
        _syncFailed = saveError != null;
      });
      if (saved.syncError == null && !timeZoneReplaced) {
        Navigator.of(context).pop();
      }
    } on AvatarValidationException catch (error) {
      if (mounted) {
        setState(() {
          _error = error.message;
          _syncFailed = false;
        });
      }
    } on Object catch (error) {
      if (mounted) {
        setState(() {
          // 保存失败就地显示在编辑页；退出编辑页后只读名片不继承这条报错。
          _error = formatUserError(error, fallback: '保存未完成，请稍后重试。');
          _syncFailed = true;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// 修改密码是独立二级页：它有自己的表单与本页无关的失败原因，
  /// 因此不把输入框塞进资料表单。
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

  /// 退出登录：与「修改密码」同属账号安全分组，因此放在同一段列表里。
  ///
  /// 先取消本机已登记的提醒（明确登出才取消，正常关应用保留未来项），再清
  /// 登录状态；若编辑页是推入的子页，登出后一并回根路由，避免停在已被登录门
  /// 替换掉的页面上。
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

  /// 「重置所有记录」：先按确认前的本机状态预检，再二次强确认，最后才动数据。
  ///
  /// 顺序是刻意的：未结束的专注/预约先被拦住（清空会抹掉仍在进行的流程），
  /// 而确认对话框拿到的指纹就是这次清空的唯一范围，之后任何不一致都由
  /// 仓储在事务内拒绝，而不是按旧范围继续删。
  Future<void> _resetAllRecords() async {
    final repository = widget.cloudSnapshotRepository;
    if (repository == null || _resetting) return;
    final messenger = ScaffoldMessenger.of(context);
    // 不碰 _error：它属于资料保存，失败时会带出「重试同步」；重置自己的失败
    // 走 SnackBar，两类原因因此不会混在同一条提示里。
    setState(() => _resetting = true);
    try {
      final state = await repository.captureLocalState();
      if (!mounted) return;
      if (state.hasUnfinishedFlow) {
        messenger.showSnackBar(
          const SnackBar(content: Text('预约或专注尚未结束，请先结束当前专注或预约，再重置数据。')),
        );
        return;
      }
      if (!await _confirmReset()) return;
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

  /// 二次强确认：把“保留什么、销毁什么、影响范围”摆在同一屏。
  ///
  /// 这是不可撤销动作之前唯一一次确认，因此不能只写“确定要重置吗”：
  /// 用户必须在点下去之前就看清楚卡片会留下、进度会消失。
  Future<bool> _confirmReset() async {
    final theme = Theme.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('重置所有记录？'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('保留', style: theme.textTheme.titleSmall),
              const SizedBox(height: PactaSpacing.xxs),
              const Text(
                '• 国策卡与国策树布局\n'
                '• 下必为例与专注信号\n'
                '• 目标（含置顶与排序）与任务',
              ),
              const SizedBox(height: PactaSpacing.md),
              Text('销毁', style: theme.textTheme.titleSmall),
              const SizedBox(height: PactaSpacing.xxs),
              const Text(
                '• 点亮、连击、内化与失败记录\n'
                '• 专注与预约记录\n'
                '• 任务的完成状态与专注进度\n'
                '• 全部日程、重复规则与导入副本',
              ),
              const SizedBox(height: PactaSpacing.md),
              Text(
                '仅重置本机，不自动覆盖云端；重置前会自动保存本机恢复点。',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            key: const ValueKey('profile-reset-records-cancel'),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            key: const ValueKey('profile-reset-records-confirm'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('确认重置'),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  Future<void> _retry() async {
    setState(() => _busy = true);
    try {
      final synced = await widget.repository.syncProfile();
      if (!mounted) return;
      final syncError = synced.syncError;
      // 重试成功也可能遇到并发时区覆盖：账号存储按修订号保留了最新接受值，
      // 这里与 _save() 用同一套说法，不静默停留在旧选择上。
      final timeZoneReplaced =
          syncError == null &&
          _timeZoneId != null &&
          synced.displayTimeZoneId != _timeZoneId;
      final effectiveZoneId = AccountTimeZones.effectiveId(
        synced.displayTimeZoneId,
      );
      setState(() {
        _storedAvatar = synced.avatar?.bytes;
        if (timeZoneReplaced) {
          _timeZoneId = synced.displayTimeZoneId;
          _loadedTimeZoneId = synced.displayTimeZoneId;
          _error =
              '账号时区已被其他设备更新，已采用最新值：$effectiveZoneId。'
              '如仍想使用刚才的选择，请重新选择后再保存。';
        } else {
          _error = syncError == null
              ? null
              : formatUserError(syncError, fallback: '保存未完成，请稍后重试。');
        }
        _syncFailed = syncError != null;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<Object?>(
      // 有未保存改动时不直接退出：让用户在「放弃 / 保存 / 取消」之间显式
      // 选一次，避免辛苦填的签名被一次误触返回吃掉。
      canPop: !_hasUnsavedChanges,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        await _confirmDiscardChanges();
      },
      child: PactaSurfaces.wrapIfMissing(
        context,
        Scaffold(
          appBar: AppBar(
            title: const Text('编辑资料'),
            // 左上角返回与系统返回键走同一条判定，否则两条退出路径行为不一致。
            leading: BackButton(
              onPressed: () async {
                if (!_hasUnsavedChanges) {
                  Navigator.of(context).pop();
                  return;
                }
                await _confirmDiscardChanges();
              },
            ),
          ),
          // 顶对齐：长屏下 `Center` 会把头像与首个输入框压到页面中部。
          body: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _avatarSection(context),
                    const SizedBox(height: 20),
                    TextField(
                      key: const ValueKey('profile-nickname-field'),
                      controller: _nameController,
                      onChanged: (_) => setState(() => _nameEdited = true),
                      enabled: !_busy,
                      maxLength: maxDisplayNameLength,
                      decoration: const InputDecoration(labelText: '昵称'),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      key: const ValueKey('profile-signature-field'),
                      controller: _signatureController,
                      // 让未保存判定在打字时就能生效（PopScope.canPop 依赖它）。
                      onChanged: (_) => setState(() {}),
                      enabled: !_busy,
                      decoration: const InputDecoration(
                        labelText: '个性签名',
                        hintText: '写一句提醒或激励自己的话（选填）',
                        counterText: '',
                      ),
                      maxLength: maxPersonalSignatureLength,
                      maxLines: 2,
                      textInputAction: TextInputAction.done,
                    ),
                    const SizedBox(height: 8),
                    _timeZoneSection(context),
                    if (_error != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _error!,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                      if (_syncFailed)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: _busy ? null : _retry,
                            icon: const Icon(Icons.refresh),
                            label: const Text('重试同步'),
                          ),
                        ),
                    ],
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 48,
                      child: FilledButton(
                        onPressed: _busy || _picking ? null : _save,
                        child: Text(_busy ? '正在保存…' : '保存'),
                      ),
                    ),
                    if (_busy) ...[
                      const SizedBox(height: 12),
                      const LinearProgressIndicator(),
                    ],
                    if (widget.authRepository != null) ...[
                      const SizedBox(height: PactaSpacing.xl),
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
                            onTap: _busy || _picking
                                ? null
                                : _openChangePassword,
                          ),
                          // 退出登录跟着账号安全走：浏览型的《我的》不再常驻一颗
                          // 危险按钮，这里与修改密码成对出现。
                          PactaSettingsTile(
                            tileKey: const ValueKey('profile-sign-out-entry'),
                            leadingIcon: Icons.logout,
                            title: '退出登录',
                            subtitle: '取消本机提醒并清空本机的登录状态',
                            showChevron: false,
                            enabled: !_busy && !_picking && !_signingOut,
                            onTap: _signOut,
                          ),
                        ],
                      ),
                    ],
                    if (widget.cloudSnapshotRepository != null) ...[
                      const SizedBox(height: PactaSpacing.xl),
                      PactaSectionHeader(
                        title: '危险操作',
                        // 与左侧错误色图标同一语义层：危险分区的标题不该仍是
                        // 主色蓝，否则「重置所有记录」看起来和普通设置同级。
                        titleColor: Theme.of(context).colorScheme.error,
                      ),
                      PactaGroupedList(
                        children: [
                          PactaSettingsTile(
                            tileKey: const ValueKey(
                              'profile-reset-records-entry',
                            ),
                            // 危险动作的图标取错误色：它和「账号安全」分成两段，
                            // 不靠分隔线区分，只靠这一处颜色与语义。
                            leading: Icon(
                              Icons.restart_alt_outlined,
                              size: PactaIconSizes.md,
                              color: Theme.of(context).colorScheme.error,
                            ),
                            title: '重置所有记录',
                            subtitle: '清空记录与进度，保留卡片、规则与任务',
                            showChevron: false,
                            enabled:
                                !_busy &&
                                !_picking &&
                                !_signingOut &&
                                !_resetting,
                            onTap: _resetAllRecords,
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 「放弃 / 保存 / 取消」三选：有未保存改动时退出前的显式确认。
  ///
  /// 三个出口都写清楚后果：放弃会丢掉本页的全部改动（昵称、签名、头像、
  /// 时区），保存等同点「保存」按钮，取消回到编辑状态继续改。
  Future<void> _confirmDiscardChanges() async {
    if (_busy) return;
    final action = await showDialog<_LeaveAction>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('要保存这次修改吗？'),
        content: const Text('昵称、个性签名、头像与时区的改动还没有保存；直接离开会丢掉它们。'),
        actions: [
          TextButton(
            key: const ValueKey('profile-discard-changes'),
            onPressed: () =>
                Navigator.of(dialogContext).pop(_LeaveAction.discard),
            child: const Text('放弃'),
          ),
          TextButton(
            key: const ValueKey('profile-cancel-leave'),
            onPressed: () =>
                Navigator.of(dialogContext).pop(_LeaveAction.cancel),
            child: const Text('取消'),
          ),
          FilledButton(
            key: const ValueKey('profile-save-and-leave'),
            onPressed: () => Navigator.of(dialogContext).pop(_LeaveAction.save),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    switch (action) {
      case _LeaveAction.discard:
        Navigator.of(context).pop();
      case _LeaveAction.save:
        await _save();
      case _LeaveAction.cancel:
      case null:
        break;
    }
  }

  /// 头像区：上方一个大圆，下方一颗按钮。两者都只做一件事——换头像。
  Widget _avatarSection(BuildContext context) {
    final avatar = _visibleAvatar;
    final label = avatar == null ? '选择头像' : '更换头像';
    final busy = _busy || _picking;
    return Column(
      children: [
        Tooltip(
          message: label,
          child: InkWell(
            key: const Key('profile-avatar'),
            onTap: busy ? null : _handleAvatarTap,
            customBorder: const CircleBorder(),
            child: Padding(
              padding: const EdgeInsets.all(PactaSpacing.xs),
              child: CircleAvatar(
                radius: 44,
                backgroundImage: avatar == null ? null : MemoryImage(avatar),
                child: avatar == null
                    ? const Icon(Icons.person_outline, size: PactaIconSizes.lg)
                    : null,
              ),
            ),
          ),
        ),
        const SizedBox(height: PactaSpacing.xs),
        OutlinedButton(
          onPressed: busy ? null : _handleAvatarTap,
          child: Text(_picking ? '正在读取图片…' : label),
        ),
      ],
    );
  }

  /// 账号级时区：各设备共享同一值；这里只放可编辑的常见城市，完整的 IANA
  /// 校验仍由 FocusTimeZones 承担（导入事件的原始时区不因此收窄）。
  ///
  /// 摘要严格单行，规则（结算点跟着账号时区走）折进行内 ⓘ；选择器下方另有
  /// 一行账号结算点与本机墙钟的实时对照。
  Widget _timeZoneSection(BuildContext context) {
    final theme = Theme.of(context);
    final selected = _timeZoneId;
    final summary = profileTimeZoneSummary(selected);
    final zoneLabel = selected ?? '未设置';
    final explanation = <String>[
      '时区 ID：$zoneLabel',
      '时区属于账号资料：各设备显示同一时区，城市按夏令时规则换算。',
      '国策检查点按账号时区的 04:00 结算，时区改变后结算时刻随之移动。',
    ].join('\n');
    // 低频设置收成一行摘要：17 个城市胶囊原本在表单正中间平铺近半页，把
    // 「保存」与「账号安全」整体推到首屏之外。选择本身不写库，选完仍要点
    // 「保存」——与其它字段同一套语义。
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PactaSectionHeader(
          title: '显示时区',
          // 只留 ⓘ：摘要已经由下方那一行的副标题承担，标题右侧再写一遍是
          // 同一句话在一屏里出现两次。
          trailing: Tooltip(
            triggerMode: TooltipTriggerMode.tap,
            message: explanation,
            child: Icon(
              Icons.info_outline,
              size: PactaIconSizes.sm,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        PactaGroupedList(
          children: [
            PactaSettingsTile(
              tileKey: const ValueKey('profile-timezone-entry'),
              leading: const Icon(Icons.public, size: PactaIconSizes.md),
              title: '显示时区',
              subtitle: summary,
              subtitleMaxLines: 1,
              onTap: _busy ? null : _openTimeZonePicker,
            ),
          ],
        ),
      ],
    );
  }

  /// 打开时区二级页；只带回「当前选择」，不写库。
  Future<void> _openTimeZonePicker() async {
    final picked = await showProfileTimeZonePage(
      context,
      initialTimeZoneId: _timeZoneId,
    );
    if (!mounted || picked == null) return;
    setState(() => _timeZoneId = picked);
  }
}
