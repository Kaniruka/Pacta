import 'package:flutter/material.dart';

import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../theme/pacta_surfaces.dart';

/// 宽屏底部抽屉的居中限宽：时间选择器与安排编辑器共用同一档。
const double pactaSheetMaxWidth = 480;

/// 达到该逻辑宽度后，底部抽屉改为居中限宽；窄屏保持整屏宽。
const double pactaSheetWideBreakpoint = 600;

/// 宽屏居中限宽、窄屏整屏宽的抽屉约束。
BoxConstraints? pactaSheetConstraints(BuildContext context) {
  if (MediaQuery.sizeOf(context).width < pactaSheetWideBreakpoint) {
    return null;
  }
  return const BoxConstraints(maxWidth: pactaSheetMaxWidth);
}

/// 24 小时制 HH:mm 文本。
///
/// 时间选择器与安排编辑器共用这一份格式：界面不再随系统 12/24 小时偏好
/// 摆动，滚轮、键盘输入与按钮标签看到的永远是同一个数。
String pactaClockLabel(TimeOfDay time) {
  final hour = time.hour.toString().padLeft(2, '0');
  final minute = time.minute.toString().padLeft(2, '0');
  return '$hour:$minute';
}

/// 选择一天中的时刻。
///
/// A4：24 小时双列滚轮（时 00..23、分 00..59，点击行即可选中，也可拖拽滚动，
/// 数字等宽）＋校验型 `HH:mm` 键盘输入。窄屏用整屏宽的底部抽屉；宽屏
/// （≥ [pactaSheetWideBreakpoint]）居中限宽到 [pactaSheetMaxWidth]。
/// 不再使用 Material 的双环时钟表盘：外层 9 与内层 21 会与指针叠在一起。
Future<TimeOfDay?> showPactaTimePicker({
  required BuildContext context,
  required TimeOfDay initialTime,
  String? title,
}) {
  return showModalBottomSheet<TimeOfDay>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    constraints: pactaSheetConstraints(context),
    builder: (_) =>
        _PactaTimePickerSheet(initialTime: initialTime, title: title ?? '选择时间'),
  );
}

class _PactaTimePickerSheet extends StatefulWidget {
  const _PactaTimePickerSheet({required this.initialTime, required this.title});

  final TimeOfDay initialTime;
  final String title;

  @override
  State<_PactaTimePickerSheet> createState() => _PactaTimePickerSheetState();
}

class _PactaTimePickerSheetState extends State<_PactaTimePickerSheet> {
  /// 滚轮单行高度：五行可见，中间一行就是选中值。
  static const double _itemExtent = 44;

  static const double _wheelHeight = _itemExtent * 5;

  static const double _wheelWidth = 96;

  static const Duration _scrollDuration = Duration(milliseconds: 180);

  static final RegExp _clockPattern = RegExp(r'^(\d{1,2}):(\d{2})$');

  late int _hour = widget.initialTime.hour;
  late int _minute = widget.initialTime.minute;
  late final TextEditingController _keyboardController = TextEditingController(
    text: pactaClockLabel(widget.initialTime),
  );
  late FixedExtentScrollController _hourController =
      FixedExtentScrollController(initialItem: _hour);
  late FixedExtentScrollController _minuteController =
      FixedExtentScrollController(initialItem: _minute);
  bool _keyboardMode = false;
  String? _keyboardError;

  @override
  void dispose() {
    _keyboardController.dispose();
    _hourController.dispose();
    _minuteController.dispose();
    super.dispose();
  }

  TimeOfDay get _value => TimeOfDay(hour: _hour, minute: _minute);

  /// 解析 `HH:mm`（也接受 `H:mm`），格式不符或越界返回 null。
  TimeOfDay? _parseClock(String raw) {
    final match = _clockPattern.firstMatch(raw.trim());
    if (match == null) return null;
    final hour = int.parse(match.group(1)!);
    final minute = int.parse(match.group(2)!);
    if (hour > 23 || minute > 59) return null;
    return TimeOfDay(hour: hour, minute: minute);
  }

  void _confirm() {
    if (_keyboardMode) {
      final parsed = _parseClock(_keyboardController.text);
      if (parsed == null) {
        setState(() => _keyboardError = '请按 HH:mm 输入 24 小时时间，例如 09:30。');
        return;
      }
      Navigator.of(context).pop(parsed);
      return;
    }
    Navigator.of(context).pop(_value);
  }

