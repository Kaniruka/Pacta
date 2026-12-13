import 'dart:convert';

import 'package:drift/drift.dart';

import '../tasks/task_database.dart';
import 'national_focus_models.dart';
import 'national_focus_store_helpers.dart';

/// Card creation, editing, renaming, strengthening-level, and edit-history
/// operations for [LocalNationalFocusRepository].
class NationalFocusCardEditsStore {
  const NationalFocusCardEditsStore(this._ctx);

  final NationalFocusStoreContext _ctx;

  static const _maxCardEditsPerCard = 50;

  PactaDatabase get _db => _ctx.database;
  String get _userId => _ctx.userId;

  Future<NationalFocusCard> createCard(NationalFocusCardDraft draft) async {
    _ctx.writeGate?.requireWritesAllowed();
    await _ctx.settleDueCheckpoints();
    await _ctx.lifecycleAccess.requireActive();
    final timestamp = _ctx.nextTimestamp();
    final id = _ctx.uuid.v4();
    final name = _ctx.requiredText(draft.name, '名称');
    final triggerCondition = draft.triggerCondition.trim();
    final action = _ctx.requiredText(draft.action, '国策规则');
    final scope = _ctx.optionalText(draft.scope);
    final exceptionNotes = _ctx.optionalText(draft.exceptionNotes);
    final iconKey = _ctx.optionalText(draft.iconKey);
    final levels = _normalizeStrengtheningLevels(draft.strengtheningLevels);
    final activeLevel = _validateActiveStrengtheningLevel(
      draft.activeStrengtheningLevel,
      levels,
    );
    final card = NationalFocusCard(
      id: id,
      name: name,
      triggerCondition: triggerCondition,
      action: action,
      scope: scope,
      exceptionNotes: exceptionNotes,
      iconKey: iconKey,
      isInTree: false,
      state: NationalFocusCardState.extinguished,
      createdAt: timestamp,
      updatedAt: timestamp,
      strengtheningLevels: levels,
      activeStrengtheningLevel: activeLevel,
    );
    await _db.transaction(() async {
      await _db
          .into(_db.localNationalFocusCards)
          .insert(
            LocalNationalFocusCardsCompanion.insert(
              userId: _userId,
              id: card.id,
              name: card.name,
              triggerCondition: card.triggerCondition,
              action: card.action,
              scope: Value(card.scope),
              exceptionNotes: Value(card.exceptionNotes),
              iconKey: Value(card.iconKey),
              isInTree: const Value(false),
              parentId: const Value(null),
              state: Value(card.state.storageValue),
              activeStrengtheningLevel: Value(card.activeStrengtheningLevel),
              createdAt: timestamp,
              updatedAt: timestamp,
            ),
          );
      if (levels.isNotEmpty) {
        await _writeStrengtheningLevels(
          cardId: card.id,
          levels: levels,
          timestamp: timestamp,
        );
      }
      await _recordCardEdit(
        cardId: card.id,
        editedAt: timestamp,
        operation: 'create_card',
        name: card.name,
        action: card.action,
        exceptionNotes: card.exceptionNotes,
        activeStrengtheningLevel: card.activeStrengtheningLevel,
        strengtheningLevels: levels,
        changedFields: const ['created'],
      );
    });
    _ctx.markUserChange();
    return card;
  }

