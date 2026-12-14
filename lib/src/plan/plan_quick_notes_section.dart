import 'package:flutter/material.dart';

import '../quick_notes/quick_note_repository.dart';
import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../ui/pacta_error_text.dart';
import '../ui/pacta_form_controls.dart';

/// 日历所选日的随手记区（R2）。
///
/// 收起时只有一行占位胶囊；点开后在原地展开输入框、三枚可选的轻标签
/// （情绪/事件/灵感）与“记下”。已有记录按创建时间列出，可编辑或删除。
/// 日期键由调用方按账号显示时区算好传入；这里不读取任何时钟或设备时区。
class PlanQuickNoteSection extends StatefulWidget {
  const PlanQuickNoteSection({
    super.key,
    required this.repository,
    required this.dateKey,
    required this.notes,
    required this.onChanged,
    this.loading = false,
    this.error,
    this.onRetry,
  });

  final QuickNoteRepository repository;

  /// 所选日的账号时区公民日，`YYYY-MM-DD`。
  final String dateKey;
  final List<QuickNote> notes;

  /// 保存、编辑或删除后的重新读取；由日历月订阅负责刷新。
  final Future<void> Function() onChanged;
  final bool loading;
  final Object? error;
  final VoidCallback? onRetry;

  @override
  State<PlanQuickNoteSection> createState() => _PlanQuickNoteSectionState();
}

class _PlanQuickNoteSectionState extends State<PlanQuickNoteSection> {
  final TextEditingController _textController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  bool _expanded = false;
  bool _busy = false;
  QuickNoteTag? _tag;

  /// 正在编辑的记录；为空表示新建。
  String? _editingId;

  @override
  void didUpdateWidget(covariant PlanQuickNoteSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 换了一天就收起并清空草稿：上一天的半句话不能落到新的一天。
    if (oldWidget.dateKey != widget.dateKey) _resetEditor();
  }

