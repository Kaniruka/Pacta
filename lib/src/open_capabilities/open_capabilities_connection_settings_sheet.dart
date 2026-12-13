import 'package:flutter/material.dart';

import '../theme/pacta_fonts.dart';
import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../ui/pacta_callouts.dart';
import '../ui/pacta_date_format.dart';
import '../ui/pacta_error_text.dart';
import '../ui/pacta_form_controls.dart';
import 'open_capabilities_access.dart';

/// 开放能力「连接设置」底部抽屉。
///
/// 集中承载活跃连接的全部就地操作：重命名、延长租期、个人记忆权限、日程
/// 权限与撤销。每次操作都通过页面回调落到仓储，立即在服务端生效；抽屉只在
/// 成功后更新本地展示，关闭时由页面统一刷新。
class NationalFocusAiConnectionSettingsSheet extends StatefulWidget {
  const NationalFocusAiConnectionSettingsSheet({
    super.key,
    required this.grant,
    required this.onRename,
    required this.onExtendLease,
    required this.onSetMemoryAccess,
    required this.onSetScheduleAccess,
    required this.onRevoke,
    this.timeZoneId,
  });

  final NationalFocusAiGrant grant;
  final Future<NationalFocusAiGrant> Function(String label) onRename;
  final Future<NationalFocusAiGrant> Function(GrantLeaseExtension extension)
  onExtendLease;
  final Future<NationalFocusAiGrant> Function(GrantMemoryAccess access)
  onSetMemoryAccess;
  final Future<NationalFocusAiGrant> Function(GrantScheduleAccess access)
  onSetScheduleAccess;

  /// 返回 `true` 表示连接已被撤销，抽屉随之关闭。
  final Future<bool> Function() onRevoke;
  final String? timeZoneId;

  @override
  State<NationalFocusAiConnectionSettingsSheet> createState() =>
      _NationalFocusAiConnectionSettingsSheetState();
}

