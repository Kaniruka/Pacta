part of 'national_focus_group_dialogs.dart';

class NationalFocusGroupFormResult {
  const NationalFocusGroupFormResult({
    required this.draft,
    required this.memberCardIds,
    required this.parentCardId,
    required this.parentGroupId,
    required this.lightUnlitMembers,
  });

  final NationalFocusGroupDraft draft;

  /// 新建时为勾选的成员；编辑时为组当前成员（编辑不换成员）。
  final List<String> memberCardIds;
  final String? parentCardId;
  final String? parentGroupId;

  /// 新建时是否把勾选的已熄灭成员立即点亮。
  final bool lightUnlitMembers;
}

/// 添加成员弹层的返回值。
class NationalFocusGroupAddMemberResult {
  const NationalFocusGroupAddMemberResult({
    required this.cardIds,
    this.lightImmediately = false,
  });

  final List<String> cardIds;

  /// 勾选的已熄灭卡片是否直接点亮；false 表示保留熄灭态加入。
  final bool lightImmediately;
}

/// 移除成员时成员的去向。
enum NationalFocusGroupRemoveTarget {
  /// 留在国策树（升到组原来的父节点下）。
  stayInTree,

  /// 放进卡片库。
  library,
}

/// 父节点下拉里代表"顶层"的哨兵值；真实父键都带 card:/group: 前缀。
const String nationalFocusGroupRootParentKey = 'root';

String nationalFocusGroupCardParentKey(String id) => 'card:$id';

String nationalFocusGroupGroupParentKey(String id) => 'group:$id';

/// 新建国策组：名称、图标、容错项数、父节点与成员多选。
Future<NationalFocusGroupFormResult?> showNationalFocusGroupCreateDialog(
  BuildContext context, {
  required NationalFocusTreeStructure structure,
}) => showDialog<NationalFocusGroupFormResult>(
  context: context,
  builder: (_) =>
      _NationalFocusGroupFormDialog(structure: structure, editGroup: null),
);

/// 编辑国策组：只改元数据与父节点，成员增删走独立入口。
Future<NationalFocusGroupFormResult?> showNationalFocusGroupEditDialog(
  BuildContext context, {
  required NationalFocusTreeStructure structure,
  required NationalFocusGroup group,
}) => showDialog<NationalFocusGroupFormResult>(
  context: context,
  builder: (_) =>
      _NationalFocusGroupFormDialog(structure: structure, editGroup: group),
);

/// 把一张独立卡片升级为国策组：默认继承卡片名称与图标。
Future<NationalFocusGroupDraft?> showNationalFocusUpgradeToGroupDialog(
  BuildContext context, {
  required NationalFocusCard card,
}) => showDialog<NationalFocusGroupDraft>(
  context: context,
  builder: (_) => _NationalFocusUpgradeGroupDialog(card: card),
);

/// 升级表单持有名称控制器：它必须随对话框一起释放，不能在 showDialog 前
/// 创建后无人 dispose。
class _NationalFocusUpgradeGroupDialog extends StatefulWidget {
  const _NationalFocusUpgradeGroupDialog({required this.card});

  final NationalFocusCard card;

  @override
  State<_NationalFocusUpgradeGroupDialog> createState() =>
      _NationalFocusUpgradeGroupDialogState();
}

