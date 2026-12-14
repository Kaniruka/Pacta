import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/pacta_fonts.dart';
import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../ui/pacta_date_format.dart';
import '../ui/pacta_grouped_list.dart';
import '../ui/pacta_modal_sheet.dart';

import 'cloud_sync_sheet_surface.dart';
import 'cloud_sync_transfer.dart';

/// 三张对比卡之间的统一纵向间距。
const double _comparisonCardGap = PactaSpacing.md;

enum CloudSyncTransferOutcome {
  succeeded,
  cancelled,
  backgrounded,
  dismissedError,
}

/// 本机相对上次成功同步的基线状态：决定下载覆盖的安全结论与风险配色。
enum CloudSyncBaselineState { clean, dirty, unknown }

class CloudSyncTransferModal extends StatefulWidget {
  const CloudSyncTransferModal({
    super.key,
    required this.sheet,
    required this.session,
    required this.displayTimeZoneId,
    required this.baseline,
  });

  final bool sheet;
  final CloudSyncTransfer session;
  final String? displayTimeZoneId;
  final CloudSyncBaselineState baseline;

  @override
  State<CloudSyncTransferModal> createState() => CloudSyncTransferModalState();
}

class CloudSyncTransferModalState extends State<CloudSyncTransferModal> {
  bool _popped = false;
  ModalRoute<dynamic>? _route;

  @override
  void initState() {
    super.initState();
    widget.session.attachModal();
    widget.session.addListener(_onSessionChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (!identical(route, _route)) {
      _route = route;
      // 拖关 / 点遮罩 / 返回键都会先完成 route.popped，然后才播放退场动画；
      // 在这里立刻转入后台，不再等 dispose()。
      unawaited(route?.popped.then((_) => _handleRoutePopped()));
    }
  }

  /// 路由一开始退场就标记已关闭：会话随后成功 / 取消时不会再 pop 一次，
  /// 也就不会把正在关闭的弹层下面的页面误 pop 掉。
  void _handleRoutePopped() {
    if (_popped) return;
    _popped = true;
    widget.session.detachModal();
  }

  @override
  void dispose() {
    widget.session.removeListener(_onSessionChanged);
    widget.session.detachModal();
    super.dispose();
  }

  void _onSessionChanged() {
    if (!mounted) return;
    if (widget.session.succeeded) {
      _closeWith(CloudSyncTransferOutcome.succeeded);
      return;
    }
    if (widget.session.cancelled) {
      _closeWith(CloudSyncTransferOutcome.cancelled);
      return;
    }
    setState(() {});
  }

  void _closeWith(CloudSyncTransferOutcome? outcome) {
    if (_popped || !mounted) return;
    _popped = true;
    Navigator.of(context).pop(outcome);
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final dialog = !session.started
        ? _buildConfirmDialog(context)
        : session.running
        ? _buildProgressDialog(context)
        : _buildErrorDialog(context);
    final content = widget.sheet
        ? cloudSyncSheetSurface(
            context,
            dialog,
            showCloseButton: !session.running,
            onClose: session.started && !session.running
                ? () => _closeWith(CloudSyncTransferOutcome.dismissedError)
                : null,
          )
        : dialog;
    return PopScope<Object?>(
      // 显式接入返回判定：系统返回 / 预测性返回一旦放行，就与拖关、点遮罩
      // 走同一条「立即转后台」路径。
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _handleRoutePopped();
      },
      child: content,
    );
  }