class _NationalFocusAiConnectionSettingsSheetState
    extends State<NationalFocusAiConnectionSettingsSheet> {
  late NationalFocusAiGrant _grant = widget.grant;
  late final TextEditingController _labelController = TextEditingController(
    text: widget.grant.label,
  );
  bool _busy = false;
  String? _notice;
  String? _error;

  @override
  void dispose() {
    _labelController.dispose();
    super.dispose();
  }

  Future<void> _run(
    Future<NationalFocusAiGrant> Function() action, {
    required String notice,
  }) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      final updated = await action();
      if (!mounted) return;
      setState(() {
        _grant = updated;
        _labelController.text = updated.label;
        _notice = notice;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = _friendlyError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveLabel() async {
    final label = _labelController.text.trim();
    if (label.isEmpty) {
      setState(() => _error = '请输入连接名称。');
      return;
    }
    if (label == _grant.label) {
      setState(() {
        _error = null;
        _notice = '连接名称未变化。';
      });
      return;
    }
    await _run(() => widget.onRename(label), notice: '已重命名连接。');
  }

  Future<void> _extend(GrantLeaseExtension extension) => _run(
    () => widget.onExtendLease(extension),
    notice: '已延长连接有效期（${extension.label}）。',
  );

  Future<void> _setMemory(GrantMemoryAccess access) {
    if (access == _grant.memoryAccess) return Future<void>.value();
    return _run(
      () => widget.onSetMemoryAccess(access),
      notice: access == GrantMemoryAccess.none
          ? '已关闭该连接的个人记忆权限。'
          : '已更新个人记忆权限，外部客户端可能需要重连才能看到变化。',
    );
  }

  Future<void> _setSchedule(GrantScheduleAccess access) {
    if (access == _grant.scheduleAccess) return Future<void>.value();
    return _run(
      () => widget.onSetScheduleAccess(access),
      notice: access == GrantScheduleAccess.none
          ? '已关闭该连接的日程权限。'
          : '已更新日程权限，外部客户端可能需要重连才能看到新工具。',
    );
  }

  Future<void> _revoke() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final revoked = await widget.onRevoke();
      if (!mounted) return;
      if (revoked) {
        Navigator.of(context).pop(true);
        return;
      }
      setState(() => _busy = false);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = _friendlyError(error);
      });
    }
  }

  String get _expiryText {
    final expiry = _grant.expiresAt;
    if (expiry == null) return '永不过期';
    return '${formatPactaDateTimeInZone(expiry, timeZoneId: widget.timeZoneId)} 到期';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final viewInsets = MediaQuery.of(context).viewInsets.bottom;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.88,
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + viewInsets),
        child: SingleChildScrollView(
          key: const ValueKey('national-focus-ai-connection-settings'),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '连接设置',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: PactaFonts.semibold,
                ),
              ),
              const SizedBox(height: PactaSpacing.xs),
              Text(
                '${_grant.tokenPrefix}，${_grant.scope.label}，$_expiryText',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: PactaSpacing.lg),
              Text('连接名称', style: theme.textTheme.labelLarge),
              const SizedBox(height: PactaSpacing.xs),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: TextField(
                      key: const ValueKey(
                        'national-focus-ai-connection-settings-label',
                      ),
                      controller: _labelController,
                      enabled: !_busy,
                      maxLength: 80,
                      decoration: pactaCardInputDecoration(
                        context,
                        hintText: '例如：MacBook Codex',
                        enabled: !_busy,
                      ),
                    ),
                  ),
                  const SizedBox(width: PactaSpacing.sm),
                  FilledButton(
                    key: const ValueKey(
                      'national-focus-ai-connection-settings-save-label',
                    ),
                    onPressed: _busy ? null : _saveLabel,
                    child: const Text('保存'),
                  ),
                ],
              ),
              const SizedBox(height: PactaSpacing.md),
              Text('延长有效期', style: theme.textTheme.labelLarge),
              const SizedBox(height: PactaSpacing.xs),
              Wrap(
                spacing: PactaSpacing.sm,
                runSpacing: PactaSpacing.xs,
                children: [
                  for (final extension in GrantLeaseExtension.values)
                    OutlinedButton(
                      key: ValueKey(
                        'national-focus-ai-connection-settings-extend-${extension.name}',
                      ),
                      onPressed: _busy ? null : () => _extend(extension),
                      child: Text(extension.label),
                    ),
                ],
              ),
              const SizedBox(height: PactaSpacing.md),
              Text('个人记忆权限', style: theme.textTheme.labelLarge),
              const SizedBox(height: PactaSpacing.xs),
              SegmentedButton<GrantMemoryAccess>(
                key: const ValueKey(
                  'national-focus-ai-connection-settings-memory',
                ),
                showSelectedIcon: false,
                style: const ButtonStyle(
                  visualDensity: VisualDensity.compact,
                  padding: WidgetStatePropertyAll(
                    EdgeInsets.symmetric(horizontal: 6),
                  ),
                ),
                segments: [
                  for (final access in GrantMemoryAccess.values)
                    ButtonSegment<GrantMemoryAccess>(
                      value: access,
                      label: Text(access.label),
                      enabled: access.allowedFor(_grant.scope),
                    ),
                ],
                selected: {_grant.memoryAccess},
                onSelectionChanged: _busy
                    ? null
                    : (selection) => _setMemory(selection.first),
              ),
              const SizedBox(height: PactaSpacing.md),
              Text('日程权限', style: theme.textTheme.labelLarge),
              const SizedBox(height: PactaSpacing.xs),
              SegmentedButton<GrantScheduleAccess>(
                key: const ValueKey(
                  'national-focus-ai-connection-settings-schedule',
                ),
                showSelectedIcon: false,
                style: const ButtonStyle(
                  visualDensity: VisualDensity.compact,
                  padding: WidgetStatePropertyAll(
                    EdgeInsets.symmetric(horizontal: 6),
                  ),
                ),
                segments: [
                  for (final access in GrantScheduleAccess.values)
                    ButtonSegment<GrantScheduleAccess>(
                      value: access,
                      label: Text(access.label),
                    ),
                ],
                selected: {_grant.scheduleAccess},
                onSelectionChanged: _busy
                    ? null
                    : (selection) => _setSchedule(selection.first),
              ),
              const SizedBox(height: PactaSpacing.xs),
              Text(
                _grant.scheduleAccess.description,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              if (_notice != null) ...[
                const SizedBox(height: PactaSpacing.md),
                PactaInfoCallout(message: _notice!),
              ],
              if (_error != null) ...[
                const SizedBox(height: PactaSpacing.md),
                PactaInlineError(_error!),
              ],
              const SizedBox(height: PactaSpacing.lg),
              OutlinedButton.icon(
                key: const ValueKey(
                  'national-focus-ai-connection-settings-revoke',
                ),
                onPressed: _busy ? null : _revoke,
                style: OutlinedButton.styleFrom(foregroundColor: colors.error),
                icon: Icon(
                  Icons.link_off_outlined,
                  size: PactaIconSizes.sm,
                  color: colors.error,
                ),
                label: const Text('撤销此连接'),
              ),
              TextButton(
                key: const ValueKey(
                  'national-focus-ai-connection-settings-close',
                ),
                onPressed: _busy
                    ? null
                    : () => Navigator.of(context).pop(false),
                child: const Text('关闭'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _friendlyError(Object error) {
  if (error is NationalFocusAiAccessError) {
    switch (error.code) {
      case '42501':
        return '当前账号状态不允许执行此操作，请重新登录后重试。';
      case '22023':
        return '连接参数无效：名称需为 1–80 个字符，且连接必须仍然生效。';
    }
  }
  return formatUserError(error, fallback: '无法完成连接设置，请检查网络后重试。');
}
