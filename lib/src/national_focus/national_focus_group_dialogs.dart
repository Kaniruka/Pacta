import 'package:flutter/material.dart';

import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../theme/pacta_surfaces.dart';
import '../ui/pacta_error_text.dart';
import 'national_focus_group_widgets.dart';
import 'national_focus_icons.dart';
import 'national_focus_models.dart';
import 'national_focus_shared_widgets.dart';

/// 新建 / 编辑国策组表单的返回值。
///
/// 界面只收集用户的选择，业务校验（容错收敛、父节点合法性、级联确认）仍由
/// 仓储执行：表单返回的是一份意图，不是一次已经成立的结构改动。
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
}) {
  final name = TextEditingController(text: card.name);
  var iconKey = card.iconKey;
  return showDialog<NationalFocusGroupDraft>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, setState) => AlertDialog(
        scrollable: true,
        title: const Text('升级为国策组'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '「${card.name}」会成为国策组的第一名成员，它原有的下游节点改挂到组下，'
              '之后还可以继续把卡片库或树上的卡片加入这个组。',
              style: Theme.of(dialogContext).textTheme.bodyMedium,
            ),
            const SizedBox(height: PactaSpacing.lg),
            // 字段顺序与「新建国策组」逐字一致：先名称、再图标。升级是同一张
            // 表单的另一种入口，光标落点与两段间距都不该另起一套。
            TextField(
              key: const ValueKey('national-focus-upgrade-group-name'),
              controller: name,
              maxLength: 40,
              decoration: pactaCardInputDecoration(
                dialogContext,
                labelText: '国策组名称',
                contentPadding: pactaFormControlContentPadding,
              ),
            ),
            const SizedBox(height: PactaSpacing.sm),
            NationalFocusGroupIconField(
              iconKey: iconKey,
              onChanged: (value) => setState(() => iconKey = value),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('取消'),
          ),
          FilledButton(
            key: const ValueKey('national-focus-upgrade-group-submit'),
            onPressed: () {
              final normalized = name.text.trim();
              if (normalized.isEmpty) return;
              Navigator.of(dialogContext).pop(
                NationalFocusGroupDraft(name: normalized, iconKey: iconKey),
              );
            },
            child: const Text('升级为国策组'),
          ),
        ],
      ),
    ),
  );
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
                          CheckboxListTile(
                            key: ValueKey(
                              'national-focus-group-add-member-${card.id}',
                            ),
                            value: selected.contains(card.id),
                            contentPadding: EdgeInsets.zero,
                            controlAffinity: ListTileControlAffinity.leading,
                            title: Text(
                              card.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              card.isInLibrary ? '来自卡片库' : '来自国策树',
                            ),
                            onChanged: (checked) => setState(() {
                              if (checked ?? false) {
                                selected.add(card.id);
                              } else {
                                selected.remove(card.id);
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
        const SizedBox(height: PactaSpacing.md),
        Text(hint, style: Theme.of(dialogContext).textTheme.bodySmall),
      ],
    ),
    actions: [
      TextButton(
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
        RadioListTile<bool>(
          key: ValueKey('$keyPrefix-light-now'),
          value: true,
          contentPadding: EdgeInsets.zero,
          title: const Text('加入并立即点亮'),
          subtitle: const Text('上级节点可点亮时，成员加入后立刻算作已点亮。'),
        ),
        RadioListTile<bool>(
          key: ValueKey('$keyPrefix-keep-unlit'),
          value: false,
          contentPadding: EdgeInsets.zero,
          title: const Text('加入但暂不点亮'),
          subtitle: const Text('保留熄灭态加入；若因此超出容错，会再确认一次。'),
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
      borderRadius: BorderRadius.circular(12),
      onTap: () async {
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

BoxConstraints _groupPickerSheetConstraints(BuildContext context) {
  final media = MediaQuery.of(context);
  final usableHeight = media.size.height - media.viewPadding.top;
  return BoxConstraints(maxHeight: usableHeight * 0.8);
}

/// 二级成员选择器：卡片库与国策树两条来源在一张可筛选的长列表里多选。
///
/// 新建国策组的对话框只保留一个与其它控件等高的「成员」字段，真正的勾选搬到
/// 这里：列表可以整屏滚动，筛选让「库里熄灭的卡」与「树上没下游的卡」不再
/// 混在一列里靠副标题辨认。
Future<Set<String>> showNationalFocusGroupMemberPickerSheet(
  BuildContext context, {
  required List<NationalFocusCard> candidates,
  required Set<String> selected,
  bool requireAtLeastOne = true,
}) => showModalBottomSheet<Set<String>>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  constraints: _groupPickerSheetConstraints(context),
  builder: (sheetContext) => SafeArea(
    top: false,
    child: _NationalFocusGroupMemberPicker(
      candidates: candidates,
      selected: selected,
      requireAtLeastOne: requireAtLeastOne,
    ),
  ),
).then((value) => value ?? selected);

/// 父节点选择器：与成员选择器共用同一套底部抽屉高度与避让规则。
Future<String?> showNationalFocusGroupParentPickerSheet(
  BuildContext context, {
  required List<NationalFocusTreeNodeRef> options,
  required String selectedKey,
}) => showModalBottomSheet<String>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  constraints: _groupPickerSheetConstraints(context),
  builder: (sheetContext) {
    final theme = Theme.of(sheetContext);
    final colors = theme.colorScheme;
    final itemCount = options.length + 1;
    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, PactaSpacing.sm),
            child: Text('选择父节点', style: theme.textTheme.titleLarge),
          ),
          Flexible(
            child: ListView.separated(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 20),
              itemCount: itemCount,
              separatorBuilder: (_, _) =>
                  const SizedBox(height: PactaSpacing.xxs),
              itemBuilder: (context, index) {
                final String optionKey;
                final String label;
                final IconData icon;
                final ValueKey<String> tileKey;
                if (index == 0) {
                  optionKey = nationalFocusGroupRootParentKey;
                  label = '顶层（根）';
                  icon = Icons.account_tree_outlined;
                  tileKey = const ValueKey(
                    'national-focus-group-parent-option-root',
                  );
                } else {
                  final ref = options[index - 1];
                  optionKey = ref.isCard
                      ? nationalFocusGroupCardParentKey(ref.id)
                      : nationalFocusGroupGroupParentKey(ref.id);
                  label = ref.isCard ? '国策卡「${ref.name}」' : '国策组「${ref.name}」';
                  icon = ref.isCard
                      ? nationalFocusIconData(ref.card?.iconKey)
                      : Icons.workspaces_outline;
                  tileKey = ValueKey(
                    'national-focus-group-parent-option-'
                    '${ref.isCard ? 'card' : 'group'}-${ref.id}',
                  );
                }
                final isSelected = optionKey == selectedKey;
                return ListTile(
                  key: tileKey,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  selected: isSelected,
                  selectedTileColor: colors.secondaryContainer.withValues(
                    alpha: 0.65,
                  ),
                  selectedColor: colors.onSecondaryContainer,
                  leading: Icon(icon, size: PactaIconSizes.md),
                  title: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: isSelected
                      ? Icon(
                          Icons.check,
                          size: PactaIconSizes.compact,
                          color: colors.primary,
                        )
                      : null,
                  onTap: () => Navigator.of(sheetContext).pop(optionKey),
                );
              },
            ),
          ),
        ],
      ),
    );
  },
);

