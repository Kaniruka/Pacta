part of 'national_focus_group_dialogs.dart';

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
    FocusManager.instance.primaryFocus?.unfocus();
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
    FocusManager.instance.primaryFocus?.unfocus();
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
    return PactaTapToDismissKeyboard(
      child: AlertDialog(
        scrollable: true,
        title: Text(editing ? '编辑国策组' : '新建国策组'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              key: const ValueKey('national-focus-group-name-field'),
              controller: _name,
              scrollPadding: PactaSpacing.inputScrollPadding,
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
              borderRadius: BorderRadius.circular(PactaSpacing.inputRadius),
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
                  borderRadius: BorderRadius.circular(PactaSpacing.inputRadius),
                  alignment: AlignmentDirectional.centerStart,
                  style: theme.textTheme.bodyLarge,
                  // 下拉层是模态的：先清掉名称输入框焦点，菜单收起后键盘不会弹回。
                  onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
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
                borderRadius: BorderRadius.circular(PactaSpacing.inputRadius),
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
      ),
    );
  }
}
