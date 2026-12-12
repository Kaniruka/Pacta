part of 'cloud_snapshot_reference_rules.dart';

/// v7：随手记与国策手动点亮日志的形状规则。
///
/// 两张表都是用户内容：随手记必须有非空短句与合法公民日，点亮日志必须
/// 指向本份载荷里的卡片。任何一条不成立都整体拒绝。
void _requireV7Rows(
  Map<String, List<Map<String, Object?>>> tables,
  Set<Object?> cardIds,
  void Function(bool valid, String message) requireRule,
  void Function(bool valid, String label) requireReference,
) {
  bool isCalendarDate(Object? value) {
    if (value is! String) return false;
    try {
      parseRecurrenceDate(value, '日期');
      return true;
    } on ArgumentError {
      return false;
    }
  }

  // v7：国策手动点亮日志。每行引用本份载荷里的一张卡；日期键必须是
  // 严格 `YYYY-MM-DD`，否则恢复后热力图无法把事件归到任何一天。
  for (final row in tables['local_national_focus_lighting_logs']!) {
    final logId = row['id'];
    requireRule(
      logId is String && logId.trim().isNotEmpty,
      '快照里的国策点亮日志缺少标识，已整体拒绝；请重新上传完整快照。',
    );
    final logCardId = row['card_id'];
    requireRule(
      logCardId is String && logCardId.isNotEmpty,
      '快照里的国策点亮日志缺少卡片标识，已整体拒绝；请重新上传完整快照。',
    );
    requireReference(
      cardIds.contains(logCardId),
      'National Focus lighting log card reference',
    );
    final litAt = row['lit_at'];
    requireRule(
      litAt is int &&
          litAt >= _minSnapshotTimestampSeconds &&
          litAt <= _maxSnapshotTimestampSeconds,
      '快照里的国策点亮时刻不是合法时间戳，已整体拒绝；请重新上传完整快照。',
    );
    requireRule(
      isCalendarDate(row['date_key']),
      '快照里的国策点亮日期不是合法日历日，已整体拒绝；请重新上传完整快照。',
    );
  }
  // v7：随手记。一句必填短句 + 可选单枚标签；日期键同样是严格日历日。
  for (final row in tables['local_quick_notes']!) {
    final noteId = row['id'];
    requireRule(
      noteId is String && noteId.trim().isNotEmpty,
      '快照里的随手记缺少标识，已整体拒绝；请重新上传完整快照。',
    );
    requireRule(
      isCalendarDate(row['date_key']),
      '快照里的随手记日期不是合法日历日，已整体拒绝；请重新上传完整快照。',
    );
    final noteText = row['text'];
    requireRule(
      noteText is String && noteText.trim().isNotEmpty,
      '快照里的随手记内容为空，已整体拒绝；请重新上传完整快照。',
    );
    final noteTag = row['tag'];
    requireRule(
      noteTag == null ||
          noteTag == 'mood' ||
          noteTag == 'event' ||
          noteTag == 'idea',
      '快照里的随手记标签不是 mood / event / idea，已整体拒绝；请重新上传完整快照。',
    );
    final createdAt = row['created_at'];
    final updatedAt = row['updated_at'];
    requireRule(
      createdAt is int &&
          updatedAt is int &&
          createdAt >= _minSnapshotTimestampSeconds &&
          updatedAt >= _minSnapshotTimestampSeconds &&
          updatedAt <= _maxSnapshotTimestampSeconds,
      '快照里的随手记时间不是合法时间戳，已整体拒绝；请重新上传完整快照。',
    );
  }
}
