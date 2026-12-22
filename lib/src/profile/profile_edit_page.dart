import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../theme/pacta_surfaces.dart';
import '../ui/pacta_circle_icon_button.dart';
import '../ui/pacta_error_text.dart';
import '../ui/pacta_expressive_loading_indicator.dart';
import '../ui/pacta_form_controls.dart';
import '../ui/pacta_hold_action_reorder.dart';
import '../ui/pacta_keyboard_dismissal.dart';
import 'avatar_crop_page.dart';
import 'avatar_image.dart';
import 'avatar_picker.dart';
import 'profile_repository.dart';

/// 有未保存改动时，退出编辑页的三个出口。
enum _LeaveAction { discard, save, cancel }

/// `编辑资料`：头像、昵称与个性签名。
///
/// 时区、修改密码、退出登录与重置记录都已迁到 `账号与偏好`；本页因此只有
/// 一个保存动作与一份未保存改动判定。头像只有一个入口：可点的大圆头像 +
/// 一颗「更换头像 / 选择头像」按钮，更换/重新裁剪/移除收进同一张操作面板。
/// 保存失败只在页内呈现并可就地重试；有未保存改动时返回会先问
/// 「放弃 / 保存 / 取消」。
class ProfileEditPage extends StatefulWidget {
  const ProfileEditPage({
    super.key,
    required this.repository,
    required this.avatarPicker,
  });

  final ProfileRepository repository;
  final AvatarPicker avatarPicker;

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
  bool _loadingImage = false;
  bool _syncFailed = false;
  bool _nameEdited = false;

  /// 载入时的昵称与签名原文，用于判断「有没有未保存的改动」。
  ///
  /// 只比文本：头像改动由 [_pickedAvatar] / [_clearAvatar] 单独跟踪。
  String _loadedName = '';
  String _loadedSignature = '';
  String? _error;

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
    });
  }

  Uint8List? get _visibleAvatar =>
      _clearAvatar ? null : (_pickedAvatar ?? _storedAvatar);

  /// 本页是否有尚未提交的改动。
  ///
  /// 昵称与签名按归一化后的文本比对：多打一个空格又删掉不算改动，用户不会
  /// 因此被拦一次。头像只要选过或标记清除就算改动。
  bool get _hasUnsavedChanges {
    if (_pickedAvatar != null || _clearAvatar) return true;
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
      _loadingImage = true;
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
      if (mounted) {
        setState(() {
          _picking = false;
          _loadingImage = false;
        });
      }
    }
  }

  Future<void> _cropAvatar(Uint8List bytes) async {
    final image = await decodeAvatarForCrop(bytes);
    if (mounted) setState(() => _loadingImage = false);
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
      _loadingImage = true;
      _error = null;
    });
    try {
      await _cropAvatar(_cropSource ?? _visibleAvatar!);
    } catch (_) {
      if (mounted) setState(() => _error = '这张图片无法读取，请重新选择。');
    } finally {
      if (mounted) {
        setState(() {
          _picking = false;
          _loadingImage = false;
        });
      }
    }
  }

  Future<void> _save() async {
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
        personalSignature: normalizePersonalSignature(
          _signatureController.text,
        ),
      );
      if (!mounted) return;
      final saveError = saved.syncError;
      setState(() {
        _storedAvatar = saved.avatar?.bytes;
        _pickedAvatar = null;
        _error = saveError == null
            ? null
            : formatUserError(saveError, fallback: '保存未完成，请稍后重试。');
        _syncFailed = saveError != null;
      });
      if (saved.syncError == null) {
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

  Future<void> _retry() async {
    setState(() => _busy = true);
    try {
      final synced = await widget.repository.syncProfile();
      if (!mounted) return;
      final syncError = synced.syncError;
      setState(() {
        _storedAvatar = synced.avatar?.bytes;
        _error = syncError == null
            ? null
            : formatUserError(syncError, fallback: '保存未完成，请稍后重试。');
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
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmDiscardChanges();
      },
      child: PactaSurfaces.wrapIfMissing(
        context,
        Scaffold(
          appBar: AppBar(
            title: const Text('编辑资料'),
            // 左上角返回与系统返回键走同一条判定，否则两条退出路径行为不一致。
            leading: PactaBackButton(
              onPressed: () async {
                if (!_hasUnsavedChanges) {
                  Navigator.of(context).pop();
                  return;
                }
                await _confirmDiscardChanges();
              },
            ),
          ),
          body: _buildBody(context),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) => PactaTapToDismissKeyboard(
    child: Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: SingleChildScrollView(
          padding: PactaSpacing.pageInsets(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _avatarSection(context),
              const SizedBox(height: PactaSpacing.lg),
              TextField(
                scrollPadding: PactaSpacing.inputScrollPadding,
                key: const ValueKey('profile-nickname-field'),
                controller: _nameController,
                onChanged: (_) => setState(() => _nameEdited = true),
                enabled: !_busy,
                maxLength: maxDisplayNameLength,
                decoration: pactaCardInputDecoration(
                  context,
                  labelText: '昵称',
                  enabled: !_busy,
                ),
              ),
              const SizedBox(height: PactaSpacing.sm),
              TextField(
                scrollPadding: PactaSpacing.inputScrollPadding,
                key: const ValueKey('profile-signature-field'),
                controller: _signatureController,
                // 让未保存判定在打字时就能生效（PopScope.canPop 依赖它）。
                onChanged: (_) => setState(() {}),
                enabled: !_busy,
                decoration: pactaCardInputDecoration(
                  context,
                  labelText: '个性签名',
                  hintText: '写一句提醒或激励自己的话（选填）',
                  counterText: '',
                  enabled: !_busy,
                ),
                maxLength: maxPersonalSignatureLength,
                maxLines: 2,
                textInputAction: TextInputAction.done,
              ),
              if (_error != null) ...[
                const SizedBox(height: PactaSpacing.sm),
                Text(
                  _error!,
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: Theme.of(context).colorScheme.error),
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
              const SizedBox(height: PactaSpacing.lg),
              SizedBox(
                height: 48,
                child: FilledButton(
                  onPressed: _busy || _picking ? null : _save,
                  child: _busy
                      ? const PactaButtonLoadingIndicator()
                      : const Text('保存'),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  /// 「放弃 / 保存 / 取消」三选：有未保存改动时退出前的显式确认。
  ///
  /// 三个出口都写清楚后果：放弃会丢掉本页的全部改动（昵称、签名、头像），
  /// 保存等同点「保存」按钮，取消回到编辑状态继续改。
  Future<void> _confirmDiscardChanges() async {
    if (_busy) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final action = await showDialog<_LeaveAction>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('要保存这次修改吗？'),
        content: const Text('昵称、个性签名与头像的改动还没有保存；直接离开会丢掉它们。'),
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
          child: _loadingImage
              ? const PactaButtonLoadingIndicator()
              : Text(label),
        ),
      ],
    );
  }
}
