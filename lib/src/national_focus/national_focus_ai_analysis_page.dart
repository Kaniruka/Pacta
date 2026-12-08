import 'dart:async';

import 'package:flutter/material.dart';

import '../personal_memory/personal_memory_page.dart';
import '../personal_memory/personal_memory_repository.dart';
import '../theme/pacta_fonts.dart';
import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../theme/pacta_status_colors.dart';
import '../theme/pacta_surfaces.dart';
import '../ui/pacta_date_format.dart';
import '../ui/pacta_disclosure_section.dart';
import '../ui/pacta_error_text.dart';
import '../ui/pacta_grouped_list.dart';
import '../ui/pacta_popup_menu_button.dart';
import 'national_focus_ai_access.dart';
import 'national_focus_ai_create_connection_sheet.dart';
import 'national_focus_client_icons.dart';
import 'national_focus_shared_widgets.dart';

part 'national_focus_ai_actions_part.dart';
part 'national_focus_ai_hero_part.dart';
part 'national_focus_ai_grants_part.dart';
part 'national_focus_ai_audit_part.dart';
part 'national_focus_ai_widgets_part.dart';

/// 从「不可访问」开启记忆权限后给用户的轻提示：MCP 客户端只在连接时读取
/// 工具清单，已连接的会话需要重连或刷新才能看到新增工具。
const String grantMemoryAccessEnabledHint = '已连接的外部客户端可能需要重连或刷新工具列表才能看到新工具';

class NationalFocusAiAnalysisEntry extends StatelessWidget {
  const NationalFocusAiAnalysisEntry({
    super.key,
    required this.mcpUrl,
    required this.repository,
    this.onOpenSync,
    this.accountTimeZoneIdLoader,
    this.personalMemoryRepository,
  });

  final String? mcpUrl;
  final NationalFocusAiGrantRepository? repository;
  final VoidCallback? onOpenSync;
  final Future<String?> Function()? accountTimeZoneIdLoader;
  final PersonalMemoryRepository? personalMemoryRepository;

  @override
  Widget build(BuildContext context) => PactaGroupedList(
    children: [
      PactaSettingsTile(
        tileKey: const ValueKey('national-focus-ai-entry'),
        leadingIcon: Icons.auto_awesome_outlined,
        title: '开放能力',
        subtitle: '连接外部 AI 工具与服务，管理访问权限与记录',
        onTap: () => Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            builder: (_) => NationalFocusAiAnalysisPage(
              mcpUrl: mcpUrl,
              repository: repository,
              onOpenSync: onOpenSync,
              accountTimeZoneIdLoader: accountTimeZoneIdLoader,
              personalMemoryRepository: personalMemoryRepository,
            ),
          ),
        ),
      ),
    ],
  );
}

class NationalFocusAiAnalysisPage extends StatefulWidget {
  const NationalFocusAiAnalysisPage({
    super.key,
    required this.mcpUrl,
    required this.repository,
    this.onOpenSync,
    this.accountTimeZoneIdLoader,
    this.personalMemoryRepository,
  });

  final String? mcpUrl;
  final NationalFocusAiGrantRepository? repository;
  final VoidCallback? onOpenSync;
  final Future<String?> Function()? accountTimeZoneIdLoader;
  final PersonalMemoryRepository? personalMemoryRepository;

  @override
  State<NationalFocusAiAnalysisPage> createState() =>
      _NationalFocusAiAnalysisPageState();
}

class _NationalFocusAiAnalysisPageState
    extends State<NationalFocusAiAnalysisPage> {
  final GlobalKey<TooltipState> _infoTooltipKey = GlobalKey<TooltipState>();
  List<NationalFocusAiGrant> _grants = const [];
  List<NationalFocusAiAuditLog> _auditLogs = const [];
  String? _loadError;
  String? _actionMessage;
  bool _loading = true;
  bool _working = false;
  bool _expiredExpanded = false;
  String? _displayTimeZoneId;
  final Set<String> _expandedAuditLogIds = <String>{};

  @override
  void initState() {
    super.initState();
    unawaited(_loadTimeZone());
    unawaited(_loadData());
  }

  void updateState(void Function() mutate) => setState(mutate);

  @override
  Widget build(BuildContext context) => buildAnalysis(context);
}
