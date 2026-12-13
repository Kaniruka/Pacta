part of 'open_capabilities_page.dart';

extension _NationalFocusAiActions on _NationalFocusAiAnalysisPageState {
  Future<void> _loadTimeZone() async {
    final loader = widget.accountTimeZoneIdLoader;
    if (loader == null) return;
    try {
      final zone = await loader();
      if (!mounted) return;
      updateState(() => _displayTimeZoneId = zone);
    } catch (_) {
      // 时区读取失败时回退到本机时区。
    }
  }

  Future<void> _loadData({bool silent = false}) async {
    final repository = widget.repository;
    if (repository == null) {
      updateState(() {
        _loading = false;
        _loadError = null;
        _grants = const [];
        _auditLogs = const [];
      });
      return;
    }
    final keepVisible = silent && _loadError == null && !_loading;
    if (!keepVisible) {
      updateState(() {
        _loading = true;
        _loadError = null;
      });
    }
    try {
      final results = await Future.wait<Object>([
        repository.listMyGrants(),
        repository.listRecentAuditLogs(limit: 20),
      ]);
      if (!mounted) return;
      updateState(() {
        _grants = results[0] as List<NationalFocusAiGrant>;
        _auditLogs = results[1] as List<NationalFocusAiAuditLog>;
        _loading = false;
        _loadError = null;
      });
    } catch (error) {
      if (!mounted) return;
      final friendly = _friendlyError(error);
      updateState(() {
        _loading = false;
        if (keepVisible) {
          _actionMessage = friendly;
        } else {
          _loadError = friendly;
        }
      });
    }
  }

  Future<void> _openCreateSheet() async {
    final repository = widget.repository;
    final mcpUrl = widget.mcpUrl;
    if (repository == null || mcpUrl == null || _working) return;
    final created = await showPactaModalSheet<CreatedNationalFocusAiGrant>(
      context: context,
      builder: (_) => NationalFocusAiCreateConnectionSheet(
        mcpUrl: mcpUrl,
        onCreate:
            ({
              required String label,
              required NationalFocusAiScope scope,
              Duration? ttl,
              String? agentPreset,
              GrantMemoryAccess memoryAccess = GrantMemoryAccess.none,
              bool allowQueryToken = false,
            }) => repository.createGrant(
              label: label,
              scope: scope,
              ttl: ttl,
              agentPreset: agentPreset,
              memoryAccess: memoryAccess,
              allowQueryToken: allowQueryToken,
            ),
      ),
    );
    if (!mounted || created == null) return;
    updateState(() => _actionMessage = '已创建连接「${created.grant.label}」。');
    await _loadData(silent: true);
  }

  Future<bool> _confirmRevoke(NationalFocusAiGrant grant) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('撤销「${grant.label}」？'),
        content: const Text('撤销后，该连接令牌会立即失效并从列表移除，历史调用记录仍会保留。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('保留连接'),
          ),
          FilledButton(
            style: pactaDestructiveFilledButtonStyle(dialogContext),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('确认撤销'),
          ),
        ],
      ),
    );
    return confirmed == true;
  }

  Future<void> _openGrantSettings(NationalFocusAiGrant grant) async {
    final repository = widget.repository;
    if (repository == null || _working) return;
    updateState(() => _actionMessage = null);
    final revoked = await showPactaModalSheet<bool>(
      context: context,
      builder: (_) => NationalFocusAiConnectionSettingsSheet(
        grant: grant,
        timeZoneId: _displayTimeZoneId,
        onRename: (label) => repository.renameGrant(grant.id, label),
        onExtendLease: (extension) =>
            repository.extendLease(grant.id, extension),
        onSetMemoryAccess: (access) =>
            repository.setMemoryAccess(grant.id, access),
        onSetScheduleAccess: (access) =>
            repository.setScheduleAccess(grant.id, access),
        onRevoke: () async {
          if (!await _confirmRevoke(grant)) return false;
          await repository.revokeGrant(grant.id);
          return true;
        },
      ),
    );
    if (!mounted) return;
    if (revoked == true) {
      updateState(() => _actionMessage = '已撤销连接「${grant.label}」。');
    }
    await _loadData();
  }

  Future<void> _deleteGrant(NationalFocusAiGrant grant) async {
    final repository = widget.repository;
    if (repository == null || _working) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('删除「${grant.label}」？'),
        content: const Text('删除后该条失效连接记录将从列表中移除，历史调用日志仍会保留。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            style: pactaDestructiveFilledButtonStyle(dialogContext),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('确认删除'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    updateState(() {
      _working = true;
      _actionMessage = null;
    });
    try {
      await repository.deleteGrant(grant.id);
      if (!mounted) return;
      updateState(() => _actionMessage = '已删除失效连接「${grant.label}」。');
      await _loadData();
    } catch (error) {
      if (mounted) updateState(() => _actionMessage = _friendlyError(error));
    } finally {
      if (mounted) updateState(() => _working = false);
    }
  }

  Future<void> _revokeAllGrants() async {
    final repository = widget.repository;
    if (repository == null || _working) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('撤销全部连接？'),
        content: const Text('当前所有生效中的连接令牌都会立即失效并移除，历史调用日志仍会保留。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            style: pactaDestructiveFilledButtonStyle(dialogContext),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('全部撤销'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    updateState(() {
      _working = true;
      _actionMessage = null;
    });
    try {
      final count = await repository.revokeAllGrants();
      if (!mounted) return;
      updateState(() => _actionMessage = '已撤销 $count 个有效连接。');
      await _loadData();
    } catch (error) {
      if (mounted) updateState(() => _actionMessage = _friendlyError(error));
    } finally {
      if (mounted) updateState(() => _working = false);
    }
  }

  Future<void> _clearExpiredGrants() async {
    final repository = widget.repository;
    if (repository == null || _working) return;
    updateState(() {
      _working = true;
      _actionMessage = null;
    });
    try {
      final count = await repository.clearExpiredGrants();
      if (!mounted) return;
      updateState(() => _actionMessage = '已清空 $count 条已过期连接。');
      await _loadData();
    } catch (error) {
      if (mounted) updateState(() => _actionMessage = _friendlyError(error));
    } finally {
      if (mounted) updateState(() => _working = false);
    }
  }

  String _friendlyError(Object error) {
    if (error is NationalFocusAiAccessError) {
      switch (error.code) {
        case '42501':
          return '当前账号状态不允许执行此操作，请重新登录后重试。';
        case 'PT429':
          return '有效连接数量已达上限，请先撤销不再使用的连接。';
        case '22023':
          return '连接参数无效，请检查名称与有效期后重试。';
      }
    }
    return formatUserError(error, fallback: '无法完成 AI 连接操作，请检查网络后重试。');
  }
}