enum _MemberSourceFilter { all, library, tree }

class _NationalFocusGroupMemberPicker extends StatefulWidget {
  const _NationalFocusGroupMemberPicker({
    required this.candidates,
    required this.selected,
    required this.requireAtLeastOne,
  });

  final List<NationalFocusCard> candidates;
  final Set<String> selected;
  final bool requireAtLeastOne;

  @override
  State<_NationalFocusGroupMemberPicker> createState() =>
      _NationalFocusGroupMemberPickerState();
}

class _NationalFocusGroupMemberPickerState
    extends State<_NationalFocusGroupMemberPicker> {
  late final Set<String> _selected = {...widget.selected};
  _MemberSourceFilter _filter = _MemberSourceFilter.all;

  int get _libraryCount =>
      widget.candidates.where((card) => card.isInLibrary).length;

  int get _treeCount =>
      widget.candidates.where((card) => !card.isInLibrary).length;

  List<NationalFocusCard> get _visible => switch (_filter) {
    _MemberSourceFilter.all => widget.candidates,
    _MemberSourceFilter.library =>
      widget.candidates
          .where((card) => card.isInLibrary)
          .toList(growable: false),
    _MemberSourceFilter.tree =>
      widget.candidates
          .where((card) => !card.isInLibrary)
          .toList(growable: false),
  };

  String _countLabel(String label, int count) => '$label ($count)';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final candidates = widget.candidates;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('选择国策组成员', style: theme.textTheme.titleLarge),
              const SizedBox(height: PactaSpacing.sm),
              Wrap(
                spacing: PactaSpacing.sm,
                runSpacing: PactaSpacing.xs,
                children: [
                  for (final entry in [
                    (_MemberSourceFilter.all, '全部', candidates.length),
                    (_MemberSourceFilter.library, '卡片库', _libraryCount),
                    (_MemberSourceFilter.tree, '国策树', _treeCount),
                  ])
                    ChoiceChip(
                      key: ValueKey(
                        'national-focus-group-member-source-${entry.$1.name}',
                      ),
                      label: Text(_countLabel(entry.$2, entry.$3)),
                      selected: _filter == entry.$1,
                      onSelected: (_) => setState(() => _filter = entry.$1),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: PactaSpacing.sm),
        Flexible(
          child: candidates.isEmpty
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                  child: Text(
                    '暂无可加入的卡片',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                )
              : ListView.builder(
                  shrinkWrap: true,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  itemCount: _visible.length,
                  itemBuilder: (context, index) {
                    final card = _visible[index];
                    return CheckboxListTile(
                      key: ValueKey(
                        'national-focus-group-member-option-${card.id}',
                      ),
                      value: _selected.contains(card.id),
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: Text(
                        card.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        card.isInLibrary ? '来自卡片库' : '来自国策树（无下游节点）',
                      ),
                      onChanged: (checked) => setState(() {
                        if (checked ?? false) {
                          _selected.add(card.id);
                        } else {
                          _selected.remove(card.id);
                        }
                      }),
                    );
                  },
                ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, PactaSpacing.sm, 20, 20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(widget.selected),
                child: const Text('取消'),
              ),
              const SizedBox(width: PactaSpacing.sm),
              FilledButton(
                key: const ValueKey(
                  'national-focus-group-member-picker-confirm',
                ),
                onPressed: widget.requireAtLeastOne && _selected.isEmpty
                    ? null
                    : () => Navigator.of(context).pop(<String>{..._selected}),
                child: Text('确认（已选 ${_selected.length} 张）'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _NationalFocusGroupFormDialog extends StatefulWidget {
  const _NationalFocusGroupFormDialog({
    required this.structure,
    required this.editGroup,
  });

  final NationalFocusTreeStructure structure;
  final NationalFocusGroup? editGroup;

  @override
  State<_NationalFocusGroupFormDialog> createState() =>
      _NationalFocusGroupFormDialogState();
}

class _NationalFocusGroupFormDialogState
    extends State<_NationalFocusGroupFormDialog> {
  late final TextEditingController _name;
  String? _iconKey;
  String? _parentKey;
  late int _allowedFailures;
  bool _lightUnlitMembers = true;
  final Set<String> _selected = {};

  @override
  void initState() {
    super.initState();
    final group = widget.editGroup;
    _name = TextEditingController(text: group?.name ?? '');
    _iconKey = group?.iconKey;
    _parentKey = _initialParentKey();
    _allowedFailures = group?.allowedFailures ?? 1;
    if (group != null) {
      for (final member in widget.structure.membersOf(group.id)) {
        _selected.add(member.id);
      }
    }
  }

  String? _initialParentKey() {
    final group = widget.editGroup;
    if (group == null) return null;
    final parentCardId = group.parentCardId;
    if (parentCardId != null) {
      return nationalFocusGroupCardParentKey(parentCardId);
    }
    final parentGroupId = group.parentGroupId;
    if (parentGroupId != null) {
      return nationalFocusGroupGroupParentKey(parentGroupId);
    }
    return null;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  /// 编辑时排除自身与自身后代，避免把组挂到自己的子树下面。
  Set<String> get _excludedIds {
    final group = widget.editGroup;
    if (group == null) return const {};
    return {
      group.id,
      ...widget.structure.descendantIds(NationalFocusTreeNodeRef.group(group)),
    };
  }

  List<NationalFocusTreeNodeRef> get _parentOptions =>
      widget.structure.parentCandidates(exclude: _excludedIds);

  List<NationalFocusCard> get _memberCandidates {
    final group = widget.editGroup;
    final ancestors = group == null
        ? const <String>{}
        : {
            for (final ancestor in widget.structure.ancestorsOf(
              NationalFocusTreeNodeRef.group(group),
            ))
              ancestor.id,
          };
    return widget.structure.groupMemberCandidates(excludeIds: ancestors);
  }

  String? get _parentCardId {
    final key = _parentKey;
    if (key == null || !key.startsWith('card:')) return null;
    return key.substring('card:'.length);
  }

  String? get _parentGroupId {
    final key = _parentKey;
    if (key == null || !key.startsWith('group:')) return null;
    return key.substring('group:'.length);
  }

  /// 所选父节点及其祖先里有没有熄灭或待今日确认的卡片或组：决定"立即点亮"是否可选。
  NationalFocusAncestorBlockReason? get _parentBlockReason {
    final cardId = _parentCardId;
    final groupId = _parentGroupId;
    if (cardId == null && groupId == null) return null;
    final NationalFocusTreeNodeRef parentRef;
    final NationalFocusCardState ownState;
    if (cardId != null) {
      final card = widget.structure.cardsById[cardId];
      if (card == null) return null;
      parentRef = NationalFocusTreeNodeRef.card(card);
      ownState = card.state;
    } else {
      final group = widget.structure.groupsById[groupId];
      if (group == null) return null;
      parentRef = NationalFocusTreeNodeRef.group(group);
      ownState = widget.structure.metricsOf(group.id).derivedState;
    }
    if (ownState == NationalFocusCardState.extinguished) {
      return NationalFocusAncestorBlockReason.extinguished;
    }
    final ancestorReason = widget.structure.ancestorBlockReason(parentRef);
    if (ancestorReason == NationalFocusAncestorBlockReason.extinguished) {
      return NationalFocusAncestorBlockReason.extinguished;
    }
    if (ownState == NationalFocusCardState.pendingTodayConfirmation ||
        ancestorReason ==
            NationalFocusAncestorBlockReason.pendingTodayConfirmation) {
      return NationalFocusAncestorBlockReason.pendingTodayConfirmation;
    }
    return null;
  }

  bool get _parentHealthy => _parentBlockReason == null;

  bool get _hasExtinguishedSelection => _memberCandidates.any(
    (card) =>
        _selected.contains(card.id) &&
        card.state == NationalFocusCardState.extinguished,
  );

  String get _parentFieldLabel {
    final cardId = _parentCardId;
    if (cardId != null) {
      final card = widget.structure.cardsById[cardId];
      if (card != null) return '国策卡「${card.name}」';
    }
    final groupId = _parentGroupId;
    if (groupId != null) {
      final group = widget.structure.groupsById[groupId];
      if (group != null) return '国策组「${group.name}」';
    }
    return '顶层（根）';
  }

  Future<void> _pickParent() async {
    final picked = await showNationalFocusGroupParentPickerSheet(
      context,
      options: _parentOptions,
      selectedKey: _parentKey ?? nationalFocusGroupRootParentKey,
    );
    if (!mounted || picked == null) return;
    setState(() {
      _parentKey = picked == nationalFocusGroupRootParentKey ? null : picked;
    });
  }

  /// 成员字段的折叠文案：空态给下一步指令，已选给出可扫读的前几张名字。
  ///
  /// 空态只有一行：「至少 1 张」这条规则已经写在字段标签上，值里再抄一遍
  /// 会把这枚输入框撑成两行，与它上面四个等高的控件对不齐。名称预览最多取
  /// 3 张并补「等」，其余计数由「已选 N 张」承担。
  String get _memberFieldLabel {
    if (_selected.isEmpty) {
      return _memberCandidates.isEmpty ? '暂无可加入的卡片' : '请选择成员卡片';
    }
    final byId = {for (final card in _memberCandidates) card.id: card.name};
    final names = [
      for (final id in _selected)
        if (byId[id] != null) byId[id]!,
    ];
    final preview = names.take(3).join('、');
    final suffix = names.length > 3 ? ' 等' : '';
    return '已选 ${_selected.length} 张：$preview$suffix';
  }

  /// 打开二级成员选择器；返回的集合直接替换当前选择。
  Future<void> _pickMembers() async {
    final picked = await showNationalFocusGroupMemberPickerSheet(
      context,
      candidates: _memberCandidates,
      selected: _selected,
    );
    if (!mounted) return;
    setState(() {
      _selected
        ..clear()
        ..addAll(picked);
      // 容错项数跟着成员数收敛：删除成员后不能保留一个超过上限的旧值。
      _allowedFailures = effectiveNationalFocusAllowedFailures(
        _allowedFailures,
        _selected.isEmpty ? 1 : _selected.length,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final editing = widget.editGroup != null;
    final candidates = _memberCandidates;
    // 容错项数的可选上限与最终落库口径一致：0..max(0, 成员数 - 1)。
    final memberCount = _selected.isEmpty ? 1 : _selected.length;
    final maxAllowedFailures = effectiveNationalFocusAllowedFailures(
      memberCount - 1,
      memberCount,
    );
    final allowedFailures = effectiveNationalFocusAllowedFailures(
      _allowedFailures,
      memberCount,
    );
    return AlertDialog(
      scrollable: true,
      title: Text(editing ? '编辑国策组' : '新建国策组'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: const ValueKey('national-focus-group-name-field'),
            controller: _name,
            autofocus: true,
            maxLength: 40,
            onChanged: (_) => setState(() {}),
            decoration: pactaCardInputDecoration(
              context,
              labelText: '国策组名称',
              hintText: '例如：晨间习惯',
              contentPadding: pactaFormControlContentPadding,
            ),
          ),
          const SizedBox(height: PactaSpacing.sm),
          NationalFocusGroupIconField(
            iconKey: _iconKey,
            onChanged: (value) => setState(() => _iconKey = value),
          ),
          const SizedBox(height: PactaSpacing.md),
          InkWell(
            key: const ValueKey('national-focus-group-parent-field'),
            borderRadius: BorderRadius.circular(12),
            onTap: _pickParent,
            child: InputDecorator(
              decoration: pactaCardInputDecoration(
                context,
                labelText: '父节点',
                contentPadding: pactaFormControlContentPadding,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _parentFieldLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyLarge,
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right,
                    size: PactaIconSizes.compact,
                    semanticLabel: '选择父节点',
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: PactaSpacing.md),
          InputDecorator(
            decoration: pactaCardInputDecoration(
              context,
              labelText: '容错项数',
              helperText: '0 表示需要全部成员点亮；最多允许成员数减一项熄灭。',
              contentPadding: pactaFormControlContentPadding,
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<int>(
                key: const ValueKey(
                  'national-focus-group-allowed-failures-field',
                ),
                value: allowedFailures,
                isExpanded: true,
                isDense: true,
                iconSize: PactaIconSizes.md,
                dropdownColor:
                    theme.extension<PactaSurfaces>()?.card ?? colors.surface,
                borderRadius: BorderRadius.circular(12),
                alignment: AlignmentDirectional.centerStart,
                style: theme.textTheme.bodyLarge,
                items: [
                  for (var value = 0; value <= maxAllowedFailures; value++)
                    DropdownMenuItem<int>(
                      value: value,
                      child: Text(value == 0 ? '需全亮（容错 0 项）' : '容错 $value 项'),
                    ),
                ],
                onChanged: (value) =>
                    setState(() => _allowedFailures = value ?? 0),
              ),
            ),
          ),
          if (!editing) ...[
            const SizedBox(height: PactaSpacing.md),
            // 成员不再内联铺开一整列复选框：对话框只保留一个与其它控件等高
            // 的可点字段，真正的多选放到二级弹层，窄屏上表单不再被成员列表
            // 撑成一页滚动。
            InkWell(
              key: const ValueKey('national-focus-group-members-field'),
              borderRadius: BorderRadius.circular(12),
              onTap: candidates.isEmpty ? null : _pickMembers,
              child: InputDecorator(
                decoration: pactaCardInputDecoration(
                  context,
                  labelText: '成员（至少 1 张）',
                  contentPadding: pactaFormControlContentPadding,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _memberFieldLabel,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: _selected.isEmpty
                              ? colors.onSurfaceVariant
                              : colors.onSurface,
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right,
                      size: PactaIconSizes.compact,
                    ),
                  ],
                ),
              ),
            ),
            if (_hasExtinguishedSelection && _parentHealthy) ...[
              const SizedBox(height: PactaSpacing.md),
              Text('所选卡片中有已熄灭的成员', style: theme.textTheme.titleSmall),
              const SizedBox(height: PactaSpacing.xxs),
              NationalFocusGroupLitChoice(
                keyPrefix: 'national-focus-group-create',
                lightImmediately: _lightUnlitMembers,
                onChanged: (value) =>
                    setState(() => _lightUnlitMembers = value),
              ),
            ],
            if (_hasExtinguishedSelection && _parentBlockReason != null) ...[
              const SizedBox(height: PactaSpacing.md),
              Text(
                _blockedMembersHint(_parentBlockReason!),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          key: const ValueKey('national-focus-group-submit'),
          onPressed:
              _name.text.trim().isEmpty || (!editing && _selected.isEmpty)
              ? null
              : () => Navigator.of(context).pop(
                  NationalFocusGroupFormResult(
                    draft: NationalFocusGroupDraft(
                      name: _name.text,
                      iconKey: _iconKey,
                      allowedFailures: allowedFailures,
                    ),
                    memberCardIds: [..._selected],
                    parentCardId: _parentCardId,
                    parentGroupId: _parentGroupId,
                    lightUnlitMembers: _parentHealthy
                        ? _lightUnlitMembers
                        : false,
                  ),
                ),
          child: Text(editing ? '保存' : '新建国策组'),
        ),
      ],
    );
  }
}
