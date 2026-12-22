part of 'personal_memory_page.dart';

String _saveErrorText(Object error) {
  if (error is PersonalMemoryConflict) {
    return '内容已在别处更新，请刷新后重试。';
  }
  if (error is PersonalMemoryOfflineError) {
    return '当前处于离线状态，联网后才能保存；你的编辑内容仍保留在表单里。';
  }
  if (error is PersonalMemoryServerError) {
    return '个人记忆服务暂时不可用，保存未完成，请稍后重试；你的编辑内容仍保留在表单里。';
  }
  if (error is PersonalMemoryAccessError) {
    final text = personalMemoryAccessErrorText(error);
    if (text != null) return text;
  }
  return formatUserError(error, fallback: '保存未完成，请检查网络后重试。');
}

String _deleteErrorText(Object error) {
  if (error is PersonalMemoryConflict) {
    return '内容已在别处更新，请刷新后重试。';
  }
  if (error is PersonalMemoryOfflineError) {
    return '当前处于离线状态，删除条目需要联网；你的内容没有任何变化。';
  }
  if (error is PersonalMemoryServerError) {
    return '个人记忆服务暂时不可用，删除未完成，请稍后重试；你的内容没有任何变化。';
  }
  if (error is PersonalMemoryAccessError) {
    final text = personalMemoryAccessErrorText(error);
    if (text != null) return text;
  }
  return formatUserError(error, fallback: '删除未完成，请检查网络后重试。');
}

/// 主题条目的新建 / 编辑页：标题、`kind` 选择、阅读触发场景与正文。
class _EntryEditorPage extends StatefulWidget {
  const _EntryEditorPage({
    required this.onSave,
    required this.onConflictReload,
    this.initialEntry,
    this.onDelete,
  });

  final PersonalMemoryEntry? initialEntry;

  /// 成功时返回 null 表示已由调用方处理；抛错表示保存失败。
  final Future<void> Function(PersonalMemoryEntry draft) onSave;

  /// 删除整批保存由调用方完成；抛错表示删除失败。
  final Future<bool> Function()? onDelete;

  /// CAS 冲突后刷新主页面内容。
  final Future<void> Function() onConflictReload;

  @override
  State<_EntryEditorPage> createState() => _EntryEditorPageState();
}

class _EntryEditorPageState extends State<_EntryEditorPage> {
  late final _titleController = TextEditingController(
    text: widget.initialEntry?.title ?? '',
  );
  late final _whenController = TextEditingController(
    text: widget.initialEntry?.whenToRead ?? '',
  );
  late final _contentController = TextEditingController(
    text: widget.initialEntry?.content ?? '',
  );
  late PersonalMemoryKind _kind =
      widget.initialEntry?.kind ?? PersonalMemoryKind.pattern;
  bool _saving = false;
  bool _deleting = false;
  bool _conflict = false;
  String? _error;

  bool get _busy => _saving || _deleting;