class _NationalFocusUpgradeGroupDialogState
    extends State<_NationalFocusUpgradeGroupDialog> {
  late final TextEditingController _name;
  late String? _iconKey;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.card.name);
    _iconKey = widget.card.iconKey;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final card = widget.card;
    return AlertDialog(
      scrollable: true,
      title: const Text('升级为国策组'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '「${card.name}」会成为国策组的第一名成员，它原有的下游节点改挂到组下，'
            '之后还可以继续把卡片库或树上的卡片加入这个组。',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: PactaSpacing.lg),
          // 字段顺序与「新建国策组」逐字一致：先名称、再图标。升级是同一张
          // 表单的另一种入口，光标落点与两段间距都不该另起一套。
          TextField(
            key: const ValueKey('national-focus-upgrade-group-name'),
            controller: _name,
            scrollPadding: PactaSpacing.inputScrollPadding,
            maxLength: 40,
            decoration: pactaCardInputDecoration(
              context,
              labelText: '国策组名称',
              contentPadding: pactaFormControlContentPadding,
            ),
          ),
          const SizedBox(height: PactaSpacing.sm),
          NationalFocusGroupIconField(
            iconKey: _iconKey,
            onChanged: (value) => setState(() => _iconKey = value),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          key: const ValueKey('national-focus-upgrade-group-submit'),
          onPressed: () {
            final normalized = _name.text.trim();
            if (normalized.isEmpty) return;
            Navigator.of(
              context,
            ).pop(NationalFocusGroupDraft(name: normalized, iconKey: _iconKey));
          },
          child: const Text('升级为国策组'),
        ),
      ],
    );
  }
}

/// 添加成员：从卡片库或树上的无子卡片中多选。
///
/// 勾选的成员里只要有一张已熄灭卡片，就要求用户显式选择「加入并立即点亮」
/// 还是「加入但暂不点亮」——两种选择在仓储里是完全不同的写路径。
Future<NationalFocusGroupAddMemberResult?> showNationalFocusAddMemberDialog(
  BuildContext context, {
  required NationalFocusTreeStructure structure,
  required NationalFocusGroup group,
}) {
  // 组的祖先链不能再被加进自己的组：组不能出现在自己的子树里。
  final ancestors = {
    for (final ancestor in structure.ancestorsOf(
      NationalFocusTreeNodeRef.group(group),
    ))
      ancestor.id,
  };
  final candidates = structure.groupMemberCandidates(excludeIds: ancestors);
  final parentBlockReason = structure.ancestorBlockReason(
    NationalFocusTreeNodeRef.group(group),
  );
  final parentHealthy = parentBlockReason == null;
  final selected = <String>{};
  var lightImmediately = true;
  return showDialog<NationalFocusGroupAddMemberResult>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, setState) {
        final hasExtinguishedSelection = candidates.any(
          (card) =>
              selected.contains(card.id) &&
              card.state == NationalFocusCardState.extinguished,
        );
        return AlertDialog(
          scrollable: true,
          title: const Text('添加国策组成员'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (candidates.isEmpty)
                const Text('没有可加入的卡片：组成员与仍有下游节点的卡片不能加入。')
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 320),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final card in candidates)
                          PactaSheetOptionTile(
                            tileKey: ValueKey(
                              'national-focus-group-add-member-${card.id}',
                            ),
                            selected: selected.contains(card.id),
                            leading: PactaSheetCheckbox(
                              value: selected.contains(card.id),
                              onChanged: (checked) => setState(() {
                                if (checked ?? false) {
                                  selected.add(card.id);
                                } else {
                                  selected.remove(card.id);
                                }
                              }),
                            ),
                            title: card.name,
                            subtitle: card.isInLibrary ? '来自卡片库' : '来自国策树',
                            onTap: () => setState(() {
                              if (selected.contains(card.id)) {
                                selected.remove(card.id);
                              } else {
                                selected.add(card.id);
                              }
                            }),
                          ),
                      ],
                    ),
                  ),
                ),
              if (hasExtinguishedSelection && parentHealthy) ...[
                const SizedBox(height: PactaSpacing.md),
                Text(
                  '所选卡片中有已熄灭的成员',
                  style: Theme.of(dialogContext).textTheme.titleSmall,
                ),
                const SizedBox(height: PactaSpacing.xxs),
                NationalFocusGroupLitChoice(
                  keyPrefix: 'national-focus-group-add-member',
                  lightImmediately: lightImmediately,
                  onChanged: (value) =>
                      setState(() => lightImmediately = value),
                ),
              ],
              if (hasExtinguishedSelection && !parentHealthy) ...[
                const SizedBox(height: PactaSpacing.md),
                Text(
                  _blockedMembersHint(parentBlockReason),
                  style: Theme.of(dialogContext).textTheme.bodySmall?.copyWith(
                    color: Theme.of(dialogContext).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('取消'),
            ),
            FilledButton(
              key: const ValueKey('national-focus-group-add-member-submit'),
              onPressed: selected.isEmpty
                  ? null
                  : () => Navigator.of(dialogContext).pop(
                      NationalFocusGroupAddMemberResult(
                        cardIds: [...selected],
                        lightImmediately: parentHealthy
                            ? lightImmediately
                            : false,
                      ),
                    ),
              child: const Text('加入国策组'),
            ),
          ],
        );
      },
    ),
  );
}

