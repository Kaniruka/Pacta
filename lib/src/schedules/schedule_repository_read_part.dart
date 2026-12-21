part of 'schedule_repository.dart';

extension _ScheduleRead on LocalScheduleRepository {
  Future<List<ScheduleRepeatRule>> getRecurrenceRulesImpl() async {
    final rows =
        await (database.select(database.localScheduleRecurrences)
              ..where((row) => row.userId.equals(userId))
              ..orderBy([
                (row) => OrderingTerm(expression: row.firstDate),
                (row) => OrderingTerm(expression: row.id),
              ]))
            .get();
    return [for (final row in rows) _ruleFromRow(row)];
  }

  /// 既有重复实例的系列级重复摘要：频率/星期取当前分段规则，结束日期取
  /// 整个系列所有存活分段的并集（任一分段不结束则为 null）。
  Future<ScheduleRepeatRule?> getSeriesRepeatRuleImpl(String scheduleId) async {
    final row =
        await (database.select(database.localSchedules)
              ..where((schedule) => schedule.userId.equals(userId))
              ..where((schedule) => schedule.id.equals(scheduleId)))
            .getSingleOrNull();
    if (row == null || row.recurrenceId == null) return null;
    final rule = await _findRule(row.recurrenceId!);
    if (rule == null) return null;
    final seriesId = row.recurrenceSeriesId ?? rule.id;
    final seriesRules = await _rulesForSeries(seriesId);
    final allRules = <String, ScheduleRepeatRule>{
      for (final seriesRule in seriesRules) seriesRule.id: seriesRule,
      rule.id: rule,
    };
    final endDate = _seriesEndDate(allRules.values);
    return rule.copyWith(endDate: endDate, clearEndDate: endDate == null);
  }

  Future<int> expandRecurrencesImpl({
    required DateTime from,
    required DateTime to,
  }) async {
    await lifecycleAccess.requireActive();
    return _expandInRange(from, to);
  }

  /// 按上限分片补齐：每个分片自身有界，整体跨度不设隐性上限。
  Future<int> _expandRangeChunked(DateTime from, DateTime to) async {
    final fromUtc = from.toUtc();
    final toUtc = to.toUtc();
    if (toUtc.isBefore(fromUtc)) {
      throw ArgumentError('重复日程的展开结束时间不能早于开始时间。');
    }
    // 分片跨度取"天数上限 - 1"：含首尾的日子数正好落在实例数上限内。
    const chunk = Duration(days: maxRecurrenceExpansionDays - 1);
    var cursor = fromUtc;
    var generated = 0;
    while (cursor.isBefore(toUtc)) {
      final end = cursor.add(chunk).isBefore(toUtc) ? cursor.add(chunk) : toUtc;
      generated += await _expandInRange(cursor, end);
      cursor = end;
    }
    return generated;
  }

  Future<int> _expandInRange(DateTime from, DateTime to) async {
    final fromUtc = from.toUtc();
    final toUtc = to.toUtc();
    if (toUtc.isBefore(fromUtc)) {
      throw ArgumentError('重复日程的展开结束时间不能早于开始时间。');
    }
    if (toUtc.difference(fromUtc).inDays > maxRecurrenceExpansionDays) {
      throw ArgumentError('重复日程的展开范围过大，请缩小查询区间。');
    }
    // 规则读取、已有身份去重与写入必须是同一个数据库事务。
    //
    // 三个步骤分开执行时，两个观察者会各自读到"还没有实例"，再各自生成一套
    // 不同 UUID 但同系列同日期的行：主键是 (userId, id)，拦不住这种重复。
    // 事务同时把整份快照替换/清除挡在外面——要么展开先提交、随后被替换删掉，
    // 要么替换先提交、展开读到的是替换后的规则，不会给已经不存在的规则补行。
    var generated = 0;
    await database.transaction(() async {
      final rules = await getRecurrenceRulesImpl();
      if (rules.isEmpty) return;
      for (final rule in rules) {
        final location = PactaTimeZones.location(rule.timeZoneId);
        final localFrom = formatRecurrenceDate(_zoneDate(fromUtc, location));
        final localTo = formatRecurrenceDate(_zoneDate(toUtc, location));
        if (localTo.compareTo(localFrom) < 0) continue;
        // 与查询区间完全不相交的规则直接跳过：查重复日程开始之前的月份应当
        // 返回空集合，而不是拿反向区间去触发严格展开的拒绝。
        if (rule.firstDate.compareTo(localTo) > 0) continue;
        final ruleEnd = rule.endDate;
        if (ruleEnd != null && ruleEnd.compareTo(localFrom) < 0) continue;
        final seriesId = await _seriesIdForRule(rule.id);
        if (seriesId == null) continue;
        final created = await _materializeRule(
          rule: rule,
          seriesId: seriesId,
          fromDate: localFrom,
          toDate: localTo,
        );
        generated += created.length;
      }
    });
    return generated;
  }

