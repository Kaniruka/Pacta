import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme/pacta_spacing.dart';
import '../ui/pacta_date_format.dart';
import '../ui/pacta_form_controls.dart';

String formatClock(int seconds) => formatPactaClock(seconds);

/// 事后判定失败的后果说明：节点会被删除、链连击会重算，有效时长保留。
const markFailedConsequenceHint = '将删除本次生成的专注节点并重算链连击，有效专注时长仍保留。';

/// 事后判定失败的必填原因输入。
///
/// 标题固定为「填写失败原因」、主按钮为「确认改判」：入口本身已经叫「判定
/// 为失败」，对话框里再复述同一个词会让同一屏出现两个同名按钮，既难点也
/// 容易让读屏与测试混淆。
Future<String?> showFocusFailureReasonDialog(
  BuildContext context, {
  required String description,
}) => showDialog<String>(
  context: context,
  builder: (_) => _FocusFailureReasonDialog(description: description),
);

class _FocusFailureReasonDialog extends StatefulWidget {
  const _FocusFailureReasonDialog({required this.description});

  final String description;

  @override
  State<_FocusFailureReasonDialog> createState() =>
      _FocusFailureReasonDialogState();
}

class _FocusFailureReasonDialogState extends State<_FocusFailureReasonDialog> {
  late final TextEditingController _reason;
  String? _error;

  @override
  void initState() {
    super.initState();
    _reason = TextEditingController();
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _save() {
    final value = _reason.text.trim();
    if (value.isEmpty) {
      setState(() => _error = '请填写失败原因。');
      return;
    }
    if (value.length > 200) {
      setState(() => _error = '失败原因不能超过 200 字。');
      return;
    }
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      scrollable: true,
      title: const Text('填写失败原因'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.description,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: PactaSpacing.sm),
          TextField(
            controller: _reason,
            scrollPadding: PactaSpacing.inputScrollPadding,
            autofocus: true,
            maxLines: 3,
            maxLength: 200,
            decoration: pactaCardInputDecoration(
              context,
              labelText: '失败原因',
              errorText: _error,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        FilledButton(onPressed: _save, child: const Text('确认改判')),
      ],
    );
  }
}

int minutesFor(int seconds) => (seconds / 60).ceil();

TextStyle? expectedEndStyle(BuildContext context) {
  final theme = Theme.of(context);
  return theme.textTheme.bodyMedium?.copyWith(
    color: theme.colorScheme.onSurfaceVariant,
    fontFeatures: const [ui.FontFeature.tabularFigures()],
  );
}

int ceilRemainingSeconds(Duration remaining, int maxSeconds) {
  if (remaining.inMicroseconds <= 0 || maxSeconds <= 0) return 0;
  return (remaining.inMicroseconds / Duration.microsecondsPerSecond)
      .ceil()
      .clamp(0, maxSeconds);
}

/// 「预计 HH:mm 结束 / 进入专注」行。
///
/// 时区解析完成前先按本地时间渲染同一行，解析完成后原行替换文本，
/// 行高不跳，倒计时卡不会因为一次异步读取而上下抖动。
class ExpectedEndClock extends StatelessWidget {
  const ExpectedEndClock({
    super.key,
    required this.endsAt,
    required this.suffix,
    required this.timeZoneId,
  });

  final DateTime endsAt;
  final String suffix;
  final Future<String?> timeZoneId;

  @override
  Widget build(BuildContext context) => FutureBuilder<String?>(
    future: timeZoneId,
    builder: (context, snapshot) => Text(
      '预计 ${formatPactaTimeInZone(endsAt, timeZoneId: snapshot.data)} $suffix',
      style: expectedEndStyle(context),
      textAlign: TextAlign.center,
    ),
  );
}
