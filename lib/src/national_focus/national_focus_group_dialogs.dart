import 'package:flutter/material.dart';

import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../theme/pacta_surfaces.dart';
import '../ui/pacta_error_text.dart';
import '../ui/pacta_form_controls.dart';
import '../ui/pacta_keyboard_dismissal.dart';
import '../ui/pacta_modal_sheet.dart';
import '../ui/pacta_sheet_option_tile.dart';
import 'national_focus_group_widgets.dart';
import 'national_focus_icons.dart';
import 'national_focus_models.dart';
import 'national_focus_shared_widgets.dart';

part 'national_focus_group_dialogs_form_page_part.dart';

/// 新建 / 编辑国策组表单的返回值。
///
/// 界面只收集用户的选择，业务校验（容错收敛、父节点合法性、级联确认）仍由
/// 仓储执行：表单返回的是一份意图，不是一次已经成立的结构改动。
part 'national_focus_group_dialogs_forms_part.dart';
part 'national_focus_group_dialogs_members_part.dart';
