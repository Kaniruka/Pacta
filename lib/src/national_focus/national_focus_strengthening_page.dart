import 'package:flutter/material.dart';

import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_motion.dart';
import '../theme/pacta_spacing.dart';
import '../theme/pacta_surfaces.dart';
import '../ui/pacta_callouts.dart';
import '../ui/pacta_check_circle.dart';
import '../ui/pacta_circle_icon_button.dart';
import '../ui/pacta_disclosure_section.dart';
import '../ui/pacta_error_text.dart';
import '../ui/pacta_expressive_loading_indicator.dart';
import '../ui/pacta_form_controls.dart';
import '../ui/pacta_grouped_list.dart';
import '../ui/pacta_keyboard_dismissal.dart';
import '../ui/pacta_modal_sheet.dart';
import 'national_focus_models.dart';
import 'national_focus_repository.dart';

/// 强化要求草稿变更回调：档位列表与当前选中档位一起交回调用方。
part 'national_focus_strengthening_page_part.dart';
part 'national_focus_strengthening_editor_part.dart';

typedef NationalFocusStrengtheningDraftChanged = void Function(
  List<NationalFocusStrengtheningLevel> levels,
  int? activeLevel,
);

/// 国策强化要求：查看全部档位、新建或编辑档位、切换当前使用项。
///
/// 两种构造：
/// - 默认构造直接读仓储并即时落盘（既有路由与单测使用）；
/// - [NationalFocusStrengtheningPage.draft] 只维护内存草稿，每次增改与切换
///   经 [onDraftChanged] 交回卡片编辑页，由编辑页底部唯一「保存」按钮随
///   卡片其余字段一次事务提交。
///
/// 页面不再维护「生效版本记录」：档位本身就是唯一的规则来源，选中行保持
/// 与列表一致的实底 card 色，只靠左侧主色强调条、选中图标与状态徽标表达
/// 「正在使用」，避免半透明混色造成的透明缺块感。
class NationalFocusStrengtheningPage extends StatefulWidget {
  const NationalFocusStrengtheningPage({
    super.key,
    required NationalFocusRepository this.repository,
    required this.cardId,
    this.displayTimeZoneId,
  }) : draftCard = null,
       initialLevels = null,
       initialActiveLevel = null,
       onDraftChanged = null;

  /// 草稿模式：不读也不写数据库。
  const NationalFocusStrengtheningPage.draft({
    super.key,
    required NationalFocusCard card,
    required List<NationalFocusStrengtheningLevel> levels,
    this.initialActiveLevel,
    this.onDraftChanged,
    this.displayTimeZoneId,
  }) : draftCard = card,
       repository = null,
       cardId = null,
       initialLevels = levels;

  final NationalFocusRepository? repository;
  final String? cardId;
  final String? displayTimeZoneId;
  final NationalFocusCard? draftCard;
  final List<NationalFocusStrengtheningLevel>? initialLevels;
  final int? initialActiveLevel;
  final NationalFocusStrengtheningDraftChanged? onDraftChanged;

  bool get isDraft => draftCard != null;

  @override
  State<NationalFocusStrengtheningPage> createState() =>
      _NationalFocusStrengtheningPageState();
}
