part of 'personal_memory_page.dart';

extension _PersonalMemoryPageActions on _PersonalMemoryPageState {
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

  Future<void> _reload({bool silent = false}) async {
    final repository = widget.repository;
    if (repository == null) {
      updateState(() {
        _loading = false;
        _loadError = '云端服务尚未配置，个人记忆暂时无法读取。';
      });
      return;
    }
    final keepVisible = silent && _snapshot != null;
    if (!keepVisible) {
      updateState(() {
        _loading = true;
        _loadError = null;
      });
    }
    try {
      final snapshot = await repository.load();
      if (!mounted) return;
      updateState(() {
        _snapshot = snapshot;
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

  Future<void> _openHistory() async {
    final repository = widget.repository;
    final snapshot = _snapshot;
    if (repository == null || snapshot == null || _working) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => PersonalMemoryHistoryPage(
          repository: repository,
          expectedRevision: snapshot.memory.revision,
          accountTimeZoneIdLoader: widget.accountTimeZoneIdLoader,
        ),
      ),
    );
    if (!mounted) return;
    // 历史里可能发生了回退：返回后以云端最新内容刷新页面与只读缓存。
    unawaited(_reload(silent: _snapshot != null));
  }

  Future<void> _save({
    required String coreSummary,
    required List<PersonalMemoryEntry> entries,
  }) async {
    final repository = widget.repository;
    final snapshot = _snapshot;
    if (repository == null || snapshot == null || _working) return;
    updateState(() {
      _working = true;
      _actionMessage = null;
    });
    try {
      final saved = await repository.save(
        expectedRevision: snapshot.memory.revision,
        coreSummary: coreSummary,
        entries: entries,
      );
      if (!mounted) return;
      updateState(() {
        _snapshot = saved;
        _working = false;
        _actionMessage = '个人记忆已保存。';
      });
    } catch (error) {
      if (!mounted) return;
      updateState(() {
        _working = false;
        _actionMessage = _friendlyError(error);
      });
      rethrow;
    }
  }

  Future<void> _openCoreSummaryEditor() async {
    final snapshot = _snapshot;
    if (snapshot == null) return;
    await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        builder: (_) => _CoreSummaryEditorPage(
          initialText: snapshot.memory.coreSummary,
          onSave: (text) =>
              _save(coreSummary: text, entries: snapshot.memory.entries),
          onConflictReload: _reload,
        ),
      ),
    );
  }

  Future<void> _openEntryEditor({PersonalMemoryEntry? entry}) async {
    final snapshot = _snapshot;
    if (snapshot == null || _working) return;
    final entries = snapshot.memory.entries;
    if (entry == null && entries.length >= personalMemoryMaxEntries) return;
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => _EntryEditorPage(
          initialEntry: entry,
          onSave: (draft) {
            final next = <PersonalMemoryEntry>[];
            var inserted = false;
            for (final existing in entries) {
              if (entry != null && existing.id == entry.id) {
                next.add(draft);
                inserted = true;
              } else {
                next.add(existing);
              }
            }
            if (!inserted) next.add(draft);
            return _save(
              coreSummary: snapshot.memory.coreSummary,
              entries: next,
            );
          },
          onDelete: entry == null ? null : () => _deleteEntry(entry),
          onConflictReload: _reload,
        ),
      ),
    );
    if (!mounted || saved != true) return;
    updateState(() {
      _actionMessage ??= '个人记忆已更新。';
    });
  }

  /// 删除确认在条目编辑器内发起，这里负责确认、整批保存与错误处理。
  Future<bool> _deleteEntry(PersonalMemoryEntry entry) async {
    final snapshot = _snapshot;
    if (snapshot == null || _working || entry.id == null) return false;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('删除「${entry.title}」？'),
        content: const Text('删除后该主题条目会从个人记忆移除；最近 15 版历史里仍可找回。'),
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
    if (confirmed != true || !mounted) return false;
    // 保存失败必须把领域错误抛回条目编辑器，由它展示错误并保留草稿；
    // 在主场悄悄吞掉会让删除按钮看起来没反应。
    await _save(
      coreSummary: snapshot.memory.coreSummary,
      entries: [
        for (final existing in snapshot.memory.entries)
          if (existing.id != entry.id) existing,
      ],
    );
    if (mounted) updateState(() => _actionMessage = '已删除「${entry.title}」。');
    return true;
  }

  String _friendlyError(Object error) {
    if (error is PersonalMemoryConflict) {
      return '内容已在别处更新，请刷新后重试。';
    }
    if (error is PersonalMemoryOfflineError) {
      return '当前处于离线状态，个人记忆只能查看本机缓存；联网后才能保存。';
    }
    if (error is PersonalMemoryServerError) {
      return '个人记忆服务暂时不可用，请稍后重试；你的内容没有变化。';
    }
    if (error is PersonalMemoryAccessError) {
      final text = personalMemoryAccessErrorText(error);
      if (text != null) return text;
    }
    return formatUserError(error, fallback: '个人记忆操作未完成，请检查网络后重试。');
  }

  /// 两步确认清空：第一步说明影响与 15 版历史可恢复，第二步才是真正的
  /// 危险动作按钮。任一步取消都不会调用服务端。
  Future<void> _showClearAllFlow() async {
    final repository = widget.repository;
    final snapshot = _snapshot;
    if (repository == null || snapshot == null || _working) return;

    final firstConfirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('清空全部个人记忆？'),
        content: const Text('会清空核心摘要与所有主题记忆条目。清空后仍可在 15 版历史中恢复。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            key: const ValueKey('personal-memory-clear-all-continue'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('继续'),
          ),
        ],
      ),
    );
    if (firstConfirmed != true || !mounted) return;

    final finalConfirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('确认清空全部个人记忆'),
        content: const Text('这是最后一次确认。清空会生成一个新版本，内容仍可在「历史版本」中找回；离线时不会执行。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            key: const ValueKey('personal-memory-clear-all-confirm'),
            style: pactaDestructiveFilledButtonStyle(dialogContext),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('确认清空'),
          ),
        ],
      ),
    );
    if (finalConfirmed != true || !mounted) return;

    updateState(() {
      _working = true;
      _actionMessage = null;
    });
    try {
      final cleared = await repository.clearAll(
        expectedRevision: snapshot.memory.revision,
      );
      if (!mounted) return;
      updateState(() {
        _snapshot = cleared;
        _working = false;
        _actionMessage = '已清空个人记忆；可在「历史版本」中恢复。';
      });
    } catch (error) {
      if (!mounted) return;
      if (error is PersonalMemoryConflict) {
        updateState(() => _working = false);
        await _reload();
        if (!mounted) return;
        updateState(() => _actionMessage = '内容已在别处更新，已刷新最新内容；请再次确认后重试。');
        return;
      }
      updateState(() {
        _working = false;
        _actionMessage = _clearAllErrorText(error);
      });
    }
  }

  String _clearAllErrorText(Object error) {
    if (error is PersonalMemoryOfflineError) {
      return '当前处于离线状态，清空个人记忆需要联网；你的内容没有任何变化。';
    }
    if (error is PersonalMemoryServerError) {
      return '个人记忆服务暂时不可用，清空未完成，请稍后重试；你的内容没有任何变化。';
    }
    return _friendlyError(error);
  }

  Future<void> _copyGrillPrompt() async {
    await Clipboard.setData(
      const ClipboardData(text: personalMemoryGrillPrompt),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('已复制引导语')));
  }
}
