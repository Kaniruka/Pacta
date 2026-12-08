part of 'national_focus_tree_page.dart';

extension _NationalFocusTreeStatus on _NationalFocusTreePageState {
  Future<void> _loadView() async {
    final request = ++_viewRequest;
    final userId = widget.userId;
    updateState(() {
      _detailed = false;
      _viewReadFailed = false;
      _viewSaveFailed = false;
      _viewBusy = userId != null;
    });
    if (userId == null) return;
    try {
      final detailed = await widget.viewPreferences.load(userId);
      if (mounted && request == _viewRequest) {
        updateState(() => _detailed = detailed);
      }
    } catch (_) {
      if (mounted && request == _viewRequest) {
        updateState(() => _viewReadFailed = true);
      }
    } finally {
      if (mounted && request == _viewRequest) {
        updateState(() => _viewBusy = false);
      }
    }
  }

  Future<void> _saveView(bool detailed) async {
    if (_viewBusy) return;
    final request = ++_viewRequest;
    final userId = widget.userId;
    updateState(() {
      _detailed = detailed;
      _viewReadFailed = false;
      _viewSaveFailed = false;
      _viewBusy = userId != null;
    });
    if (userId == null) return;
    try {
      await widget.viewPreferences.save(userId, detailed);
    } catch (_) {
      if (mounted && request == _viewRequest) {
        updateState(() => _viewSaveFailed = true);
      }
    } finally {
      if (mounted && request == _viewRequest) {
        updateState(() => _viewBusy = false);
      }
    }
  }

  Future<void> _loadDisplayTimeZone() async {
    try {
      final zoneId = await widget.displayTimeZoneLoader?.call();
      if (!mounted || zoneId == null || !PactaTimeZones.contains(zoneId)) {
        return;
      }
      updateState(() => _displayTimeZoneId = zoneId);
    } catch (_) {
      // UTC remains a clear fallback if the device zone cannot be read.
    }
  }

  /// 确认窗口与结算窗口必须来自同一个账号时区，因此直接问仓储。
  Future<void> _loadCheckpointTimeZone() async {
    final repository = widget.repository;
    if (repository is! LocalNationalFocusRepository) return;
    try {
      final zoneId = await repository.checkpointTimeZoneId();
      if (!mounted || zoneId == _checkpointTimeZoneId) return;
      updateState(() => _checkpointTimeZoneId = zoneId);
    } catch (_) {
      // 读不到账号时区就按北京时间结算，与仓储的回退一致。
    }
  }

  /// 结算说明：账号时区的 04:00，设备时区不同时并列显示本机时间。
  String get _checkpointSummary => AccountTimeZones.formatCheckpointComparison(
    accountTimeZoneId: _checkpointTimeZoneId,
    referenceUtc: _now,
    deviceOffsetOverride: widget.deviceOffsetOverride,
  );

  Future<void> _refreshCheckpointState() async {
    _now = (widget.now?.call() ?? DateTime.now()).toUtc();
    try {
      await widget.repository.settleDueCheckpoints();
    } catch (_) {
      // Keep the last readable tree visible; the next repository operation
      // retries settlement and reports any actionable error.
    }
    if (mounted) updateState(() {});
  }

