part of 'national_focus_tree_page.dart';

extension _NationalFocusTreeGroupActions on _NationalFocusTreePageState {
  /// 组头 / 组成员两条入口共用的组操作弹层。
  ///
  /// [structureOverride] 用于刚写完库、流还没把新结构送到界面的场景（例如
  /// 升级为国策组之后立刻打开弹层）。
  Future<void> _openGroupActions(
    NationalFocusGroup group, {
    NationalFocusTreeStructure? structureOverride,
  }) async {
    final structure = structureOverride ?? _structure();
    final members = structure.membersOf(group.id);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      constraints: _nationalFocusSheetConstraints(context),
      builder: (sheetContext) => SafeArea(
        top: false,
        child: _GroupActionsSheet(
          group: group,
          metrics: structure.metricsOf(group.id),
          memberCount: members.length,
          busy: _busyGroupIds.contains(group.id),
          onEdit: () async {
            Navigator.of(sheetContext).pop();
            await _editGroup(group);
          },
          onManageMembers: () async {
            Navigator.of(sheetContext).pop();
            await _openGroupMembersPage(group);
          },
          onDisband: () async {
            Navigator.of(sheetContext).pop();
            await _disbandGroup(group);
          },
          onMoveBranchToLibrary: () async {
            Navigator.of(sheetContext).pop();
            await _moveGroupBranchToLibrary(group);
          },
        ),
      ),
    );
  }

  Future<void> _openGroupMembersPage(NationalFocusGroup group) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => NationalFocusGroupMembersPage(
          repository: widget.repository,
          groupId: group.id,
          onAddMember: _addGroupMember,
          onRemoveMember: _removeMemberFromGroup,
          onOpenMember: (card, structure) => _openNodeActions(
            card: card,
            ancestorBlockReason: structure.ancestorBlockReason(
              NationalFocusTreeNodeRef.card(card),
            ),
            cascadeSourceLabel: _cascadeSourceLabelOf(card, structure),
          ),
        ),
      ),
    );
  }

  Future<void> _editGroup(NationalFocusGroup group) async {
    final result = await showNationalFocusGroupEditDialog(
      context,
      structure: _structure(),
      group: group,
    );
    if (result == null || !mounted) return;
    if (!_busyGroupIds.add(group.id)) return;
    updateState(() => _error = null);
    try {
      await _runWithCascadeConfirmation(
        (confirmDownstreamCascade) => widget.repository.updateGroup(
          groupId: group.id,
          draft: result.draft,
          parentCardId: result.parentCardId,
          parentGroupId: result.parentGroupId,
          clearParent:
              result.parentCardId == null && result.parentGroupId == null,
          confirmDownstreamCascade: confirmDownstreamCascade,
        ),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('国策组已更新。')));
    } catch (error) {
      if (mounted) updateState(() => _error = formatUserError(error));
    } finally {
      _busyGroupIds.remove(group.id);
      if (mounted) updateState(() {});
    }
  }

  /// 添加成员：逐张走 addCardToGroup。
  ///
  /// 勾选的已熄灭卡片若选择「加入但暂不点亮」，且因此让组超出容错并带走
  /// 点亮/待确认的下游，仓储会抛级联确认信号；这里确认后带
  /// `confirmDownstreamCascade: true` 重试同一张卡片。
  Future<void> _addGroupMember(NationalFocusGroup group) async {
    final result = await showNationalFocusAddMemberDialog(
      context,
      structure: _structure(),
      group: group,
    );
    if (result == null || !mounted || result.cardIds.isEmpty) return;
    if (!_busyGroupIds.add(group.id)) return;
    updateState(() => _error = null);
    try {
      for (final cardId in result.cardIds) {
        await _runWithCascadeConfirmation(
          (confirmDownstreamCascade) => widget.repository.addCardToGroup(
            cardId: cardId,
            groupId: group.id,
            lightImmediately: result.lightImmediately,
            confirmDownstreamCascade: confirmDownstreamCascade,
          ),
        );
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('已把 ${result.cardIds.length} 张卡片加入国策组「${group.name}」。'),
        ),
      );
    } catch (error) {
      if (mounted) updateState(() => _error = formatUserError(error));
    } finally {
      _busyGroupIds.remove(group.id);
      if (mounted) updateState(() {});
    }
  }

  Future<void> _removeMemberFromGroup(
    NationalFocusGroup group,
    NationalFocusCard card,
  ) async {
    final target = await showNationalFocusRemoveMemberDialog(
      context,
      card: card,
      group: group,
    );
    if (target == null || !mounted) return;
    if (!_busyGroupIds.add(group.id)) return;
    updateState(() => _error = null);
    try {
      await widget.repository.removeCardFromGroup(
        cardId: card.id,
        moveToLibrary: target == NationalFocusGroupRemoveTarget.library,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('已把「${card.name}」移出国策组。')));
    } catch (error) {
      if (!mounted) return;
      // 移除被下游点亮节点挡住时，仓储给的是可执行的中文说明；这里额外
      // 补一条下一步，账户不必自己猜该先做什么。
      if (error is StateError) {
        await showNationalFocusGroupErrorDialog(
          context,
          error: error,
          hint: '可以先熄灭下游节点、点亮其余成员，或把整支移入卡片库后再调整。',
        );
        if (mounted) updateState(() {});
      } else {
        updateState(() => _error = formatUserError(error));
      }
    } finally {
      _busyGroupIds.remove(group.id);
      if (mounted) updateState(() {});
    }
  }

  Future<void> _disbandGroup(NationalFocusGroup group) async {
    final confirmed = await showNationalFocusDisbandGroupDialog(
      context,
      group: group,
      metrics: _structure().metricsOf(group.id),
    );
    if (!confirmed || !mounted) return;
    if (!_busyGroupIds.add(group.id)) return;
    updateState(() => _error = null);
    try {
      await widget.repository.disbandGroup(group.id);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('已解散国策组「${group.name}」，成员已上移。')));
    } catch (error) {
      if (mounted) updateState(() => _error = formatUserError(error));
    } finally {
      _busyGroupIds.remove(group.id);
      if (mounted) updateState(() {});
    }
  }

  Future<void> _moveGroupBranchToLibrary(NationalFocusGroup group) async {
    final structure = _structure();
    final branchCards = <String>{
      for (final member in structure.membersOf(group.id)) member.id,
    };
    for (final id in structure.descendantIds(
      NationalFocusTreeNodeRef.group(group),
    )) {
      if (structure.cardsById.containsKey(id)) branchCards.add(id);
    }
    final confirmed = await showNationalFocusMoveGroupBranchDialog(
      context,
      group: group,
      branchCardCount: branchCards.length,
    );
    if (!confirmed || !mounted) return;
    if (!_busyGroupIds.add(group.id)) return;
    updateState(() => _error = null);
    try {
      await widget.repository.moveGroupBranchToLibrary(group.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '已把国策组「${group.name}」及 ${branchCards.length} 张卡片移入卡片库。',
          ),
        ),
      );
    } catch (error) {
      if (mounted) updateState(() => _error = formatUserError(error));
    } finally {
      _busyGroupIds.remove(group.id);
      if (mounted) updateState(() {});
    }
  }

  /// 捕获 [NationalFocusCascadeConfirmationRequired] 并给出唯一的确认出口。
  ///
  /// 用户确认后带 `confirmDownstreamCascade: true` 重试同一个写操作；取消则
  /// 原样把异常交回调用方，结构保持未改动。
  Future<T> _runWithCascadeConfirmation<T>(
    Future<T> Function(bool confirmDownstreamCascade) action,
  ) async {
    try {
      return await action(false);
    } on NationalFocusCascadeConfirmationRequired catch (error) {
      if (!mounted) rethrow;
      final confirmed = await showNationalFocusCascadeConfirmationDialog(
        context,
        message: formatUserError(error),
      );
      if (!confirmed) rethrow;
      return action(true);
    }
  }

  Future<void> _openLibrary({String? parentId}) async {
    final card = await Navigator.of(context).push<NationalFocusCard>(
      MaterialPageRoute<NationalFocusCard>(
        builder: (_) => NationalFocusCardLibraryPage(
          repository: widget.repository,
          selectCreatedCard: parentId != null,
          displayTimeZoneId: _displayTimeZoneId,
          scheduleRepository: widget.scheduleRepository,
          scheduleGoals: _scheduleGoals,
        ),
      ),
    );
    if (!mounted || card == null) return;
    if (parentId != null) {
      await _placeCard(card, parentId);
      return;
    }
    updateState(() {
      _placementCard = card;
      _error = null;
    });
  }

  void _beginPlacement(NationalFocusCard card) {
    updateState(() {
      _placementCard = card;
      _error = null;
    });
  }

  Future<void> _placeAt(String? parentId) async {
    final card = _placementCard;
    if (card == null) return;
    await _placeCard(card, parentId);
  }

  /// 放置模式：把当前卡片挂到所选国策组下面（placeCard 的 parentGroupId）。
  Future<void> _placeAtGroup(String groupId) async {
    final card = _placementCard;
    if (card == null) return;
    await _placeCard(card, null, parentGroupId: groupId);
  }

  Future<void> _placeCard(
    NationalFocusCard card,
    String? parentId, {
    String? parentGroupId,
  }) async {
    updateState(() => _error = null);
    try {
      await widget.repository.placeCard(
        cardId: card.id,
        parentId: parentId,
        parentGroupId: parentGroupId,
      );
      final placedCard = await widget.repository.getCard(card.id);
      if (!mounted) return;
      updateState(() => _placementCard = null);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${parentId == null && parentGroupId == null ? '已放到顶层' : '已放置到所选父节点下'}；'
            '${switch (placedCard.state) {
              NationalFocusCardState.extinguished => '请手动点亮。',
              NationalFocusCardState.pendingTodayConfirmation => '请确认。',
              NationalFocusCardState.lit => '当前已点亮。',
            }}',
          ),
        ),
      );
    } catch (error) {
      if (mounted) updateState(() => _error = formatUserError(error));
    }
  }

  Future<void> _moveBranchToLibrary(NationalFocusCard card) async {
    if (_busyCardIds.contains(card.id)) return;
    late final int descendantCount;
    try {
      final treeCards = await widget.repository.getTreeCards();
      final childrenByParent = <String, List<NationalFocusCard>>{};
      for (final treeCard in treeCards) {
        final parentId = treeCard.parentId;
        if (parentId != null) {
          childrenByParent.putIfAbsent(parentId, () => []).add(treeCard);
        }
      }
      descendantCount = _descendantsOf(card.id, childrenByParent).length;
    } catch (error) {
      if (mounted) updateState(() => _error = formatUserError(error));
      return;
    }
    if (!mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('移入卡片库？'),
        content: Text(
          descendantCount == 0
              ? '「${card.name}」将移入卡片库。'
              : '「${card.name}」及 $descendantCount 张后代卡片将一起移入卡片库并解除父子关系。之后需要逐张重新放置和点亮。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('移入卡片库'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || !_busyCardIds.add(card.id)) return;

    updateState(() => _error = null);
    try {
      await widget.repository.moveCardToLibrary(card.id);
      if (mounted) {
        final message = descendantCount == 0
            ? '已将「${card.name}」移入卡片库。'
            : '已将「${card.name}」和 $descendantCount 张后代卡片移入卡片库。';
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      }
    } catch (error) {
      if (mounted) updateState(() => _error = formatUserError(error));
    } finally {
      _busyCardIds.remove(card.id);
      if (mounted) updateState(() {});
    }
  }

  void _cancelPlacement() {
    updateState(() {
      _placementCard = null;
      _error = null;
    });
  }
}