  Future<void> updateCard({
    required String cardId,
    required NationalFocusCardDraft draft,
  }) async {
    _ctx.writeGate?.requireWritesAllowed();
    await _ctx.settleDueCheckpoints();
    await _ctx.lifecycleAccess.requireActive();
    final normalized = NationalFocusCardDraft(
      name: _ctx.requiredText(draft.name, '名称'),
      triggerCondition: draft.triggerCondition.trim(),
      action: _ctx.requiredText(draft.action, '国策规则'),
      scope: _ctx.optionalText(draft.scope),
      exceptionNotes: _ctx.optionalText(draft.exceptionNotes),
      iconKey: _ctx.optionalText(draft.iconKey),
      strengtheningLevels: draft.strengtheningLevels,
      activeStrengtheningLevel: draft.activeStrengtheningLevel,
      updateStrengthening: draft.updateStrengthening,
    );
    var changed = false;
    await _db.transaction(() async {
      final card = await _ctx.findCardRow(cardId);
      if (card.deletedAt != null) {
        throw StateError('已删除的国策卡需要先恢复到卡片库。');
      }
      final updatesStrengthening =
          normalized.updateStrengthening ||
          normalized.strengtheningLevels != null;
      final levels = updatesStrengthening
          ? _normalizeStrengtheningLevels(normalized.strengtheningLevels)
          : const <NationalFocusStrengtheningLevel>[];
      final activeLevel = updatesStrengthening
          ? _validateActiveStrengtheningLevel(
              normalized.activeStrengtheningLevel,
              levels,
            )
          : card.activeStrengtheningLevel;
      final storedLevels = updatesStrengthening
          ? await (_db.select(_db.localNationalFocusStrengtheningLevels)
                  ..where(
                    (level) =>
                        level.userId.equals(_userId) &
                        level.cardId.equals(cardId),
                  )
                  ..orderBy([(level) => OrderingTerm.asc(level.levelNumber)]))
                .get()
          : const <LocalNationalFocusStrengtheningLevel>[];
      final levelsChanged =
          updatesStrengthening &&
          !_sameStrengtheningLevels(storedLevels, levels);
      final activeChanged =
          updatesStrengthening && card.activeStrengtheningLevel != activeLevel;
      final fieldsChanged =
          card.name != normalized.name ||
          card.triggerCondition != normalized.triggerCondition ||
          card.action != normalized.action ||
          card.scope != normalized.scope ||
          card.exceptionNotes != normalized.exceptionNotes ||
          card.iconKey != normalized.iconKey;
      if (!fieldsChanged && !levelsChanged && !activeChanged) return;

      final timestamp = _ctx.nextTimestamp(card.updatedAt);
      if (levelsChanged) {
        await _writeStrengtheningLevels(
          cardId: cardId,
          levels: levels,
          timestamp: timestamp,
          retainedCreatedAt: {
            for (final level in storedLevels)
              level.levelNumber: level.createdAt,
          },
        );
      }
      await _ctx.updateCard(
        card,
        LocalNationalFocusCardsCompanion(
          name: Value(normalized.name),
          triggerCondition: Value(normalized.triggerCondition),
          action: Value(normalized.action),
          scope: Value(normalized.scope),
          exceptionNotes: Value(normalized.exceptionNotes),
          iconKey: Value(normalized.iconKey),
          activeStrengtheningLevel: updatesStrengthening
              ? Value(activeLevel)
              : const Value.absent(),
          updatedAt: Value(timestamp),
        ),
      );
      final changedFields = <String>[
        if (card.name != normalized.name) 'name',
        if (card.action != normalized.action) 'action',
        if (card.exceptionNotes != normalized.exceptionNotes) 'exception_notes',
        if (levelsChanged) 'strengthening_levels',
        if (activeChanged) 'active_strengthening_level',
      ];
      if (changedFields.isNotEmpty) {
        await _recordCardEdit(
          cardId: cardId,
          editedAt: timestamp,
          operation: 'edit_card',
          name: normalized.name,
          action: normalized.action,
          exceptionNotes: normalized.exceptionNotes,
          activeStrengtheningLevel: updatesStrengthening
              ? activeLevel
              : card.activeStrengtheningLevel,
          strengtheningLevels: updatesStrengthening ? levels : null,
          changedFields: changedFields,
        );
      }
      changed = true;
    });
    // 信号在事务提交后发出，避免协调器在事务 Zone 内取快照或写生命周期。
    if (changed) _ctx.markUserChange();
  }

  Future<void> renameCard({
    required String cardId,
    required String name,
  }) async {
    _ctx.writeGate?.requireWritesAllowed();
    await _ctx.settleDueCheckpoints();
    await _ctx.lifecycleAccess.requireActive();
    final normalizedName = _ctx.requiredText(name, '名称');
    var changed = false;
    await _db.transaction(() async {
      final card = await _ctx.findCardRow(cardId);
      if (card.deletedAt != null) {
        throw StateError('已删除的国策卡需要先恢复到卡片库。');
      }
      if (card.name == normalizedName) return;
      final timestamp = _ctx.nextTimestamp(card.updatedAt);
      await _ctx.updateCard(
        card,
        LocalNationalFocusCardsCompanion(
          name: Value(normalizedName),
          updatedAt: Value(timestamp),
        ),
      );
      await _recordCardEdit(
        cardId: cardId,
        editedAt: timestamp,
        operation: 'rename_card',
        name: normalizedName,
        action: card.action,
        exceptionNotes: card.exceptionNotes,
        activeStrengtheningLevel: card.activeStrengtheningLevel,
        changedFields: const ['name'],
      );
      changed = true;
    });
    if (changed) _ctx.markUserChange();
  }

