import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../tasks/task_models.dart';
import '../ui/pacta_date_format.dart';
import '../ui/pacta_form_controls.dart';
import '../ui/pacta_keyboard_dismissal.dart';
import '../ui/pacta_time_picker.dart';

/// 目标与任务的新建/编辑弹窗。
///
/// 任务的分类在创建后双向锁定：编辑弹窗只读展示当前分类，仓储层另行拒绝
/// 任何分类变更；目标的新任务默认分类始终可改。
Future<GoalDraft?> showGoalDialog(BuildContext context, {Goal? initial}) =>
    showDialog<GoalDraft>(
      context: context,
      builder: (_) => _GoalDialog(initial: initial),
    );

Future<TaskDraft?> showTaskDialog(
  BuildContext context, {
  Goal? goal,
  Task? task,
}) => showDialog<TaskDraft>(
  context: context,
  builder: (_) => _TaskDialog(goal: goal, initial: task),
);

final _descriptionInputFormatters = <TextInputFormatter>[
  FilteringTextInputFormatter.deny(
    RegExp(r'\r\n|[\r\n\u000b\u000c\u0085  ]'),
    replacementString: ' ',
  ),
];

class DescriptionField extends StatelessWidget {
  const DescriptionField({super.key, required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    keyboardType: TextInputType.multiline,
    minLines: 2,
    maxLines: 4,
    maxLength: taskDescriptionMaxGraphemes,
    maxLengthEnforcement: MaxLengthEnforcement.enforced,
    inputFormatters: _descriptionInputFormatters,
    decoration: pactaCardInputDecoration(
      context,
      labelText: '描述（可选）',
      helperText: '单段，最多 200 个字符',
      helperMaxLines: 2,
      alignLabelWithHint: true,
    ),
  );
}

/// 分类选择器：新建任务时可改，编辑既有任务时只读。
///
/// 只读时不附带任何规则解释：锁定本身足够清楚，说明文字只会制造噪音。
class _ClassificationDropdown extends StatelessWidget {
  const _ClassificationDropdown({
    required this.value,
    required this.label,
    this.onChanged,
  });

  final TaskClassification value;
  final String label;
  final ValueChanged<TaskClassification>? onChanged;

  @override
  Widget build(BuildContext context) =>
      DropdownButtonFormField<TaskClassification>(
        initialValue: value,
        decoration: pactaCardInputDecoration(context, labelText: label),
        // 下拉层是模态的：先清掉输入框焦点，菜单收起后键盘不会弹回。
        onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
        items: [
          for (final classification in TaskClassification.values)
            DropdownMenuItem(
              value: classification,
              child: Text(classification.label),
            ),
        ],
        onChanged: onChanged == null
            ? null
            : (selection) {
                if (selection != null) onChanged!(selection);
              },
      );
}

class _GoalDialog extends StatefulWidget {
  const _GoalDialog({this.initial});

  final Goal? initial;

  @override
  State<_GoalDialog> createState() => _GoalDialogState();
}

class _GoalDialogState extends State<_GoalDialog> {
  late final TextEditingController _title;
  late final TextEditingController _description;
  late TaskClassification _classification;

  @override
  void initState() {
    super.initState();
    _title = TextEditingController(text: widget.initial?.title);
    _description = TextEditingController(text: widget.initial?.description);
    _classification =
        widget.initial?.classification ?? TaskClassification.regular;
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.initial == null ? '新建目标' : '编辑目标'),
    content: PactaTapToDismissKeyboard(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _title,
              decoration: pactaCardInputDecoration(context, labelText: '目标名称'),
            ),
            const SizedBox(height: 12),
            DescriptionField(controller: _description),
            const SizedBox(height: 12),
            _ClassificationDropdown(
              value: _classification,
              label: '新任务默认分类',
              onChanged: (value) => setState(() => _classification = value),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('取消'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(
          context,
          GoalDraft(
            title: _title.text,
            description: _description.text,
            classification: _classification,
          ),
        ),
        child: const Text('保存'),
      ),
    ],
  );
}

class _TaskDialog extends StatefulWidget {
  const _TaskDialog({this.goal, this.initial});

  final Goal? goal;
  final Task? initial;

  @override
  State<_TaskDialog> createState() => _TaskDialogState();
}

class _TaskDialogState extends State<_TaskDialog> {
  late final TextEditingController _title;
  late final TextEditingController _description;
  late final TextEditingController _estimatedValue;
  late TaskClassification _classification;
  _EstimateUnit _estimateUnit = _EstimateUnit.minutes;
  String? _estimateError;
  DateTime? _deadline;

  @override
  void initState() {
    super.initState();
    _title = TextEditingController(text: widget.initial?.title);
    _description = TextEditingController(text: widget.initial?.description);
    _estimatedValue = TextEditingController(
      text: widget.initial?.estimatedMinutes?.toString(),
    );
    _classification =
        widget.initial?.classification ??
        widget.goal?.classification ??
        TaskClassification.regular;
    _deadline = widget.initial?.deadline?.toLocal();
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _estimatedValue.dispose();
    super.dispose();
  }

