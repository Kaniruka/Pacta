import 'package:flutter/material.dart';

import '../theme/pacta_spacing.dart';
import 'chain_signals_repository.dart';
import 'focus_models.dart';

export 'chain_signal_shared.dart';
export 'focus_chain_overview.dart' show FocusChainOverview;

class ChainSignalInstructions extends StatelessWidget {
  const ChainSignalInstructions({
    super.key,
    required this.repository,
    required this.mode,
  });
  final ChainSignalsRepository repository;

  /// The chain whose flow shows the instruction; the Focus Marker itself is
  /// shared by both chains.
  final FocusChainMode mode;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final labelStyle = theme.textTheme.labelSmall?.copyWith(
      color: colors.onSurfaceVariant,
    );
    final valueStyle = theme.textTheme.bodySmall;
    Widget label(String text) => Padding(
      padding: const EdgeInsets.only(
        right: PactaSpacing.sm,
        bottom: PactaSpacing.xxs,
      ),
      child: Text(text, style: labelStyle),
    );
    Widget value(String text, String semanticsLabel) => Padding(
      padding: const EdgeInsets.only(bottom: PactaSpacing.xxs),
      child: Semantics(
        label: semanticsLabel,
        child: Text(text, style: valueStyle),
      ),
    );
    return StreamBuilder<ChainSignalTexts>(
      stream: repository.watch(),
      builder: (context, snapshot) {
        final texts = snapshot.data;
        if (texts == null) return const SizedBox.shrink();
        return Table(
          // 标签列按内容取宽，两行天然对齐；值列吃掉剩余宽度。
          columnWidths: const {0: IntrinsicColumnWidth(), 1: FlexColumnWidth()},
          defaultVerticalAlignment: TableCellVerticalAlignment.top,
          children: [
            TableRow(
              children: [
                label('触发信号'),
                value(
                  texts.appointmentTriggerSignal.isEmpty
                      ? '未设置'
                      : texts.appointmentTriggerSignal,
                  '触发信号',
                ),
              ],
            ),
            TableRow(
              children: [
                label('专注标志'),
                value(
                  texts.focusMarker.isEmpty ? '未设置' : texts.focusMarker,
                  '${mode.label}专注标志',
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}