  Future<NationalFocusStrengtheningLevel> saveStrengtheningLevel({
    required String cardId,
    int? levelNumber,
    required NationalFocusStrengtheningLevelDraft draft,
  }) async {
    _ctx.writeGate?.requireWritesAllowed();
    await _ctx.settleDueCheckpoints();
    await _ctx.lifecycleAccess.requireActive();
    final triggerOverride = _ctx.optionalText(draft.triggerCondition);
    final actionOverride = _ctx.optionalText(draft.action);
    if (triggerOverride == null && actionOverride == null) {
      throw ArgumentError('至少填写一项强化要求；留空字段会沿用基础要求。');
    }

    var changed = false;
    final saved = await _db.transaction(() async {
      final card = await _ctx.findCardRow(cardId);
      if (card.deletedAt != null) {
        throw StateError('已删除的国策卡需要先恢复到卡片库。');
      }
      final storedLevels =
          await (_db.select(_db.localNationalFocusStrengtheningLevels)
                ..where(
                  (level) =>
                      level.userId.equals(_userId) &
                      level.cardId.equals(cardId),
                )
                ..orderBy([(level) => OrderingTerm.asc(level.levelNumber)]))
              .get();

      final isCreating = levelNumber == null;
      final targetLevelNumber =
          levelNumber ??
          (storedLevels.isEmpty ? 1 : storedLevels.last.levelNumber + 1);
      if (targetLevelNumber < 1 ||
          targetLevelNumber > maxNationalFocusStrengtheningLevels) {
        throw ArgumentError(
          '强化等级只能在 1 到 $maxNationalFocusStrengtheningLevels 之间。',
        );
      }
      LocalNationalFocusStrengtheningLevel? existing;
      for (final level in storedLevels) {
        if (level.levelNumber == targetLevelNumber) {
          existing = level;
          break;
        }
      }
      if (isCreating) {
        if (storedLevels.length >= maxNationalFocusStrengtheningLevels) {
          throw StateError(
            '一张国策卡最多建立 $maxNationalFocusStrengtheningLevels 个强化等级。',
          );
        }
        if (existing != null) throw StateError('强化等级编号已存在。');
      } else if (existing == null) {
        throw StateError('找不到要编辑的强化等级。');
      }

      if (existing != null &&
          existing.triggerConditionOverride == triggerOverride &&
          existing.actionOverride == actionOverride) {
        return NationalFocusStrengtheningLevel(
          levelNumber: targetLevelNumber,
          triggerCondition: triggerOverride,
          action: actionOverride,
        );
      }

      final timestamp = _ctx.nextTimestamp(card.updatedAt);
      if (existing == null) {
        await _db
            .into(_db.localNationalFocusStrengtheningLevels)
            .insert(
              LocalNationalFocusStrengtheningLevelsCompanion.insert(
                userId: _userId,
                cardId: cardId,
                levelNumber: targetLevelNumber,
                triggerConditionOverride: Value(triggerOverride),
                actionOverride: Value(actionOverride),
                createdAt: timestamp,
                updatedAt: timestamp,
              ),
            );
      } else {
        await (_db.update(_db.localNationalFocusStrengtheningLevels)..where(
              (level) =>
                  level.userId.equals(_userId) &
                  level.cardId.equals(cardId) &
                  level.levelNumber.equals(targetLevelNumber),
            ))
            .write(
              LocalNationalFocusStrengtheningLevelsCompanion(
                triggerConditionOverride: Value(triggerOverride),
                actionOverride: Value(actionOverride),
                updatedAt: Value(timestamp),
              ),
            );
      }

      await _ctx.updateCard(
        card,
        LocalNationalFocusCardsCompanion(updatedAt: Value(timestamp)),
      );
      await _recordCardEdit(
        cardId: cardId,
        editedAt: timestamp,
        operation: 'edit_strengthening_level',
        name: card.name,
        action: card.action,
        exceptionNotes: card.exceptionNotes,
        activeStrengtheningLevel: card.activeStrengtheningLevel,
        changedFields: const ['strengthening_levels'],
      );
      changed = true;
      return NationalFocusStrengtheningLevel(
        levelNumber: targetLevelNumber,
        triggerCondition: triggerOverride,
        action: actionOverride,
      );
    });
    if (changed) _ctx.markUserChange();
    return saved;
  }

