import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../auth/user_lifecycle.dart';
import '../sync/cloud_auto_upload_signal.dart';
import '../tasks/task_database.dart';
import '../ui/pacta_date_key.dart';
import '../update/business_write_gate.dart';
import 'quick_note_models.dart';

export 'quick_note_models.dart';

/// 随手记仓储：按账号显示时区公民日读写一句短记。
///
/// 随手记独立于日程、专注链、国策与个人记忆；日期归属由调用方按账号显示
/// 时区算好后以 `YYYY-MM-DD` 传入，仓储只负责持久化与范围查询。
abstract interface class QuickNoteRepository {
  /// 按公民日区间读取（含首尾），早的日期在前、同日按创建时间。
  Future<List<QuickNote>> listByDateRange({
    required String fromDateKey,
    required String toDateKey,
  });

  Future<QuickNote> create({
    required String dateKey,
    required String text,
    QuickNoteTag? tag,
  });

  Future<QuickNote> update(
    String noteId, {
    String? text,
    Object? tag = _unchangedTag,
  });

  Future<void> delete(String noteId);
}

const _unchangedTag = Object();

class LocalQuickNoteRepository implements QuickNoteRepository {
  LocalQuickNoteRepository({
    required this.database,
    required this.userId,
    UserLifecycleAccess? lifecycleAccess,
    DateTime Function()? now,
    this.autoUploadSignal,
    this.writeGate,
  }) : lifecycleAccess =
           lifecycleAccess ?? const AlwaysActiveUserLifecycleAccess(),
       _now = now ?? DateTime.now {
    if (userId.trim().isEmpty) {
      throw ArgumentError.value(userId, 'userId', '用户标识不能为空。');
    }
  }

  final PactaDatabase database;
  final String userId;
  final UserLifecycleAccess lifecycleAccess;
  final DateTime Function() _now;
  final _uuid = const Uuid();

  /// 用户新建、编辑或删除随手记后报告自动上传意图。
  final CloudAutoUploadSignal? autoUploadSignal;

  /// 强制更新锁定期间冻结业务写入的共享闸门。
  final BusinessWriteGate? writeGate;

  void _markPlanChanged() =>
      autoUploadSignal?.call(CloudAutoUploadScope.planScheduleNotes);

  /// 一句随手记的字符上限：保留一句短句，不把日历当日区变成第二本笔记。
  static const int textMaxGraphemes = 200;

  @override
  Future<List<QuickNote>> listByDateRange({
    required String fromDateKey,
    required String toDateKey,
  }) async {
    requirePactaDateKey(fromDateKey);
    requirePactaDateKey(toDateKey);
    if (toDateKey.compareTo(fromDateKey) < 0) {
      throw ArgumentError('结束日期不能早于开始日期。');
    }
    final rows =
        await (database.select(database.localQuickNotes)
              ..where((row) => row.userId.equals(userId))
              ..where((row) => row.dateKey.isBiggerOrEqualValue(fromDateKey))
              ..where((row) => row.dateKey.isSmallerOrEqualValue(toDateKey))
              ..orderBy([
                (row) => OrderingTerm.asc(row.dateKey),
                (row) => OrderingTerm.asc(row.createdAt),
                (row) => OrderingTerm.asc(row.id),
              ]))
            .get();
    return [for (final row in rows) _fromRow(row)];
  }

  @override
  Future<QuickNote> create({
    required String dateKey,
    required String text,
    QuickNoteTag? tag,
  }) async {
    writeGate?.requireWritesAllowed();
    await lifecycleAccess.requireActive();
    requirePactaDateKey(dateKey);
    final timestamp = _nextTimestamp();
    final note = QuickNote(
      id: _uuid.v4(),
      dateKey: dateKey,
      text: _requiredText(text),
      tag: tag,
      createdAt: timestamp,
      updatedAt: timestamp,
    );
    await database
        .into(database.localQuickNotes)
        .insertOnConflictUpdate(
          LocalQuickNotesCompanion.insert(
            userId: userId,
            id: note.id,
            dateKey: note.dateKey,
            noteText: note.text,
            tag: Value(note.tag?.storageValue),
            createdAt: note.createdAt,
            updatedAt: note.updatedAt,
          ),
        );
    _markPlanChanged();
    return note;
  }

  @override
  Future<QuickNote> update(
    String noteId, {
    String? text,
    Object? tag = _unchangedTag,
  }) async {
    writeGate?.requireWritesAllowed();
    await lifecycleAccess.requireActive();
    final existing = await _find(noteId);
    final updated = existing.copyWith(
      text: text == null ? null : _requiredText(text),
      tag: identical(tag, _unchangedTag) ? existing.tag : tag as QuickNoteTag?,
      updatedAt: _nextTimestamp(existing.updatedAt),
    );
    await database
        .into(database.localQuickNotes)
        .insertOnConflictUpdate(
          LocalQuickNotesCompanion.insert(
            userId: userId,
            id: updated.id,
            dateKey: updated.dateKey,
            noteText: updated.text,
            tag: Value(updated.tag?.storageValue),
            createdAt: updated.createdAt,
            updatedAt: updated.updatedAt,
          ),
        );
    _markPlanChanged();
    return updated;
  }

  @override
  Future<void> delete(String noteId) async {
    writeGate?.requireWritesAllowed();
    await lifecycleAccess.requireActive();
    await (database.delete(database.localQuickNotes)
          ..where((row) => row.userId.equals(userId))
          ..where((row) => row.id.equals(noteId)))
        .go();
    _markPlanChanged();
  }

  Future<QuickNote> _find(String noteId) async {
    final row =
        await (database.select(database.localQuickNotes)
              ..where((row) => row.userId.equals(userId))
              ..where((row) => row.id.equals(noteId)))
            .getSingleOrNull();
    if (row == null) throw StateError('随手记不存在或已不属于当前用户。');
    return _fromRow(row);
  }

  QuickNote _fromRow(LocalQuickNote row) => QuickNote(
    id: row.id,
    dateKey: row.dateKey,
    text: row.noteText,
    tag: QuickNoteTag.fromStorage(row.tag),
    createdAt: row.createdAt,
    updatedAt: row.updatedAt,
  );

  String _requiredText(String value) {
    final normalized = value.trim();
    if (normalized.isEmpty) throw ArgumentError('随手记内容不能为空。');
    if (normalized.runes.length > textMaxGraphemes) {
      throw ArgumentError('随手记不能超过 $textMaxGraphemes 个字符。');
    }
    return normalized;
  }

  DateTime _nextTimestamp([DateTime? previous]) {
    final candidate = _now().toUtc();
    final second = DateTime.fromMillisecondsSinceEpoch(
      candidate.millisecondsSinceEpoch - candidate.millisecond,
      isUtc: true,
    );
    if (previous == null) return second;
    final previousUtc = previous.toUtc();
    return second.isAfter(previousUtc)
        ? second
        : previousUtc.add(const Duration(seconds: 1));
  }
}
