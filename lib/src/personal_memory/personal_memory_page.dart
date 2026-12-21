import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/pacta_fonts.dart';
import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../theme/pacta_status_colors.dart';
import '../theme/pacta_surfaces.dart';
import '../ui/pacta_callouts.dart';
import '../ui/pacta_circle_icon_button.dart';
import '../ui/pacta_date_format.dart';
import '../ui/pacta_error_text.dart';
import '../ui/pacta_expressive_loading_indicator.dart';
import '../ui/pacta_form_controls.dart';
import '../ui/pacta_grouped_list.dart';
import '../ui/pacta_modal_sheet.dart';
import '../ui/pacta_refresh_shortcuts.dart';
import 'personal_memory_error_text.dart';
import 'personal_memory_history_page.dart';
import 'personal_memory_repository.dart';

part 'personal_memory_entries_part.dart';

/// 空态主引导语：复制后直接粘贴给已授权「可读写记忆」的 AI，启动 `grill-me`
/// 深度梳理访谈；不含给人看的前置操作提示。
part 'personal_memory_page_actions_part.dart';
part 'personal_memory_page_view_part.dart';
part 'personal_memory_summary_part.dart';

const String personalMemoryGrillPrompt =
    '请使用 personal-memory 技能，用 grill-me 的方式和我做一次深度梳理访谈：'
    '帮我把长期、可复用的个人背景（作息与精力节律、环境干扰、信息流灰区边界、'
    '反复踩过的坑、需要避开的约束）逐条问透，先达成一致理解再整理成核心摘要与主题记忆条目，'
    '并逐条和我确认后再写入个人记忆。';

/// 《个人记忆》主页面：核心摘要 + 主题条目，离线只读、联网 CAS 写入。
///
/// 空态主推一键复制 AI 梳理引导语；有内容态提供摘要编辑页与条目增删改，
/// 顶栏 `ⓘ` 说明云端直存与第三方 AI 数据流向，刷新随时拉取最新版本。
class PersonalMemoryPage extends StatefulWidget {
  const PersonalMemoryPage({
    super.key,
    required this.repository,
    this.accountTimeZoneIdLoader,
    this.writableMemoryGrantLabels,
  });

  final PersonalMemoryRepository? repository;
  final Future<String?> Function()? accountTimeZoneIdLoader;

  /// 已开启「可读写记忆」的生效连接名列表；用于空态联动显示就绪或前置提醒。
  final List<String>? writableMemoryGrantLabels;

  @override
  State<PersonalMemoryPage> createState() => _PersonalMemoryPageState();
}

class _PersonalMemoryPageState extends State<PersonalMemoryPage> {
  final GlobalKey<TooltipState> _infoTooltipKey = GlobalKey<TooltipState>();
  PersonalMemorySnapshot? _snapshot;
  String? _loadError;
  String? _actionMessage;
  bool _loading = true;
  bool _working = false;
  String? _displayTimeZoneId;
  @override
  void initState() {
    super.initState();
    unawaited(_loadTimeZone());
    unawaited(_reload());
  }

  void updateState(void Function() mutate) => setState(mutate);

  @override
  Widget build(BuildContext context) => buildPage(context);
}
