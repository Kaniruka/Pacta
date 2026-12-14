import 'package:flutter/material.dart';

import '../tasks/task_models.dart';
import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_motion.dart';
import '../theme/pacta_spacing.dart';
import '../theme/pacta_surfaces.dart';
import '../ui/pacta_error_text.dart';
import '../ui/pacta_form_controls.dart';
import '../ui/pacta_grouped_list.dart';
import '../ui/pacta_modal_sheet.dart';
import 'focus_models.dart';
import 'focus_repository.dart';

String? findTaskTitle(List<Goal> goals, String taskId) {
  for (final goal in goals) {
    for (final task in goal.tasks) {
      if (task.id == taskId) return taskDisplayTitle(task);
    }
  }
  return null;
}

String taskDisplayTitle(Task task) =>
    task.isDeleted ? '${task.title}（已删除）' : task.title;

void showFocusError(BuildContext context, Object error) {
  ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(formatUserError(error))));
}

Future<String?> showTextEditor(
  BuildContext context, {
  required String title,
  required String label,
  required String initial,
  bool required = false,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _TextEditorDialog(
      title: title,
      label: label,
      initial: initial,
      required: required,
    ),
  );
}

class _TextEditorDialog extends StatefulWidget {
  const _TextEditorDialog({
    required this.title,
    required this.label,
    required this.initial,
    this.required = false,
  });

  final String title;
  final String label;
  final String initial;
  final bool required;

  @override
  State<_TextEditorDialog> createState() => _TextEditorDialogState();
}

class _TextEditorDialogState extends State<_TextEditorDialog> {
  late final TextEditingController _text;
  String? _error;

  @override
  void initState() {
    super.initState();
    _text = TextEditingController(text: widget.initial);
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _save() {
    final value = _text.text.trim();
    if (widget.required && value.isEmpty) {
      setState(() => _error = '请填写${widget.label}。');
      return;
    }
    if (value.length > 500) {
      setState(() => _error = '内容不能超过 500 字。');
      return;
    }
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      controller: _text,
      autofocus: true,
      maxLines: 4,
      maxLength: 500,
      decoration: pactaCardInputDecoration(
        context,
        labelText: widget.label,
        errorText: _error,
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('取消'),
      ),
      FilledButton(onPressed: _save, child: const Text('保存')),
    ],
  );
}

Future<String?> showPrecedentRulePicker(
  BuildContext context, {
  required FocusRepository repository,
  required List<PrecedentRule> rules,
  required String confirmLabel,
}) {
  return showPactaModalSheet<String>(
    context: context,
    builder: (sheetContext) => PactaSurfaces.wrapIfMissing(
      sheetContext,
      _PrecedentRulePickerSheet(
        repository: repository,
        rules: rules,
        confirmLabel: confirmLabel,
      ),
    ),
  );
}

class _PrecedentRulePickerSheet extends StatefulWidget {
  const _PrecedentRulePickerSheet({
    required this.repository,
    required this.rules,
    required this.confirmLabel,
  });

  final FocusRepository repository;
  final List<PrecedentRule> rules;
  final String confirmLabel;

  @override
  State<_PrecedentRulePickerSheet> createState() =>
      _PrecedentRulePickerSheetState();
}

class _PrecedentRulePickerSheetState extends State<_PrecedentRulePickerSheet> {
  late List<PrecedentRule> _rules;
  String? _selectedRuleId;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _rules = [...widget.rules];
  }

  Future<void> _createAndUse() async {
    final text = await showTextEditor(
      context,
      title: '新建并使用下必为例',
      label: '下必为例',
      initial: '',
      required: true,
    );
    if (text == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final rule = await widget.repository.createPrecedentRule(text: text);
      if (!mounted) return;
      setState(() {
        _rules = [rule, ..._rules];
        _selectedRuleId = rule.id;
        _error = null;
      });
    } catch (error) {
      if (mounted) {
        setState(() => _error = formatUserError(error));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    return PactaModalSheet(
      title: '选择下必为例',
      subtitle: '选择已有规则，或新建一条并立即使用。',
      footer: Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: _busy ? null : () => Navigator.of(context).maybePop(),
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
              child: const Text('取消'),
            ),
          ),
          const SizedBox(width: PactaSpacing.md),
          Expanded(
            child: FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
              onPressed: _busy || _selectedRuleId == null
                  ? null
                  : () {
                      final selected = _rules.firstWhere(
                        (rule) => rule.id == _selectedRuleId,
                      );
                      Navigator.of(context).pop(selected.text);
                    },
              child: Text(widget.confirmLabel),
            ),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_rules.isEmpty)
            PactaGroupedList(
              children: [
                ListTile(
                  leading: Icon(
                    Icons.rule_outlined,
                    size: PactaIconSizes.md,
                    color: colors.onSurfaceVariant,
                  ),
                  title: const Text('还没有共享规则，请先新建。'),
                ),
              ],
            )
          else
            RadioGroup<String>(
              groupValue: _selectedRuleId,
              onChanged: _busy
                  ? (_) {}
                  : (value) => setState(() => _selectedRuleId = value),
              child: PactaGroupedList(
                children: [
                  for (final rule in _rules)
                    // 选中背景用与全站一致的 180ms 过渡，而不是单选圆点
                    // 独自跳变；整行可点，圆点仍承担单选语义。
                    AnimatedContainer(
                      duration: PactaMotion.selectionDuration,
                      curve: PactaMotion.curve,
                      decoration: BoxDecoration(
                        color: rule.id == _selectedRuleId
                            ? colors.primary.withValues(
                                alpha: dark ? 0.22 : 0.10,
                              )
                            : Colors.transparent,
                      ),
                      // ListTile 的水波纹画在紧贴它的透明 Material 上，
                      // 位于 180ms 动画底色之上；不会因动画背景而不可见。
                      child: Material(
                        type: MaterialType.transparency,
                        child: ListTile(
                          contentPadding: const EdgeInsets.fromLTRB(
                            PactaSpacing.lg,
                            0,
                            PactaSpacing.sm,
                            0,
                          ),
                          title: Text(
                            rule.text,
                            style: theme.textTheme.bodyLarge,
                          ),
                          trailing: Radio<String>(value: rule.id),
                          onTap: _busy
                              ? null
                              : () => setState(() => _selectedRuleId = rule.id),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          if (_error != null) ...[
            const SizedBox(height: PactaSpacing.sm),
            Text(
              _error!,
              style: theme.textTheme.bodyMedium?.copyWith(color: colors.error),
            ),
          ],
          const SizedBox(height: PactaSpacing.md),
          OutlinedButton.icon(
            onPressed: _busy ? null : _createAndUse,
            icon: const Icon(Icons.add, size: PactaIconSizes.sm),
            label: const Text('新建并使用'),
          ),
        ],
      ),
    );
  }
}