  Future<void> _pickDeadline() async {
    // 选择器是模态的：先清掉输入框焦点，返回后键盘不会自动弹回。
    FocusManager.instance.primaryFocus?.unfocus();
    final initialDate = _deadline ?? DateTime.now();
    final date = await showDatePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      initialDate: initialDate,
    );
    if (!mounted || date == null) return;
    final time = await showPactaTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_deadline ?? DateTime.now()),
      title: '截止时间',
    );
    if (!mounted || time == null) return;
    setState(
      () => _deadline = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      ),
    );
  }

  /// 仅防 int 存储溢出（2^53-1，double 可精确表示的最大整数）。
  static const _maxStoredMinutes = 9007199254740991;

  /// 浮点误差级容差：只用于消掉 1/60*60 这类噪声，不改变用户输入。
  static const _minuteEpsilon = 1e-7;

  /// 原始输入折算成的分钟数；空串、非法输入或非有限值返回 null。
  double? _estimatedMinutesValue() {
    final text = _estimatedValue.text.trim();
    if (text.isEmpty) return null;
    final value = double.tryParse(text);
    if (value == null || !value.isFinite || value <= 0) return null;
    final minutes = value * _estimateUnit.minutesPerUnit;
    if (!minutes.isFinite || minutes <= 0) return null;
    return minutes;
  }

  void _switchEstimateUnit(_EstimateUnit unit) {
    if (unit == _estimateUnit) return;
    final minutes = _estimatedMinutesValue();
    setState(() {
      if (minutes != null) {
        final converted = minutes / unit.minutesPerUnit;
        // 只抹掉浮点噪声（如 1/60*60 = 0.9999999999999999），不截断精度。
        final rounded = converted.roundToDouble();
        final shown = (converted - rounded).abs() <= _minuteEpsilon
            ? rounded
            : converted;
        final text = shown.toString();
        _estimatedValue.text = text.endsWith('.0')
            ? text.substring(0, text.length - 2)
            : text;
      }
      _estimateUnit = unit;
      _estimateError = null;
    });
  }

  /// 空输入表示不设置；统一折算成分钟保存，内部字段仍是分钟。
  int? _parseEstimatedMinutes() {
    final minutes = _estimatedMinutesValue();
    if (minutes == null) return null;
    final rounded = minutes.round();
    if (rounded < 1 || (minutes - rounded).abs() > _minuteEpsilon) return null;
    return rounded;
  }

  bool _validateEstimatedValue() {
    final text = _estimatedValue.text.trim();
    if (text.isEmpty) {
      setState(() => _estimateError = null);
      return true;
    }
    final minutes = _estimatedMinutesValue();
    if (minutes == null) {
      setState(() => _estimateError = '请输入大于 0 的数字，留空表示不设置');
      return false;
    }
    if (minutes > _maxStoredMinutes) {
      setState(() => _estimateError = '数值超出可存储范围，请使用更小的值');
      return false;
    }
    final rounded = minutes.round();
    if (rounded < 1) {
      setState(() => _estimateError = '按分钟至少 1 分钟');
      return false;
    }
    if ((minutes - rounded).abs() > _minuteEpsilon) {
      setState(() => _estimateError = '按分钟需为整数，例如 1.5 小时');
      return false;
    }
    setState(() => _estimateError = null);
    return true;
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.initial == null ? '新建任务' : '编辑任务'),
    content: PactaTapToDismissKeyboard(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _title,
              decoration: pactaCardInputDecoration(context, labelText: '任务名称'),
            ),
            const SizedBox(height: 12),
            DescriptionField(controller: _description),
            const SizedBox(height: 12),
            // 创建时可选分类；创建后分类双向锁定，编辑只读展示。
            _ClassificationDropdown(
              value: _classification,
              label: '适用专注链',
              onChanged: widget.initial == null
                  ? (value) => setState(() => _classification = value)
                  : null,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _estimatedValue,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: pactaCardInputDecoration(
                context,
                labelText: '预计时长（可选）',
                errorText: _estimateError,
                errorMaxLines: 2,
              ),
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: SizedBox(
                width: 132,
                child: DropdownButtonFormField<String>(
                  initialValue: _estimateUnit.name,
                  isExpanded: true,
                  decoration: pactaCardInputDecoration(
                    context,
                    labelText: '单位',
                  ),
                  // 下拉层是模态的：先清掉输入框焦点，菜单收起后键盘不会弹回。
                  onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
                  items: [
                    for (final unit in _EstimateUnit.values)
                      DropdownMenuItem(
                        value: unit.name,
                        child: Text(unit.label),
                      ),
                  ],
                  onChanged: (value) {
                    if (value == null) return;
                    _switchEstimateUnit(
                      _EstimateUnit.values.firstWhere(
                        (unit) => unit.name == value,
                      ),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    _deadline == null
                        ? '未设置截止时间'
                        : '截止 ${formatPactaDateTime(_deadline!)}',
                  ),
                ),
                IconButton(
                  tooltip: '设置截止时间',
                  onPressed: _pickDeadline,
                  icon: const Icon(Icons.event_outlined),
                ),
                if (_deadline != null)
                  IconButton(
                    tooltip: '清除截止时间',
                    onPressed: () => setState(() => _deadline = null),
                    icon: const Icon(Icons.clear),
                  ),
              ],
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('取消'),
      ),
      FilledButton(
        onPressed: () {
          if (!_validateEstimatedValue()) return;
          Navigator.pop(
            context,
            TaskDraft(
              title: _title.text,
              description: _description.text,
              classification: _classification,
              estimatedMinutes: _parseEstimatedMinutes(),
              deadline: _deadline,
            ),
          );
        },
        child: const Text('保存'),
      ),
    ],
  );
}

enum _EstimateUnit {
  minutes('分钟', 1),
  hours('小时', 60);

  const _EstimateUnit(this.label, this.minutesPerUnit);

  final String label;
  final int minutesPerUnit;
}