  Future<void> selectStrengtheningLevel({
    required String cardId,
    required int? levelNumber,
  }) async {
    _ctx.writeGate?.requireWritesAllowed();
    await _ctx.settleDueCheckpoints();
    await _ctx.lifecycleAccess.requireActive();
    var changed = false;
    await _db.transaction(() async {
      final card = await _ctx.findCardRow(cardId);
      if (card.deletedAt != null) {
        throw StateError('已删除的国策卡需要先恢复到卡片库。');
      }
      if (levelNumber != null &&
          (levelNumber < 1 ||
              levelNumber > maxNationalFocusStrengtheningLevels)) {
        throw ArgumentError(
          '强化等级只能在 1 到 $maxNationalFocusStrengtheningLevels 之间。',
        );
      }
      if (card.activeStrengtheningLevel == levelNumber) return;

      if (levelNumber != null) {
        final level =
            await (_db.select(_db.localNationalFocusStrengtheningLevels)..where(
                  (candidate) =>
                      candidate.userId.equals(_userId) &
                      candidate.cardId.equals(cardId) &
                      candidate.levelNumber.equals(levelNumber),
                ))
                .getSingleOrNull();
        if (level == null) throw StateError('找不到要采用的强化等级。');
      }

      final timestamp = _ctx.nextTimestamp(card.updatedAt);
      await _ctx.updateCard(
        card,
        LocalNationalFocusCardsCompanion(
          activeStrengtheningLevel: Value(levelNumber),
          updatedAt: Value(timestamp),
        ),
      );
      await _recordCardEdit(
        cardId: cardId,
        editedAt: timestamp,
        operation: 'select_strengthening_level',
        name: card.name,
        action: card.action,
        exceptionNotes: card.exceptionNotes,
        activeStrengtheningLevel: levelNumber,
        changedFields: const ['active_strengthening_level'],
      );
      changed = true;
    });
    if (changed) _ctx.markUserChange();
  }

  Future<void> _recordCardEdit({
    required String cardId,
    required DateTime editedAt,
    required String operation,
    required String name,
    required String action,
    required String? exceptionNotes,
    required int? activeStrengtheningLevel,
    required List<String> changedFields,
    List<NationalFocusStrengtheningLevel>? strengtheningLevels,
  }) async {
    final resolvedLevels =
        strengtheningLevels ??
        [
          for (final row
              in await (_db.select(_db.localNationalFocusStrengtheningLevels)
                    ..where(
                      (level) =>
                          level.userId.equals(_userId) &
                          level.cardId.equals(cardId),
                    )
                    ..orderBy([(level) => OrderingTerm.asc(level.levelNumber)]))
                  .get())
            NationalFocusStrengtheningLevel(
              levelNumber: row.levelNumber,
              triggerCondition: row.triggerConditionOverride,
              action: row.actionOverride,
            ),
        ];
    final sortedLevels = [...resolvedLevels]
      ..sort((left, right) => left.levelNumber.compareTo(right.levelNumber));
    final levelsJson = jsonEncode([
      for (final level in sortedLevels)
        {
          'level_number': level.levelNumber,
          'action_override': level.action,
          'trigger_condition_override': level.triggerCondition,
        },
    ]);
    await _db
        .into(_db.localNationalFocusCardEdits)
        .insert(
          LocalNationalFocusCardEditsCompanion.insert(
            id: _ctx.uuid.v4(),
            userId: _userId,
            cardId: cardId,
            editedAt: editedAt,
            source: 'app',
            operation: operation,
            name: name,
            action: action,
            exceptionNotes: Value(exceptionNotes),
            activeStrengtheningLevel: Value(activeStrengtheningLevel),
            strengtheningLevelsJson: Value(levelsJson),
            changedFieldsJson: Value(jsonEncode(changedFields)),
          ),
        );
    final rows =
        await (_db.select(_db.localNationalFocusCardEdits)
              ..where(
                (row) => row.userId.equals(_userId) & row.cardId.equals(cardId),
              )
              ..orderBy([
                (row) => OrderingTerm.desc(row.editedAt),
                (row) => OrderingTerm.desc(row.id),
              ]))
            .get();
    if (rows.length > _maxCardEditsPerCard) {
      final staleIds = [
        for (final row in rows.skip(_maxCardEditsPerCard)) row.id,
      ];
      await (_db.delete(
            _db.localNationalFocusCardEdits,
          )..where((row) => row.userId.equals(_userId) & row.id.isIn(staleIds)))
          .go();
    }
  }

