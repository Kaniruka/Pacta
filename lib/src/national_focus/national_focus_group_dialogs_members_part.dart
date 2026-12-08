part of 'national_focus_group_dialogs.dart';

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

  String _countLabel(String label, int count) => '$label（$count）';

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