String _blockedMembersHint(NationalFocusAncestorBlockReason reason) =>
    switch (reason) {
      NationalFocusAncestorBlockReason.extinguished =>
        '上级节点熄灭期间不能点亮组成员，这些卡片会保留熄灭态加入。',
      NationalFocusAncestorBlockReason.pendingTodayConfirmation =>
        '上级节点待今日确认期间不能点亮组成员，这些卡片会保留熄灭态加入。',
    };

/// 移除成员：选择留在国策树还是放进卡片库。
Future<NationalFocusGroupRemoveTarget?> showNationalFocusRemoveMemberDialog(
  BuildContext context, {
  required NationalFocusCard card,
  required NationalFocusGroup group,
}) => showDialog<NationalFocusGroupRemoveTarget>(
  context: context,
  builder: (dialogContext) => AlertDialog(
    scrollable: true,
    title: const Text('移出国策组'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '「${card.name}」将离开国策组「${group.name}」，组的容错项数会自动收敛。',
          style: Theme.of(dialogContext).textTheme.bodyMedium,
        ),
        const SizedBox(height: PactaSpacing.md),
        const Text('移出后放到哪里？'),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(dialogContext).pop(),
        child: const Text('取消'),
      ),
      TextButton(
        key: const ValueKey('national-focus-group-remove-member-library'),
        onPressed: () =>
            Navigator.of(dialogContext)
                .pop(NationalFocusGroupRemoveTarget.library),
        child: const Text('移出并放入卡片库'),
      ),
      FilledButton(
        key: const ValueKey('national-focus-group-remove-member-stay'),
        onPressed: () =>
            Navigator.of(dialogContext)
                .pop(NationalFocusGroupRemoveTarget.stayInTree),
        child: const Text('移出后留在国策树'),
      ),
    ],
  ),
);