  @override
  void dispose() {
    _textController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _resetEditor() {
    _expanded = false;
    _editingId = null;
    _tag = null;
    _textController.clear();
  }

  void _startCreate() {
    setState(() {
      _editingId = null;
      _tag = null;
      _textController.clear();
      _expanded = true;
    });
  }

  void _startEdit(QuickNote note) {
    setState(() {
      _editingId = note.id;
      _tag = note.tag;
      _textController.text = note.text;
      _expanded = true;
    });
  }

  void _collapse() {
    if (_busy) return;
    setState(_resetEditor);
    _focusNode.unfocus();
  }

  Future<void> _save() async {
    if (_busy) return;
    final text = _textController.text.trim();
    if (text.isEmpty) {
      _showMessage('先写一句，再记下。');
      return;
    }
    setState(() => _busy = true);
    try {
      final editingId = _editingId;
      if (editingId == null) {
        await widget.repository.create(
          dateKey: widget.dateKey,
          text: text,
          tag: _tag,
        );
      } else {
        await widget.repository.update(editingId, text: text, tag: _tag);
      }
      await widget.onChanged();
      if (!mounted) return;
      setState(_resetEditor);
      _focusNode.unfocus();
      _showMessage(editingId == null ? '已记下。' : '已更新。');
    } catch (error) {
      if (mounted) {
        _showMessage(formatUserError(error, fallback: '这一句没有保存成功。'));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(QuickNote note) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.repository.delete(note.id);
      await widget.onChanged();
      if (!mounted) return;
      if (_editingId == note.id) setState(_resetEditor);
      _showMessage('已删除。');
    } catch (error) {
      if (mounted) {
        _showMessage(formatUserError(error, fallback: '这一句没有删除成功。'));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      key: const ValueKey('plan-quick-notes'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: PactaSpacing.md),
        if (widget.error != null)
          _ErrorRow(onRetry: widget.onRetry)
        else if (widget.loading && widget.notes.isEmpty)
          Text(
            '正在读取这一天的随手记…',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          )
        else ...[
          for (final note in widget.notes)
            Padding(
              padding: const EdgeInsets.only(bottom: PactaSpacing.sm),
              child: _NoteRow(
                note: note,
                busy: _busy,
                onEdit: () => _startEdit(note),
                onDelete: () => _delete(note),
              ),
            ),
          if (_expanded)
            _buildEditor(context)
          else
            _buildCollapsedPill(context),
        ],
      ],
    );
  }

  Widget _buildCollapsedPill(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final radius = BorderRadius.circular(PactaSpacing.menuItemRadius);
    return Material(
      color: scheme.surfaceContainerLow,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: const ValueKey('plan-quick-note-pill'),
        onTap: _startCreate,
        borderRadius: radius,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: PactaSpacing.md,
            vertical: PactaSpacing.md,
          ),
          child: Row(
            children: [
              Icon(
                Icons.edit_outlined,
                size: PactaIconSizes.compact,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(width: PactaSpacing.sm),
              Expanded(
                child: Text(
                  '记一句此刻的想法、情绪或小事…',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(width: PactaSpacing.sm),
              Text(
                '记一句',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: scheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEditor(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      key: const ValueKey('plan-quick-note-editor'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextField(
                key: const ValueKey('plan-quick-note-field'),
                controller: _textController,
                focusNode: _focusNode,
                autofocus: true,
                minLines: 1,
                maxLines: 3,
                maxLength: LocalQuickNoteRepository.textMaxGraphemes,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _save(),
                onChanged: (_) => setState(() {}),
                decoration: pactaCardInputDecoration(
                  context,
                  isDense: true,
                  hintText: '输入一句话…',
                  counterText: '',
                ),
              ),
            ),
            const SizedBox(width: PactaSpacing.sm),
            FilledButton(
              key: const ValueKey('plan-quick-note-save'),
              onPressed: _busy || _textController.text.trim().isEmpty
                  ? null
                  : _save,
              child: Text(_editingId == null ? '记下' : '保存'),
            ),
          ],
        ),
        const SizedBox(height: PactaSpacing.sm),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: PactaSpacing.sm,
          runSpacing: PactaSpacing.xs,
          children: [
            Wrap(
              spacing: PactaSpacing.xs,
              runSpacing: PactaSpacing.xs,
              children: [
                for (final tag in QuickNoteTag.values)
                  ChoiceChip(
                    key: ValueKey('plan-quick-note-tag-${tag.storageValue}'),
                    label: Text(tag.label),
                    selected: _tag == tag,
                    onSelected: (selected) => setState(() {
                      _tag = selected ? tag : null;
                    }),
                  ),
              ],
            ),
            TextButton(
              key: const ValueKey('plan-quick-note-collapse'),
              onPressed: _busy ? null : _collapse,
              style: TextButton.styleFrom(
                foregroundColor: scheme.onSurfaceVariant,
              ),
              child: const Text('收起'),
            ),
          ],
        ),
      ],
    );
  }
}

class _NoteRow extends StatelessWidget {
  const _NoteRow({
    required this.note,
    required this.busy,
    required this.onEdit,
    required this.onDelete,
  });

  final QuickNote note;
  final bool busy;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      key: ValueKey('plan-quick-note-item-${note.id}'),
      padding: const EdgeInsets.fromLTRB(
        PactaSpacing.md,
        PactaSpacing.xs,
        PactaSpacing.xs,
        PactaSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(PactaSpacing.menuItemRadius),
      ),
      child: Row(
        children: [
          Expanded(
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: PactaSpacing.sm,
              runSpacing: PactaSpacing.xxs,
              children: [
                Text(note.text, style: theme.textTheme.bodyMedium),
                if (note.tag case final tag?)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: PactaSpacing.sm,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer,
                      borderRadius: BorderRadius.circular(
                        PactaSpacing.pillRadius,
                      ),
                    ),
                    child: Text(
                      tag.label,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onPrimaryContainer,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          IconButton(
            key: ValueKey('plan-quick-note-edit-${note.id}'),
            tooltip: '编辑',
            visualDensity: VisualDensity.compact,
            onPressed: busy ? null : onEdit,
            icon: const Icon(Icons.edit_outlined, size: PactaIconSizes.sm),
          ),
          IconButton(
            key: ValueKey('plan-quick-note-delete-${note.id}'),
            tooltip: '删除',
            visualDensity: VisualDensity.compact,
            onPressed: busy ? null : onDelete,
            icon: const Icon(Icons.delete_outline, size: PactaIconSizes.sm),
          ),
        ],
      ),
    );
  }
}

class _ErrorRow extends StatelessWidget {
  const _ErrorRow({this.onRetry});

  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(Icons.error_outline, size: PactaIconSizes.sm, color: scheme.error),
        const SizedBox(width: PactaSpacing.sm),
        const Expanded(child: Text('暂时不能读取这一天的随手记。')),
        if (onRetry case final retry?)
          OutlinedButton(onPressed: retry, child: const Text('重试')),
      ],
    );
  }
}
