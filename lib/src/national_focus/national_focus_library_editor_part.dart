part of 'national_focus_library_page.dart';

class NationalFocusCardEditorPage extends StatefulWidget {
  const NationalFocusCardEditorPage({
    super.key,
    required this.repository,
    this.card,
    this.displayTimeZoneId,
  });

  final NationalFocusRepository repository;
  final NationalFocusCard? card;
  final String? displayTimeZoneId;

  @override
  State<NationalFocusCardEditorPage> createState() =>
      _NationalFocusCardEditorPageState();
}

class _NationalFocusCardEditorPageState
    extends State<NationalFocusCardEditorPage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _action = TextEditingController();
  final _exceptionNotes = TextEditingController();
  String? _iconKey;
  List<NationalFocusStrengtheningLevel> _strengtheningLevels = const [];
  int? _activeStrengtheningLevel;
  late final String _initialName;
  late final String _initialAction;
  late final String _initialExceptionNotes;
  late final String? _initialIconKey;
  late final List<NationalFocusStrengtheningLevel> _initialStrengtheningLevels;
  late final int? _initialActiveStrengtheningLevel;
  bool _dirty = false;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final card = widget.card;
    _initialName = card?.name ?? '';
    _initialAction = card?.action ?? '';
    _initialExceptionNotes = card?.exceptionNotes ?? '';
    _initialIconKey = card?.iconKey;
    _initialStrengtheningLevels = List.unmodifiable(
      card?.strengtheningLevels ?? const <NationalFocusStrengtheningLevel>[],
    );
    _initialActiveStrengtheningLevel = card?.activeStrengtheningLevel;
    _name.text = _initialName;
    _action.text = _initialAction;
    _exceptionNotes.text = _initialExceptionNotes;
    _iconKey = _initialIconKey;
    _strengtheningLevels = [..._initialStrengtheningLevels];
    _activeStrengtheningLevel = _initialActiveStrengtheningLevel;
    _name.addListener(_onFieldChanged);
    _action.addListener(_onFieldChanged);
    _exceptionNotes.addListener(_onFieldChanged);
  }

  @override
  void dispose() {
    _name.removeListener(_onFieldChanged);
    _action.removeListener(_onFieldChanged);
    _exceptionNotes.removeListener(_onFieldChanged);
    _name.dispose();
    _action.dispose();
    _exceptionNotes.dispose();
    super.dispose();
  }

  void _onFieldChanged() {
    final dirty = _hasUnsavedChanges();
    if (dirty == _dirty) return;
    setState(() => _dirty = dirty);
  }

  /// 逐项对照进入页面时的快照：名称、规则、例外、图标、强化档位与当前选中
  /// 档位任一项变化都算未保存。强化草稿按编号与规则逐条比较，增删改都算。
  bool _hasUnsavedChanges() {
    if (_name.text != _initialName ||
        _action.text != _initialAction ||
        _exceptionNotes.text != _initialExceptionNotes ||
        _iconKey != _initialIconKey ||
        _activeStrengtheningLevel != _initialActiveStrengtheningLevel ||
        _strengtheningLevels.length != _initialStrengtheningLevels.length) {
      return true;
    }
    for (var index = 0; index < _strengtheningLevels.length; index++) {
      final current = _strengtheningLevels[index];
      final initial = _initialStrengtheningLevels[index];
      if (current.levelNumber != initial.levelNumber ||
          current.triggerCondition != initial.triggerCondition ||
          current.action != initial.action) {
        return true;
      }
    }
    return false;
  }

  /// 强化草稿页只读这份临时卡片：名称与基础规则取当前输入，不写库。
  NationalFocusCard _strengtheningDraftCard() {
    final card = widget.card;
    final timestamp = DateTime.now().toUtc();
    return NationalFocusCard(
      id: card?.id ?? 'draft',
      name: _name.text.trim().isEmpty ? '未命名国策卡' : _name.text.trim(),
      triggerCondition: '',
      action: _action.text.trim(),
      isInTree: card?.isInTree ?? false,
      state: card?.state ?? NationalFocusCardState.extinguished,
      createdAt: card?.createdAt ?? timestamp,
      updatedAt: card?.updatedAt ?? timestamp,
      strengtheningLevels: _strengtheningLevels,
      activeStrengtheningLevel: _activeStrengtheningLevel,
      iconKey: _iconKey,
    );
  }

  /// 强化等级是卡片草稿的一部分：进入子页调整，改动经回调写回本页状态，
  /// 直到点底部唯一「保存」才随卡片一次事务落盘。
  Future<void> _openStrengtheningDraft() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => NationalFocusStrengtheningPage.draft(
          card: _strengtheningDraftCard(),
          levels: _strengtheningLevels,
          initialActiveLevel: _activeStrengtheningLevel,
          displayTimeZoneId: widget.displayTimeZoneId,
          onDraftChanged: (levels, activeLevel) {
            if (!mounted) return;
            setState(() {
              _strengtheningLevels = List.unmodifiable(levels);
              _activeStrengtheningLevel = activeLevel;
              _dirty = _hasUnsavedChanges();
            });
          },
        ),
      ),
    );
    if (mounted) setState(() => _dirty = _hasUnsavedChanges());
  }

  Future<void> _pickIcon() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final selection = await showNationalFocusIconPicker(
      context,
      selectedKey: _iconKey,
    );
    if (selection == null || !mounted) return;
    setState(() {
      _iconKey = selection == nationalFocusIconResetSelection
          ? null
          : selection;
      _dirty = _hasUnsavedChanges();
    });
  }

  Future<void> _save() async {
    FocusManager.instance.primaryFocus?.unfocus();
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final draft = NationalFocusCardDraft(
        name: _name.text,
        triggerCondition: '',
        action: _action.text,
        scope: null,
        exceptionNotes: _exceptionNotes.text,
        iconKey: _iconKey,
        strengtheningLevels: _strengtheningLevels,
        activeStrengtheningLevel: _activeStrengtheningLevel,
        updateStrengthening: true,
      );
      final existing = widget.card;
      final NationalFocusCard card;
      if (existing == null) {
        card = await widget.repository.createCard(draft);
      } else {
        await widget.repository.updateCard(cardId: existing.id, draft: draft);
        card = await widget.repository.getCard(existing.id);
      }
      if (mounted) Navigator.of(context).pop(card);
    } catch (error) {
      if (mounted) setState(() => _error = formatUserError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _requestExit() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final choice = await showDialog<_UnsavedChangesChoice>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('尚未保存更改'),
        content: const Text('名称、图标、国策规则、例外或强化草稿还有未保存的修改。'),
        actions: [
          TextButton(
            key: const ValueKey('national-focus-editor-discard'),
            onPressed: () =>
                Navigator.of(dialogContext).pop(_UnsavedChangesChoice.discard),
            child: const Text('放弃'),
          ),
          TextButton(
            key: const ValueKey('national-focus-editor-keep-editing'),
            onPressed: () =>
                Navigator.of(dialogContext)
                    .pop(_UnsavedChangesChoice.keepEditing),
            child: const Text('继续编辑'),
          ),
          FilledButton(
            key: const ValueKey('national-focus-editor-save'),
            onPressed: () =>
                Navigator.of(dialogContext).pop(_UnsavedChangesChoice.save),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (choice == _UnsavedChangesChoice.discard) {
      Navigator.of(context).pop();
    } else if (choice == _UnsavedChangesChoice.save) {
      await _save();
    }
  }

  @override
  Widget build(BuildContext context) => PactaSurfaces.wrapIfMissing(
    context,
    PopScope<NationalFocusCard>(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _requestExit();
      },
      child: Builder(builder: _buildForm),
    ),
  );

  Widget _buildForm(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final surfaces = PactaSurfaces.of(context);
    final activeStrengtheningLevel = _activeStrengtheningLevel;
    return Scaffold(
      appBar: AppBar(
        leading: const PactaBackButton(),
        title: Text(widget.card == null ? '新建国策卡' : '编辑国策卡'),
      ),
      body: PactaTapToDismissKeyboard(
        child: Form(
          key: _formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: ListView(
                padding: PactaSpacing.pageInsets(context),
                children: [
                  const PactaSectionHeader(
                    title: '基础内容',
                    padding: EdgeInsets.fromLTRB(4, 0, 4, 8),
                  ),
                  Card(
                    key: const ValueKey('national-focus-editor-base-card'),
                    child: Padding(
                      padding: PactaSpacing.cardInsets,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              NationalFocusCardIconWell(iconKey: _iconKey),
                              const SizedBox(width: PactaSpacing.md),
                              Expanded(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '卡片图标',
                                      style: theme.textTheme.titleSmall,
                                    ),
                                    const SizedBox(height: PactaSpacing.xxs),
                                    Text(
                                      _iconKey == null
                                          ? '未设置（默认灯泡）'
                                          : nationalFocusIconLabel(_iconKey),
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: colors.onSurfaceVariant,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                              TextButton.icon(
                                key: const ValueKey(
                                  'national-focus-editor-icon',
                                ),
                                onPressed: _busy ? null : _pickIcon,
                                icon: const Icon(
                                  Icons.palette_outlined,
                                  size: PactaIconSizes.sm,
                                ),
                                label: const Text('更换图标'),
                              ),
                            ],
                          ),
                          const SizedBox(height: PactaSpacing.lg),
                          if (activeStrengtheningLevel != null) ...[
                            PactaInfoCallout(
                              message:
                                  '当前正使用强化等级 $activeStrengtheningLevel，此处修改的是基础要求。',
                            ),
                            const SizedBox(height: PactaSpacing.lg),
                          ],
                          TextFormField(
                            controller: _name,
                            textInputAction: TextInputAction.next,
                            decoration: pactaCardInputDecoration(
                              context,
                              labelText: '卡片名称',
                            ),
                            validator: (value) =>
                                _requiredFieldError(value, '卡片名称'),
                          ),
                          const SizedBox(height: PactaSpacing.lg),
                          TextFormField(
                            controller: _action,
                            minLines: 3,
                            maxLines: 6,
                            textInputAction: TextInputAction.next,
                            decoration: pactaCardInputDecoration(
                              context,
                              labelText: '国策规则',
                              hintText: '写清在什么情况下做什么，例如：坐到书桌前后，先完成计划中的第一项',
                              alignLabelWithHint: true,
                            ),
                            validator: (value) =>
                                _requiredFieldError(value, '国策规则'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const PactaSectionHeader(title: '进阶设置'),
                  PactaGroupedList(
                    children: [
                      PactaDisclosureSection(
                        leading: Icon(
                          Icons.menu_book_outlined,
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
                        title: const Text('例外与判例'),
                        // 只订阅输入框的值刷新副标题：展开状态与焦点都不受影响。
                        subtitle: ValueListenableBuilder<TextEditingValue>(
                          valueListenable: _exceptionNotes,
                          builder: (context, value, _) => Text(
                            value.text.trim().isNotEmpty
                                ? '已填写（按需展开）'
                                : '可选（按需展开）',
                          ),
                        ),
                        children: [
                          TextFormField(
                            key: const ValueKey(
                              'national-focus-exception-notes',
                            ),
                            controller: _exceptionNotes,
                            minLines: 2,
                            maxLines: 4,
                            textInputAction: TextInputAction.done,
                            decoration: pactaCardInputDecoration(
                              context,
                              hintText: '例如：出差时顺延；当天取消安排记“不适用”',
                              alignLabelWithHint: true,
                            ),
                          ),
                        ],
                      ),
                      _StrengtheningEntry(
                        activeLevel: _activeStrengtheningLevel,
                        levelCount: _strengtheningLevels.length,
                        enabled: !_busy,
                        onManage: _openStrengtheningDraft,
                      ),
                    ],
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: PactaSpacing.lg),
                    PactaInlineError(_error!),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
      // 底部固定操作区：白底 + 1dp 发丝线，与表单共用同一条页边距，保存按钮
      // 与「基础内容」白卡左右缘严格对齐。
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
                    onPressed: _busy ? null : _save,
                    icon: _busy
                        ? const SizedBox.square(
                            dimension: PactaIconSizes.sm,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(
                            Icons.save_outlined,
                            size: PactaIconSizes.sm,
                          ),
                    label: Text(
                      _busy
                          ? '保存中'
                          : widget.card == null
                          ? '保存到卡片库'
                          : '保存',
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

/// 编辑页返回时的三选一：放弃修改、留下继续编辑、校验后保存。
enum _UnsavedChangesChoice { discard, keepEditing, save }

/// The only entrance to strengthening management: the card editor.
///
/// 这里不再包一层 surfaceContainerLow 阴影框：页面底色本身就是浅蓝灰，
/// 再叠一层同族色只会读成"发灰的第二个卡片"。整行改用标准设置行，
/// 强化档位与已设数量各占一个语义位。
