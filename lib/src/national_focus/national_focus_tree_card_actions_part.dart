part of 'national_focus_tree_page.dart';

extension _NationalFocusTreeCardActions on _NationalFocusTreePageState {
  Future<void> _loadScheduleGoals() async {
    if (_scheduleGoalsLoaded) return;
    _scheduleGoalsLoaded = true;
    final loader = widget.scheduleGoalsLoader;
    if (loader == null) return;
    try {
      final goals = await loader();
      if (!mounted) return;
      updateState(() => _scheduleGoals = goals);
    } catch (_) {
      // 读不到目标不影响点亮计划本身：编辑器的任务档会退回为空列表。
    }
  }

  bool _hasExtinguishedAncestor(
    NationalFocusCard card,
    NationalFocusTreeStructure structure,
  ) => structure.hasExtinguishedAncestor(NationalFocusTreeNodeRef.card(card));

  Future<void> _lightCard(
    NationalFocusCard card, {
    DateTime? expectedCheckpoint,
  }) async {
    if (!_busyCardIds.add(card.id)) return;
    updateState(() => _error = null);
    // R7：只有从熄灭到点亮（新点亮或复亮）才记一条手动点亮日志；待今日
    // 确认的卡走同一条 _lightCard，但它是日常确认，不写日志。
    final logLighting =
        card.state == NationalFocusCardState.extinguished &&
        widget.lightingLogRepository != null;
    try {
      await widget.repository.lightCard(
        card.id,
        expectedConfirmationCheckpoint: expectedCheckpoint,
      );
      if (logLighting) {
        try {
          await widget.lightingLogRepository!.append(
            cardId: card.id,
            litAt: (widget.now?.call() ?? DateTime.now()).toUtc(),
          );
        } catch (_) {
          // 日志是辅助历史：追加失败不回滚已经成功的点亮。
        }
      }
      if (card.state == NationalFocusCardState.pendingTodayConfirmation) {
        _recordTodayConfirmation();
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              card.state == NationalFocusCardState.pendingTodayConfirmation
                  ? '已确认「${card.name}」今日继续有效。'
                  : '已点亮「${card.name}」。',
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) updateState(() => _error = formatUserError(error));
    } finally {
      _busyCardIds.remove(card.id);
      if (mounted) updateState(() {});
    }
  }

  Future<void> _extinguishCard(
    NationalFocusCard card, {
    DateTime? expectedCheckpoint,
  }) async {
    late final List<NationalFocusCard> treeCards;
    try {
      treeCards = await widget.repository.getTreeCards();
    } catch (error) {
      if (mounted) updateState(() => _error = formatUserError(error));
      return;
    }
    if (!mounted) return;
    final childrenByParent = <String, List<NationalFocusCard>>{};
    for (final treeCard in treeCards) {
      final parentId = treeCard.parentId;
      if (parentId != null) {
        childrenByParent.putIfAbsent(parentId, () => []).add(treeCard);
      }
    }
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => _ExtinguishReasonDialog(
        card: card,
        descendantCount: _descendantsOf(card.id, childrenByParent).length,
      ),
    );
    if (reason == null || !mounted) return;
    if (expectedCheckpoint != null &&
        !_isSameConfirmationWindow(expectedCheckpoint)) {
      // The reason dialog stayed open across the checkpoint. Settle and leave
      // the old batch rather than extinguishing new-day state.
      try {
        await widget.repository.settleDueCheckpoints();
      } catch (_) {
        // The next read still reflects the latest readable tree.
      }
      if (mounted) updateState(() {});
      return;
    }
    if (!_busyCardIds.add(card.id)) return;

