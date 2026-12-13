part of 'national_focus_strengthening_page.dart';

class _StrengtheningLevelEditorPage extends StatefulWidget {
  const _StrengtheningLevelEditorPage({
    required this.baseAction,
    required this.levelNumber,
    this.initialAction,
    this.initialTriggerCondition,
  });

  final String baseAction;
  final int levelNumber;
  final String? initialAction;
  final String? initialTriggerCondition;

  @override
  State<_StrengtheningLevelEditorPage> createState() =>
      _StrengtheningLevelEditorPageState();
}

class _StrengtheningLevelEditorPageState
    extends State<_StrengtheningLevelEditorPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _action;
  late final String? _legacyTriggerCondition;
  late final String _initialAction;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    _legacyTriggerCondition = widget.initialTriggerCondition;
    _initialAction = widget.initialAction ?? '';
    _action = TextEditingController(text: _initialAction);
    _action.addListener(_onTextChanged);
  }

  void _onTextChanged() {
    final dirty = _action.text != _initialAction;
    if (dirty == _dirty) return;
    setState(() => _dirty = dirty);
  }

  @override
  void dispose() {
    _action.removeListener(_onTextChanged);
    _action.dispose();
    super.dispose();
  }

  void _save() {
    FocusManager.instance.primaryFocus?.unfocus();
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(
      NationalFocusStrengtheningLevelDraft(
        // Legacy trigger overrides stay stored; they are no longer a new
        // input field and are passed through unchanged when editing.
        triggerCondition: _legacyTriggerCondition,
        action: _action.text,
      ),
    );
  }

  /// 有未保存输入时系统返回 / 顶栏返回都先确认：强化规则是用户手写的
  /// 判据，不能像普通弹层一样一按就吞掉。
  Future<void> _confirmDiscard() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final discard = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('放弃未保存的修改？'),
        content: Text('强化等级 ${widget.levelNumber} 的修改还没有保存。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('继续编辑'),
          ),
          FilledButton(
            style: pactaDestructiveFilledButtonStyle(dialogContext),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('放弃'),
          ),
        ],
      ),
    );
    if (discard == true && mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) => PactaSurfaces.wrapIfMissing(
    context,
    PopScope<NationalFocusStrengtheningLevelDraft>(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _confirmDiscard();
      },
      child: Builder(builder: _buildPage),
    ),
  );

  Widget _buildPage(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isEditing = widget.initialAction != null;
    final title =
        (isEditing ? '编辑强化等级 ' : '新建强化等级 ') + widget.levelNumber.toString();
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: PactaSpacing.md),
            child: FilledButton.tonal(
              onPressed: _save,
              child: const Text('保存'),
            ),
          ),
        ],
      ),
      body: PactaTapToDismissKeyboard(
        child: Form(
          key: _formKey,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 800),
              child: ListView(
                padding: PactaSpacing.pageInsets(context),
                children: [
                  const PactaSectionHeader(
                    title: '强化规则',
                    padding: EdgeInsets.fromLTRB(4, 0, 4, 8),
                  ),
                  Card(
                    child: Padding(
                      padding: PactaSpacing.cardInsets,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextFormField(
                            key: const ValueKey('strengthened-rule'),
                            controller: _action,
                            minLines: 3,
                            maxLines: 6,
                            textCapitalization: TextCapitalization.sentences,
                            decoration: pactaCardInputDecoration(
                              context,
                              labelText: '强化后的国策规则',
                              helperText: '留空则沿用基础要求',
                              alignLabelWithHint: true,
                            ),
                          ),
                          FormField<bool>(
                            validator: (_) =>
                                _action.text.trim().isEmpty &&
                                    (_legacyTriggerCondition ?? '')
                                        .trim()
                                        .isEmpty
                                ? '填写强化后的国策规则。'
                                : null,
                            builder: (state) => state.hasError
                                ? Padding(
                                    padding: const EdgeInsets.only(
                                      top: PactaSpacing.md,
                                    ),
                                    child: Text(
                                      state.errorText!,
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(color: colors.error),
                                    ),
                                  )
                                : const SizedBox.shrink(),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: PactaSpacing.lg),
                  // 对照参考是只读材料：默认折叠，需要核对时展开同一张白卡。
                  const PactaSectionHeader(
                    title: '参考对照',
                    padding: EdgeInsets.fromLTRB(4, 0, 4, 8),
                  ),
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: PactaDisclosureSection(
                      leading: Icon(
                        Icons.article_outlined,
                        size: PactaIconSizes.md,
                        color: colors.onSurfaceVariant,
                      ),
                      tilePadding: const EdgeInsets.symmetric(
                        horizontal: PactaSpacing.lg,
                        vertical: PactaSpacing.xs,
                      ),
                      childrenPadding: const EdgeInsets.fromLTRB(
                        PactaSpacing.lg,
                        0,
                        PactaSpacing.lg,
                        PactaSpacing.lg,
                      ),
                      title: const Text('对照基础规则'),
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            widget.baseAction.trim().isEmpty
                                ? '未设置'
                                : widget.baseAction,
                            style: theme.textTheme.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