  /// 滚轮与键盘是同一个值的两种表达：切换时互相带上当前选择。
  void _toggleMode() {
    if (_keyboardMode) {
      // 键盘里写的是合法时间就带回滚轮；写坏了仍回到滚轮上的当前值，
      // 两个控件不会各说各话。
      final parsed = _parseClock(_keyboardController.text);
      if (parsed != null) {
        _hour = parsed.hour;
        _minute = parsed.minute;
      }
      _hourController.dispose();
      _minuteController.dispose();
      _hourController = FixedExtentScrollController(initialItem: _hour);
      _minuteController = FixedExtentScrollController(initialItem: _minute);
    } else {
      _keyboardController.text = pactaClockLabel(_value);
    }
    setState(() {
      _keyboardMode = !_keyboardMode;
      _keyboardError = null;
    });
  }

  void _selectHour(int index) {
    if (index == _hour) return;
    setState(() => _hour = index);
  }

  void _selectMinute(int index) {
    if (index == _minute) return;
    setState(() => _minute = index);
  }

  void _jumpTo(FixedExtentScrollController controller, int index) {
    if (!controller.hasClients) return;
    controller.animateToItem(
      index,
      duration: _scrollDuration,
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final surfaces = PactaSurfaces.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return SafeArea(
      key: const ValueKey('pacta-time-picker-sheet'),
      top: false,
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              PactaSpacing.xl,
              0,
              PactaSpacing.xl,
              PactaSpacing.md,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.title,
                        style: theme.textTheme.titleLarge,
                      ),
                    ),
                    IconButton(
                      key: const ValueKey('pacta-time-picker-mode-toggle'),
                      tooltip: _keyboardMode ? '改用滚轮选择' : '改用键盘输入',
                      onPressed: _toggleMode,
                      icon: Icon(
                        _keyboardMode
                            ? Icons.schedule_outlined
                            : Icons.keyboard_outlined,
                        size: PactaIconSizes.compact,
                      ),
                    ),
                  ],
                ),
                if (_keyboardMode)
                  TextField(
                    key: const ValueKey('pacta-time-picker-input'),
                    controller: _keyboardController,
                    autofocus: true,
                    keyboardType: TextInputType.datetime,
                    textInputAction: TextInputAction.done,
                    onChanged: (_) {
                      if (_keyboardError == null) return;
                      setState(() => _keyboardError = null);
                    },
                    onSubmitted: (_) => _confirm(),
                    decoration: InputDecoration(
                      labelText: '时间（HH:mm）',
                      hintText: '09:30',
                      errorText: _keyboardError,
                    ),
                  )
                else
                  SizedBox(
                    height: _wheelHeight,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        IgnorePointer(
                          child: Center(
                            child: Container(
                              height: _itemExtent,
                              decoration: BoxDecoration(
                                color: surfaces.card,
                                border: Border.symmetric(
                                  horizontal: BorderSide(
                                    color: surfaces.hairline,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _wheel(
                              keyPrefix: 'pacta-time-picker-hour',
                              count: 24,
                              controller: _hourController,
                              value: _hour,
                              onSelected: _selectHour,
                              onJump: (index) =>
                                  _jumpTo(_hourController, index),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: PactaSpacing.xxs,
                              ),
                              child: Text(
                                ':',
                                style: theme.textTheme.titleLarge,
                              ),
                            ),
                            _wheel(
                              keyPrefix: 'pacta-time-picker-minute',
                              count: 60,
                              controller: _minuteController,
                              value: _minute,
                              onSelected: _selectMinute,
                              onJump: (index) =>
                                  _jumpTo(_minuteController, index),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: PactaSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        key: const ValueKey('pacta-time-picker-cancel'),
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('取消'),
                      ),
                    ),
                    const SizedBox(width: PactaSpacing.sm),
                    Expanded(
                      child: FilledButton(
                        key: const ValueKey('pacta-time-picker-confirm'),
                        onPressed: _confirm,
                        child: const Text('确定'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _wheel({
    required String keyPrefix,
    required int count,
    required FixedExtentScrollController controller,
    required int value,
    required ValueChanged<int> onSelected,
    required ValueChanged<int> onJump,
  }) {
    final theme = Theme.of(context);
    final base = theme.textTheme.titleLarge?.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final selectedStyle = base?.copyWith(color: theme.colorScheme.primary);
    final idleStyle = base?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    return SizedBox(
      width: _wheelWidth,
      height: _wheelHeight,
      child: ListWheelScrollView.useDelegate(
        key: ValueKey('$keyPrefix-wheel'),
        controller: controller,
        itemExtent: _itemExtent,
        diameterRatio: 1.6,
        perspective: 0.004,
        physics: const FixedExtentScrollPhysics(),
        onSelectedItemChanged: onSelected,
        childDelegate: ListWheelChildBuilderDelegate(
          childCount: count,
          builder: (context, index) {
            final label = index.toString().padLeft(2, '0');
            return GestureDetector(
              key: ValueKey('$keyPrefix-$label'),
              behavior: HitTestBehavior.opaque,
              onTap: () {
                onSelected(index);
                onJump(index);
              },
              child: Center(
                child: Text(
                  label,
                  style: index == value ? selectedStyle : idleStyle,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