  @override
  void dispose() {
    _titleController.dispose();
    _whenController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  PersonalMemoryEntry get _draft => PersonalMemoryEntry(
    id: widget.initialEntry?.id,
    title: _titleController.text.trim(),
    kind: _kind,
    whenToRead: _whenController.text.trim(),
    content: _contentController.text.trim(),
  );

  Future<void> _save() async {
    final draft = _draft;
    final validation = draft.validate();
    if (validation != null) {
      setState(() => _error = validation);
      return;
    }
    setState(() {
      _saving = true;
      _conflict = false;
      _error = null;
    });
    try {
      await widget.onSave(draft);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _conflict = error is PersonalMemoryConflict;
        _error = _saveErrorText(error);
      });
    }
  }

  Future<void> _reloadAfterConflict() async {
    if (_busy) return;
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

  Future<void> _delete() async {
    final entry = widget.initialEntry;
    final onDelete = widget.onDelete;
    if (entry == null || entry.id == null || onDelete == null || _busy) {
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('删除「${entry.title}」？'),
        content: const Text('删除后该主题条目会从个人记忆移除；最近 15 版历史里仍可找回。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            style: pactaDestructiveFilledButtonStyle(dialogContext),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('确认删除'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _deleting = true;
      _conflict = false;
      _error = null;
    });
    try {
      final deleted = await onDelete();
      if (!mounted) return;
      if (deleted) {
        Navigator.of(context).pop(true);
        return;
      }
      setState(() => _deleting = false);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _deleting = false;
        _conflict = error is PersonalMemoryConflict;
        _error = _deleteErrorText(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final surfaces = PactaSurfaces.of(context);
    final editing = widget.initialEntry != null;
    return PactaSurfaces.wrapIfMissing(
      context,
      Scaffold(
        appBar: AppBar(
          leading: const PactaBackButton(),
          title: Text(editing ? '编辑记忆条目' : '新建记忆条目'),
          actionsPadding: PactaSpacing.appBarActionsPadding(context),
          actions: [
            if (editing && widget.onDelete != null)
              IconButton(
                key: const ValueKey('personal-memory-entry-delete'),
                onPressed: _busy ? null : _delete,
                tooltip: '删除此条目',
                icon: Icon(
                  Icons.delete_outline,
                  size: PactaIconSizes.md,
                  color: colors.error,
                ),
              ),
          ],
        ),
        body: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: ListView(
              key: const ValueKey('personal-memory-entry-editor'),
              padding: PactaSpacing.pageInsets(context),
              children: [
                TextField(
                  scrollPadding: PactaSpacing.inputScrollPadding,
                  key: const ValueKey('personal-memory-entry-title'),
                  controller: _titleController,
                  enabled: !_busy,
                  maxLength: personalMemoryEntryTitleMaxLength,
                  decoration: pactaCardInputDecoration(
                    context,
                    labelText: '标题',
                    hintText: '例如：低能量日',
                    enabled: !_busy,
                  ),
                ),
                const SizedBox(height: PactaSpacing.md),
                Text('类型', style: theme.textTheme.labelLarge),
                const SizedBox(height: PactaSpacing.xs),
                SegmentedButton<PersonalMemoryKind>(
                  showSelectedIcon: false,
                  segments: [
                    for (final kind in PersonalMemoryKind.values)
                      ButtonSegment<PersonalMemoryKind>(
                        value: kind,
                        label: Text(kind.label),
                      ),
                  ],
                  selected: {_kind},
                  onSelectionChanged: _busy
                      ? null
                      : (selection) => setState(() => _kind = selection.first),
                ),
                const SizedBox(height: PactaSpacing.md),
                TextField(
                  scrollPadding: PactaSpacing.inputScrollPadding,
                  key: const ValueKey('personal-memory-entry-when'),
                  controller: _whenController,
                  enabled: !_busy,
                  maxLength: personalMemoryWhenToReadMaxLength,
                  decoration: pactaCardInputDecoration(
                    context,
                    labelText: '何时读取',
                    hintText: '例如：为低谷日排计划时',
                    enabled: !_busy,
                  ),
                ),
                const SizedBox(height: PactaSpacing.md),
                TextField(
                  scrollPadding: PactaSpacing.inputScrollPadding,
                  key: const ValueKey('personal-memory-entry-content'),
                  controller: _contentController,
                  enabled: !_busy,
                  maxLines: null,
                  minLines: 6,
                  maxLength: personalMemoryEntryContentMaxLength,
                  decoration: pactaCardInputDecoration(
                    context,
                    labelText: '正文',
                    hintText: '写清这一条对 AI 的具体约束或可操作事实。',
                    alignLabelWithHint: true,
                    enabled: !_busy,
                  ),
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
                        onPressed: _busy ? null : _reloadAfterConflict,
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
                      key: const ValueKey('personal-memory-entry-save'),
                      onPressed: _busy ? null : _save,
                      icon: _busy
                          ? const PactaButtonLoadingIndicator()
                          : const Icon(
                              Icons.save_outlined,
                              size: PactaIconSizes.sm,
                            ),
                      label: _busy
                          ? const SizedBox.shrink()
                          : const Text('保存条目'),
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
