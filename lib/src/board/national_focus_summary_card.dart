import 'package:flutter/foundation.dart';

import '../national_focus/national_focus_models.dart';

/// 今日国策状态的纯计算口径。
///
/// 节点按点亮 / 待确认 / 熄灭计数。看板融合卡片与国策摘要共用这一份口径，
/// 两个入口对同一天的判断因此永远一致。
@immutable
class NationalFocusStatusCounts {
  const NationalFocusStatusCounts({
    required this.totalCount,
    required this.litCount,
    required this.pendingCount,
    required this.extinguishedCount,
  });

  factory NationalFocusStatusCounts.fromCards(List<NationalFocusCard> cards) {
    var lit = 0;
    var pending = 0;
    var extinguished = 0;
    for (final card in cards) {
      switch (card.state) {
        case NationalFocusCardState.lit:
          lit += 1;
        case NationalFocusCardState.pendingTodayConfirmation:
          pending += 1;
        case NationalFocusCardState.extinguished:
          extinguished += 1;
      }
    }
    return NationalFocusStatusCounts(
      totalCount: cards.length,
      litCount: lit,
      pendingCount: pending,
      extinguishedCount: extinguished,
    );
  }

  /// 国策树里的节点总数。
  final int totalCount;
  final int litCount;
  final int pendingCount;
  final int extinguishedCount;

  bool get isEmpty => totalCount == 0;

  /// 有确定结论的节点数。
  int get confirmedCount => litCount + pendingCount + extinguishedCount;

  /// 全部确定节点都点亮。
  bool get allLit => confirmedCount > 0 && litCount == confirmedCount;
}