    updateState(() => _error = null);
    try {
      await widget.repository.extinguishCard(
        cardId: card.id,
        failureReason: reason,
        expectedConfirmationCheckpoint: expectedCheckpoint,
      );
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('已熄灭「${card.name}」。')));
      }
    } catch (error) {
      if (mounted) updateState(() => _error = formatUserError(error));
    } finally {
      _busyCardIds.remove(card.id);
      if (mounted) updateState(() {});
    }
  }

  Future<void> _openFailureRecords() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => NationalFocusFailureHistoryPage(
          repository: widget.repository,
          displayTimeZoneId: _displayTimeZoneId,
          accountCheckpointTimeZoneId: _checkpointTimeZoneId,
          nextCheckpointAt: nextNationalFocusCheckpoint(
            _now,
            timeZoneId: _checkpointTimeZoneId,
          ),
        ),
      ),
    );
  }

  BoxConstraints _nationalFocusSheetConstraints(BuildContext context) {
    final media = MediaQuery.of(context);
    final usableHeight = media.size.height - media.viewPadding.top;
    return BoxConstraints(maxHeight: usableHeight * 0.8);
  }

  Future<void> _openNodeActions({
    required NationalFocusCard card,
    required NationalFocusAncestorBlockReason? ancestorBlockReason,
    required String? cascadeSourceLabel,
  }) async {
    final windowEnd = _confirmationWindowEnd();
    final structure = _structure();
    final groupId = card.groupId;
    final group = groupId == null ? null : structure.groupsById[groupId];
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      constraints: _nationalFocusSheetConstraints(context),
      builder: (sheetContext) => SafeArea(
        top: false,
        child: _NodeActionsSheet(
          card: card,
          ancestorBlockReason: ancestorBlockReason,
          group: group,
          onAction: (action) async {
            Navigator.of(sheetContext).pop();
            if (!mounted) return;
            switch (action) {
              case _NodeAction.light:
                await _lightCard(
                  card,
                  expectedCheckpoint:
                      card.state ==
                          NationalFocusCardState.pendingTodayConfirmation
                      ? windowEnd
                      : null,
                );
              case _NodeAction.details:
                // 详情页会用到任务来源（点亮计划编辑器）；第一次打开时读一次。
                await _loadScheduleGoals();
                if (!mounted) return;
                await Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (_) => NationalFocusCardDetailPage(
                      repository: widget.repository,
                      card: card,
                      lightBlocked: ancestorBlockReason != null,
                      cascadeSourceLabel: cascadeSourceLabel,
                      cascadeSourceGroupName: card.cascadeSourceGroupId == null
                          ? null
                          : _structure()
                                .groupsById[card.cascadeSourceGroupId!]
                                ?.name,
                      displayTimeZoneId: _displayTimeZoneId,
                      scheduleRepository: widget.scheduleRepository,
                      scheduleGoals: _scheduleGoals,
                    ),
                  ),
                );
              case _NodeAction.addChild:
                await _openLibrary(parentId: card.id);
              case _NodeAction.relocate:
                _beginPlacement(card);
              case _NodeAction.extinguish:
                await _extinguishCard(card, expectedCheckpoint: windowEnd);
              case _NodeAction.library:
                await _moveBranchToLibrary(card);
              case _NodeAction.upgradeToGroup:
                await _upgradeCardToGroup(card);
              case _NodeAction.leaveGroup:
                if (group != null) {
                  await _removeMemberFromGroup(group, card);
                }
              case _NodeAction.openGroup:
                if (group != null) await _openGroupActions(group);
            }
          },
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------
  // 国策组操作：新建 / 升级 / 编辑 / 成员 / 解散 / 整支移库
  // ---------------------------------------------------------------------

  /// 新建卡片：直接复用卡片库的编辑器页，工具栏不另造一套表单。
  ///
  /// 与 [NationalFocusLibraryPage._createCard] 同一条路径；返回的卡片落在卡片库，
  /// 需要进树时再放置——与卡片库里的入口行为一致。
  Future<void> _createCard() async {
    final created = await Navigator.of(context).push<NationalFocusCard>(
      MaterialPageRoute<NationalFocusCard>(
        builder: (_) => NationalFocusCardEditorPage(
          repository: widget.repository,
          displayTimeZoneId: _displayTimeZoneId,
        ),
      ),
    );
    if (!mounted || created == null) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('已创建「${created.name}」，可在卡片库中放置。')));
  }

  /// 新建国策组：工具栏与「更多」菜单共用的唯一入口。
  Future<void> _createGroup() async {
    final result = await showNationalFocusGroupCreateDialog(
      context,
      structure: _structure(),
    );
    if (result == null || !mounted) return;
    updateState(() => _error = null);
    try {
      await _runWithCascadeConfirmation(
        (confirmDownstreamCascade) => widget.repository.createGroup(
          draft: result.draft,
          memberCardIds: result.memberCardIds,
          parentCardId: result.parentCardId,
          parentGroupId: result.parentGroupId,
          lightUnlitMembers: result.lightUnlitMembers,
          confirmDownstreamCascade: confirmDownstreamCascade,
        ),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('已创建国策组「${result.draft.name}」。')));
    } catch (error) {
      if (mounted) updateState(() => _error = formatUserError(error));
    }
  }

  /// 把独立卡片升级为国策组。
  ///
  /// 升级成功后直接接上组操作弹层：用户刚做完"把这张卡变成一个组"，下一步
  /// 必然是继续加成员或调容错，不再多绕一次点组头。
  Future<void> _upgradeCardToGroup(NationalFocusCard card) async {
    final draft = await showNationalFocusUpgradeToGroupDialog(
      context,
      card: card,
    );
    if (draft == null || !mounted) return;
    if (!_busyCardIds.add(card.id)) return;
    updateState(() => _error = null);
    try {
      final createdGroup = await widget.repository.upgradeCardToGroup(
        cardId: card.id,
        draft: draft,
      );
      if (!mounted) return;
      // 组流与卡片流各推一份快照，弹层必须等新结构到位再渲染：否则会读到
      // 升级前的成员列表，组头显示旧的三态与 M/N。
      final freshStructure = NationalFocusTreeStructure(
        cards: await widget.repository.getTreeCards(),
        groups: await widget.repository.getTreeGroups(),
        libraryCards: await widget.repository.getLibraryCards(),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('已把「${card.name}」升级为国策组「${draft.name}」。')),
      );
      await _openGroupActions(createdGroup, structureOverride: freshStructure);
    } catch (error) {
      if (mounted) updateState(() => _error = formatUserError(error));
    } finally {
      _busyCardIds.remove(card.id);
      if (mounted) updateState(() {});
    }
  }
}
