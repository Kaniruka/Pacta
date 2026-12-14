part of 'national_focus_library_page.dart';

class _StrengtheningEntry extends StatelessWidget {
  const _StrengtheningEntry({
    required this.activeLevel,
    required this.levelCount,
    required this.enabled,
    required this.onManage,
  });

  final int? activeLevel;
  final int levelCount;
  final bool enabled;
  final VoidCallback onManage;

  @override
  Widget build(BuildContext context) {
    final current = activeLevel == null ? '基础要求' : '强化等级 $activeLevel';
    return PactaSettingsTile(
      tileKey: const ValueKey('national-focus-editor-strengthening-entry'),
      leadingIcon: Icons.trending_up,
      title: '强化要求',
      subtitle: '当前使用$current，进入调整草稿并随卡片保存',
      statusBadge: PactaStatusBadge(
        label: '$levelCount / $maxNationalFocusStrengtheningLevels 级',
        tone: activeLevel == null
            ? PactaStatusBadgeTone.neutral
            : PactaStatusBadgeTone.primary,
      ),
      enabled: enabled,
      onTap: onManage,
    );
  }
}

class _LibraryCard extends StatelessWidget {
  const _LibraryCard({
    required this.onDetails,
    required this.card,
    required this.onPlace,
    required this.onDelete,
  });

  final NationalFocusCard card;
  final VoidCallback? onPlace;
  final VoidCallback? onDelete;
  final VoidCallback onDetails;

  @override
  Widget build(BuildContext context) {
    return _LibraryCardShell(
      card: card,
      // 整卡是详情入口：读者点标题、规则或留白都进同一个阅读页。
      onTap: onDetails,
      trailing: PactaPopupMenuButton<String>(
        tooltip: '卡片操作',
        onSelected: (value) {
          if (value == 'details') {
            onDetails();
          } else if (value == 'delete') {
            onDelete?.call();
          }
        },
        items: [
          const PactaMenuItem(value: 'details', label: '查看详情'),
          PactaMenuItem(
            value: 'delete',
            label: '删除',
            enabled: onDelete != null,
            destructive: true,
          ),
        ],
      ),
      action: FilledButton.tonalIcon(
        onPressed: onPlace,
        icon: const Icon(Icons.account_tree_outlined, size: PactaIconSizes.sm),
        label: const Text('放入国策树'),
      ),
      compactAction: _compactLibraryAction(onPressed: onPlace, label: '放入国策树'),
    );
  }
}

/// 卡片库外壳：卡片库与已删除列表共用同一套三段式布局。
///
/// [onTap] 为空时（已删除卡片）不包 InkWell；[trailing] 为空时头部右侧改留
/// 16dp 内缘，标题不会因为少一颗按钮而贴边。卡片内容宽度不足 300dp 时底栏
/// 仍保持单排：进度摘要吃满余宽，动作换成 [compactAction]（无图标、收窄
/// 内边距），不再另起一行右对齐。
class _LibraryCardShell extends StatelessWidget {
  const _LibraryCardShell({
    required this.card,
    required this.action,
    required this.compactAction,
    this.onTap,
    this.trailing,
  });

  final NationalFocusCard card;

  /// 内容宽 `>= 300dp` 时使用的主操作（带图标）。
  final Widget action;