  Future<void> _confirmToday() async {
    if (_confirming) return;
    // Confirming is a real reminder-related use, so ask once if still needed.
    widget.onNotificationCapabilityUse?.call();
    updateState(() {
      _confirming = true;
      _error = null;
    });
    final windowEnd = _confirmationWindowEnd();
    _todayBatchOpen = true;
    _todayBatchConfirmed = false;
    try {
      final count = await widget.repository.confirmToday(
        expectedConfirmationCheckpoint: windowEnd,
      );
      if (count > 0) _recordTodayConfirmation();
      if (count > 0 && mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('已确认 $count 个国策节点今日继续有效。')));
      }
      final handledWithException = await _confirmExceptionPendingCards(
        windowEnd,
      );
      if (!mounted) return;
      final remaining = await _loadedExceptionPendingCards();
      if (!mounted) return;
      if (count == 0 && handledWithException == 0 && remaining.isEmpty) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('当前没有待确认节点。')));
      }
    } catch (error) {
      if (mounted) updateState(() => _error = formatUserError(error));
    } finally {
      _todayBatchOpen = false;
      // 部分成功（含逐项例外被关闭）也要为已成功的变更排一次上传。
      if (_todayBatchConfirmed) {
        _todayBatchConfirmed = false;
        _queueTodayConfirmationUpload();
      }
      if (mounted) updateState(() => _confirming = false);
    }
  }

  /// 记录一次成功的今日确认；批量期间只记标记，结束后统一回调一次。
  void _recordTodayConfirmation() {
    if (_todayBatchOpen) {
      _todayBatchConfirmed = true;
      return;
    }
    _queueTodayConfirmationUpload();
  }

  void _queueTodayConfirmationUpload() {
    final callback = widget.onTodayConfirmed;
    if (callback == null) return;
    // 上传由协调器排队与重试，界面不为网络等待阻塞。
    unawaited(callback().catchError((Object _) {}));
  }

  /// Walks pending nodes that carry exception or precedent notes one by one.
  /// Closing the panel leaves the remaining nodes pending.
  Future<int> _confirmExceptionPendingCards(DateTime windowEnd) async {
    var handled = 0;
    while (mounted && _isSameConfirmationWindow(windowEnd)) {
      final pending = await _loadedExceptionPendingCards();
      if (!mounted) break;
      if (pending.isEmpty) break;
      if (!_isSameConfirmationWindow(windowEnd)) break;
      final card = pending.first;
      final action = await showDialog<_ExceptionConfirmationAction>(
        context: context,
        builder: (_) =>
            _ExceptionConfirmationDialog(card: card, remaining: pending.length),
      );
      if (!mounted ||
          action == null ||
          action == _ExceptionConfirmationAction.close) {
        break;
      }
      final stateBefore = card.state;
      if (action == _ExceptionConfirmationAction.confirm) {
        await _lightCard(card, expectedCheckpoint: windowEnd);
      } else {
        if (!_isSameConfirmationWindow(windowEnd)) break;
        await _extinguishCard(card, expectedCheckpoint: windowEnd);
      }
      if (!mounted) break;
      final refreshed = await widget.repository.getTreeCards();
      final updated = refreshed.where((item) => item.id == card.id).firstOrNull;
      if (updated == null || updated.state == stateBefore) break;
      handled++;
    }
    return handled;
  }

  DateTime _confirmationWindowEnd() => nextNationalFocusCheckpoint(
    (widget.now?.call() ?? DateTime.now()).toUtc(),
    timeZoneId: _checkpointTimeZoneId,
  );

  bool _isSameConfirmationWindow(DateTime windowEnd) =>
      _confirmationWindowEnd().isAtSameMomentAs(windowEnd);

  Future<List<NationalFocusCard>> _loadedExceptionPendingCards() async {
    final cards = await widget.repository.getTreeCards();
    final groups = await widget.repository.getTreeGroups();
    final structure = NationalFocusTreeStructure(cards: cards, groups: groups);
    final pending =
        [
          for (final card in cards)
            if (card.state == NationalFocusCardState.pendingTodayConfirmation &&
                (card.exceptionNotes?.trim().isNotEmpty ?? false) &&
                !_hasExtinguishedAncestor(card, structure) &&
                structure.ancestorBlockReason(
                      NationalFocusTreeNodeRef.card(card),
                    ) ==
                    null)
              card,
        ]..sort((first, second) {
          final byCreated = first.createdAt.compareTo(second.createdAt);
          return byCreated != 0 ? byCreated : first.id.compareTo(second.id);
        });
    return pending;
  }
}
