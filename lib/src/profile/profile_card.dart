import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../ui/pacta_error_text.dart';
import 'avatar_picker.dart';
import 'profile_edit_page.dart';
import 'profile_models.dart';
import 'profile_repository.dart';

/// 纯身份卡：头像、昵称、账号与个性签名。
///
/// 统计与账号动作都已迁出：国策与专注数字归 `数据`，时区、密码、登出与
/// 重置归 `账号与偏好`。整行仍是 `编辑资料` 入口，命中高度 ≥48dp。
class MyProfileCard extends StatefulWidget {
  const MyProfileCard({
    super.key,
    required this.repository,
    required this.avatarPicker,
    this.accountIdentifier,
  });

  final ProfileRepository repository;
  final AvatarPicker avatarPicker;
  final String? accountIdentifier;

  static const double avatarRadius = 26;

  @override
  State<MyProfileCard> createState() => _MyProfileCardState();
}

class _MyProfileCardState extends State<MyProfileCard> {
  ProfileAccount? _profile;

  /// The first sync reports a failed read in memory only, because the
  /// repository must not invent a local version for it. The card therefore
  /// keeps that reason so an empty cache still says what went wrong.
  String? _syncError;

  bool _syncing = false;

  @override
  void initState() {
    super.initState();
    // initState runs before the first build, so this first pass must not
    // schedule a rebuild.
    unawaited(_syncProfile(initial: true));
  }

  Future<void> _syncProfile({bool initial = false}) async {
    if (_syncing) return;
    if (initial) {
      _syncing = true;
    } else {
      setState(() => _syncing = true);
    }
    ProfileAccount? profile;
    String? failure;
    try {
      profile = await widget.repository.syncProfile();
    } catch (error) {
      failure = formatUserError(error, fallback: '资料暂时无法读取，请稍后重试。');
    }
    if (!mounted) return;
    setState(() {
      if (profile != null) _profile = profile;
      _syncError = failure ?? profile?.syncError;
      _syncing = false;
    });
  }

  /// 只读名片只在"没有可展示资料"时报告错误。
  ///
  /// 编辑页保存失败属于编辑页：它在原地显示原因并提供就地重试，退出编辑页
  /// 后这张只读名片不得继续展示那条保存报错。仓库也只把读取/初始化失败写进
  /// 缓存行，因此这里按"本机是否已有资料版本"决定是否显示。
  String? _profileError(ProfileAccount? stored) {
    if (stored != null && stored.updatedAt != null) return null;
    final message = _syncError ?? stored?.syncError;
    if (message == null) return null;
    return formatUserError(message, fallback: '资料暂时无法读取，请稍后重试。');
  }

  Future<void> _openEdit() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ProfileEditPage(
          repository: widget.repository,
          avatarPicker: widget.avatarPicker,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<ProfileAccount>(
    stream: widget.repository.watchProfile(),
    builder: (context, profileSnapshot) {
      final stored = profileSnapshot.data;
      final profile = stored ?? _profile ?? ProfileAccount(userId: '');
      if (stored != null) _profile = stored;
      final errorText = _profileError(stored);
      return Card(
        child: Padding(
          padding: PactaSpacing.cardInsets,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _header(context, profile),
              if (errorText != null) ...[
                const SizedBox(height: PactaSpacing.sm),
                _syncErrorRow(context, errorText),
              ],
            ],
          ),
        ),
      );
    },
  );

  /// 身份整行即编辑入口：头像 + 昵称 + 账号 + 右侧箭头，命中高度 ≥48dp。
  Widget _header(BuildContext context, ProfileAccount profile) {
    final avatar = profile.avatar;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final texts = theme.textTheme;
    return Semantics(
      button: profile.userId.isNotEmpty,
      label: '编辑资料',
      child: Tooltip(
        message: '编辑资料',
        excludeFromSemantics: true,
        child: InkWell(
          onTap: profile.userId.isEmpty ? null : _openEdit,
          borderRadius: BorderRadius.circular(PactaSpacing.md),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: PactaSpacing.xs),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: MyProfileCard.avatarRadius,
                    backgroundColor: colors.primaryContainer,
                    foregroundColor: colors.onPrimaryContainer,
                    backgroundImage: avatar == null
                        ? null
                        : MemoryImage(avatar.bytes),
                    child: avatar == null
                        ? const Icon(
                            Icons.person_outline,
                            size: PactaIconSizes.md,
                          )
                        : null,
                  ),
                  const SizedBox(width: PactaSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          profile.effectiveDisplayName,
                          style: texts.titleMedium,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: PactaSpacing.xxs),
                        Text(
                          widget.accountIdentifier ?? '账号资料随账号同步',
                          style: texts.bodySmall,
                          overflow: TextOverflow.ellipsis,
                        ),
                        // 个性签名属于这张身份卡：它写在昵称与账号同一列里，
                        // 左缘自然与两者对齐，右缘也不越过 chevron。
                        if (profile.hasPersonalSignature) ...[
                          const SizedBox(height: PactaSpacing.xxs),
                          Text(
                            profile.personalSignature,
                            style: texts.bodySmall?.copyWith(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                            // 单行省略：身份卡的首要信息仍是昵称，签名是附属
                            // 说明；允许两行会把 header 撑高到破坏 48dp 节奏。
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: PactaSpacing.sm),
                  Icon(
                    Icons.chevron_right,
                    size: PactaIconSizes.compact,
                    color: colors.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _syncErrorRow(BuildContext context, String message) => Wrap(
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: PactaSpacing.sm,
    children: [
      Text(
        message,
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: Theme.of(context).colorScheme.error),
      ),
      TextButton(
        onPressed: _syncing ? null : () => _syncProfile(),
        child: const Text('重试'),
      ),
    ],
  );
}
