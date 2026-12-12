/// 随手记的一枚轻标签。空值表示未选，一张随手记最多带一枚。
enum QuickNoteTag {
  mood,
  event,
  idea;

  String get storageValue => switch (this) {
    QuickNoteTag.mood => 'mood',
    QuickNoteTag.event => 'event',
    QuickNoteTag.idea => 'idea',
  };

  String get label => switch (this) {
    QuickNoteTag.mood => '情绪',
    QuickNoteTag.event => '事件',
    QuickNoteTag.idea => '灵感',
  };

  static QuickNoteTag? fromStorage(String? value) {
    if (value == null || value.isEmpty) return null;
    return switch (value) {
      'mood' => QuickNoteTag.mood,
      'event' => QuickNoteTag.event,
      'idea' => QuickNoteTag.idea,
      _ => throw ArgumentError('Unknown quick note tag: $value'),
    };
  }
}

/// 一条随手记：账号显示时区公民日 + 一句必填短句 + 可选单枚标签。
///
/// 它不属于日程，也没有完成状态；只随 Cloud Snapshot v7 跨端同步。
class QuickNote {
  const QuickNote({
    required this.id,
    required this.dateKey,
    required this.text,
    required this.createdAt,
    required this.updatedAt,
    this.tag,
  });

  final String id;

  /// 账号显示时区下的公民日，`YYYY-MM-DD`。
  final String dateKey;
  final String text;
  final QuickNoteTag? tag;
  final DateTime createdAt;
  final DateTime updatedAt;

  QuickNote copyWith({
    String? dateKey,
    String? text,
    Object? tag = _unchanged,
    DateTime? updatedAt,
  }) {
    return QuickNote(
      id: id,
      dateKey: dateKey ?? this.dateKey,
      text: text ?? this.text,
      tag: identical(tag, _unchanged) ? this.tag : tag as QuickNoteTag?,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

const _unchanged = Object();
