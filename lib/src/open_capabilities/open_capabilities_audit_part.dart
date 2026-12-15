part of 'open_capabilities_page.dart';

extension _NationalFocusAiAudit on _NationalFocusAiAnalysisPageState {
  Widget _buildAuditSection(BuildContext context, ColorScheme colors) {
    final theme = Theme.of(context);
    if (_loading) {
      return PactaGroupedList(
        children: [
          Padding(
            padding: PactaSpacing.cardInsets,
            child: Text(
              '正在读取最近记录…',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
        ],
      );
    }
    if (_auditLogs.isEmpty) {
      return PactaGroupedList(
        children: [
          Padding(
            padding: PactaSpacing.cardInsets,
            child: Text(
              '尚无调用记录',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
        ],
      );
    }
    return PactaGroupedList(
      children: [for (final log in _auditLogs) _buildAuditRow(context, log)],
    );
  }

  static final RegExp _legacyFailureRangePattern = RegExp(
    r'^查询失败记录\s+(\d{4}-\d{2}-\d{2})\.\.(\d{4}-\d{2}-\d{2})$',
  );
  static final RegExp _memoryWriteAuditPattern = RegExp(
    r'^写入个人记忆（条目\s+(\d+) 条\s*(?:：(.*))?）$',
  );
  static final RegExp _memoryReadOnDemandPattern = RegExp(
    r'^读取个人记忆条目（按需\s+(\d+) 条\s*(?:：(.*?))?(?:；缺失 \d+ 条)?）$',
  );
  static final RegExp _batchAuditPattern = RegExp(
    r'^批量修改国策（(\d+) 项）(?:：(.*))?$',
  );
  static final RegExp _legacyBatchAuditPattern = RegExp(
    r'^批量执行\s+(\d+) 项\s*(?:：(.*))?$',
  );

  String _formatAuditSummary(String raw) {
    final match = _legacyFailureRangePattern.firstMatch(raw.trim());
    if (match != null) {
      return '查询失败记录（${match.group(1)} 至 ${match.group(2)}）';
    }
    return raw;
  }

  List<String> _splitAuditDetail(String? raw, String separator, int count) {
    final value = raw?.trim();
    if (value == null || value.isEmpty) return const [];
    final items = [
      for (final item in value.split(separator))
        if (item.trim().isNotEmpty) item.trim(),
    ];
    // 标题本身可能含分隔字符；只有切分数与声明数量一致时才按条目编号，
    // 否则保留原文段落，避免编号数与计数胶囊自相矛盾。
    return items.length == count ? items : const [];
  }

  _AuditLogPresentation _presentAuditLog(NationalFocusAiAuditLog log) {
    final raw = _formatAuditSummary(log.summary).trim();
    if (log.isWrite) {
      final memory = _memoryWriteAuditPattern.firstMatch(raw);
      if (memory != null) {
        final details = _splitAuditDetail(
          memory.group(2),
          '；',
          int.parse(memory.group(1)!),
        );
        if (details.isNotEmpty) {
          return _AuditLogPresentation(
            title: '写入个人记忆',
            countLabel: '${memory.group(1)} 条',
            detailItems: details,
          );
        }
        final paragraph = memory.group(2)?.trim();
        if (paragraph != null && paragraph.isNotEmpty) {
          return _AuditLogPresentation(
            title: '写入个人记忆',
            countLabel: '${memory.group(1)} 条',
            detailItems: [paragraph],
          );
        }
      }
      final batch =
          _batchAuditPattern.firstMatch(raw) ??
          _legacyBatchAuditPattern.firstMatch(raw);
      if (batch != null) {
        final details = _splitAuditDetail(
          batch.group(2),
          '；',
          int.parse(batch.group(1)!),
        );
        if (details.isNotEmpty) {
          return _AuditLogPresentation(
            title: '批量修改国策',
            countLabel: '${batch.group(1)} 项',
            detailItems: details,
          );
        }
        final paragraph = batch.group(2)?.trim();
        if (paragraph != null && paragraph.isNotEmpty) {
          return _AuditLogPresentation(
            title: '批量修改国策',
            countLabel: '${batch.group(1)} 项',
            detailItems: [paragraph],
          );
        }
      }
    } else {
      final read = _memoryReadOnDemandPattern.firstMatch(raw);
      if (read != null) {
        final details = _splitAuditDetail(
          read.group(2),
          '；',
          int.parse(read.group(1)!),
        );
        if (details.isNotEmpty) {
          return _AuditLogPresentation(
            title: '读取个人记忆条目',
            countLabel: '${read.group(1)} 条',
            detailItems: details,
          );
        }
        final paragraph = read.group(2)?.trim();
        if (paragraph != null && paragraph.isNotEmpty) {
          return _AuditLogPresentation(
            title: '读取个人记忆条目',
            countLabel: '${read.group(1)} 条',
            detailItems: [paragraph],
          );
        }
      }
    }
    return _AuditLogPresentation(title: raw);
  }

  Widget _buildAuditRow(BuildContext context, NationalFocusAiAuditLog log) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final surfaces = PactaSurfaces.of(context);
    final timeLabel = formatPactaRelativePast(
      log.createdAt,
      timeZoneId: _displayTimeZoneId,
    );
    final presentation = _presentAuditLog(log);
    final hasDetails = presentation.detailItems.isNotEmpty;
    final expanded = hasDetails && _expandedAuditLogIds.contains(log.id);
    final revision = log.snapshotRevision;
    final secondary = revision == null
        ? log.grantLabel
        : '${log.grantLabel}  #$revision';
    final metaStyle = theme.textTheme.bodySmall?.copyWith(
      color: colors.onSurfaceVariant,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final body = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: PactaSpacing.lg,
        vertical: PactaSpacing.md,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _AuditKindIcon(isWrite: log.isWrite),
              const SizedBox(width: PactaSpacing.md),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  presentation.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: PactaFonts.medium,
                                  ),
                                ),
                              ),
                              if (presentation.countLabel != null) ...[
                                const SizedBox(width: PactaSpacing.xs),
                                _AuditCountChip(
                                  key: ValueKey(
                                    'national-focus-ai-audit-count-${log.id}',
                                  ),
                                  label: presentation.countLabel!,
                                  expanded: expanded,
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: PactaSpacing.sm),
                        Text(timeLabel, style: metaStyle),
                      ],
                    ),
                    const SizedBox(height: PactaSpacing.xs),
                    Text(
                      secondary,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: metaStyle,
                    ),
                  ],
                ),
              ),
            ],
          ),
          // 详情区高度与胶囊上的旋转箭头共用同一条 220ms 曲线：展开时
          // 分隔线与明细一起推开，收起时一起收拢，不再整块硬切。
          AnimatedSize(
            duration: PactaMotion.expandDuration,
            curve: PactaMotion.curve,
            alignment: Alignment.topCenter,
            child: expanded
                ? Padding(
                    padding: const EdgeInsets.only(top: PactaSpacing.sm),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border(
                          top: BorderSide(color: surfaces.hairline),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.only(top: PactaSpacing.sm),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final item in presentation.detailItems)
                              Padding(
                                padding: const EdgeInsets.only(
                                  bottom: PactaSpacing.xs,
                                ),
                                child: Text(
                                  item,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
    final key = ValueKey('national-focus-ai-audit-${log.id}');
    if (!hasDetails) return KeyedSubtree(key: key, child: body);
    return InkWell(
      key: key,
      onTap: () => updateState(() {
        if (!_expandedAuditLogIds.remove(log.id)) {
          _expandedAuditLogIds.add(log.id);
        }
      }),
      child: body,
    );
  }
}