/// 级联确认：仓储抛出 [NationalFocusCascadeConfirmationRequired] 后的唯一出口。
Future<bool> showNationalFocusCascadeConfirmationDialog(
  BuildContext context, {
  required String message,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      scrollable: true,
      icon: const Icon(Icons.warning_amber_rounded, size: PactaIconSizes.lg),
      title: const Text('会连带熄灭下游节点'),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('取消'),
        ),
        FilledButton(
          key: const ValueKey('national-focus-group-cascade-confirm'),
          style: pactaDestructiveFilledButtonStyle(dialogContext),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('确认并继续'),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}

/// 解散国策组：成员与组外下游无损升到组原来的父节点。
Future<bool> showNationalFocusDisbandGroupDialog(
  BuildContext context, {
  required NationalFocusGroup group,
  required NationalFocusGroupDerivedMetrics metrics,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      scrollable: true,
      title: const Text('解散国策组？'),
      content: Text(
        '「${group.name}」会解散，${metrics.memberCount} 名成员与组外下游节点一起升到'
        '组原来的父节点，状态与记录都不变。',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('取消'),
        ),
        FilledButton(
          key: const ValueKey('national-focus-group-disband-confirm'),
          style: pactaDestructiveFilledButtonStyle(dialogContext),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('解散国策组'),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}

/// 整支移入卡片库：组、成员与组外下游一起离开国策树。
Future<bool> showNationalFocusMoveGroupBranchDialog(
  BuildContext context, {
  required NationalFocusGroup group,
  required int branchCardCount,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      scrollable: true,
      title: const Text('整支移入卡片库？'),
      content: Text(
        '「${group.name}」及 $branchCardCount 张卡片会一起移入卡片库并解除层级关系。'
        '卡片记录保留，之后需要逐张重新放置和点亮。',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('取消'),
        ),
        FilledButton(
          key: const ValueKey('national-focus-group-move-branch-confirm'),
          style: pactaDestructiveFilledButtonStyle(dialogContext),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('移入卡片库'),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}

/// 组操作失败的清晰呈现：错误原文 + 可执行的下一步。
Future<void> showNationalFocusGroupErrorDialog(
  BuildContext context, {
  required Object error,
  required String hint,
}) => showDialog<void>(
  context: context,
  builder: (dialogContext) => AlertDialog(
    scrollable: true,
    icon: const Icon(Icons.error_outline, size: PactaIconSizes.lg),
    title: const Text('这次改动没有生效'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(formatUserError(error)),
        const SizedBox(height: PactaSpacing.sm),
        Text(
          hint,
          style: Theme.of(dialogContext).textTheme.bodySmall?.copyWith(
            color: Theme.of(dialogContext).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    ),
    actions: [
      FilledButton(
        onPressed: () => Navigator.of(dialogContext).pop(),
        child: const Text('知道了'),
      ),
    ],
  ),
);

/// 「加入并立即点亮」与「加入但暂不点亮」二选一。
class NationalFocusGroupLitChoice extends StatelessWidget {
  const NationalFocusGroupLitChoice({
    super.key,
    required this.keyPrefix,
    required this.lightImmediately,
    required this.onChanged,
  });

  final String keyPrefix;
  final bool lightImmediately;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => RadioGroup<bool>(
    groupValue: lightImmediately,
    onChanged: (value) => onChanged(value ?? true),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PactaSheetOptionTile(
          tileKey: ValueKey('$keyPrefix-light-now'),
          selected: lightImmediately,
          leading: const PactaSheetRadio<bool>(value: true),
          title: '加入并立即点亮',
          subtitle: '上级节点可点亮时，成员加入后立刻算作已点亮。',
          onTap: () => onChanged(true),
        ),
        const SizedBox(height: PactaSpacing.sheetOptionGap),
        PactaSheetOptionTile(
          tileKey: ValueKey('$keyPrefix-keep-unlit'),
          selected: !lightImmediately,
          leading: const PactaSheetRadio<bool>(value: false),
          title: '加入但暂不点亮',
          subtitle: '保留熄灭态加入；若因此超出容错，会再确认一次。',
          onTap: () => onChanged(false),
        ),
      ],
    ),
  );
}

/// 图标选择字段：复用 national_focus_icons.dart 的四套离线图标库。
class NationalFocusGroupIconField extends StatelessWidget {
  const NationalFocusGroupIconField({
    super.key,
    required this.iconKey,
    required this.onChanged,
  });

  final String? iconKey;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      key: const ValueKey('national-focus-group-icon-field'),
      borderRadius: BorderRadius.circular(PactaSpacing.inputRadius),
      onTap: () async {
        FocusManager.instance.primaryFocus?.unfocus();
        final selection = await showNationalFocusIconPicker(
          context,
          selectedKey: iconKey,
        );
        if (selection == null) return;
        onChanged(
          selection == nationalFocusIconResetSelection ? null : selection,
        );
      },
      child: InputDecorator(
        decoration: pactaCardInputDecoration(
          context,
          labelText: '图标',
          contentPadding: pactaFormControlContentPadding,
        ),
        child: Row(
          children: [
            Icon(
              nationalFocusIconData(iconKey),
              size: PactaIconSizes.md,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: PactaSpacing.sm),
            Expanded(
              child: Text(
                nationalFocusIconLabel(iconKey),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyLarge,
              ),
            ),
            const Icon(
              Icons.chevron_right,
              size: PactaIconSizes.compact,
              semanticLabel: '选择图标',
            ),
          ],
        ),
      ),
    );
  }
}