  /// 内容宽 `< 300dp` 时使用的紧凑主操作（无图标、收窄内边距）。
  final Widget compactAction;

  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PactaCardHeader(
          title: card.name,
          // 卡片自定义图标：标题旁的紧凑圆形图标井，空值回落默认灯泡。
          leading: NationalFocusCardIconWell(
            iconKey: card.iconKey,
            diameter: PactaIconSizes.lg,
          ),
          titleStyle: theme.textTheme.titleMedium?.copyWith(
            fontWeight: PactaFonts.semibold,
          ),
          padding: EdgeInsets.fromLTRB(
            16,
            8,
            trailing == null ? 16 : 8,
            PactaSpacing.sm,
          ),
          trailing: trailing,
          // 元数据胶囊跟标题同属一个视觉块：只有「含判例」时也不会独占
          // 一整行把卡片拉高；没有元数据时整个副标题槽不占位，标题保持
          // 单行并与图标井、右侧 `⋮` 共享同一条水平中线。
          subtitle: _hasLibraryCardMeta(card)
              ? _LibraryCardMeta(card: card)
              : null,
        ),
        Padding(
          // 与正文和操作行之间的 md 同值：按钮上下各一档 12dp，
          // 卡片底缘不再比按钮上方多出 2dp 的视觉偏移。
          padding: const EdgeInsets.fromLTRB(16, 0, 16, PactaSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 列表只负责识别这张卡：规则最多三行，全文留给详情页，
              // 滚动时不再被长文本撑成一屏一张卡。
              Text(
                card.effectiveAction.isEmpty ? '未设置' : card.effectiveAction,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: PactaSpacing.md),
              // 左右平衡底栏：左侧进度摘要吃满余宽，右侧只留一颗主操作。
              // 窄于 300dp 时只把动作换成紧凑版，不拆成上下两行。
              LayoutBuilder(
                builder: (context, constraints) {
                  final compactProgress = _LibraryCardProgress(card: card);
                  final resolvedAction = constraints.maxWidth >= 300
                      ? action
                      : compactAction;
                  return Row(
                    children: [
                      Expanded(child: compactProgress),
                      const SizedBox(width: PactaSpacing.md),
                      resolvedAction,
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
    return Card(
      clipBehavior: Clip.antiAlias,
      child: onTap == null ? content : InkWell(onTap: onTap, child: content),
    );
  }
}

/// 卡片是否带有任何元数据胶囊（强化档位 / 已内化 / 判例）。
///
/// 三项都不成立时外壳不挂副标题槽：标题保持单行，不与空胶囊槽共享高度。
bool _hasLibraryCardMeta(NationalFocusCard card) {
  final exceptionNotes = card.exceptionNotes?.trim() ?? '';
  return card.activeStrengtheningLevel != null ||
      card.isInternalized ||
      exceptionNotes.isNotEmpty;
}

/// 卡片库外壳的元数据胶囊行：强化档位 / 已内化 / 判例。
///
/// 只在外壳确认存在任一胶囊时挂载（见 `_hasLibraryCardMeta`）：三项都不
/// 成立时整个副标题槽不占位，短卡片不会因为「胶囊槽」被撑出一条空带。
class _LibraryCardMeta extends StatelessWidget {
  const _LibraryCardMeta({required this.card});

  final NationalFocusCard card;

  @override
  Widget build(BuildContext context) {
    final strengtheningLevel = card.activeStrengtheningLevel;
    final hasExceptionNotes = (card.exceptionNotes ?? '').trim().isNotEmpty;
    // 这行胶囊挂在 PactaCardHeader 的标题列里，纵向间距由那一层统一给
    // （标题与胶囊之间 xs），这里不再自己补 bottom，否则会与下方正文之间
    // 空两截。
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      children: [
        if (strengtheningLevel != null)
          PactaStatusBadge(
            label: '强化 $strengtheningLevel 级',
            icon: Icons.trending_up,
            tone: PactaStatusBadgeTone.primary,
          ),
        if (card.isInternalized)
          const PactaStatusBadge(
            label: '已内化',
            icon: Icons.verified_outlined,
            tone: PactaStatusBadgeTone.success,
          ),
        if (hasExceptionNotes)
          const PactaStatusBadge(label: '含判例', icon: Icons.menu_book_outlined),
      ],
    );
  }
}

/// 卡片底栏左侧的等宽摘要 + 4dp 内化轨。
class _LibraryCardProgress extends StatelessWidget {
  const _LibraryCardProgress({required this.card});

  final NationalFocusCard card;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final progress = card.internalizationProgress.clamp(0.0, 100.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '成功日 ${card.successfulDays} 天，内化 ${progress.toStringAsFixed(1)}%',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 6),
        NationalFocusInternalizationBar(card: card, height: 4),
      ],
    );
  }
}

class _DeletedLibraryCard extends StatelessWidget {
  const _DeletedLibraryCard({required this.card, required this.onRestore});

  final NationalFocusCard card;
  final VoidCallback? onRestore;

  @override
  Widget build(BuildContext context) {
    // 已删除列表与卡片库共用同一套三段布局，只把主操作换成恢复；恢复说明
    // 是整页共同前提，统一放在列表上方的固定提示区，不在每张卡片重复。
    return _LibraryCardShell(
      card: card,
      action: FilledButton.tonalIcon(
        onPressed: onRestore,
        icon: const Icon(Icons.restore, size: PactaIconSizes.sm),
        label: const Text('恢复到卡片库'),
      ),
      compactAction: _compactLibraryAction(
        onPressed: onRestore,
        label: '恢复到卡片库',
      ),
    );
  }
}

/// 窄卡片底栏的无图标紧凑动作：保持 40dp 视觉高度，命中区仍由
/// [MaterialTapTargetSize.padded] 撑到 48dp。
Widget _compactLibraryAction({
  required VoidCallback? onPressed,
  required String label,
}) => FilledButton.tonal(
  onPressed: onPressed,
  style: FilledButton.styleFrom(
    padding: const EdgeInsets.symmetric(horizontal: PactaSpacing.md),
    minimumSize: const Size(0, 40),
  ),
  child: Text(label),
);
