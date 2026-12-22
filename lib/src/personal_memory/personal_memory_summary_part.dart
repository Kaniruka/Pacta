part of 'personal_memory_page.dart';

class _OfflineBadge extends StatelessWidget {
  const _OfflineBadge();

  @override
  Widget build(BuildContext context) => const PactaStatusBadge(
    label: '离线只读',
    icon: Icons.cloud_off_outlined,
    tone: PactaStatusBadgeTone.warning,
  );
}

/// 核心摘要的独立编辑页：字数计数 + 软/硬上限提示，保存失败保留草稿。
class _CoreSummaryEditorPage extends StatefulWidget {
  const _CoreSummaryEditorPage({
    required this.initialText,
    required this.onSave,
    required this.onConflictReload,
  });

  final String initialText;
  final Future<void> Function(String text) onSave;
  final Future<void> Function() onConflictReload;

  @override
  State<_CoreSummaryEditorPage> createState() => _CoreSummaryEditorPageState();
}

class _CoreSummaryEditorPageState extends State<_CoreSummaryEditorPage> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialText,
  );
  bool _saving = false;
  bool _conflict = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final text = _controller.text;
    if (text.trim().length > personalMemoryCoreSummaryHardLimit) {
      setState(
        () => _error = '核心摘要不能超过 $personalMemoryCoreSummaryHardLimit 字。',
      );
      return;
    }
    setState(() {
      _saving = true;
      _conflict = false;
      _error = null;
    });
    try {
      await widget.onSave(text);
      if (!mounted) return;
      Navigator.of(context).pop(text);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _conflict = error is PersonalMemoryConflict;
        _error = _saveErrorText(error);
      });
    }
  }

  /// CAS 冲突的唯一正确恢复路径：拉取最新内容并关闭编辑页，绝不覆盖。
  Future<void> _reloadAfterConflict() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await widget.onConflictReload();
    } catch (_) {
      // 刷新失败时保留页面与错误提示，用户可再次尝试。
    }
    if (!mounted) return;
    setState(() => _saving = false);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final surfaces = PactaSurfaces.of(context);
    final length = _controller.text.trim().length;
    return PactaSurfaces.wrapIfMissing(
      context,
      Scaffold(
        appBar: AppBar(
          leading: const PactaBackButton(),
          title: const Text('编辑核心摘要'),
        ),
        body: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: ListView(
              padding: PactaSpacing.pageInsets(context),
              children: [
                TextField(
                  scrollPadding: PactaSpacing.inputScrollPadding,
                  key: const ValueKey('personal-memory-core-summary-field'),
                  controller: _controller,
                  enabled: !_saving,
                  maxLines: null,
                  minLines: 8,
                  maxLength: personalMemoryCoreSummaryHardLimit,
                  onChanged: (_) => setState(() {}),
                  buildCounter:
                      (
                        context, {
                        required currentLength,
                        required maxLength,
                        required isFocused,
                      }) {
                        final trimmed = _controller.text.trim().length;
                        final color =
                            trimmed > personalMemoryCoreSummaryHardLimit
                            ? colors.error
                            : trimmed > personalMemoryCoreSummaryWarnLimit
                            ? colors.tertiary
                            : trimmed > personalMemoryCoreSummarySoftLimit
                            ? colors.primary
                            : colors.onSurfaceVariant;
                        return Text(
                          '$trimmed / $personalMemoryCoreSummaryHardLimit',
                          key: const ValueKey(
                            'personal-memory-core-summary-count',
                          ),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: color,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        );
                      },
                  decoration: pactaCardInputDecoration(
                    context,
                    hintText: '用简短的长期事实描述你的背景，例如作息、精力节律与必须避开的约束。',
                    alignLabelWithHint: true,
                    enabled: !_saving,
                  ),
                ),
                const SizedBox(height: PactaSpacing.md),
                PactaInfoCallout(
                  message: length > personalMemoryCoreSummaryWarnLimit
                      ? '已超过 $personalMemoryCoreSummaryWarnLimit 字：摘要过长会稀释 AI 的注意力，'
                            '建议压缩为高杠杆的长期事实，其余细节拆成主题条目。'
                      : '建议控制在 $personalMemoryCoreSummarySoftLimit 字以内；'
                            '超过 $personalMemoryCoreSummaryWarnLimit 字会提醒压缩，'
                            '硬上限 $personalMemoryCoreSummaryHardLimit 字。',
                ),
                if (_error != null) ...[
                  const SizedBox(height: PactaSpacing.md),
                  PactaInlineError(_error!),
                  if (_conflict) ...[
                    const SizedBox(height: PactaSpacing.sm),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        key: const ValueKey('personal-memory-reload'),
                        onPressed: _saving ? null : _reloadAfterConflict,
                        icon: const Icon(
                          Icons.refresh,
                          size: PactaIconSizes.sm,
                        ),
                        label: const Text('刷新最新内容'),
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
        bottomNavigationBar: DecoratedBox(
          decoration: BoxDecoration(
            color: surfaces.actionBar,
            border: Border(top: BorderSide(color: surfaces.hairline)),
          ),
          child: SafeArea(
            top: false,
            child: Center(
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Padding(
                  padding: PactaSpacing.pageInsets(
                    context,
                    top: PactaSpacing.md,
                    bottom: PactaSpacing.md,
                  ),
                  child: SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: FilledButton.icon(
                      key: const ValueKey('personal-memory-save'),
                      onPressed: _saving ? null : _save,
                      icon: _saving
                          ? const PactaButtonLoadingIndicator()
                          : const Icon(
                              Icons.save_outlined,
                              size: PactaIconSizes.sm,
                            ),
                      label: _saving
                          ? const SizedBox.shrink()
                          : const Text('保存摘要'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
