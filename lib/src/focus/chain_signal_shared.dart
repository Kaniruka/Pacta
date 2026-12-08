import 'package:flutter/material.dart';

import '../theme/pacta_spacing.dart';
import '../ui/pacta_grouped_list.dart';
import 'chain_signals_repository.dart';
import 'focus_models.dart';

const focusDurationRule = '累计与平均包含失败专注的有效时间，不含暂停。';

/// 共用动作的完整规则句：信号卡提示与测试共用一份。
const sharedFocusMarkerRule = '精锐链与普通链共用这一动作，两条链的连续记录仍各自独立。';

/// 预约链的入口说明：挂在链名所在行，说明预约成立后的下一步。
const appointmentEntryRule = '主动预约后进入准备';

/// 编辑弹窗里的共用动作说明：既说清共用关系，也说清留空的结果。
const sharedSignalHelperText = '精锐链与普通链共用，连续记录各自独立。留空即清除，已有记录不变。';

/// 非共用动作的弹窗说明：只说明留空的结果。
const singleSignalHelperText = '留空即清除，已有记录不变。';

/// 累计与平均口径提示的键：卡片与测试共用。
const focusChainNoteKey = ValueKey('focus-chain-note');

/// 预约链入口提示的键：卡片与测试共用。
const appointmentNoteKey = ValueKey('focus-chain-appointment-note');

/// 当前连续端正的语义：0 连击用中性语气，有连击用主色语气。
PactaStatusBadgeTone focusStreakTone(int current) =>
    current > 0 ? PactaStatusBadgeTone.primary : PactaStatusBadgeTone.neutral;

/// 三链当前连续的只读投影：同一条链出现多次时后者覆盖。
///
/// 选择任务页、开始专注弹窗、执行页与预约准备页都用这一份口径读取，
/// 读不到记录时按 0 计——图形层不自行推断连胜。
Map<FocusChainMode, int> focusStreakByMode(List<FocusChainRecord> records) {
  final streaks = <FocusChainMode, int>{
    for (final mode in FocusChainMode.values) mode: 0,
  };
  for (final record in records) {
    streaks[record.mode] = record.currentConsecutive;
  }
  return streaks;
}

/// 当前连续 `#N` 胶囊：链表、模式选择与会话页共用同一份外观。
///
/// 0 连击也保留胶囊（中性语气），用户因此始终读得到「当前这一档是多少」，
/// 不必等断链后才发现数字消失。
class FocusStreakBadge extends StatelessWidget {
  const FocusStreakBadge({
    super.key,
    required this.current,
    this.semanticsLabel,
    this.textStyle,
    this.emphasized = true,
  });

  final int current;

  /// 读屏用的完整句子；为空时只读胶囊文本。
  final String? semanticsLabel;

  /// 胶囊字阶；为空时用 [PactaStatusBadge] 默认的 `labelSmall`。
  ///
  /// 放进分段按钮（「精锐」「普通」）时由调用方传同一字阶，否则同一段
  /// 文字里 `#7` 会明显小于档位名。
  final TextStyle? textStyle;

  /// 是否用主色强调「有连胜」。分段控件里只有选中段保持 true：
  /// 未选中段的 `#N` 退到中性，否则 `#7` 会比选中态更抢眼。
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final badge = PactaStatusBadge(
      label: '#$current',
      tone: emphasized
          ? focusStreakTone(current)
          : PactaStatusBadgeTone.neutral,
      textStyle: textStyle,
    );
    final label = semanticsLabel;
    if (label == null) return badge;
    return Semantics(label: label, excludeSemantics: true, child: badge);
  }
}

/// 模式分段标签：链名 + `#N` 连续胶囊。
///
/// 链名保持纯文本（读屏与既有按链名定位的交互仍能命中），连续次数由
/// 胶囊单独承担；缩放交给调用方的 FittedBox，360dp 窄屏也不折行。
class FocusModeSegmentLabel extends StatelessWidget {
  const FocusModeSegmentLabel({
    super.key,
    required this.mode,
    required this.current,
    this.textStyle,
    this.emphasized = true,
  });

  final FocusChainMode mode;
  final int current;

  /// 与所在分段按钮正文同字阶；为空时沿用胶囊默认字阶。
  final TextStyle? textStyle;

  /// 分段控件里由调用方按「是否当前选中」传入。
  final bool emphasized;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(mode.label, maxLines: 1, softWrap: false),
      const SizedBox(width: PactaSpacing.xs),
      FocusStreakBadge(
        current: current,
        textStyle: textStyle,
        emphasized: emphasized,
      ),
    ],
  );
}

/// The two commitment actions the overview can edit.
///
/// The Focus Marker is shared by both Focus Chains, so it has one entry point;
/// the Appointment Chain keeps its own Trigger Signal.
enum SignalTarget {
  marker(
    label: '专注标志',
    dialogTitle: '专注标志',
    tooltip: '编辑专注标志',
    icon: Icons.flag_outlined,
    note: sharedFocusMarkerRule,
  ),
  appointment(
    label: '触发信号',
    dialogTitle: '触发信号',
    tooltip: '编辑预约链触发信号',
    icon: Icons.notifications_outlined,
  );

  const SignalTarget({
    required this.label,
    required this.dialogTitle,
    required this.tooltip,
    required this.icon,
    this.note,
  });

  final String label;
  final String dialogTitle;
  final String tooltip;
  final IconData icon;

  /// 作为行内提示展示的规则句；只有共用关系的动作需要。
  final String? note;

  String text(ChainSignalTexts texts) => switch (this) {
    marker => texts.focusMarker,
    appointment => texts.appointmentTriggerSignal,
  };

  Key get editKey => ValueKey('focus-signal-edit-$name');

  /// 行内提示的 Key：每个动作一个独立语义节点。
  Key get noteKey => ValueKey('focus-signal-note-$name');
}