  Future<void> _writeStrengtheningLevels({
    required String cardId,
    required List<NationalFocusStrengtheningLevel> levels,
    required DateTime timestamp,
    Map<int, DateTime> retainedCreatedAt = const {},
  }) async {
    await (_db.delete(_db.localNationalFocusStrengtheningLevels)..where(
          (level) => level.userId.equals(_userId) & level.cardId.equals(cardId),
        ))
        .go();
    for (final level in levels) {
      await _db
          .into(_db.localNationalFocusStrengtheningLevels)
          .insert(
            LocalNationalFocusStrengtheningLevelsCompanion.insert(
              userId: _userId,
              cardId: cardId,
              levelNumber: level.levelNumber,
              triggerConditionOverride: Value(level.triggerCondition),
              actionOverride: Value(level.action),
              createdAt: retainedCreatedAt[level.levelNumber] ?? timestamp,
              updatedAt: timestamp,
            ),
          );
    }
  }

  List<NationalFocusStrengtheningLevel> _normalizeStrengtheningLevels(
    List<NationalFocusStrengtheningLevel>? levels,
  ) {
    if (levels == null || levels.isEmpty) return const [];
    if (levels.length > maxNationalFocusStrengtheningLevels) {
      throw ArgumentError(
        '一张国策卡最多建立 $maxNationalFocusStrengtheningLevels 个强化等级。',
      );
    }
    final sorted = [...levels]
      ..sort((left, right) => left.levelNumber.compareTo(right.levelNumber));
    final normalized = <NationalFocusStrengtheningLevel>[];
    for (var index = 0; index < sorted.length; index++) {
      final level = sorted[index];
      if (level.levelNumber != index + 1) {
        throw ArgumentError('强化等级必须从 1 开始连续编号。');
      }
      final trigger = _ctx.optionalText(level.triggerCondition);
      final action = _ctx.optionalText(level.action);
      if (trigger == null && action == null) {
        throw ArgumentError(
          '强化等级 ${level.levelNumber} 至少填写一项强化要求；留空字段会沿用基础要求。',
        );
      }
      normalized.add(
        NationalFocusStrengtheningLevel(
          levelNumber: level.levelNumber,
          triggerCondition: trigger,
          action: action,
        ),
      );
    }
    return normalized;
  }

  int? _validateActiveStrengtheningLevel(
    int? activeLevel,
    List<NationalFocusStrengtheningLevel> levels,
  ) {
    if (activeLevel == null) return null;
    if (!levels.any((level) => level.levelNumber == activeLevel)) {
      throw ArgumentError('当前选中的强化等级不存在。');
    }
    return activeLevel;
  }

  bool _sameStrengtheningLevels(
    List<LocalNationalFocusStrengtheningLevel> stored,
    List<NationalFocusStrengtheningLevel> draft,
  ) {
    if (stored.length != draft.length) return false;
    for (var index = 0; index < draft.length; index++) {
      final left = stored[index];
      final right = draft[index];
      if (left.levelNumber != right.levelNumber ||
          _ctx.optionalText(left.triggerConditionOverride) !=
              _ctx.optionalText(right.triggerCondition) ||
          _ctx.optionalText(left.actionOverride) !=
              _ctx.optionalText(right.action)) {
        return false;
      }
    }
    return true;
  }
}