  Future<List<Schedule>> getSchedulesImpl({
    DateTime? from,
    DateTime? to,
  }) async {
    if (from != null && to != null) {
      // 读取范围内按需补齐重复实例；已存在的实例（含例外与墓碑）永不重写。
      // 宽范围按有界分片补齐，既能覆盖长区间查询，也不会一次展开到底。
      await _expandRangeChunked(from, to);
    }
    final query = database.select(database.localSchedules)
      ..where((row) => row.userId.equals(userId))
      ..where((row) => row.isRecurrenceCancelled.equals(false))
      ..orderBy([
        (row) => OrderingTerm(expression: row.startsAt),
        (row) => OrderingTerm(expression: row.id),
      ]);
    final rows = await query.get();
    final fromUtc = from?.toUtc();
    final toUtc = to?.toUtc();
    return [
      for (final row in rows)
        if (_overlaps(row, fromUtc, toUtc)) _scheduleFromRow(row),
    ];
  }

  /// 当前日程，随后每一次数据库变更再推一次。
  ///
  /// 观察的是数据库里的日程表本身，而不是本仓储实例的写入口：云快照恢复
  /// 直接事务替换整份账号数据、另一个仓储实例（同一数据库、另一个页面）
  /// 写入，都不会经过这个对象，却都必须让计划页与提醒看到新状态。
  ///
  /// 流仍显式构造而不是 `async*`：取消订阅要立即释放数据库观察，不能让一个
  /// 停在 `await for` 里的生成器等到下一次变更才醒来。
  ///
  /// 观察只在真正有人订阅时才建立；从未订阅的流既不占用数据库连接，也不进入
  /// 关闭列表。暂停会释放观察，恢复时重新建连并重读当前结果。
  Stream<List<Schedule>> watchSchedulesImpl({DateTime? from, DateTime? to}) =>
      _ScheduleWatch(repository: this, from: from, to: to).stream;

  /// 按关联国策卡过滤的实时流。
  ///
  /// 复用同一条观察通道：`from`/`to` 为 null，卡关联与时间窗口无关——一张卡
  /// 的点亮计划可能落在任何日期。过滤在读取后按 [Schedule.nationalFocusCardId]
  /// 精确相等完成，不做前缀或模糊匹配。
  Stream<List<Schedule>> watchSchedulesForNationalFocusCardImpl(String cardId) {
    final normalized = cardId.trim();
    if (normalized.isEmpty) return Stream.value(const []);
    return watchSchedulesImpl().map(
      (schedules) => [
        for (final schedule in schedules)
          if (schedule.nationalFocusCardId == normalized) schedule,
      ],
    );
  }

  void _forgetWatch(_ScheduleWatch watch) => _watches.remove(watch);

  bool _overlaps(LocalSchedule row, DateTime? from, DateTime? to) {
    if (from != null && !row.endsAt.toUtc().isAfter(from)) return false;
    if (to != null && !row.startsAt.toUtc().isBefore(to)) return false;
    return true;
  }
}