  AlertDialog _buildConfirmDialog(BuildContext context) {
    final session = widget.session;
    final upload = session.upload;
    final local = session.local;
    final cloud = session.cloud;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final localIsNewer =
        cloud != null && local.dataUpdatedAt.isAfter(cloud.dataUpdatedAt);
    final cloudIsNewer =
        cloud != null && cloud.dataUpdatedAt.isAfter(local.dataUpdatedAt);
    final isDestructive = upload ? cloud != null : local.rowCount > 0;
    // 风险配色随真实状态变化：可安全更新用信息/中性色；回退、未同步修改或
    // 无法确认基线用警告色；上传会覆盖较新的云端快照保持错误色。
    final Color calloutBg;
    final Color calloutFg;
    final IconData calloutIcon;
    if (upload) {
      if (cloudIsNewer) {
        calloutBg = colors.errorContainer;
        calloutFg = colors.onErrorContainer;
        calloutIcon = Icons.error_outline;
      } else if (cloud != null) {
        calloutBg = colors.tertiaryContainer;
        calloutFg = colors.onTertiaryContainer;
        calloutIcon = Icons.warning_amber_rounded;
      } else {
        calloutBg = colors.surfaceContainerLow;
        calloutFg = colors.onSurfaceVariant;
        calloutIcon = Icons.info_outline;
      }
    } else if (widget.baseline == CloudSyncBaselineState.clean &&
        !localIsNewer) {
      calloutBg = colors.surfaceContainerLow;
      calloutFg = colors.onSurfaceVariant;
      calloutIcon = Icons.info_outline;
    } else {
      calloutBg = colors.tertiaryContainer;
      calloutFg = colors.onTertiaryContainer;
      calloutIcon = Icons.warning_amber_rounded;
    }

    final tabularStyle = theme.textTheme.bodyMedium?.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final secondaryTabularStyle = theme.textTheme.bodySmall?.copyWith(
      color: colors.onSurfaceVariant,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    final actionLabel = upload
        ? (cloud == null ? '确认上传' : '覆盖云端')
        : (local.rowCount > 0 ? '覆盖本机' : '确认下载');

    return AlertDialog(
      constraints: const BoxConstraints(maxWidth: 560),
      title: Text(upload ? '上传并覆盖云端？' : '下载并覆盖本机？'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SnapshotComparisonCard(
              key: const ValueKey('cloud-sync-compare-local'),
              icon: Icons.smartphone_outlined,
              title: '本机数据',
              isNewer: localIsNewer,
              children: [
                // 标题已经写明「本机」，正文不再重复前缀。两张卡用同一套
                // 行序（条数 / 更新时间），差异由数字本身表达。
                Text('${local.rowCount} 条记录', style: tabularStyle),
                const SizedBox(height: PactaSpacing.xs),
                Text(
                  formatPactaDateTimeSeconds(
                    local.dataUpdatedAt,
                    timeZoneId: widget.displayTimeZoneId,
                  ),
                  style: secondaryTabularStyle,
                ),
              ],
            ),
            const SizedBox(height: _comparisonCardGap),
            _SnapshotComparisonCard(
              key: const ValueKey('cloud-sync-compare-cloud'),
              icon: Icons.cloud_outlined,
              title: '云端数据',
              isNewer: cloudIsNewer,
              children: cloud == null
                  ? [Text('云端暂无备份。', style: secondaryTabularStyle)]
                  : [
                      Text('${cloud.rowCount} 条记录', style: tabularStyle),
                      const SizedBox(height: PactaSpacing.xs),
                      Text(
                        formatPactaDateTimeSeconds(
                          cloud.uploadedAt,
                          timeZoneId: widget.displayTimeZoneId,
                        ),
                        style: secondaryTabularStyle,
                      ),
                      const SizedBox(height: PactaSpacing.xs),
                      Text(
                        '来自 ${cloud.deviceName}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
            ),
            const SizedBox(height: _comparisonCardGap),
            Container(
              key: const ValueKey('cloud-sync-risk-callout'),
              padding: const EdgeInsets.all(PactaSpacing.md),
              decoration: BoxDecoration(
                color: calloutBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(calloutIcon, size: PactaIconSizes.sm, color: calloutFg),
                  const SizedBox(width: PactaSpacing.sm),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // 一句「会发生什么」加一句状态感知的安全检查；设备
                        // 来源与两端条数只由上方对比卡承担，不再复述。
                        Text(
                          upload
                              ? (cloud == null
                                    ? '本机数据将作为首份云端快照。'
                                    : '将用本机数据替换云端；云端当前快照会被覆盖。')
                              : '将用云端快照完整替换本机数据；未上传到云端的修改无法恢复。',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: calloutFg,
                            fontWeight: PactaFonts.medium,
                          ),
                        ),
                        if (upload && cloudIsNewer) ...[
                          const SizedBox(height: PactaSpacing.xs),
                          Text(
                            '云端较新，上传会覆盖这些更新。',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: calloutFg,
                            ),
                          ),
                        ],
                        if (!upload) ...[
                          const SizedBox(height: PactaSpacing.xs),
                          Text(
                            _downloadSafety(localIsNewer),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: calloutFg,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: PactaSpacing.sm),
            Text(
              '设备设置和登录状态不变。',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => _closeWith(null), child: const Text('取消')),
        FilledButton(
          style: isDestructive
              ? pactaDestructiveFilledButtonStyle(context)
              : null,
          onPressed: () => unawaited(session.start()),
          child: Text(actionLabel),
        ),
      ],
    );
  }

  /// 下载方向唯一的安全检查句：先看基线，再结合云端与本机的新旧。
  String _downloadSafety(bool localIsNewer) {
    switch (widget.baseline) {
      case CloudSyncBaselineState.unknown:
        return '无法确认本机是否有未同步修改，请谨慎覆盖。';
      case CloudSyncBaselineState.dirty:
        return '本机有尚未同步的修改，覆盖后无法恢复。';
      case CloudSyncBaselineState.clean:
        return localIsNewer
            ? '本机自上次同步后没有修改，但云端快照比本机旧；下载会回退到较早的数据。'
            : '本机自上次成功同步后没有修改；云端快照较新，可安全更新。';
    }
  }

  AlertDialog _buildProgressDialog(BuildContext context) {
    final session = widget.session;
    final progress = session.progress;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final percent = (progress.fraction.clamp(0.0, 1.0) * 100).round();
    return AlertDialog(
      constraints: const BoxConstraints(maxWidth: 560),
      title: Text(session.upload ? '正在上传到云端' : '正在从云端更新'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LinearProgressIndicator(value: progress.fraction.clamp(0.0, 1.0)),
          const SizedBox(height: PactaSpacing.md),
          Row(
            children: [
              Expanded(
                child: Text(
                  progress.stageLabel,
                  style: theme.textTheme.bodyMedium,
                ),
              ),
              const SizedBox(width: PactaSpacing.sm),
              Text(
                '$percent%',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          if (!progress.cancellable) ...[
            const SizedBox(height: PactaSpacing.sm),
            Text(
              '正在提交数据，请稍候…',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: progress.cancellable ? session.cancel : null,
          child: const Text('取消'),
        ),
        FilledButton.tonal(
          onPressed: () {
            session.detachModal();
            _closeWith(CloudSyncTransferOutcome.backgrounded);
          },
          child: const Text('转入后台'),
        ),
      ],
    );
  }

  AlertDialog _buildErrorDialog(BuildContext context) {
    final session = widget.session;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return AlertDialog(
      constraints: const BoxConstraints(maxWidth: 560),
      title: Text(session.upload ? '上传未完成' : '下载未完成'),
      content: Container(
        padding: const EdgeInsets.all(PactaSpacing.md),
        decoration: BoxDecoration(
          color: colors.errorContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.error_outline,
              size: PactaIconSizes.sm,
              color: colors.onErrorContainer,
            ),
            const SizedBox(width: PactaSpacing.sm),
            Expanded(
              child: Text(
                session.errorMessage ?? '同步未完成，请重试。',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onErrorContainer,
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        if (!widget.sheet)
          TextButton(
            onPressed: () =>
                _closeWith(CloudSyncTransferOutcome.dismissedError),
            child: const Text('关闭'),
          ),
        if (session.retryable)
          FilledButton(
            onPressed: () => unawaited(session.start()),
            child: const Text('重试'),
          ),
      ],
    );
  }
}

/// 用户在操作面板里选中的方向，以及当时读到的两端状态。
///
/// `upload` 为 true 表示上传（用本机覆盖云端）；外层据此沿用原有的覆盖确认、
/// 防重复与冲突检测流程，反馈与执行语义都不变。
class _SnapshotComparisonCard extends StatelessWidget {
  const _SnapshotComparisonCard({
    super.key,
    required this.icon,
    required this.title,
    required this.isNewer,
    required this.children,
  });

  final IconData icon;
  final String title;
  final bool isNewer;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(PactaSpacing.md),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                icon,
                size: PactaIconSizes.sm,
                color: colors.onSurfaceVariant,
              ),
              const SizedBox(width: PactaSpacing.sm),
              Expanded(child: Text(title, style: theme.textTheme.titleSmall)),
              if (isNewer) ...[
                const SizedBox(width: PactaSpacing.sm),
                const PactaStatusBadge(
                  label: '较新',
                  tone: PactaStatusBadgeTone.primary,
                ),
              ],
            ],
          ),
          const SizedBox(height: PactaSpacing.sm),
          ...children,
        ],
      ),
    );
  }
}

/// 把 [AlertDialog] 的标题、内容与底栏动作排成 Android 底部弹层。
///
/// 内容自带滚动容器，这里只负责最大高度、安全间距与动作换行。
