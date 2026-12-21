import 'dart:async';

import 'package:flutter/material.dart';

import '../focus/focus_repository.dart';
import '../personal_memory/personal_memory_repository.dart';
import '../sync/cloud_auto_upload.dart';
import '../sync/cloud_snapshot_repository.dart';
import '../sync/cloud_sync_flow.dart';
import '../sync/cloud_version_check.dart';
import '../theme/pacta_fonts.dart';
import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_motion.dart';
import '../theme/pacta_spacing.dart';
import '../theme/pacta_status_colors.dart';
import '../theme/pacta_surfaces.dart';
import '../ui/pacta_callouts.dart';
import '../ui/pacta_circle_icon_button.dart';
import '../ui/pacta_date_format.dart';
import '../ui/pacta_disclosure_section.dart';
import '../ui/pacta_error_text.dart';
import '../ui/pacta_expressive_loading_indicator.dart';
import '../ui/pacta_grouped_list.dart';
import '../ui/pacta_modal_sheet.dart';
import '../ui/pacta_refresh_shortcuts.dart';
import 'open_capabilities_access.dart';
import 'open_capabilities_client_icons.dart';
import 'open_capabilities_connection_settings_sheet.dart';
import 'open_capabilities_connection_sheet.dart';

part 'open_capabilities_actions_part.dart';
part 'open_capabilities_audit_part.dart';
part 'open_capabilities_grants_part.dart';
part 'open_capabilities_hero_part.dart';
part 'open_capabilities_widgets_part.dart';

/// 从「不可访问」开启记忆权限后给用户的轻提示：MCP 客户端只在连接时读取
/// 工具清单，已连接的会话需要重连或刷新才能看到新增工具。
const String grantMemoryAccessEnabledHint = '已连接的外部客户端可能需要重连或刷新工具列表才能看到新工具';

class NationalFocusAiAnalysisEntry extends StatelessWidget {
  const NationalFocusAiAnalysisEntry({
    super.key,
    required this.mcpUrl,
    required this.repository,
    this.cloudSyncRepository,
    this.cloudSyncVersionCheck,
    this.cloudSyncAutoUpload,
    this.cloudSyncFocusRepository,
    this.cloudSyncOnDownloaded,
    this.cloudSyncCanSync,
    this.cloudSyncRefreshPolicy,
    this.accountTimeZoneIdLoader,
    this.personalMemoryRepository,
  });

  final String? mcpUrl;
  final NationalFocusAiGrantRepository? repository;
  final CloudSnapshotRepository? cloudSyncRepository;
  final CloudVersionCheck? cloudSyncVersionCheck;
  final CloudAutoUploadCoordinator? cloudSyncAutoUpload;
  final FocusRepository? cloudSyncFocusRepository;
  final Future<void> Function()? cloudSyncOnDownloaded;
  final bool Function()? cloudSyncCanSync;
  final Future<void> Function()? cloudSyncRefreshPolicy;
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
              cloudSyncRepository: cloudSyncRepository,
              cloudSyncVersionCheck: cloudSyncVersionCheck,
              cloudSyncAutoUpload: cloudSyncAutoUpload,
              cloudSyncFocusRepository: cloudSyncFocusRepository,
              cloudSyncOnDownloaded: cloudSyncOnDownloaded,
              cloudSyncCanSync: cloudSyncCanSync,
              cloudSyncRefreshPolicy: cloudSyncRefreshPolicy,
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
    this.cloudSyncRepository,
    this.cloudSyncVersionCheck,
    this.cloudSyncAutoUpload,
    this.cloudSyncFocusRepository,
    this.cloudSyncOnDownloaded,
    this.cloudSyncCanSync,
    this.cloudSyncRefreshPolicy,
    this.accountTimeZoneIdLoader,
    this.personalMemoryRepository,
  });

  final String? mcpUrl;
  final NationalFocusAiGrantRepository? repository;

  /// 「数据同步」直接打开云同步操作面板所需的依赖；为空时该入口不出现。
  final CloudSnapshotRepository? cloudSyncRepository;
  final CloudVersionCheck? cloudSyncVersionCheck;
  final CloudAutoUploadCoordinator? cloudSyncAutoUpload;
  final FocusRepository? cloudSyncFocusRepository;
  final Future<void> Function()? cloudSyncOnDownloaded;

  /// 强制更新门禁：锁定期冻结这个入口的手动同步。
  final bool Function()? cloudSyncCanSync;

  /// 同步前重新读取云端兼容性策略。
  final Future<void> Function()? cloudSyncRefreshPolicy;

  final Future<String?> Function()? accountTimeZoneIdLoader;
  final PersonalMemoryRepository? personalMemoryRepository;

  @override
  State<NationalFocusAiAnalysisPage> createState() =>
      _NationalFocusAiAnalysisPageState();
}

class _NationalFocusAiAnalysisPageState
    extends State<NationalFocusAiAnalysisPage> {
  static bool _alwaysAllowSync() => true;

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

  /// 页面持有的同步编排：点「数据同步」直接弹出同一个操作面板。
  CloudSyncFlow? _syncFlow;

  @override
  void initState() {
    super.initState();
    unawaited(_loadTimeZone());
    unawaited(_loadData());
  }

  void updateState(void Function() mutate) => setState(mutate);

  @override
  void dispose() {
    _syncFlow?.dispose();
    super.dispose();
  }

  CloudSyncFlow? _ensureSyncFlow() {
    final repository = widget.cloudSyncRepository;
    if (repository == null) return null;
    final existing = _syncFlow;
    if (existing != null) return existing;
    final flow = CloudSyncFlow(
      repository: repository,
      versionCheck: widget.cloudSyncVersionCheck,
      autoUpload: widget.cloudSyncAutoUpload,
      focusRepository: widget.cloudSyncFocusRepository,
      onDownloaded: widget.cloudSyncOnDownloaded ?? () async {},
      canSync: widget.cloudSyncCanSync ?? _alwaysAllowSync,
      refreshPolicyBeforeSync: widget.cloudSyncRefreshPolicy,
      accountTimeZoneIdLoader: widget.accountTimeZoneIdLoader,
    );
    flow.addListener(_syncFlowChanged);
    _syncFlow = flow;
    return flow;
  }

  void _syncFlowChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _openCloudSync() async {
    final flow = _ensureSyncFlow();
    if (flow == null) return;
    await flow.open(context);
  }

  @override
  Widget build(BuildContext context) => buildAnalysis(context);
}
