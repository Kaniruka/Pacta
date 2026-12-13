import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/pacta_fonts.dart';
import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../ui/pacta_callouts.dart';
import '../ui/pacta_error_text.dart';
import '../ui/pacta_form_controls.dart';
import 'open_capabilities_access.dart';

/// 开放能力「创建 MCP 连接」底部抽屉，含表单录入与一次性凭据展示。
class NationalFocusAiCreateConnectionSheet extends StatefulWidget {
  const NationalFocusAiCreateConnectionSheet({
    super.key,
    required this.mcpUrl,
    required this.onCreate,
  });

  final String mcpUrl;
  final Future<CreatedNationalFocusAiGrant> Function({
    required String label,
    required NationalFocusAiScope scope,
    Duration? ttl,
    String? agentPreset,
    GrantMemoryAccess memoryAccess,
    bool allowQueryToken,
  })
  onCreate;

  @override
  State<NationalFocusAiCreateConnectionSheet> createState() =>
      _NationalFocusAiCreateConnectionSheetState();
}

class _NationalFocusAiCreateConnectionSheetState
    extends State<NationalFocusAiCreateConnectionSheet> {
  final _labelController = TextEditingController(
    text: NationalFocusAgentPreset.antigravity.defaultConnectionName,
  );
  final _customTtlController = TextEditingController(text: '14');
  NationalFocusAgentPreset _preset = NationalFocusAgentPreset.antigravity;
  NationalFocusAiScope _scope = NationalFocusAiScope.read;
  GrantMemoryAccess _memoryAccess = GrantMemoryAccess.none;
  NationalFocusAiTtlPreset _ttlPreset = NationalFocusAiTtlPreset.sevenDays;
  bool _customTtlSelected = false;
  NationalFocusAiCustomTtlUnit _customTtlUnit =
      NationalFocusAiCustomTtlUnit.days;
  bool _labelEditedManually = false;
  bool _submitting = false;
  String? _error;
  CreatedNationalFocusAiGrant? _created;

  @override
  void dispose() {
    _labelController.dispose();
    _customTtlController.dispose();
    super.dispose();
  }

  void _selectPreset(NationalFocusAgentPreset preset) {
    setState(() {
      _preset = preset;
      if (!_labelEditedManually && _created == null) {
        _labelController.text = preset.defaultConnectionName;
      }
    });
  }

  /// 主权限变化时收敛记忆权限：只读连接不能携带「可读写记忆」。
  void _selectScope(NationalFocusAiScope scope) {
    setState(() {
      _scope = scope;
      if (!_memoryAccess.allowedFor(scope)) {
        _memoryAccess = GrantMemoryAccess.read;
      }
    });
  }

  Future<void> _submit() async {
    final label = _labelController.text.trim();
    if (label.isEmpty) {
      setState(() => _error = '请输入连接名称。');
      return;
    }
    Duration? ttl;
    if (_customTtlSelected) {
      ttl = parseCustomNationalFocusTtl(
        _customTtlController.text,
        _customTtlUnit,
      );
      if (ttl == null) {
        setState(() => _error = '自定义有效期需在 1 分钟至 3650 天之间。');
        return;
      }
    } else {
      ttl = _ttlPreset.duration;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final created = await widget.onCreate(
        label: label,
        scope: _scope,
        ttl: ttl,
        agentPreset: _preset.storageValue,
        memoryAccess: _memoryAccess,
        allowQueryToken: _preset.allowsQueryToken,
      );
      if (!mounted) return;
      setState(() {
        _created = created;
        _submitting = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = error is NationalFocusAiAccessError && error.code == 'PT429'
            ? '有效连接数量已达上限，请先撤销不再使用的连接。'
            : formatUserError(error, fallback: '创建连接失败，请稍后重试。');
      });
    }
  }

  Future<void> _copy(String text, String message) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final created = _created;
    final viewInsets = MediaQuery.of(context).viewInsets.bottom;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.88,
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + viewInsets),
        child: SingleChildScrollView(
          child: created == null
              ? _buildCreateForm(context)
              : _buildCredentialResult(context, created),
        ),
      ),
    );
  }

  Widget _buildCreateForm(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '创建 MCP 连接',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: PactaFonts.semibold,
          ),
        ),
        const SizedBox(height: PactaSpacing.md),
        Text('客户端预设', style: theme.textTheme.labelLarge),
        const SizedBox(height: PactaSpacing.xs),
        Wrap(
          spacing: PactaSpacing.sm,
          runSpacing: PactaSpacing.xs,
          children: [
            for (final preset in NationalFocusAgentPreset.values)
              ChoiceChip(
                label: Text(preset.label),
                selected: _preset == preset,
                onSelected: _submitting ? null : (_) => _selectPreset(preset),
              ),
          ],
        ),
        if (_preset.allowsQueryToken) ...[
          const SizedBox(height: PactaSpacing.sm),
          const _UrlTokenWarningCallout(
            key: ValueKey('national-focus-ai-url-token-warning'),
            message: '适用于 Gemini 网页版等不支持自定义请求头的客户端；连接地址内含密钥，请勿分享或截图。',
          ),
        ],
        const SizedBox(height: PactaSpacing.md),
        TextField(
          key: const ValueKey('national-focus-ai-grant-label'),
          controller: _labelController,
          enabled: !_submitting,
          maxLength: 80,
          onChanged: (_) => _labelEditedManually = true,
          decoration: pactaCardInputDecoration(
            context,
            labelText: '连接名称',
            hintText: '例如：MacBook Codex、家里 Antigravity',
            enabled: !_submitting,
          ),
        ),
        const SizedBox(height: PactaSpacing.md),
        Text('授权范围', style: theme.textTheme.labelLarge),
        const SizedBox(height: PactaSpacing.xs),
        SegmentedButton<NationalFocusAiScope>(
          segments: [
            for (final scope in NationalFocusAiScope.values)
              ButtonSegment<NationalFocusAiScope>(
                value: scope,
                label: Text(scope.label),
              ),
          ],
          selected: {_scope},
          onSelectionChanged: _submitting
              ? null
              : (selection) => _selectScope(selection.first),
        ),
        const SizedBox(height: PactaSpacing.xs),
        Text(
          _scope == NationalFocusAiScope.readWrite
              ? '允许 AI 创建/修改卡片、调整强化与树结构并自动备份云端快照；禁止修改点亮状态、连胜与失败记录。'
              : '仅允许读取最近一次上传的云端快照与失败历史，不提供写入工具。',
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: PactaSpacing.md),
        Text('个人记忆权限', style: theme.textTheme.labelLarge),
        const SizedBox(height: PactaSpacing.xs),
        SegmentedButton<GrantMemoryAccess>(
          key: const ValueKey('national-focus-ai-memory-access'),
          segments: [
            for (final access in GrantMemoryAccess.values)
              ButtonSegment<GrantMemoryAccess>(
                value: access,
                label: Text(access.label),
                enabled: access.allowedFor(_scope),
              ),
          ],
          selected: {_memoryAccess},
          onSelectionChanged: _submitting
              ? null
              : (selection) => setState(() => _memoryAccess = selection.first),
        ),
        const SizedBox(height: PactaSpacing.xs),
        Text(
          _memoryAccess == GrantMemoryAccess.none
              ? '该连接看不到也读不到你的个人记忆。'
              : _scope == NationalFocusAiScope.read
              ? '只读主权限最高仅可读记忆；外部客户端可能需要重连后才能看到记忆工具。'
              : '可读并可请求修改个人记忆；每次改动仍需你在对话中确认，且外部客户端可能需要重连后才能看到记忆工具。',
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: PactaSpacing.md),
        Text('有效期', style: theme.textTheme.labelLarge),
        const SizedBox(height: PactaSpacing.xs),
        Wrap(
          spacing: PactaSpacing.sm,
          runSpacing: PactaSpacing.xs,
          children: [
            for (final ttl in NationalFocusAiTtlPreset.values)
              ChoiceChip(
                label: Text(ttl.label),
                selected: !_customTtlSelected && _ttlPreset == ttl,
                onSelected: _submitting
                    ? null
                    : (_) => setState(() {
                        _customTtlSelected = false;
                        _ttlPreset = ttl;
                      }),
              ),
            ChoiceChip(
              key: const ValueKey('national-focus-ai-ttl-custom'),
              label: const Text('自定义'),
              selected: _customTtlSelected,
              onSelected: _submitting
                  ? null
                  : (_) => setState(() => _customTtlSelected = true),
            ),
          ],
        ),
        if (_customTtlSelected) ...[
          const SizedBox(height: PactaSpacing.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: 108,
                child: TextField(
                  key: const ValueKey('national-focus-ai-ttl-custom-value'),
                  controller: _customTtlController,
                  enabled: !_submitting,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: pactaCardInputDecoration(
                    context,
                    labelText: '时长',
                    hintText: '14',
                    enabled: !_submitting,
                  ),
                ),
              ),
              const SizedBox(width: PactaSpacing.sm),
              Expanded(
                child: SegmentedButton<NationalFocusAiCustomTtlUnit>(
                  segments: [
                    for (final unit in NationalFocusAiCustomTtlUnit.values)
                      ButtonSegment<NationalFocusAiCustomTtlUnit>(
                        value: unit,
                        label: Text(unit.label),
                      ),
                  ],
                  selected: {_customTtlUnit},
                  onSelectionChanged: _submitting
                      ? null
                      : (selection) =>
                            setState(() => _customTtlUnit = selection.first),
                ),
              ),
            ],
          ),
        ],
        if (_error != null) ...[
          const SizedBox(height: PactaSpacing.md),
          PactaInlineError(_error!),
        ],
        const SizedBox(height: PactaSpacing.lg),
        FilledButton.icon(
          key: const ValueKey('national-focus-ai-submit-create'),
          onPressed: _submitting ? null : _submit,
          icon: const Icon(Icons.vpn_key_outlined, size: PactaIconSizes.sm),
          label: Text(_submitting ? '生成中…' : '生成连接令牌'),
        ),
      ],
    );
  }

  Widget _buildCredentialResult(
    BuildContext context,
    CreatedNationalFocusAiGrant created,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final endpoint = nationalFocusMcpEndpointUrl(
      widget.mcpUrl,
      created.grant.scope,
    );
    final isUrlTokenGrant = created.grant.allowQueryToken;
    final activePreset = isUrlTokenGrant
        ? NationalFocusAgentPreset.urlToken
        : _preset.allowsQueryToken
        ? NationalFocusAgentPreset.genericHttp
        : _preset;
    final config = buildNationalFocusAgentConfig(
      preset: activePreset,
      endpointUrl: endpoint,
      token: created.token,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '连接已创建',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: PactaFonts.semibold,
          ),
        ),
        const SizedBox(height: PactaSpacing.md),
        if (isUrlTokenGrant)
          const _UrlTokenWarningCallout(
            message: '令牌与连接地址仅展示这一次，且地址内含密钥，请勿分享或截图；如遗失请撤销后重新创建。',
          )
        else
          const PactaInfoCallout(message: '令牌仅展示这一次，关闭后无法再次查看；如遗失请撤销后重新创建。'),
        const SizedBox(height: PactaSpacing.md),
        if (isUrlTokenGrant)
          Text('直连地址（含密钥）', style: theme.textTheme.labelLarge)
        else ...[
          Text('切换客户端配置格式', style: theme.textTheme.labelLarge),
          const SizedBox(height: PactaSpacing.xs),
          Wrap(
            spacing: PactaSpacing.sm,
            runSpacing: PactaSpacing.xs,
            children: [
              for (final preset in NationalFocusAgentPreset.values)
                if (!preset.allowsQueryToken)
                  ChoiceChip(
                    label: Text(preset.label),
                    selected: activePreset == preset,
                    onSelected: (_) => setState(() => _preset = preset),
                  ),
            ],
          ),
        ],
        const SizedBox(height: PactaSpacing.md),
        DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: colors.outlineVariant),
          ),
          child: Padding(
            padding: const EdgeInsets.all(PactaSpacing.md),
            child: SelectableText(
              config,
              key: const ValueKey('national-focus-ai-config-preview'),
              style: theme.textTheme.bodySmall,
            ),
          ),
        ),
        const SizedBox(height: PactaSpacing.md),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                key: const ValueKey('national-focus-ai-copy-token'),
                onPressed: () => _copy(created.token, '已复制连接令牌'),
                icon: const Icon(Icons.key_outlined, size: PactaIconSizes.sm),
                label: const Text('复制令牌'),
              ),
            ),
            const SizedBox(width: PactaSpacing.sm),
            Expanded(
              child: FilledButton.icon(
                key: const ValueKey('national-focus-ai-copy-config'),
                onPressed: () => _copy(
                  config,
                  isUrlTokenGrant ? '已复制连接地址' : '已复制 ${activePreset.label} 配置',
                ),
                icon: const Icon(Icons.copy_outlined, size: PactaIconSizes.sm),
                label: Text(isUrlTokenGrant ? '复制连接地址' : '复制配置'),
              ),
            ),
          ],
        ),
        const SizedBox(height: PactaSpacing.sm),
        TextButton(
          key: const ValueKey('national-focus-ai-sheet-done'),
          onPressed: () => Navigator.of(context).pop(created),
          child: const Text('完成'),
        ),
      ],
    );
  }
}

class _UrlTokenWarningCallout extends StatelessWidget {
  const _UrlTokenWarningCallout({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.tertiaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(PactaSpacing.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.warning_amber_rounded,
              size: PactaIconSizes.sm,
              color: colors.onTertiaryContainer,
            ),
            const SizedBox(width: PactaSpacing.sm),
            Expanded(
              child: Text(
                message,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onTertiaryContainer,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
