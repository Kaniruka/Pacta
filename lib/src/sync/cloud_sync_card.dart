import 'dart:async';

import 'package:flutter/material.dart';

import '../focus/focus_repository.dart';
import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import 'cloud_auto_upload.dart';
import 'cloud_snapshot_repository.dart';
import 'cloud_sync_flow.dart';
import 'cloud_version_check.dart';

class CloudSyncCard extends StatefulWidget {
  const CloudSyncCard({
    super.key,
    required this.repository,
    required this.onDownloaded,
    this.versionCheck,
    this.focusRepository,
    this.autoUpload,
    this.accountTimeZoneIdLoader,
    this.now,
  });

  final CloudVersionCheck? versionCheck;
  final FocusRepository? focusRepository;

  /// 今日确认后的自动上传协调器；为空表示当前未配置云端连接。
  final CloudAutoUploadCoordinator? autoUpload;
  final CloudSnapshotRepository? repository;
  final Future<void> Function() onDownloaded;
  final Future<String?> Function()? accountTimeZoneIdLoader;
  final DateTime Function()? now;

  @override
  State<CloudSyncCard> createState() => _CloudSyncCardState();
}

/// 常驻云同步卡片：状态摘要 + 一个点击入口。
///
/// 卡片只画表面；操作面板、覆盖确认与传输弹层都由 [CloudSyncFlow] 编排。
class _CloudSyncCardState extends State<CloudSyncCard> {
  late CloudSyncFlow _flow;

  @override
  void initState() {
    super.initState();
    _flow = _createFlow();
  }

  CloudSyncFlow _createFlow() {
    final flow = CloudSyncFlow(
      repository: widget.repository,
      versionCheck: widget.versionCheck,
      autoUpload: widget.autoUpload,
      focusRepository: widget.focusRepository,
      onDownloaded: widget.onDownloaded,
      accountTimeZoneIdLoader: widget.accountTimeZoneIdLoader,
      now: widget.now,
      automaticPrompts: true,
    );
    flow.addListener(_flowChanged);
    return flow;
  }

  void _flowChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(covariant CloudSyncCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.repository != widget.repository) {
      final previous = _flow;
      _flow = _createFlow();
      previous.removeListener(_flowChanged);
      previous.dispose();
      return;
    }
    // 仓储身份不变时只换依赖：收尾中的传输与待弹的完成提示不能被拆掉。
    if (oldWidget.versionCheck != widget.versionCheck ||
        oldWidget.autoUpload != widget.autoUpload ||
        oldWidget.focusRepository != widget.focusRepository ||
        oldWidget.onDownloaded != widget.onDownloaded) {
      _flow.updateDependencies(
        onDownloaded: widget.onDownloaded,
        accountTimeZoneIdLoader: widget.accountTimeZoneIdLoader,
      );
    }
  }

  @override
  void dispose() {
    _flow.removeListener(_flowChanged);
    _flow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 常驻卡片是自动上传提示的宿主：每次构建把当前 context 交给编排，
    // 后台停止/完成的消息才能以 SnackBar 落在卡片所在页面。
    _flow.attachContext(context);
    final backgroundRunning = _flow.backgroundRunning;
    final failed = _flow.failed;
    final transfer = _flow.activeTransfer;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Tooltip(
        message: backgroundRunning
            ? '查看同步进度'
            : failed
            ? '重试云端检查'
            : '查看云同步',
        child: InkWell(
          onTap: _flow.repository == null || _flow.busy
              ? null
              : () => unawaited(_flow.open(context)),
          child: Padding(
            padding: PactaSpacing.cardInsets,
            child: LayoutBuilder(
              builder: (context, constraints) {
                // 窄屏（< 400dp）把时间放到标题下一行时，两者必须在同一个
                // 列里左对齐：状态行留在图标右侧的内容列内，就不能掉到图标
                // 正下方，也不会因尾部箭头压缩而错位。
                final compact = constraints.maxWidth < 400;
                final status = Text(
                  _flow.summary,
                  style: Theme.of(context).textTheme.bodySmall,
                  textAlign: compact ? TextAlign.start : TextAlign.end,
                  softWrap: false,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                );
                final heading = Text(
                  '数据同步',
                  style: Theme.of(context).textTheme.titleMedium,
                );
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.cloud_sync_outlined,
                      size: PactaIconSizes.md,
                    ),
                    const SizedBox(width: PactaSpacing.md),
                    Expanded(
                      child: compact
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                heading,
                                const SizedBox(height: PactaSpacing.xs),
                                status,
                              ],
                            )
                          : Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(child: heading),
                                const SizedBox(width: PactaSpacing.md),
                                // 非 flex 子项按内容取宽并夹紧上限：状态贴着
                                // 箭头右对齐，只有真放不下才省略。
                                ConstrainedBox(
                                  constraints: BoxConstraints(
                                    maxWidth: constraints.maxWidth * 0.5,
                                  ),
                                  child: status,
                                ),
                              ],
                            ),
                    ),
                    const SizedBox(width: PactaSpacing.xs),
                    if (backgroundRunning && transfer != null)
                      SizedBox(
                        width: PactaIconSizes.compact,
                        height: PactaIconSizes.compact,
                        child: CircularProgressIndicator(
                          value: transfer.progress.fraction.clamp(0.05, 1.0),
                          strokeWidth: 2.5,
                        ),
                      )
                    else
                      Icon(
                        failed ? Icons.refresh : Icons.chevron_right,
                        size: PactaIconSizes.compact,
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
