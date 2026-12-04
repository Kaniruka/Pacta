import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:drift/drift.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../auth/user_lifecycle.dart';
import '../profile/account_time_zone.dart';
import '../tasks/task_database.dart';
import 'national_focus_checkpoints.dart';
import 'national_focus_models.dart';

/// 读取本地账号的国策结算检查点时区；无账号或未设置时回落默认国策时区。
Future<String> readAccountCheckpointTimeZoneId(
  PactaDatabase database,
  String? userId,
) async {
  if (userId == null) {
    return AccountTimeZones.defaultNationalFocusTimeZoneId;
  }
  final row = await (database.select(
    database.localProfileAccounts,
  )..where((entry) => entry.userId.equals(userId))).getSingleOrNull();
  return AccountTimeZones.checkpointTimeZoneId(row?.timeZoneId);
}

abstract interface class NationalFocusRepository {
  Stream<List<NationalFocusCard>> watchTreeCards();
  Stream<List<NationalFocusCard>> watchLibraryCards();
  Stream<List<NationalFocusCard>> watchDeletedCards();
  Future<List<NationalFocusCard>> getTreeCards();
  Future<List<NationalFocusCard>> getLibraryCards();
  Future<List<NationalFocusCard>> getDeletedCards();
  Future<NationalFocusCard> getCard(String cardId);
  Stream<List<NationalFocusGroup>> watchTreeGroups();
  Future<List<NationalFocusGroup>> getTreeGroups();
  Future<NationalFocusGroup> getGroup(String groupId);
  Future<NationalFocusGroup> createGroup({
    required NationalFocusGroupDraft draft,
    required List<String> memberCardIds,
    String? parentCardId,
    String? parentGroupId,
    bool lightUnlitMembers = false,
    bool confirmDownstreamCascade = false,
  });
  Future<NationalFocusGroup> upgradeCardToGroup({
    required String cardId,
    required NationalFocusGroupDraft draft,
  });
  Future<NationalFocusGroup> updateGroup({
    required String groupId,
    required NationalFocusGroupDraft draft,
    String? parentCardId,
    String? parentGroupId,
    bool clearParent = false,
    bool confirmDownstreamCascade = false,
  });
  Future<void> addCardToGroup({
    required String cardId,
    required String groupId,
    bool lightImmediately = false,
    bool confirmDownstreamCascade = false,
  });
  Future<void> removeCardFromGroup({
    required String cardId,
    bool moveToLibrary = false,
  });
  Future<void> disbandGroup(String groupId);
  Future<void> moveGroupBranchToLibrary(String groupId);
  Future<NationalFocusCard> createCard(NationalFocusCardDraft draft);
  Future<void> updateCard({
    required String cardId,
    required NationalFocusCardDraft draft,
  });
  Future<void> renameCard({required String cardId, required String name});
  Future<NationalFocusStrengtheningLevel> saveStrengtheningLevel({
    required String cardId,
    int? levelNumber,
    required NationalFocusStrengtheningLevelDraft draft,
  });
  Future<void> selectStrengtheningLevel({
    required String cardId,
    required int? levelNumber,
  });
  Future<void> placeCard({
    required String cardId,
    String? parentId,
    String? parentGroupId,
  });
  Future<void> moveCardToLibrary(String cardId);
  Future<NationalFocusCardDeletion> deleteCard(String cardId);
  Future<void> restoreDeletedCard(String cardId);
  Future<void> lightCard(
    String cardId, {
    DateTime? expectedConfirmationCheckpoint,
  });
  Future<void> extinguishCard({
    required String cardId,
    String? failureReason,
    DateTime? expectedConfirmationCheckpoint,
  });
  Future<int> confirmToday({DateTime? expectedConfirmationCheckpoint});
  Future<void> settleDueCheckpoints();
  Stream<List<NationalFocusFailure>> watchFailures();
  Future<List<NationalFocusFailure>> getFailures({String? cardId});
  Future<void> updateFailureExplanation({
    required String batchId,
    required String? explanation,
  });

  /// 把一组失败记录标为已回顾；重复标记是幂等的，不产生额外副作用。
  Future<void> markFailureReviewed({required String batchId});
  Future<void> dispose();
}

abstract interface class NationalFocusRemoteDataSource {
  Future<List<NationalFocusSyncSource>> pull({required String userId});
  Future<void> upsertSources({
    required String userId,
    required List<NationalFocusSyncSource> sources,
  });
}

class InMemoryNationalFocusRemoteDataSource
    implements NationalFocusRemoteDataSource {
  final Map<String, Map<String, NationalFocusSyncSource>> _sourcesByUser = {};

  @override
  Future<List<NationalFocusSyncSource>> pull({required String userId}) async =>
      List.unmodifiable(_sourcesByUser[userId]?.values ?? const []);

  @override
  Future<void> upsertSources({
    required String userId,
    required List<NationalFocusSyncSource> sources,
  }) async {
    final byId = _sourcesByUser.putIfAbsent(userId, () => {});
    for (final source in sources) {
      byId.putIfAbsent(source.sourceId, () => source);
    }
  }
}

class SupabaseNationalFocusRemoteDataSource
    implements NationalFocusRemoteDataSource {
  SupabaseNationalFocusRemoteDataSource(this.client);

  final SupabaseClient client;

  @override
  Future<List<NationalFocusSyncSource>> pull({required String userId}) async {
    const pageSize = 500;
    final sources = <NationalFocusSyncSource>[];
    for (var offset = 0; ; offset += pageSize) {
      final page = await client
          .from('focus_sync_sources')
          .select()
          .eq('user_id', userId)
          .eq('entity_type', 'national_focus_tree')
          .eq('entity_id', _nationalFocusTreeEntityId)
          .order('occurred_at')
          .order('source_id')
          .range(offset, offset + pageSize - 1);
      sources.addAll(page.map(_nationalFocusSourceFromJson));
      if (page.length < pageSize) break;
    }
    return sources;
  }

  @override
  Future<void> upsertSources({
    required String userId,
    required List<NationalFocusSyncSource> sources,
  }) async {
    for (var offset = 0; offset < sources.length; offset += 200) {
      final chunk = sources.skip(offset).take(200);
      await client
          .from('focus_sync_sources')
          .upsert(
            [
              for (final source in chunk)
                _nationalFocusSourceToJson(source, userId: userId),
            ],
            onConflict: 'source_id',
            ignoreDuplicates: true,
          );
    }
  }
}

class UnavailableNationalFocusRemoteDataSource
    implements NationalFocusRemoteDataSource {
  const UnavailableNationalFocusRemoteDataSource();

  @override
  Future<List<NationalFocusSyncSource>> pull({required String userId}) async =>
      const [];

  @override
  Future<void> upsertSources({
    required String userId,
    required List<NationalFocusSyncSource> sources,
  }) async {}
}

/// 冻结树快照的 Cloud Snapshot v5 JSON：严格对象结构
/// {"cards": [...], "groups": [...]}，不为 v4 的裸数组留兼容分支。
String encodeNationalFocusTreeSnapshot({
  required List<Map<String, Object?>> cards,
  required List<Map<String, Object?>> groups,
}) => jsonEncode({'cards': cards, 'groups': groups});

/// 快照里的国策组结构（只冻结结构，不冻结任何统计）。
List<NationalFocusGroup> decodeNationalFocusSnapshotGroups(Object? raw) {
  if (raw is! List) return const [];
  return [
    for (final item in raw.whereType<Map<String, dynamic>>())
      NationalFocusGroup(
        id: item['id'] as String,
        name: item['name'] as String,
        iconKey: item['iconKey'] as String?,
        parentCardId: item['parentCardId'] as String?,
        parentGroupId: item['parentGroupId'] as String?,
        allowedFailures: item['allowedFailures'] as int? ?? 0,
        createdAt: DateTime.parse(item['createdAt'] as String),
        updatedAt: DateTime.parse(item['updatedAt'] as String),
      ),
  ];
}

const _nationalFocusTreeEntityId = '00000000-0000-4000-8000-000000000018';

class LocalNationalFocusRepository implements NationalFocusRepository {
  LocalNationalFocusRepository({
    required this.database,
    required this.userId,
    this.remote = const UnavailableNationalFocusRemoteDataSource(),
    this.cloudSyncEnabled = true,
    UserLifecycleAccess? lifecycleAccess,
    DateTime Function()? now,
  }) : lifecycleAccess =
           lifecycleAccess ?? const AlwaysActiveUserLifecycleAccess(),
       _now = now ?? DateTime.now {
    if (userId.trim().isEmpty) {
      throw ArgumentError.value(userId, 'userId', '用户标识不能为空。');
    }
  }

  final PactaDatabase database;
  final String userId;
  final NationalFocusRemoteDataSource remote;
  final bool cloudSyncEnabled;
  final UserLifecycleAccess lifecycleAccess;
  final DateTime Function() _now;
  final _uuid = const Uuid();

  @override
  Stream<List<NationalFocusCard>> watchTreeCards() =>
      _watchCards(inTree: true, deleted: false);

  @override
  Stream<List<NationalFocusCard>> watchLibraryCards() =>
      _watchCards(inTree: false, deleted: false);

  @override
  Stream<List<NationalFocusCard>> watchDeletedCards() =>
      _watchCards(inTree: false, deleted: true);

  Stream<List<NationalFocusCard>> _watchCards({
    required bool inTree,
    required bool deleted,
  }) async* {
    await settleDueCheckpoints();
    final query = database.select(database.localNationalFocusCards)
      ..where((card) => card.userId.equals(userId))
      ..where((card) => card.isInTree.equals(inTree))
      ..where(
        (card) =>
            deleted ? card.deletedAt.isNotNull() : card.deletedAt.isNull(),
      )
      ..orderBy([
        (card) => OrderingTerm.asc(card.createdAt),
        (card) => OrderingTerm.asc(card.id),
      ]);
    yield* query.watch().asyncMap(_cardsFromRows);
  }

  @override
  Future<List<NationalFocusCard>> getTreeCards() =>
      _getCards(inTree: true, deleted: false);

  @override
  Future<List<NationalFocusCard>> getLibraryCards() =>
      _getCards(inTree: false, deleted: false);

  @override
  Future<List<NationalFocusCard>> getDeletedCards() =>
      _getCards(inTree: false, deleted: true);

  @override
  Future<NationalFocusCard> getCard(String cardId) async {
    await settleDueCheckpoints();
    return _cardFromRow(await _findCardRow(cardId));
  }

  @override
  Future<NationalFocusCard> createCard(NationalFocusCardDraft draft) async {
    await settleDueCheckpoints();
    await lifecycleAccess.requireActive();
    final timestamp = _nextTimestamp();
    final id = _uuid.v4();
    final name = _requiredText(draft.name, '名称');
    final triggerCondition = draft.triggerCondition.trim();
    final action = _requiredText(draft.action, '国策规则');
    final scope = _optionalText(draft.scope);
    final exceptionNotes = _optionalText(draft.exceptionNotes);
    final iconKey = _optionalText(draft.iconKey);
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
    await database.transaction(() async {
      await database
          .into(database.localNationalFocusCards)
          .insert(
            LocalNationalFocusCardsCompanion.insert(
              userId: userId,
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
      await _recordSyncSnapshot(operation: 'create_card');
    });
    return card;
  }

  @override
  Future<void> updateCard({
    required String cardId,
    required NationalFocusCardDraft draft,
  }) async {
    await settleDueCheckpoints();
    await lifecycleAccess.requireActive();
    final normalized = NationalFocusCardDraft(
      name: _requiredText(draft.name, '名称'),
      triggerCondition: draft.triggerCondition.trim(),
      action: _requiredText(draft.action, '国策规则'),
      scope: _optionalText(draft.scope),
      exceptionNotes: _optionalText(draft.exceptionNotes),
      iconKey: _optionalText(draft.iconKey),
      strengtheningLevels: draft.strengtheningLevels,
      activeStrengtheningLevel: draft.activeStrengtheningLevel,
      updateStrengthening: draft.updateStrengthening,
    );
    await database.transaction(() async {
      final card = await _findCardRow(cardId);
      if (card.deletedAt != null) {
        throw StateError('已删除的国策卡需要先恢复到卡片库。');
      }
      // 编辑页把名称、图标、规则、例外与强化档位一起提交：这里先校验整份
      // 草稿，再在同一次事务里落盘，任何一项非法都不会留下半张卡。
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
          ? await (database.select(
                    database.localNationalFocusStrengtheningLevels,
                  )
                  ..where(
                    (level) =>
                        level.userId.equals(userId) &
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

      final timestamp = _nextTimestamp(card.updatedAt);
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
      await _updateCard(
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
      await _recordSyncSnapshot(operation: 'edit_card');
    });
  }

  @override
  Future<void> renameCard({
    required String cardId,
    required String name,
  }) async {
    await settleDueCheckpoints();
    await lifecycleAccess.requireActive();
    final normalizedName = _requiredText(name, '名称');
    await database.transaction(() async {
      final card = await _findCardRow(cardId);
      if (card.deletedAt != null) {
        throw StateError('已删除的国策卡需要先恢复到卡片库。');
      }
      if (card.name == normalizedName) return;
      final timestamp = _nextTimestamp(card.updatedAt);
      await _updateCard(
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
      await _recordSyncSnapshot(operation: 'rename_card');
    });
  }

  @override
  Future<NationalFocusStrengtheningLevel> saveStrengtheningLevel({
    required String cardId,
    int? levelNumber,
    required NationalFocusStrengtheningLevelDraft draft,
  }) async {
    await settleDueCheckpoints();
    await lifecycleAccess.requireActive();
    final triggerOverride = _optionalText(draft.triggerCondition);
    final actionOverride = _optionalText(draft.action);
    if (triggerOverride == null && actionOverride == null) {
      throw ArgumentError('至少填写一项强化要求；留空字段会沿用基础要求。');
    }

    final savedLevel = await database.transaction(() async {
      final card = await _findCardRow(cardId);
      if (card.deletedAt != null) {
        throw StateError('已删除的国策卡需要先恢复到卡片库。');
      }
      final storedLevels =
          await (database.select(database.localNationalFocusStrengtheningLevels)
                ..where(
                  (level) =>
                      level.userId.equals(userId) & level.cardId.equals(cardId),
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
        if (existing != null) {
          throw StateError('强化等级编号已存在。');
        }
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

      final timestamp = _nextTimestamp(card.updatedAt);
      if (existing == null) {
        await database
            .into(database.localNationalFocusStrengtheningLevels)
            .insert(
              LocalNationalFocusStrengtheningLevelsCompanion.insert(
                userId: userId,
                cardId: cardId,
                levelNumber: targetLevelNumber,
                triggerConditionOverride: Value(triggerOverride),
                actionOverride: Value(actionOverride),
                createdAt: timestamp,
                updatedAt: timestamp,
              ),
            );
      } else {
        await (database.update(database.localNationalFocusStrengtheningLevels)
              ..where(
                (level) =>
                    level.userId.equals(userId) &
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

      await _updateCard(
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
      await _recordSyncSnapshot(operation: 'edit_strengthening_level');
      return NationalFocusStrengtheningLevel(
        levelNumber: targetLevelNumber,
        triggerCondition: triggerOverride,
        action: actionOverride,
      );
    });
    return savedLevel;
  }

  @override
  Future<void> selectStrengtheningLevel({
    required String cardId,
    required int? levelNumber,
  }) async {
    await settleDueCheckpoints();
    await lifecycleAccess.requireActive();
    await database.transaction(() async {
      final card = await _findCardRow(cardId);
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

      LocalNationalFocusStrengtheningLevel? level;
      if (levelNumber != null) {
        level =
            await (database.select(
                  database.localNationalFocusStrengtheningLevels,
                )..where(
                  (candidate) =>
                      candidate.userId.equals(userId) &
                      candidate.cardId.equals(cardId) &
                      candidate.levelNumber.equals(levelNumber),
                ))
                .getSingleOrNull();
        if (level == null) throw StateError('找不到要采用的强化等级。');
      }

      final timestamp = _nextTimestamp(card.updatedAt);
      await _updateCard(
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
      await _recordSyncSnapshot(operation: 'select_strengthening_level');
    });
  }

  static const _maxCardEditsPerCard = 50;

  /// 追加一条只读的国策卡编辑历史记录，并将单卡历史裁剪到最近 50 条。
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
              in await (database.select(
                      database.localNationalFocusStrengtheningLevels,
                    )
                    ..where(
                      (level) =>
                          level.userId.equals(userId) &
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
    await database
        .into(database.localNationalFocusCardEdits)
        .insert(
          LocalNationalFocusCardEditsCompanion.insert(
            id: _uuid.v4(),
            userId: userId,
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
        await (database.select(database.localNationalFocusCardEdits)
              ..where(
                (row) => row.userId.equals(userId) & row.cardId.equals(cardId),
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
      await (database.delete(database.localNationalFocusCardEdits)
            ..where((row) => row.userId.equals(userId) & row.id.isIn(staleIds)))
          .go();
    }
  }

  /// 用草稿整体替换一张卡的强化档位。
  ///
  /// 只保留同编号档位的创建时间，规则与更新时间取本次保存的时间：编辑器
  /// 底部唯一「保存」按钮执行的就是这一次全量替换。
  Future<void> _writeStrengtheningLevels({
    required String cardId,
    required List<NationalFocusStrengtheningLevel> levels,
    required DateTime timestamp,
    Map<int, DateTime> retainedCreatedAt = const {},
  }) async {
    await (database.delete(database.localNationalFocusStrengtheningLevels)
          ..where(
            (level) =>
                level.userId.equals(userId) & level.cardId.equals(cardId),
          ))
        .go();
    for (final level in levels) {
      await database
          .into(database.localNationalFocusStrengtheningLevels)
          .insert(
            LocalNationalFocusStrengtheningLevelsCompanion.insert(
              userId: userId,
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

  /// 校验并归一化强化档位草稿：最多 5 级、编号从 1 连续递增、每级至少
  /// 一条非空规则。任何一项不满足都整体拒绝，不写半份草稿。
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
      final trigger = _optionalText(level.triggerCondition);
      final action = _optionalText(level.action);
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
          _optionalText(left.triggerConditionOverride) !=
              _optionalText(right.triggerCondition) ||
          _optionalText(left.actionOverride) != _optionalText(right.action)) {
        return false;
      }
    }
    return true;
  }

  @override
  Future<void> placeCard({
    required String cardId,
    String? parentId,
    String? parentGroupId,
  }) async {
    await settleDueCheckpoints();
    await lifecycleAccess.requireActive();
    if (parentId != null && parentGroupId != null) {
      throw ArgumentError('父卡片与父国策组不能同时指定。');
    }
    await database.transaction(() async {
      final index = await _loadTreeIndex();
      final card = index.cardsById[cardId];
      if (card == null) throw StateError('国策卡不存在或不属于当前用户。');
      if (card.deletedAt != null) {
        throw StateError('已删除的国策卡需要先恢复到卡片库。');
      }
      if (card.groupId != null) {
        throw StateError('这张卡片在国策组里；请先把它移出组，再改挂位置。');
      }

      final targetRef = _resolveParent(
        index,
        parentCardId: parentId,
        parentGroupId: parentGroupId,
      );
      if (targetRef != null) {
        if (targetRef.isCard && targetRef.id == cardId) {
          throw ArgumentError('国策卡不能成为自己的父节点。');
        }
        if (index.pathContains(targetRef, cardId)) {
          throw ArgumentError('不能把国策卡放到自己的后代节点下。');
        }
        final walk = index.ancestorsOf(targetRef);
        if (walk.broken) {
          throw StateError('所选父节点的树结构无效，无法继续放置。');
        }
        final blockReason = index.ancestorBlockReason([
          targetRef,
          ...walk.chain,
        ]);
        if (blockReason == NationalFocusAncestorBlockReason.extinguished) {
          final movedBranch = [card, ...index.descendantCardsOf(cardId)];
          if (movedBranch.any((candidate) {
            final state = NationalFocusCardState.fromStorage(candidate.state);
            return state == NationalFocusCardState.lit ||
                state == NationalFocusCardState.pendingTodayConfirmation;
          })) {
            throw StateError('不能把仍在点亮或待确认的分支放到熄灭父节点下。');
          }
        } else if (blockReason ==
            NationalFocusAncestorBlockReason.pendingTodayConfirmation) {
          final movedBranch = [card, ...index.descendantCardsOf(cardId)];
          if (movedBranch.any(
            (candidate) =>
                NationalFocusCardState.fromStorage(candidate.state) ==
                NationalFocusCardState.lit,
          )) {
            throw StateError('不能把已点亮的分支放到待确认父节点下。');
          }
        }
      }

      if (card.isInTree &&
          card.parentId == parentId &&
          card.parentGroupId == parentGroupId) {
        return;
      }
      await _updateCard(
        card,
        LocalNationalFocusCardsCompanion(
          isInTree: const Value(true),
          parentId: Value(parentId),
          parentGroupId: Value(parentGroupId),
          updatedAt: Value(_nextTimestamp(card.updatedAt)),
        ),
      );
      await _recordSyncSnapshot(operation: 'place_card');
    });
  }

  @override
  Future<void> moveCardToLibrary(String cardId) async {
    await settleDueCheckpoints();
    await lifecycleAccess.requireActive();
    await database.transaction(() async {
      final index = await _loadTreeIndex();
      final card = index.cardsById[cardId];
      if (card == null) throw StateError('国策卡不存在或不属于当前用户。');
      if (card.deletedAt != null) {
        throw StateError('已删除的国策卡需要先恢复到卡片库。');
      }
      final groupId = card.groupId;
      if (groupId != null) {
        // 组成员离组必须先经过组生命周期：成员离开会收敛容错并可能连带
        // 熄灭下游，不能由「移入卡片库」绕过。
        await _removeMemberToLibrary(index, card, groupId);
        await _recordSyncSnapshot(operation: 'move_card_to_library');
        return;
      }
      if (!card.isInTree) return;
      final branch = [card, ...index.descendantCardsOf(card.id)];
      for (final branchCard in branch) {
        await _sendCardToLibrary(branchCard);
      }
      await _recordSyncSnapshot(operation: 'move_card_to_library');
    });
  }

  /// 组成员移入卡片库：走移除成员规则（含最后一个成员的整组解散）。
  Future<void> _removeMemberToLibrary(
    _NationalFocusTreeIndex index,
    LocalNationalFocusCard card,
    String groupId,
  ) async {
    final group = index.groupsById[groupId];
    if (group == null) throw StateError('国策组不存在或不属于当前用户。');
    final remaining = [
      for (final member in index.membersByGroup[groupId] ?? const [])
        if (member.id != card.id) member,
    ];
    if (remaining.isEmpty) {
      await _promoteGroupChildren(index, group);
      await _deleteGroupRow(group.id);
      await _sendCardToLibrary(card);
      return;
    }
    final nextAllowedFailures = math.min(
      group.allowedFailures,
      math.max(0, remaining.length - 1),
    );
    final remainingMetrics = index.metricsFor(
      groupId,
      allowedFailuresOverride: nextAllowedFailures,
      excludeCardIds: {card.id},
    );
    if (remainingMetrics.isExtinguished &&
        _hasActiveDownstreamCards(index, groupId)) {
      throw StateError('移入卡片库会让国策组「${group.name}」熄灭并连带熄灭下游节点；请先处理下游节点。');
    }
    await _sendCardToLibrary(card);
    if (nextAllowedFailures != group.allowedFailures) {
      await _updateGroupRow(
        group,
        LocalNationalFocusGroupsCompanion(
          allowedFailures: Value(nextAllowedFailures),
          updatedAt: Value(_nextTimestamp(group.updatedAt)),
        ),
      );
    }
  }

  @override
  Future<NationalFocusCardDeletion> deleteCard(String cardId) async {
    await settleDueCheckpoints();
    await lifecycleAccess.requireActive();
    final deletion = await database.transaction(() async {
      final card =
          await (database.select(database.localNationalFocusCards)
                ..where((candidate) => candidate.userId.equals(userId))
                ..where((candidate) => candidate.id.equals(cardId)))
              .getSingleOrNull();
      if (card == null) {
        return NationalFocusCardDeletion.permanentlyDeleted;
      }
      if (card.deletedAt != null) {
        return NationalFocusCardDeletion.softDeleted;
      }
      if (card.isInTree) {
        throw StateError('请先把国策卡移入卡片库，再删除。');
      }
      final attachedCards =
          await (database.select(database.localNationalFocusCards)
                ..where((candidate) => candidate.userId.equals(userId))
                ..where((candidate) => candidate.parentId.equals(cardId)))
              .get();
      if (attachedCards.isNotEmpty) {
        throw StateError('请先把所属分支移入卡片库，再删除。');
      }

      final failures = await (database.select(
        database.localNationalFocusFailures,
      )..where((failure) => failure.userId.equals(userId))).get();
      var referencedByHistory = false;
      for (final failure in failures) {
        if (failure.cardId == cardId) {
          referencedByHistory = true;
          break;
        }
        try {
          final snapshot = jsonDecode(failure.treeSnapshot);
          final cards = snapshot is Map<String, dynamic>
              ? snapshot['cards'] as List<dynamic>? ?? const []
              : const <dynamic>[];
          if (cards.any(
            (entry) => (entry as Map<String, dynamic>)['id'] == cardId,
          )) {
            referencedByHistory = true;
            break;
          }
        } on FormatException {
          throw StateError('无法读取国策历史快照；为保护历史记录，无法删除这张卡。');
        } on TypeError {
          throw StateError('国策历史快照格式无效；为保护历史记录，无法删除这张卡。');
        }
      }

      if (!referencedByHistory) {
        await (database.delete(database.localNationalFocusStrengtheningLevels)
              ..where(
                (level) =>
                    level.userId.equals(userId) & level.cardId.equals(cardId),
              ))
            .go();
        await (database.delete(database.localNationalFocusCardEdits)..where(
              (edit) => edit.userId.equals(userId) & edit.cardId.equals(cardId),
            ))
            .go();
        await (database.delete(database.localNationalFocusCards)
              ..where((candidate) => candidate.userId.equals(userId))
              ..where((candidate) => candidate.id.equals(cardId)))
            .go();
        await _recordSyncSnapshot(
          operation: 'permanently_delete_card',
          deletedCardIds: {cardId},
        );
        return NationalFocusCardDeletion.permanentlyDeleted;
      }

      final deletedAt = _nextTimestamp(card.updatedAt);
      await _updateCard(
        card,
        LocalNationalFocusCardsCompanion(
          deletedAt: Value(deletedAt),
          updatedAt: Value(deletedAt),
        ),
      );
      await _recordSyncSnapshot(operation: 'soft_delete_card');
      return NationalFocusCardDeletion.softDeleted;
    });
    return deletion;
  }

  @override
  Future<void> restoreDeletedCard(String cardId) async {
    await settleDueCheckpoints();
    await lifecycleAccess.requireActive();
    await database.transaction(() async {
      final card = await _findCardRow(cardId);
      if (card.deletedAt == null && !card.isInTree) return;
      if (card.deletedAt == null || card.isInTree) {
        throw StateError('已删除列表中找不到这张国策卡。');
      }
      await _updateCard(
        card,
        LocalNationalFocusCardsCompanion(
          deletedAt: const Value(null),
          isInTree: const Value(false),
          parentId: const Value(null),
          updatedAt: Value(_nextTimestamp(card.updatedAt)),
        ),
      );
      await _recordSyncSnapshot(operation: 'restore_deleted_card');
    });
  }

  @override
  Future<void> lightCard(
    String cardId, {
    DateTime? expectedConfirmationCheckpoint,
  }) async {
    await settleDueCheckpoints();
    await lifecycleAccess.requireActive();
    final zoneId = await _accountCheckpointTimeZoneId();
    await database.transaction(() async {
      final index = await _loadTreeIndex();
      final card = index.cardsById[cardId];
      if (card == null) throw StateError('国策卡不存在或不属于当前用户。');
      if (card.deletedAt != null) {
        throw StateError('已删除的国策卡需要先恢复到卡片库。');
      }
      if (!card.isInTree) {
        throw StateError('卡片需要先放入国策树才能点亮。');
      }
      if (expectedConfirmationCheckpoint != null) {
        // A batch confirmation captured its checkpoint window. Settlement above
        // may already have failed the node or started a new day, so the stale
        // window must never relight it.
        final windowEnd = nextNationalFocusCheckpoint(
          _trustedNow(),
          timeZoneId: zoneId,
        );
        if (!windowEnd.isAtSameMomentAs(expectedConfirmationCheckpoint)) {
          throw StateError('确认窗口已跨过检查点；请刷新后重试。');
        }
        if (card.state == NationalFocusCardState.extinguished.storageValue) {
          throw StateError('这个节点已按检查点结算，不能再按旧确认点亮。');
        }
      }
      // 上游未点亮的卡片与上游未点亮的国策组都挡住手动点亮/确认（熄灭或待今日确认）。
      // 组成员自己的组不在祖先链上，因此重新点亮/确认组内成员始终可行——这正是
      // 组从熄灭或待确认推进到点亮的唯一途径。
      final ancestors = index.ancestorsOf(_NationalFocusTreeRef.card(card));
      if (ancestors.broken) {
        throw StateError('现有国策树结构无效，无法点亮节点。');
      }
      String? pendingBlockMessage;
      for (final ancestor in ancestors.chain) {
        final ancestorCard = ancestor.card;
        if (ancestorCard != null) {
          final ancestorState = index.stateOf(ancestorCard);
          if (ancestorState == NationalFocusCardState.extinguished) {
            throw StateError('父节点熄灭期间不能点亮子节点。');
          }
          if (ancestorState ==
              NationalFocusCardState.pendingTodayConfirmation) {
            pendingBlockMessage ??= '请先确认父节点今日有效。';
          }
        } else {
          final groupState = index.metricsFor(ancestor.id).derivedState;
          if (groupState == NationalFocusCardState.extinguished) {
            throw StateError('上级国策组熄灭期间不能点亮它的下游节点。');
          }
          if (groupState == NationalFocusCardState.pendingTodayConfirmation) {
            pendingBlockMessage ??= '请先确认上级国策组今日有效。';
          }
        }
      }
      if (pendingBlockMessage != null) {
        throw StateError(pendingBlockMessage);
      }
      if (card.state == NationalFocusCardState.lit.storageValue) return;

      await _updateCard(
        card,
        LocalNationalFocusCardsCompanion(
          state: Value(NationalFocusCardState.lit.storageValue),
          currentConsecutiveDays: Value(
            card.maintenanceCycleStarted ? card.currentConsecutiveDays : 0,
          ),
          maintenanceCycleStarted: const Value(true),
          failureReason: const Value(null),
          cascadeSourceCardId: const Value(null),
          cascadeSourceGroupId: const Value(null),
          cascadePriorState: const Value(null),
          updatedAt: Value(_nextTimestamp(card.updatedAt)),
        ),
      );
      await _recordSyncSnapshot(operation: 'light_card');
    });
  }

  @override
  Future<void> extinguishCard({
    required String cardId,
    String? failureReason,
    DateTime? expectedConfirmationCheckpoint,
  }) async {
    await settleDueCheckpoints();
    await lifecycleAccess.requireActive();
    final zoneId = await _accountCheckpointTimeZoneId();
    await database.transaction(() async {
      final index = await _loadTreeIndex();
      final card = index.cardsById[cardId];
      if (card == null) throw StateError('国策卡不存在或不属于当前用户。');
      if (card.deletedAt != null) {
        throw StateError('已删除的国策卡需要先恢复到卡片库。');
      }
      if (!card.isInTree) {
        throw StateError('卡片不在国策树中。');
      }
      if (expectedConfirmationCheckpoint != null) {
        final windowEnd = nextNationalFocusCheckpoint(
          _trustedNow(),
          timeZoneId: zoneId,
        );
        if (!windowEnd.isAtSameMomentAs(expectedConfirmationCheckpoint)) {
          throw StateError('熄灭窗口已跨过检查点；请刷新后重试。');
        }
      }
      if (card.state == NationalFocusCardState.extinguished.storageValue) {
        return;
      }
      await _updateCard(
        card,
        LocalNationalFocusCardsCompanion(
          state: Value(NationalFocusCardState.extinguished.storageValue),
          failureReason: Value(_optionalText(failureReason)),
          updatedAt: Value(_nextTimestamp(card.updatedAt)),
        ),
      );
      index.stateOverrides[card.id] = NationalFocusCardState.extinguished;

      final groupId = card.groupId;
      if (groupId != null) {
        // 组成员熄灭：组内兄弟之间绝不互相熄灭（Q4），只按容错边界向下游扩散。
        final metricsAfter = index.metricsFor(
          groupId,
          extraMemberStates: {card.id: NationalFocusCardState.extinguished},
        );
        if (metricsAfter.isExtinguished) {
          await _cascadeDownstreamOfGroup(
            index,
            groupId: groupId,
            cascadeSourceCardId: null,
          );
        }
      } else {
        // 上游卡片熄灭：穿透国策组，把组内成员与下游一起带走（Q9）。
        await _cascadeDownstreamOfCard(
          index,
          card: card,
          cascadeSourceCardId: card.id,
        );
      }
      await _recordSyncSnapshot(operation: 'extinguish_card');
    });
  }

  /// 上游卡片 [card] 熄灭时，穿透国策组级联到所有下游卡片。
  Future<void> _cascadeDownstreamOfCard(
    _NationalFocusTreeIndex index, {
    required LocalNationalFocusCard card,
    required String cascadeSourceCardId,
    DateTime? updatedAt,
  }) async {
    final descendants = index.descendantCardsOf(
      card.id,
      includeGroupMembers: true,
    );
    for (final descendant in descendants) {
      final state = NationalFocusCardState.fromStorage(descendant.state);
      final hasExistingCascade =
          descendant.cascadeSourceCardId != null ||
          descendant.cascadeSourceGroupId != null;
      if (state == NationalFocusCardState.extinguished && !hasExistingCascade) {
        // Preserve a child's own already-pending failure as an independent
        // source, and leave a previously settled failure untouched.
        continue;
      }
      final stateBeforeCascade = descendant.cascadePriorState == null
          ? state
          : NationalFocusCardState.fromStorage(descendant.cascadePriorState!);
      await _updateCard(
        descendant,
        LocalNationalFocusCardsCompanion(
          state: Value(NationalFocusCardState.extinguished.storageValue),
          failureReason: const Value(null),
          cascadeSourceCardId: Value(cascadeSourceCardId),
          cascadeSourceGroupId: const Value(null),
          cascadePriorState: Value(stateBeforeCascade.storageValue),
          updatedAt: Value(updatedAt ?? _nextTimestamp(descendant.updatedAt)),
        ),
      );
      index.stateOverrides[descendant.id] = NationalFocusCardState.extinguished;
    }
  }

  @override
  Future<int> confirmToday({DateTime? expectedConfirmationCheckpoint}) async {
    await settleDueCheckpoints();
    await lifecycleAccess.requireActive();
    final zoneId = await _accountCheckpointTimeZoneId();
    final confirmedCardIds = <String>[];
    final confirmedCount = await database.transaction(() async {
      if (expectedConfirmationCheckpoint != null) {
        final windowEnd = nextNationalFocusCheckpoint(
          _trustedNow(),
          timeZoneId: zoneId,
        );
        if (!windowEnd.isAtSameMomentAs(expectedConfirmationCheckpoint)) {
          return 0;
        }
      }
      // Q8：自顶向下逐个确认。每确认一张就重算它所在的组，组的派生状态
      // 决定下游是否还能被这一轮批量确认覆盖。
      final index = await _loadTreeIndex();
      var count = 0;
      for (final card in index.treeCardsInTopologicalOrder()) {
        if (index.stateOf(card) !=
            NationalFocusCardState.pendingTodayConfirmation) {
          continue;
        }
        // Cards with exception or precedent notes are confirmed one by one so
        // the batch action cannot bypass their user-authored judgment.
        if (card.exceptionNotes?.trim().isNotEmpty ?? false) continue;
        if (_isBlockedForConfirmation(index, card)) continue;
        await _updateCard(
          card,
          LocalNationalFocusCardsCompanion(
            state: Value(NationalFocusCardState.lit.storageValue),
            failureReason: const Value(null),
            cascadeSourceCardId: const Value(null),
            cascadeSourceGroupId: const Value(null),
            cascadePriorState: const Value(null),
            updatedAt: Value(_nextTimestamp(card.updatedAt)),
          ),
        );
        index.stateOverrides[card.id] = NationalFocusCardState.lit;
        confirmedCardIds.add(card.id);
        count++;
      }
      if (confirmedCardIds.isNotEmpty) {
        await _recordSyncSnapshot(
          operation: 'confirm_today',
          checkpointAt: nextNationalFocusCheckpoint(
            _trustedNow(),
            timeZoneId: zoneId,
          ),
          confirmedCardIds: confirmedCardIds,
        );
      }
      return count;
    });
    return confirmedCount;
  }

  /// 批量确认时这张卡是否被上游挡住：祖先卡片或祖先国策组熄灭即挡住。
  bool _isBlockedForConfirmation(
    _NationalFocusTreeIndex index,
    LocalNationalFocusCard card,
  ) {
    final ancestors = index.ancestorsOf(_NationalFocusTreeRef.card(card));
    if (ancestors.broken) return true;
    return index.isBlockedByAncestor(ancestors.chain);
  }

  @override
  Future<void> settleDueCheckpoints() async {
    await database.transaction(() async {
      await _settleCheckpointsThrough(_now().toUtc());
    });
  }

  Future<void> _settleCheckpointsThrough(DateTime now) async {
    // 账号时区决定换天：当地 04:00 就是一次检查点，设备时区只影响显示。
    final zoneId = await _accountCheckpointTimeZoneId();
    final progress = await (database.select(
      database.localNationalFocusMaintenance,
    )..where((row) => row.userId.equals(userId))).getSingleOrNull();
    if (progress == null) {
      await database
          .into(database.localNationalFocusMaintenance)
          .insert(
            LocalNationalFocusMaintenanceCompanion.insert(
              userId: userId,
              lastSettledCheckpointAt: nationalFocusCheckpointAtOrBefore(
                now,
                timeZoneId: zoneId,
              ),
            ),
          );
      await _recordSyncSnapshot(operation: 'initialize_checkpoints');
      return;
    }

    var lastSettled = progress.lastSettledCheckpointAt.toUtc();
    var checkpoint = nextNationalFocusCheckpoint(
      lastSettled,
      timeZoneId: zoneId,
      lastSettledCheckpointAt: lastSettled,
    );
    while (!checkpoint.isAfter(now)) {
      await _settleCheckpoint(checkpoint);
      lastSettled = checkpoint;
      await (database.update(
        database.localNationalFocusMaintenance,
      )..where((row) => row.userId.equals(userId))).write(
        LocalNationalFocusMaintenanceCompanion(
          lastSettledCheckpointAt: Value(checkpoint),
        ),
      );
      final checkpointFailures = await (database.select(
        database.localNationalFocusFailures,
      )..where((failure) => failure.userId.equals(userId))).get();
      await _recordSyncSnapshot(
        operation: 'settle_checkpoint',
        checkpointAt: checkpoint,
        missedConfirmationCardIds: [
          for (final failure in checkpointFailures)
            if (failure.checkpointAt.isAtSameMomentAs(checkpoint) &&
                failure.cause ==
                    NationalFocusFailureCause.missedConfirmation.storageValue)
              failure.cardId,
        ],
      );
      // 每次都用新的已结算时刻作为锚点：时区改变时不会回拨进度，也不会在
      // 12 小时内重复结算。
      checkpoint = nextNationalFocusCheckpoint(
        lastSettled,
        timeZoneId: zoneId,
        lastSettledCheckpointAt: lastSettled,
      );
    }
  }

  DateTime _trustedNow() => _now().toUtc();

  /// 结算用的账号时区：账号资料里的 IANA 值，读不到就按北京时间。
  ///
  /// 账号时区随账号同步，不跟随设备；因此同一账号在任何手机上换天时刻一致。
  Future<String> _accountCheckpointTimeZoneId() =>
      readAccountCheckpointTimeZoneId(database, userId);

  /// 供界面读取同一份结算时区，避免界面显示的窗口与仓储实际结算的窗口分叉。
  Future<String> checkpointTimeZoneId() async => _accountCheckpointTimeZoneId();

  Future<void> _settleCheckpoint(
    DateTime checkpoint, {
    Set<String>? onlyCardIds,
  }) async {
    final index = await _loadTreeIndex();
    final storedCards =
        [
          for (final card in index.cardsById.values)
            if (card.isInTree || card.maintenanceCycleStarted) card,
        ]..sort((left, right) {
          final byCreated = left.createdAt.compareTo(right.createdAt);
          return byCreated != 0 ? byCreated : left.id.compareTo(right.id);
        });
    final cards = onlyCardIds == null
        ? storedCards
        : storedCards
              .where((card) => onlyCardIds.contains(card.id))
              .toList(growable: false);
    if (cards.isEmpty) return;

    final plannedFailures = _planIndependentFailures(storedCards, index);
    final failureSourceCardIds = _failureSourceCardIds(
      storedCards,
      index,
      plannedFailures,
    );
    final failedCardIds = {
      for (final entry in failureSourceCardIds.entries)
        if (entry.key == entry.value) entry.key,
    };
    final plannedCascades = _planSettledCascades(
      index,
      failedCardIds: failedCardIds,
    );
    final snapshotJson = await _failureSnapshotJson(
      index,
      storedCards,
      failureSourceCardIds: failureSourceCardIds,
      plannedCascades: plannedCascades,
    );
    final missedConfirmationBatchId =
        plannedFailures.values.any(
          (failure) =>
              failure.cause == NationalFocusFailureCause.missedConfirmation,
        )
        ? _uuid.v4()
        : null;

    for (final card in cards) {
      final plannedFailure = plannedFailures[card.id];
      if (plannedFailure == null) continue;
      await _recordFailure(
        card: card,
        checkpoint: checkpoint,
        cause: plannedFailure.cause,
        failureReason: plannedFailure.failureReason,
        batchId:
            plannedFailure.cause == NationalFocusFailureCause.missedConfirmation
            ? missedConfirmationBatchId!
            : _uuid.v4(),
        snapshotJson: snapshotJson,
      );
    }

    for (final card in cards) {
      final failureSourceId = failureSourceCardIds[card.id];
      final state = NationalFocusCardState.fromStorage(card.state);
      if (failureSourceId != null ||
          state == NationalFocusCardState.extinguished) {
        if (state == NationalFocusCardState.extinguished &&
            !card.maintenanceCycleStarted &&
            card.cascadeSourceCardId == null &&
            card.cascadeSourceGroupId == null) {
          continue;
        }
        final cascade = plannedCascades[card.id];
        final preserveExistingCascade =
            cascade == null &&
            !card.maintenanceCycleStarted &&
            failureSourceId == null;
        await _updateCard(
          card,
          LocalNationalFocusCardsCompanion(
            state: Value(NationalFocusCardState.extinguished.storageValue),
            currentConsecutiveDays: const Value(0),
            maintenanceCycleStarted: const Value(false),
            failureReason: const Value(null),
            cascadeSourceCardId: preserveExistingCascade
                ? const Value.absent()
                : Value(cascade?.cascadeSourceCardId),
            cascadeSourceGroupId: preserveExistingCascade
                ? const Value.absent()
                : Value(cascade?.cascadeSourceGroupId),
            cascadePriorState: preserveExistingCascade
                ? const Value.absent()
                : Value(cascade?.cascadePriorState.storageValue),
            updatedAt: Value(checkpoint),
          ),
        );
        index.stateOverrides[card.id] = NationalFocusCardState.extinguished;
      } else if (state == NationalFocusCardState.lit) {
        // 组内存活的点亮成员照常累计成功日与连胜，即使同组兄弟失败导致
        // 整组熄灭并连带熄灭下游（Q4：不惩罚守规矩的兄弟）。
        final currentConsecutive = card.currentConsecutiveDays + 1;
        await _updateCard(
          card,
          LocalNationalFocusCardsCompanion(
            state: Value(
              NationalFocusCardState.pendingTodayConfirmation.storageValue,
            ),
            successfulDays: Value(card.successfulDays + 1),
            currentConsecutiveDays: Value(currentConsecutive),
            bestConsecutiveDays: Value(
              currentConsecutive > card.bestConsecutiveDays
                  ? currentConsecutive
                  : card.bestConsecutiveDays,
            ),
            maintenanceCycleStarted: const Value(true),
            failureReason: const Value(null),
            cascadeSourceCardId: const Value(null),
            cascadeSourceGroupId: const Value(null),
            cascadePriorState: const Value(null),
            updatedAt: Value(checkpoint),
          ),
        );
        index.stateOverrides[card.id] =
            NationalFocusCardState.pendingTodayConfirmation;
      }
    }
  }

  /// 按自顶向下拓扑顺序推导本次检查点结算后的级联归因（卡片与国策组）。
  ///
  /// 冻结快照与写库更新共用同一份结果，确保 `tree_snapshot` 与树表上的
  /// `cascadeSourceCardId` / `cascadeSourceGroupId` / `cascadePriorState` 一致。
  Map<String, _PlannedNationalFocusCascade> _planSettledCascades(
    _NationalFocusTreeIndex index, {
    required Set<String> failedCardIds,
  }) {
    final cascades = <String, _PlannedNationalFocusCascade>{};

    void recordCascade(
      LocalNationalFocusCard target, {
      required String? sourceCardId,
      required String? sourceGroupId,
    }) {
      if (failedCardIds.contains(target.id)) return;
      if (cascades.containsKey(target.id)) return;
      final state = NationalFocusCardState.fromStorage(target.state);
      final hasExistingCascade =
          target.cascadeSourceCardId != null ||
          target.cascadeSourceGroupId != null;
      if (state == NationalFocusCardState.extinguished && !hasExistingCascade) {
        return;
      }
      final prior = target.cascadePriorState == null
          ? state
          : NationalFocusCardState.fromStorage(target.cascadePriorState!);
      cascades[target.id] = _PlannedNationalFocusCascade(
        cascadeSourceCardId: sourceCardId,
        cascadeSourceGroupId: sourceGroupId,
        cascadePriorState: prior,
      );
    }

    for (final card in index.treeCardsInTopologicalOrder()) {
      if (!failedCardIds.contains(card.id)) continue;
      if (card.cascadeSourceCardId != null ||
          card.cascadeSourceGroupId != null) {
        continue;
      }
      for (final descendant in index.descendantCardsOf(
        card.id,
        includeGroupMembers: true,
      )) {
        recordCascade(descendant, sourceCardId: card.id, sourceGroupId: null);
      }
    }

    final touchedGroups =
        [
          for (final group in index.groupsById.values)
            if ((index.membersByGroup[group.id] ?? const []).any(
              (member) => failedCardIds.contains(member.id),
            ))
              group,
        ]..sort(
          (left, right) =>
              _groupDepth(left, index).compareTo(_groupDepth(right, index)),
        );
    for (final group in touchedGroups) {
      final members = index.membersByGroup[group.id] ?? const [];
      final settledMetrics = index.metricsFor(
        group.id,
        extraMemberStates: {
          for (final member in members)
            if (failedCardIds.contains(member.id))
              member.id: NationalFocusCardState.extinguished,
        },
      );
      if (!settledMetrics.isExtinguished) continue;
      for (final downstream in index.downstreamCardsOfGroup(group.id)) {
        recordCascade(downstream, sourceCardId: null, sourceGroupId: group.id);
      }
    }

    return cascades;
  }

  /// 冻结失败那一刻的整棵树：Cloud Snapshot v5 的
  /// {"cards": [...], "groups": [...]} 对象结构，不再兼容 v4 数组。
  Future<String> _failureSnapshotJson(
    _NationalFocusTreeIndex index,
    List<LocalNationalFocusCard> cards, {
    required Map<String, String> failureSourceCardIds,
    required Map<String, _PlannedNationalFocusCascade> plannedCascades,
  }) async {
    final snapshotCards = await Future.wait(
      cards.map(
        (card) => _snapshotJson(
          card,
          failureSourceCardId: failureSourceCardIds[card.id],
          cascadeAttribution: plannedCascades[card.id],
        ),
      ),
    );
    return encodeNationalFocusTreeSnapshot(
      cards: snapshotCards,
      groups: [
        for (final group in index.groupsById.values)
          {
            'id': group.id,
            'name': group.name,
            'iconKey': group.iconKey,
            'parentCardId': group.parentCardId,
            'parentGroupId': group.parentGroupId,
            'allowedFailures': group.allowedFailures,
            'createdAt': group.createdAt.toUtc().toIso8601String(),
            'updatedAt': group.updatedAt.toUtc().toIso8601String(),
          },
      ],
    );
  }

  Future<void> _recordFailure({
    required LocalNationalFocusCard card,
    required DateTime checkpoint,
    required NationalFocusFailureCause cause,
    required String? failureReason,
    required String batchId,
    required String snapshotJson,
  }) async {
    await database
        .into(database.localNationalFocusFailures)
        .insert(
          LocalNationalFocusFailuresCompanion.insert(
            userId: userId,
            id: _uuid.v4(),
            batchId: batchId,
            cardId: card.id,
            checkpointAt: checkpoint,
            cause: cause.storageValue,
            failureReason: Value(failureReason),
            sharedExplanation: const Value(null),
            treeSnapshot: snapshotJson,
          ),
        );
  }

  @override
  Future<List<NationalFocusFailure>> getFailures({String? cardId}) async {
    await settleDueCheckpoints();
    final query = database.select(database.localNationalFocusFailures)
      ..where((failure) => failure.userId.equals(userId))
      ..orderBy([
        (failure) => OrderingTerm.desc(failure.checkpointAt),
        (failure) => OrderingTerm.asc(failure.cardId),
      ]);
    if (cardId != null) {
      query.where((failure) => failure.cardId.equals(cardId));
    }
    return (await query.get()).map(_failureFromRow).toList(growable: false);
  }

  @override
  Stream<List<NationalFocusFailure>> watchFailures() async* {
    await settleDueCheckpoints();
    final query = database.select(database.localNationalFocusFailures)
      ..where((failure) => failure.userId.equals(userId))
      ..orderBy([
        (failure) => OrderingTerm.desc(failure.checkpointAt),
        (failure) => OrderingTerm.asc(failure.cardId),
      ]);
    yield* query.watch().map(
      (rows) => rows.map(_failureFromRow).toList(growable: false),
    );
  }

  @override
  Future<void> markFailureReviewed({required String batchId}) async {
    await settleDueCheckpoints();
    await lifecycleAccess.requireActive();
    final reviewedAt = _nextTimestamp();
    await database.transaction(() async {
      final updated =
          await (database.update(database.localNationalFocusFailures)
                ..where((failure) => failure.userId.equals(userId))
                ..where((failure) => failure.batchId.equals(batchId))
                ..where((failure) => failure.reviewedAt.isNull()))
              .write(
                LocalNationalFocusFailuresCompanion(
                  reviewedAt: Value(reviewedAt),
                ),
              );
      if (updated == 0) {
        // 幂等：整组已经回顾过就什么都不写，也不新增同步来源。
        final existing =
            await (database.select(database.localNationalFocusFailures)
                  ..where((failure) => failure.userId.equals(userId))
                  ..where((failure) => failure.batchId.equals(batchId))
                  ..limit(1))
                .getSingleOrNull();
        if (existing == null) {
          throw StateError('找不到这组国策失败记录。');
        }
        return;
      }
      await _recordSyncSnapshot(operation: 'mark_failure_reviewed');
    });
  }

  @override
  Future<void> updateFailureExplanation({
    required String batchId,
    required String? explanation,
  }) async {
    await settleDueCheckpoints();
    await lifecycleAccess.requireActive();
    final normalized = _optionalText(explanation);
    if (normalized != null && normalized.length > 500) {
      throw ArgumentError('补充说明不能超过 500 个字符。');
    }
    await database.transaction(() async {
      final updated =
          await (database.update(database.localNationalFocusFailures)
                ..where((failure) => failure.userId.equals(userId))
                ..where((failure) => failure.batchId.equals(batchId)))
              .write(
                LocalNationalFocusFailuresCompanion(
                  sharedExplanation: Value(normalized),
                ),
              );
      if (updated == 0) {
        throw StateError('找不到这组国策失败记录。');
      }
      await _recordSyncSnapshot(operation: 'edit_failure_explanation');
    });
  }

  Future<List<NationalFocusSyncSource>> _getNationalFocusSyncSources() async {
    final rows =
        await (database.select(database.focusSyncSources)
              ..where((row) => row.userId.equals(userId))
              ..where((row) => row.entityType.equals('national_focus_tree'))
              ..where((row) => row.entityId.equals(_nationalFocusTreeEntityId))
              ..orderBy([
                (row) => OrderingTerm.asc(row.occurredAt),
                (row) => OrderingTerm.asc(row.sourceId),
              ]))
            .get();
    return [
      for (final row in rows)
        NationalFocusSyncSource(
          sourceId: row.sourceId,
          deviceId: row.deviceId,
          parentSourceIds: _decodeNationalFocusSourceParents(
            row.parentSourceId,
            row.parentSourceIds,
          ),
          occurredAt: row.occurredAt.toUtc(),
          payload: row.payload,
        ),
    ];
  }

  Future<void> _recordSyncSnapshot({
    required String operation,
    DateTime? checkpointAt,
    Iterable<String> confirmedCardIds = const [],
    Iterable<String> missedConfirmationCardIds = const [],
    Set<String> deletedCardIds = const {},
    List<String>? parentSourceIds,
  }) async {
    final existingSources = await _getNationalFocusSyncSources();
    final tombstones = <String>{...deletedCardIds};
    for (final source in existingSources) {
      final previous = _nationalFocusPayload(source)['tombstones'];
      if (previous is List) tombstones.addAll(previous.whereType<String>());
    }
    final resolvedParents =
        (parentSourceIds ??
                [
                  for (final head in _nationalFocusSourceHeads(existingSources))
                    head.sourceId,
                ])
            .toSet()
            .toList()
          ..sort();
    final snapshot = await _currentNationalFocusSnapshot();
    final payload = {
      ...snapshot,
      'operation': operation,
      'checkpointAt': checkpointAt?.toUtc().toIso8601String(),
      'confirmedCardIds': confirmedCardIds.toSet().toList()..sort(),
      'missedConfirmationCardIds': missedConfirmationCardIds.toSet().toList()
        ..sort(),
      'tombstones': tombstones.toList()..sort(),
    };
    final deviceId = await _getNationalFocusDeviceId();
    final source = NationalFocusSyncSource(
      sourceId: _uuid.v4(),
      deviceId: deviceId,
      parentSourceIds: resolvedParents,
      occurredAt: _trustedNow(),
      payload: jsonEncode(payload),
    );
    await database
        .into(database.focusSyncSources)
        .insert(
          FocusSyncSourcesCompanion.insert(
            userId: userId,
            sourceId: source.sourceId,
            deviceId: source.deviceId,
            entityType: 'national_focus_tree',
            entityId: _nationalFocusTreeEntityId,
            parentSourceId: Value(
              resolvedParents.isEmpty ? null : resolvedParents.first,
            ),
            parentSourceIds: Value(jsonEncode(resolvedParents)),
            occurredAt: source.occurredAt,
            payload: source.payload,
          ),
          mode: InsertMode.insertOrIgnore,
        );
  }

  Future<String> _getNationalFocusDeviceId() async {
    final existing = await (database.select(
      database.focusSourceDevices,
    )..where((row) => row.userId.equals(userId))).getSingleOrNull();
    if (existing != null) return existing.deviceId;
    final deviceId = _uuid.v4();
    await database
        .into(database.focusSourceDevices)
        .insertOnConflictUpdate(
          FocusSourceDevicesCompanion.insert(
            userId: userId,
            deviceId: deviceId,
          ),
        );
    return deviceId;
  }

  Future<Map<String, dynamic>> _currentNationalFocusSnapshot() async {
    final cardRows =
        await (database.select(database.localNationalFocusCards)
              ..where((row) => row.userId.equals(userId))
              ..orderBy([
                (row) => OrderingTerm.asc(row.createdAt),
                (row) => OrderingTerm.asc(row.id),
              ]))
            .get();
    final cards = <Map<String, dynamic>>[];
    for (final card in cardRows) {
      final levels =
          await (database.select(
                database.localNationalFocusStrengtheningLevels,
              )..where(
                (level) =>
                    level.userId.equals(userId) & level.cardId.equals(card.id),
              ))
              .get();
      cards.add({
        'id': card.id,
        'name': card.name,
        'iconKey': card.iconKey,
        'triggerCondition': card.triggerCondition,
        'action': card.action,
        'scope': card.scope,
        'exceptionNotes': card.exceptionNotes,
        'isInTree': card.isInTree,
        'parentId': card.parentId,
        'groupId': card.groupId,
        'parentGroupId': card.parentGroupId,
        'state': card.state,
        'successfulDays': card.successfulDays,
        'currentConsecutiveDays': card.currentConsecutiveDays,
        'bestConsecutiveDays': card.bestConsecutiveDays,
        'maintenanceCycleStarted': card.maintenanceCycleStarted,
        'failureReason': card.failureReason,
        'cascadeSourceCardId': card.cascadeSourceCardId,
        'cascadeSourceGroupId': card.cascadeSourceGroupId,
        'cascadePriorState': card.cascadePriorState,
        'activeStrengtheningLevel': card.activeStrengtheningLevel,
        'reviewDisposition': card.reviewDisposition,
        'createdAt': card.createdAt.toUtc().toIso8601String(),
        'updatedAt': card.updatedAt.toUtc().toIso8601String(),
        'deletedAt': card.deletedAt?.toUtc().toIso8601String(),
        'strengtheningLevels': [
          for (final level in levels)
            {
              'levelNumber': level.levelNumber,
              'triggerConditionOverride': level.triggerConditionOverride,
              'actionOverride': level.actionOverride,
              'createdAt': level.createdAt.toUtc().toIso8601String(),
              'updatedAt': level.updatedAt.toUtc().toIso8601String(),
            },
        ],
      });
    }

    final groupRows =
        await (database.select(database.localNationalFocusGroups)
              ..where((row) => row.userId.equals(userId))
              ..orderBy([
                (row) => OrderingTerm.asc(row.createdAt),
                (row) => OrderingTerm.asc(row.id),
              ]))
            .get();
    final failureRows = await (database.select(
      database.localNationalFocusFailures,
    )..where((row) => row.userId.equals(userId))).get();
    final maintenance = await (database.select(
      database.localNationalFocusMaintenance,
    )..where((row) => row.userId.equals(userId))).getSingleOrNull();
    return {
      'schemaVersion': 1,
      'cards': cards,
      'groups': [
        for (final group in groupRows)
          {
            'id': group.id,
            'name': group.name,
            'iconKey': group.iconKey,
            'parentCardId': group.parentCardId,
            'parentGroupId': group.parentGroupId,
            'allowedFailures': group.allowedFailures,
            'createdAt': group.createdAt.toUtc().toIso8601String(),
            'updatedAt': group.updatedAt.toUtc().toIso8601String(),
          },
      ],
      'failures': [
        for (final failure in failureRows)
          {
            'id': failure.id,
            'batchId': failure.batchId,
            'cardId': failure.cardId,
            'checkpointAt': failure.checkpointAt.toUtc().toIso8601String(),
            'cause': failure.cause,
            'failureReason': failure.failureReason,
            'sharedExplanation': failure.sharedExplanation,
            'treeSnapshot': failure.treeSnapshot,
            'reviewDisposition': failure.reviewDisposition,
            'reviewedAt': failure.reviewedAt?.toUtc().toIso8601String(),
          },
      ],
      'maintenance': maintenance == null
          ? null
          : {
              'lastSettledCheckpointAt': maintenance.lastSettledCheckpointAt
                  .toUtc()
                  .toIso8601String(),
            },
    };
  }

  @override
  Future<void> dispose() async {}

  Future<List<NationalFocusCard>> _getCards({
    required bool inTree,
    required bool deleted,
  }) async {
    await settleDueCheckpoints();
    final query = database.select(database.localNationalFocusCards)
      ..where((card) => card.userId.equals(userId))
      ..where((card) => card.isInTree.equals(inTree))
      ..where(
        (card) =>
            deleted ? card.deletedAt.isNotNull() : card.deletedAt.isNull(),
      )
      ..orderBy([
        (card) => OrderingTerm.asc(card.createdAt),
        (card) => OrderingTerm.asc(card.id),
      ]);
    return _cardsFromRows(await query.get());
  }

  // ---------------------------------------------------------------------
  // 国策组（Issue #115）
  // ---------------------------------------------------------------------

  @override
  Stream<List<NationalFocusGroup>> watchTreeGroups() async* {
    await settleDueCheckpoints();
    final query = database.select(database.localNationalFocusGroups)
      ..where((group) => group.userId.equals(userId))
      ..orderBy([
        (group) => OrderingTerm.asc(group.createdAt),
        (group) => OrderingTerm.asc(group.id),
      ]);
    yield* query.watch().map(_groupsFromRows);
  }

  @override
  Future<List<NationalFocusGroup>> getTreeGroups() async {
    await settleDueCheckpoints();
    final rows =
        await (database.select(database.localNationalFocusGroups)
              ..where((group) => group.userId.equals(userId))
              ..orderBy([
                (group) => OrderingTerm.asc(group.createdAt),
                (group) => OrderingTerm.asc(group.id),
              ]))
            .get();
    return _groupsFromRows(rows);
  }

  @override
  Future<NationalFocusGroup> getGroup(String groupId) async {
    await settleDueCheckpoints();
    return _groupFromRow(await _findGroupRow(groupId));
  }

  List<NationalFocusGroup> _groupsFromRows(
    List<LocalNationalFocusGroup> rows,
  ) => [for (final row in rows) _groupFromRow(row)];

  NationalFocusGroup _groupFromRow(LocalNationalFocusGroup row) =>
      NationalFocusGroup(
        id: row.id,
        name: row.name,
        iconKey: row.iconKey,
        parentCardId: row.parentCardId,
        parentGroupId: row.parentGroupId,
        allowedFailures: row.allowedFailures,
        createdAt: row.createdAt,
        updatedAt: row.updatedAt,
      );

  Future<LocalNationalFocusGroup> _findGroupRow(String groupId) async {
    final row =
        await (database.select(database.localNationalFocusGroups)
              ..where((group) => group.userId.equals(userId))
              ..where((group) => group.id.equals(groupId)))
            .getSingleOrNull();
    if (row == null) throw StateError('国策组不存在或不属于当前用户。');
    return row;
  }

  Future<_NationalFocusTreeIndex> _loadTreeIndex() async {
    final cardRows =
        await (database.select(database.localNationalFocusCards)
              ..where((card) => card.userId.equals(userId))
              ..orderBy([
                (card) => OrderingTerm.asc(card.createdAt),
                (card) => OrderingTerm.asc(card.id),
              ]))
            .get();
    final groupRows =
        await (database.select(database.localNationalFocusGroups)
              ..where((group) => group.userId.equals(userId))
              ..orderBy([
                (group) => OrderingTerm.asc(group.createdAt),
                (group) => OrderingTerm.asc(group.id),
              ]))
            .get();
    return _NationalFocusTreeIndex(cards: cardRows, groups: groupRows);
  }

  @override
  Future<NationalFocusGroup> createGroup({
    required NationalFocusGroupDraft draft,
    required List<String> memberCardIds,
    String? parentCardId,
    String? parentGroupId,
    bool lightUnlitMembers = false,
    bool confirmDownstreamCascade = false,
  }) async {
    await settleDueCheckpoints();
    await lifecycleAccess.requireActive();
    draft.validated();
    if (memberCardIds.isEmpty) {
      throw ArgumentError('国策组至少需要一张成员卡片。');
    }
    if (memberCardIds.toSet().length != memberCardIds.length) {
      throw ArgumentError('同一张卡片不能重复加入国策组。');
    }
    if (parentCardId != null && parentGroupId != null) {
      throw ArgumentError('国策组的父卡片与父组不能同时指定。');
    }
    return database.transaction(() async {
      final index = await _loadTreeIndex();
      final members = <LocalNationalFocusCard>[];
      for (final cardId in memberCardIds) {
        final card = index.cardsById[cardId];
        if (card == null) throw StateError('要加入国策组的卡片不存在。');
        if (card.deletedAt != null) {
          throw StateError('已删除的国策卡需要先恢复到卡片库。');
        }
        if (card.groupId != null) {
          throw StateError('这张卡片已经属于另一个国策组，请先移出。');
        }
        if (_hasDirectChildren(index, card.id)) {
          throw StateError('这张卡片还有下游节点；请先把下游节点移出，或改用升级为国策组。');
        }
        members.add(card);
      }

      final parentRef = _resolveParent(
        index,
        parentCardId: parentCardId,
        parentGroupId: parentGroupId,
      );
      final ancestors = parentRef == null
          ? const _NationalFocusAncestorWalk(chain: [], broken: false)
          : index.ancestorsOf(parentRef);
      final ancestorChain = parentRef == null
          ? const <_NationalFocusTreeRef>[]
          : <_NationalFocusTreeRef>[parentRef, ...ancestors.chain];
      final blockReason = ancestors.broken
          ? NationalFocusAncestorBlockReason.extinguished
          : index.ancestorBlockReason(ancestorChain);
      final ancestorBlocked = blockReason != null;
      if (lightUnlitMembers && ancestorBlocked) {
        throw StateError(
          blockReason ==
                  NationalFocusAncestorBlockReason.pendingTodayConfirmation
              ? '上级节点待今日确认期间不能点亮国策组成员。'
              : '上级节点熄灭期间不能点亮国策组成员。',
        );
      }
      if (blockReason == NationalFocusAncestorBlockReason.extinguished &&
          members.any(
            (member) =>
                index.stateOf(member) != NationalFocusCardState.extinguished,
          )) {
        throw StateError('不能把仍在点亮或待确认的卡片放到熄灭父节点下。');
      }
      if (blockReason ==
              NationalFocusAncestorBlockReason.pendingTodayConfirmation &&
          members.any(
            (member) => index.stateOf(member) == NationalFocusCardState.lit,
          )) {
        throw StateError('不能把已点亮的卡片放到待确认父节点下。');
      }

      final timestamp = _nextTimestamp();
      final group = NationalFocusGroup(
        id: _uuid.v4(),
        name: draft.name,
        iconKey: draft.iconKey,
        parentCardId: parentCardId,
        parentGroupId: parentGroupId,
        allowedFailures: draft.allowedFailures,
        createdAt: timestamp,
        updatedAt: timestamp,
      );
      final clamped = group.clampAllowedFailures(members.length);
      await database
          .into(database.localNationalFocusGroups)
          .insert(
            LocalNationalFocusGroupsCompanion.insert(
              userId: userId,
              id: group.id,
              name: group.name,
              iconKey: Value(group.iconKey),
              parentCardId: Value(group.parentCardId),
              parentGroupId: Value(group.parentGroupId),
              allowedFailures: Value(clamped),
              createdAt: timestamp,
              updatedAt: timestamp,
            ),
          );
      for (final card in members) {
        final light =
            lightUnlitMembers &&
            !ancestorBlocked &&
            NationalFocusCardState.fromStorage(card.state) ==
                NationalFocusCardState.extinguished;
        await _updateCard(
          card,
          LocalNationalFocusCardsCompanion(
            isInTree: const Value(true),
            parentId: const Value(null),
            parentGroupId: const Value(null),
            groupId: Value(group.id),
            state: Value(
              light
                  ? NationalFocusCardState.lit.storageValue
                  : NationalFocusCardState.fromStorage(card.state).storageValue,
            ),
            failureReason: light ? const Value(null) : const Value.absent(),
            cascadeSourceCardId: light
                ? const Value(null)
                : const Value.absent(),
            cascadeSourceGroupId: light
                ? const Value(null)
                : const Value.absent(),
            cascadePriorState: light ? const Value(null) : const Value.absent(),
            maintenanceCycleStarted: light
                ? const Value(true)
                : const Value.absent(),
            updatedAt: Value(_nextTimestamp(card.updatedAt)),
          ),
        );
      }
      await _recordSyncSnapshot(operation: 'create_group');
      return group.copyWith(allowedFailures: clamped);
    });
  }

  @override
  Future<NationalFocusGroup> upgradeCardToGroup({
    required String cardId,
    required NationalFocusGroupDraft draft,
  }) async {
    await settleDueCheckpoints();
    await lifecycleAccess.requireActive();
    draft.validated();
    return database.transaction(() async {
      final index = await _loadTreeIndex();
      final card = index.cardsById[cardId];
      if (card == null) throw StateError('国策卡不存在或不属于当前用户。');
      if (card.deletedAt != null) {
        throw StateError('已删除的国策卡需要先恢复到卡片库。');
      }
      if (!card.isInTree) {
        throw StateError('卡片需要先放入国策树，才能升级为国策组。');
      }
      if (card.groupId != null) {
        throw StateError('国策组成员不能再升级为国策组。');
      }

      final timestamp = _nextTimestamp(card.updatedAt);
      final group = NationalFocusGroup(
        id: _uuid.v4(),
        name: draft.name,
        iconKey: draft.iconKey,
        parentCardId: card.parentId,
        parentGroupId: card.parentGroupId,
        allowedFailures: 0,
        createdAt: timestamp,
        updatedAt: timestamp,
      );
      await database
          .into(database.localNationalFocusGroups)
          .insert(
            LocalNationalFocusGroupsCompanion.insert(
              userId: userId,
              id: group.id,
              name: group.name,
              iconKey: Value(group.iconKey),
              parentCardId: Value(group.parentCardId),
              parentGroupId: Value(group.parentGroupId),
              allowedFailures: const Value(0),
              createdAt: timestamp,
              updatedAt: timestamp,
            ),
          );
      for (final child in index.childCardsByCard[cardId] ?? const []) {
        await _updateCard(
          child,
          LocalNationalFocusCardsCompanion(
            parentId: const Value(null),
            parentGroupId: Value(group.id),
            updatedAt: Value(_nextTimestamp(child.updatedAt)),
          ),
        );
      }
      for (final childGroup in index.childGroupsByCard[cardId] ?? const []) {
        await _updateGroupRow(
          childGroup,
          LocalNationalFocusGroupsCompanion(
            parentCardId: const Value(null),
            parentGroupId: Value(group.id),
            updatedAt: Value(_nextTimestamp(childGroup.updatedAt)),
          ),
        );
      }
      await _updateCard(
        card,
        LocalNationalFocusCardsCompanion(
          groupId: Value(group.id),
          parentId: const Value(null),
          parentGroupId: const Value(null),
          updatedAt: Value(_nextTimestamp(card.updatedAt)),
        ),
      );
      await _recordSyncSnapshot(operation: 'upgrade_card_to_group');
      return group;
    });
  }

  @override
  Future<NationalFocusGroup> updateGroup({
    required String groupId,
    required NationalFocusGroupDraft draft,
    String? parentCardId,
    String? parentGroupId,
    bool clearParent = false,
    bool confirmDownstreamCascade = false,
  }) async {
    await settleDueCheckpoints();
    await lifecycleAccess.requireActive();
    draft.validated();
    if (!clearParent && parentCardId != null && parentGroupId != null) {
      throw ArgumentError('国策组的父卡片与父组不能同时指定。');
    }
    return database.transaction(() async {
      final index = await _loadTreeIndex();
      final row = index.groupsById[groupId];
      if (row == null) throw StateError('国策组不存在或不属于当前用户。');

      var nextParentCardId = row.parentCardId;
      var nextParentGroupId = row.parentGroupId;
      var reparented = false;
      if (clearParent) {
        reparented = row.parentCardId != null || row.parentGroupId != null;
        nextParentCardId = null;
        nextParentGroupId = null;
      } else if (parentCardId != null || parentGroupId != null) {
        final parentRef = _resolveParent(
          index,
          parentCardId: parentCardId,
          parentGroupId: parentGroupId,
        );
        if (parentRef != null && index.pathContains(parentRef, groupId)) {
          throw ArgumentError('不能把国策组放到自己或自己的后代节点下。');
        }
        reparented =
            parentCardId != row.parentCardId ||
            parentGroupId != row.parentGroupId;
        nextParentCardId = parentCardId;
        nextParentGroupId = parentGroupId;
      }

      final members = index.membersByGroup[groupId] ?? const [];
      final clamped = math.min(
        math.max(0, draft.allowedFailures),
        math.max(0, members.length - 1),
      );
      final nextAncestors = reparented
          ? index.ancestorsOfGroupAt(
              groupId: row.id,
              parentCardId: nextParentCardId,
              parentGroupId: nextParentGroupId,
            )
          : const _NationalFocusAncestorWalk(chain: [], broken: false);
      final nextBlockReason = !reparented
          ? null
          : (nextAncestors.broken
                ? NationalFocusAncestorBlockReason.extinguished
                : index.ancestorBlockReason(nextAncestors.chain));
      final underExtinguishedAncestor =
          nextBlockReason == NationalFocusAncestorBlockReason.extinguished;
      final underPendingAncestor =
          nextBlockReason ==
          NationalFocusAncestorBlockReason.pendingTodayConfirmation;
      final before = index.metricsFor(groupId);
      final after = index.metricsFor(groupId, allowedFailuresOverride: clamped);
      final tipsOver = !before.isExtinguished && after.isExtinguished;
      if (underExtinguishedAncestor &&
          (!before.isExtinguished ||
              members.any(
                (member) =>
                    index.stateOf(member) !=
                    NationalFocusCardState.extinguished,
              ))) {
        throw StateError('不能把仍在点亮或待确认的国策组放到熄灭父节点下。');
      }
      if (underPendingAncestor &&
          (before.derivedState == NationalFocusCardState.lit ||
              members.any(
                (member) => index.stateOf(member) == NationalFocusCardState.lit,
              ) ||
              index
                  .downstreamCardsOfGroup(groupId)
                  .any(
                    (card) => index.stateOf(card) == NationalFocusCardState.lit,
                  ))) {
        throw StateError('不能把已点亮的国策组放到待确认父节点下。');
      }
      if (tipsOver &&
          _hasActiveDownstreamCards(index, groupId) &&
          !confirmDownstreamCascade) {
        throw NationalFocusCascadeConfirmationRequired(
          '这次改动会让国策组「${row.name}」熄灭并连带熄灭下游节点，请确认后再继续。',
        );
      }

      final timestamp = _nextTimestamp(row.updatedAt);
      await _updateGroupRow(
        row,
        LocalNationalFocusGroupsCompanion(
          name: Value(draft.name),
          iconKey: Value(draft.iconKey),
          parentCardId: Value(nextParentCardId),
          parentGroupId: Value(nextParentGroupId),
          allowedFailures: Value(clamped),
          updatedAt: Value(timestamp),
        ),
      );
      if (tipsOver || underExtinguishedAncestor) {
        await _cascadeDownstreamOfGroup(
          index,
          groupId: groupId,
          cascadeSourceCardId: null,
        );
      }
      await _recordSyncSnapshot(operation: 'update_group');
      return NationalFocusGroup(
        id: row.id,
        name: draft.name,
        iconKey: draft.iconKey,
        parentCardId: nextParentCardId,
        parentGroupId: nextParentGroupId,
        allowedFailures: clamped,
        createdAt: row.createdAt,
        updatedAt: timestamp,
      );
    });
  }

  @override
  Future<void> addCardToGroup({
    required String cardId,
    required String groupId,
    bool lightImmediately = false,
    bool confirmDownstreamCascade = false,
  }) async {
    await settleDueCheckpoints();
    await lifecycleAccess.requireActive();
    await database.transaction(() async {
      final index = await _loadTreeIndex();
      final group = index.groupsById[groupId];
      if (group == null) throw StateError('国策组不存在或不属于当前用户。');
      final card = index.cardsById[cardId];
      if (card == null) throw StateError('国策卡不存在或不属于当前用户。');
      if (card.deletedAt != null) {
        throw StateError('已删除的国策卡需要先恢复到卡片库。');
      }
      if (card.groupId != null) {
        throw StateError('这张卡片已经属于国策组，请先移出再重新加入。');
      }
      if (_hasDirectChildren(index, card.id)) {
        throw StateError('这张卡片还有下游节点；请先把下游节点移出，或改用升级为国策组。');
      }
      final ancestors = index.ancestorsOf(_NationalFocusTreeRef.group(group));
      if (ancestors.chain.any((ref) => ref.isCard && ref.id == cardId)) {
        throw ArgumentError('不能把国策组的祖先卡片加入它自己的组。');
      }
      final blockReason = ancestors.broken
          ? NationalFocusAncestorBlockReason.extinguished
          : index.ancestorBlockReason(ancestors.chain);
      final ancestorBlocked = blockReason != null;
      final state = NationalFocusCardState.fromStorage(card.state);
      if (lightImmediately && ancestorBlocked) {
        throw StateError(
          blockReason ==
                  NationalFocusAncestorBlockReason.pendingTodayConfirmation
              ? '上级节点待今日确认期间不能点亮国策组成员。'
              : '上级节点熄灭期间不能点亮国策组成员。',
        );
      }
      if (blockReason == NationalFocusAncestorBlockReason.extinguished &&
          state != NationalFocusCardState.extinguished) {
        throw StateError('不能把仍在点亮或待确认的卡片放到熄灭父节点下。');
      }
      if (blockReason ==
              NationalFocusAncestorBlockReason.pendingTodayConfirmation &&
          state == NationalFocusCardState.lit) {
        throw StateError('不能把已点亮的卡片放到待确认父节点下。');
      }
      final light =
          lightImmediately && state == NationalFocusCardState.extinguished;

      final after = index.metricsFor(
        groupId,
        extraMemberStates: {
          card.id: light ? NationalFocusCardState.lit : state,
        },
      );
      final tipsOver =
          after.isExtinguished && _hasActiveDownstreamCards(index, groupId);
      if (tipsOver && !confirmDownstreamCascade) {
        throw NationalFocusCascadeConfirmationRequired(
          '这张卡片不点亮会让国策组「${group.name}」熄灭并连带熄灭下游节点，请确认后再继续。',
        );
      }

      await _updateCard(
        card,
        LocalNationalFocusCardsCompanion(
          isInTree: const Value(true),
          parentId: const Value(null),
          parentGroupId: const Value(null),
          groupId: Value(groupId),
          state: light
              ? Value(NationalFocusCardState.lit.storageValue)
              : Value(state.storageValue),
          failureReason: light ? const Value(null) : const Value.absent(),
          cascadeSourceCardId: light ? const Value(null) : const Value.absent(),
          cascadeSourceGroupId: light
              ? const Value(null)
              : const Value.absent(),
          cascadePriorState: light ? const Value(null) : const Value.absent(),
          maintenanceCycleStarted: light
              ? const Value(true)
              : const Value.absent(),
          updatedAt: Value(_nextTimestamp(card.updatedAt)),
        ),
      );
      final memberCount =
          (index.membersByGroup[groupId] ?? const []).length + 1;
      final clamped = math.min(
        math.max(0, group.allowedFailures),
        math.max(0, memberCount - 1),
      );
      if (clamped != group.allowedFailures) {
        await _updateGroupRow(
          group,
          LocalNationalFocusGroupsCompanion(
            allowedFailures: Value(clamped),
            updatedAt: Value(_nextTimestamp(group.updatedAt)),
          ),
        );
      }
      if (tipsOver) {
        await _cascadeDownstreamOfGroup(
          index,
          groupId: groupId,
          cascadeSourceCardId: null,
        );
      }
      await _recordSyncSnapshot(operation: 'add_card_to_group');
    });
  }

  @override
  Future<void> removeCardFromGroup({
    required String cardId,
    bool moveToLibrary = false,
  }) async {
    await settleDueCheckpoints();
    await lifecycleAccess.requireActive();
    await database.transaction(() async {
      final index = await _loadTreeIndex();
      final card = index.cardsById[cardId];
      if (card == null) throw StateError('国策卡不存在或不属于当前用户。');
      final groupId = card.groupId;
      if (groupId == null) throw StateError('这张卡片不在任何国策组里。');
      final group = index.groupsById[groupId];
      if (group == null) throw StateError('国策组不存在或不属于当前用户。');
      final remaining = [
        for (final member in index.membersByGroup[groupId] ?? const [])
          if (member.id != cardId) member,
      ];

      if (remaining.isEmpty) {
        // 最后一个成员：整组解散，成员与下游无损上移到组原来的父。
        await _promoteGroupChildren(index, group);
        await _deleteGroupRow(group.id);
        if (moveToLibrary) {
          await _sendCardToLibrary(card);
        } else {
          await _updateCard(
            card,
            LocalNationalFocusCardsCompanion(
              groupId: const Value(null),
              parentId: Value(group.parentCardId),
              parentGroupId: Value(group.parentGroupId),
              updatedAt: Value(_nextTimestamp(card.updatedAt)),
            ),
          );
        }
        await _recordSyncSnapshot(operation: 'remove_card_from_group');
        return;
      }

      final nextAllowedFailures = math.min(
        group.allowedFailures,
        math.max(0, remaining.length - 1),
      );
      final remainingMetrics = index.metricsFor(
        groupId,
        allowedFailuresOverride: nextAllowedFailures,
        excludeCardIds: {cardId},
      );
      if (remainingMetrics.isExtinguished &&
          _hasActiveDownstreamCards(index, groupId)) {
        throw StateError(
          '移除后国策组「${group.name}」会熄灭并连带熄灭下游节点；请先处理下游节点，或先点亮其余成员。',
        );
      }

      await _updateCard(
        card,
        moveToLibrary
            ? LocalNationalFocusCardsCompanion(
                isInTree: const Value(false),
                parentId: const Value(null),
                groupId: const Value(null),
                parentGroupId: const Value(null),
                state: Value(
                  _needsRelightingOnLeavingTree(card)
                      ? NationalFocusCardState
                            .pendingTodayConfirmation
                            .storageValue
                      : NationalFocusCardState.fromStorage(card.state)
                            .storageValue,
                ),
                cascadeSourceCardId: const Value(null),
                cascadeSourceGroupId: const Value(null),
                cascadePriorState: const Value(null),
                updatedAt: Value(_nextTimestamp(card.updatedAt)),
              )
            : LocalNationalFocusCardsCompanion(
                groupId: const Value(null),
                parentId: Value(group.parentCardId),
                parentGroupId: Value(group.parentGroupId),
                updatedAt: Value(_nextTimestamp(card.updatedAt)),
              ),
      );
      if (nextAllowedFailures != group.allowedFailures) {
        await _updateGroupRow(
          group,
          LocalNationalFocusGroupsCompanion(
            allowedFailures: Value(nextAllowedFailures),
            updatedAt: Value(_nextTimestamp(group.updatedAt)),
          ),
        );
      }
      await _recordSyncSnapshot(operation: 'remove_card_from_group');
    });
  }

  @override
  Future<void> disbandGroup(String groupId) async {
    await settleDueCheckpoints();
    await lifecycleAccess.requireActive();
    await database.transaction(() async {
      final index = await _loadTreeIndex();
      final group = index.groupsById[groupId];
      if (group == null) throw StateError('国策组不存在或不属于当前用户。');
      await _promoteGroupChildren(index, group);
      await _deleteGroupRow(group.id);
      await _recordSyncSnapshot(operation: 'disband_group');
    });
  }

  @override
  Future<void> moveGroupBranchToLibrary(String groupId) async {
    await settleDueCheckpoints();
    await lifecycleAccess.requireActive();
    await database.transaction(() async {
      final index = await _loadTreeIndex();
      final group = index.groupsById[groupId];
      if (group == null) throw StateError('国策组不存在或不属于当前用户。');
      // 整支移库既要带走组外下游，也要带走沿途每个子组的成员——否则成员
      // 会在所属子组被删掉之后变成无主的树节点。
      final members = index.membersByGroup[groupId] ?? const [];
      final downstream = index.downstreamBranchOfGroup(groupId);
      final downstreamCards = downstream.cards;
      final downstreamGroups = downstream.groups;

      for (final row in downstreamGroups) {
        await _deleteGroupRow(row.id);
      }
      await _deleteGroupRow(group.id);
      for (final member in members) {
        await _sendCardToLibrary(member);
      }
      for (final card in downstreamCards) {
        await _sendCardToLibrary(card);
      }
      await _recordSyncSnapshot(operation: 'move_group_branch_to_library');
    });
  }

  /// 组解散（或移除最后一个成员）时，把成员和直接下游无损上移到组原来的父。
  Future<void> _promoteGroupChildren(
    _NationalFocusTreeIndex index,
    LocalNationalFocusGroup group,
  ) async {
    for (final member in index.membersByGroup[group.id] ?? const []) {
      await _updateCard(
        member,
        LocalNationalFocusCardsCompanion(
          groupId: const Value(null),
          parentId: Value(group.parentCardId),
          parentGroupId: Value(group.parentGroupId),
          updatedAt: Value(_nextTimestamp(member.updatedAt)),
        ),
      );
    }
    for (final child in index.childCardsByGroup[group.id] ?? const []) {
      await _updateCard(
        child,
        LocalNationalFocusCardsCompanion(
          parentId: Value(group.parentCardId),
          parentGroupId: Value(group.parentGroupId),
          updatedAt: Value(_nextTimestamp(child.updatedAt)),
        ),
      );
    }
    for (final childGroup in index.childGroupsByGroup[group.id] ?? const []) {
      await _updateGroupRow(
        childGroup,
        LocalNationalFocusGroupsCompanion(
          parentCardId: Value(group.parentCardId),
          parentGroupId: Value(group.parentGroupId),
          updatedAt: Value(_nextTimestamp(childGroup.updatedAt)),
        ),
      );
    }
  }

  /// 组超出容错时只连带熄灭组的下游；组内兄弟之间绝不互相熄灭。
  Future<void> _cascadeDownstreamOfGroup(
    _NationalFocusTreeIndex index, {
    required String groupId,
    required String? cascadeSourceCardId,
    DateTime? updatedAt,
  }) async {
    for (final card in index.downstreamCardsOfGroup(groupId)) {
      final state = NationalFocusCardState.fromStorage(card.state);
      if (state == NationalFocusCardState.extinguished &&
          card.cascadeSourceCardId == null &&
          card.cascadeSourceGroupId == null) {
        continue;
      }
      final prior = card.cascadePriorState == null
          ? state
          : NationalFocusCardState.fromStorage(card.cascadePriorState!);
      await _updateCard(
        card,
        LocalNationalFocusCardsCompanion(
          state: Value(NationalFocusCardState.extinguished.storageValue),
          failureReason: const Value(null),
          cascadeSourceCardId: Value(cascadeSourceCardId),
          cascadeSourceGroupId: Value(
            cascadeSourceCardId == null ? groupId : null,
          ),
          cascadePriorState: Value(prior.storageValue),
          updatedAt: Value(updatedAt ?? _nextTimestamp(card.updatedAt)),
        ),
      );
      index.stateOverrides[card.id] = NationalFocusCardState.extinguished;
    }
  }

  bool _needsRelightingOnLeavingTree(LocalNationalFocusCard card) {
    final state = NationalFocusCardState.fromStorage(card.state);
    final prior = card.cascadePriorState == null
        ? null
        : NationalFocusCardState.fromStorage(card.cascadePriorState!);
    return state == NationalFocusCardState.lit ||
        state == NationalFocusCardState.pendingTodayConfirmation ||
        prior == NationalFocusCardState.lit ||
        prior == NationalFocusCardState.pendingTodayConfirmation;
  }

  Future<void> _sendCardToLibrary(LocalNationalFocusCard card) async {
    await _updateCard(
      card,
      LocalNationalFocusCardsCompanion(
        isInTree: const Value(false),
        parentId: const Value(null),
        groupId: const Value(null),
        parentGroupId: const Value(null),
        state: Value(
          _needsRelightingOnLeavingTree(card)
              ? NationalFocusCardState.pendingTodayConfirmation.storageValue
              : NationalFocusCardState.fromStorage(card.state).storageValue,
        ),
        cascadeSourceCardId: const Value(null),
        cascadeSourceGroupId: const Value(null),
        cascadePriorState: const Value(null),
        updatedAt: Value(_nextTimestamp(card.updatedAt)),
      ),
    );
  }

  Future<void> _deleteGroupRow(String groupId) async {
    await (database.delete(database.localNationalFocusGroups)
          ..where((row) => row.userId.equals(userId))
          ..where((row) => row.id.equals(groupId)))
        .go();
  }

  bool _hasDirectChildren(_NationalFocusTreeIndex index, String cardId) =>
      (index.childCardsByCard[cardId] ?? const []).isNotEmpty ||
      (index.childGroupsByCard[cardId] ?? const []).isNotEmpty;

  bool _hasActiveDownstreamCards(
    _NationalFocusTreeIndex index,
    String groupId,
  ) => index.downstreamCardsOfGroup(groupId).any((card) {
    final state = NationalFocusCardState.fromStorage(card.state);
    return state == NationalFocusCardState.lit ||
        state == NationalFocusCardState.pendingTodayConfirmation;
  });

  _NationalFocusTreeRef? _resolveParent(
    _NationalFocusTreeIndex index, {
    required String? parentCardId,
    required String? parentGroupId,
  }) {
    if (parentCardId == null && parentGroupId == null) return null;
    if (parentCardId != null) {
      final parent = index.cardsById[parentCardId];
      if (parent == null || !parent.isInTree) {
        throw StateError('所选父节点不存在或不在当前用户的树中。');
      }
      if (parent.groupId != null) {
        throw StateError('国策组成员不能作为父节点；请改用所属国策组。');
      }
      return _NationalFocusTreeRef.card(parent);
    }
    final group = index.groupsById[parentGroupId!];
    if (group == null) {
      throw StateError('所选父国策组不存在或不在当前用户的树中。');
    }
    return _NationalFocusTreeRef.group(group);
  }

  Future<void> _updateGroupRow(
    LocalNationalFocusGroup group,
    LocalNationalFocusGroupsCompanion update,
  ) async {
    await (database.update(database.localNationalFocusGroups)
          ..where((candidate) => candidate.userId.equals(userId))
          ..where((candidate) => candidate.id.equals(group.id)))
        .write(update);
  }

  Future<LocalNationalFocusCard> _findCardRow(String cardId) async {
    final row =
        await (database.select(database.localNationalFocusCards)
              ..where((card) => card.userId.equals(userId))
              ..where((card) => card.id.equals(cardId)))
            .getSingleOrNull();
    if (row == null) {
      throw StateError('国策卡不存在或不属于当前用户。');
    }
    return row;
  }

  Map<String, _PlannedNationalFocusFailure> _planIndependentFailures(
    List<LocalNationalFocusCard> cards,
    _NationalFocusTreeIndex index,
  ) {
    final planned = <String, _PlannedNationalFocusFailure>{};
    for (final card in cards) {
      final state = NationalFocusCardState.fromStorage(card.state);
      if (state == NationalFocusCardState.pendingTodayConfirmation) {
        planned[card.id] = _PlannedNationalFocusFailure(
          NationalFocusFailureCause.missedConfirmation,
          NationalFocusFailureCause.missedConfirmation.label,
        );
      } else if (state == NationalFocusCardState.extinguished &&
          card.maintenanceCycleStarted) {
        final priorState = card.cascadePriorState == null
            ? null
            : NationalFocusCardState.fromStorage(card.cascadePriorState!);
        if (card.cascadeSourceCardId == null &&
            card.cascadeSourceGroupId == null) {
          planned[card.id] = _PlannedNationalFocusFailure(
            NationalFocusFailureCause.activeExtinguish,
            card.failureReason,
          );
        } else if (priorState ==
            NationalFocusCardState.pendingTodayConfirmation) {
          // A parent's manual failure does not erase the child's own missed
          // confirmation obligation.
          planned[card.id] = _PlannedNationalFocusFailure(
            NationalFocusFailureCause.missedConfirmation,
            NationalFocusFailureCause.missedConfirmation.label,
          );
        }
      }
    }

    final orphanedCascades =
        cards
            .where(
              (card) =>
                  (card.cascadeSourceCardId != null ||
                      card.cascadeSourceGroupId != null) &&
                  card.maintenanceCycleStarted &&
                  !planned.containsKey(card.id),
            )
            .toList(growable: false)
          ..sort(
            (first, second) =>
                _treeDepth(first, index).compareTo(_treeDepth(second, index)),
          );
    for (final card in orphanedCascades) {
      if (_nearestFailingAncestorId(card, index, planned) != null) {
        continue;
      }
      // If the original parent was restored but this node stayed extinguished,
      // the remaining unlit branch now has its own pending failure source.
      planned[card.id] = _PlannedNationalFocusFailure(
        NationalFocusFailureCause.activeExtinguish,
        card.failureReason,
      );
    }
    return planned;
  }

  Map<String, String> _failureSourceCardIds(
    List<LocalNationalFocusCard> cards,
    _NationalFocusTreeIndex index,
    Map<String, _PlannedNationalFocusFailure> plannedFailures,
  ) {
    final sources = <String, String>{};
    for (final card in cards) {
      if (plannedFailures.containsKey(card.id)) {
        sources[card.id] = card.id;
        continue;
      }
      final ancestorId = _nearestFailingAncestorId(
        card,
        index,
        plannedFailures,
      );
      if (ancestorId != null) sources[card.id] = ancestorId;
    }
    return sources;
  }

  /// 沿 `groupId` / `parentId` / `parentGroupId` / `group.parentCardId` /
  /// `group.parentGroupId` 向上查找最近的失败祖先卡片，并识别在本次检查点
  /// 超出容错的祖先国策组。
  String? _nearestFailingAncestorId(
    LocalNationalFocusCard card,
    _NationalFocusTreeIndex index,
    Map<String, _PlannedNationalFocusFailure> plannedFailures,
  ) {
    final visited = <String>{card.id};
    String? nextCardId;
    String? nextGroupId;
    if (card.groupId != null) {
      final ownGroup = index.groupsById[card.groupId!];
      if (ownGroup == null) return null;
      visited.add(ownGroup.id);
      nextCardId = ownGroup.parentCardId;
      nextGroupId = ownGroup.parentGroupId;
    } else {
      nextCardId = card.parentId;
      nextGroupId = card.parentGroupId;
    }
    while (nextCardId != null || nextGroupId != null) {
      final cardId = nextCardId;
      if (cardId != null) {
        if (!visited.add(cardId)) break;
        if (plannedFailures.containsKey(cardId)) return cardId;
        final ancestor = index.cardsById[cardId];
        if (ancestor == null) break;
        if (ancestor.groupId != null) {
          final group = index.groupsById[ancestor.groupId!];
          if (group == null) break;
          visited.add(group.id);
          nextCardId = group.parentCardId;
          nextGroupId = group.parentGroupId;
        } else {
          nextCardId = ancestor.parentId;
          nextGroupId = ancestor.parentGroupId;
        }
      } else {
        final groupId = nextGroupId!;
        if (!visited.add(groupId)) break;
        final group = index.groupsById[groupId];
        if (group == null) break;
        final members = index.membersByGroup[group.id] ?? const [];
        final settledMetrics = index.metricsFor(
          group.id,
          extraMemberStates: {
            for (final member in members)
              if (plannedFailures.containsKey(member.id))
                member.id: NationalFocusCardState.extinguished,
          },
        );
        if (settledMetrics.isExtinguished) {
          final failingMember = _firstFailingMember(members, plannedFailures);
          if (failingMember != null) return failingMember.id;
        }
        nextCardId = group.parentCardId;
        nextGroupId = group.parentGroupId;
      }
    }
    return null;
  }

  LocalNationalFocusCard? _firstFailingMember(
    List<LocalNationalFocusCard> members,
    Map<String, _PlannedNationalFocusFailure> plannedFailures,
  ) {
    final failing =
        [
          for (final member in members)
            if (plannedFailures.containsKey(member.id)) member,
        ]..sort((left, right) {
          final byCreated = left.createdAt.compareTo(right.createdAt);
          return byCreated != 0 ? byCreated : left.id.compareTo(right.id);
        });
    return failing.firstOrNull;
  }

  int _treeDepth(LocalNationalFocusCard card, _NationalFocusTreeIndex index) {
    var depth = 0;
    final visited = <String>{card.id};
    String? nextCardId;
    String? nextGroupId;
    if (card.groupId != null) {
      final ownGroup = index.groupsById[card.groupId!];
      if (ownGroup == null) return depth;
      visited.add(ownGroup.id);
      depth++;
      nextCardId = ownGroup.parentCardId;
      nextGroupId = ownGroup.parentGroupId;
    } else {
      nextCardId = card.parentId;
      nextGroupId = card.parentGroupId;
    }
    return depth +
        _ancestorChainDepth(
          index,
          nextCardId: nextCardId,
          nextGroupId: nextGroupId,
          visited: visited,
        );
  }

  int _groupDepth(
    LocalNationalFocusGroup group,
    _NationalFocusTreeIndex index,
  ) => _ancestorChainDepth(
    index,
    nextCardId: group.parentCardId,
    nextGroupId: group.parentGroupId,
    visited: {group.id},
  );

  int _ancestorChainDepth(
    _NationalFocusTreeIndex index, {
    required String? nextCardId,
    required String? nextGroupId,
    required Set<String> visited,
  }) {
    var depth = 0;
    var cardId = nextCardId;
    var groupId = nextGroupId;
    while (cardId != null || groupId != null) {
      if (cardId != null) {
        if (!visited.add(cardId)) break;
        final ancestor = index.cardsById[cardId];
        if (ancestor == null) break;
        depth++;
        if (ancestor.groupId != null) {
          final group = index.groupsById[ancestor.groupId!];
          if (group == null) break;
          visited.add(group.id);
          depth++;
          cardId = group.parentCardId;
          groupId = group.parentGroupId;
        } else {
          cardId = ancestor.parentId;
          groupId = ancestor.parentGroupId;
        }
      } else {
        final currentGroupId = groupId!;
        if (!visited.add(currentGroupId)) break;
        final group = index.groupsById[currentGroupId];
        if (group == null) break;
        depth++;
        cardId = group.parentCardId;
        groupId = group.parentGroupId;
      }
    }
    return depth;
  }

  Future<void> _updateCard(
    LocalNationalFocusCard card,
    LocalNationalFocusCardsCompanion update,
  ) async {
    await (database.update(database.localNationalFocusCards)
          ..where((candidate) => candidate.userId.equals(userId))
          ..where((candidate) => candidate.id.equals(card.id)))
        .write(update);
  }

  Future<List<NationalFocusCard>> _cardsFromRows(
    List<LocalNationalFocusCard> rows,
  ) => Future.wait(rows.map(_cardFromRow));

  Future<NationalFocusCard> _cardFromRow(LocalNationalFocusCard row) async {
    final levelRows =
        await (database.select(database.localNationalFocusStrengtheningLevels)
              ..where(
                (level) =>
                    level.userId.equals(userId) & level.cardId.equals(row.id),
              )
              ..orderBy([(level) => OrderingTerm.asc(level.levelNumber)]))
            .get();
    return NationalFocusCard(
      id: row.id,
      name: row.name,
      triggerCondition: row.triggerCondition,
      action: row.action,
      scope: row.scope,
      exceptionNotes: row.exceptionNotes,
      isInTree: row.isInTree,
      parentId: row.parentId,
      groupId: row.groupId,
      parentGroupId: row.parentGroupId,
      state: NationalFocusCardState.fromStorage(row.state),
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      successfulDays: row.successfulDays,
      currentConsecutiveDays: row.currentConsecutiveDays,
      bestConsecutiveDays: row.bestConsecutiveDays,
      maintenanceCycleStarted: row.maintenanceCycleStarted,
      failureReason: row.failureReason,
      cascadeSourceCardId: row.cascadeSourceCardId,
      cascadeSourceGroupId: row.cascadeSourceGroupId,
      cascadePriorState: row.cascadePriorState == null
          ? null
          : NationalFocusCardState.fromStorage(row.cascadePriorState!),
      deletedAt: row.deletedAt,
      strengtheningLevels: levelRows
          .map(
            (level) => NationalFocusStrengtheningLevel(
              levelNumber: level.levelNumber,
              triggerCondition: level.triggerConditionOverride,
              action: level.actionOverride,
            ),
          )
          .toList(growable: false),
      activeStrengtheningLevel: row.activeStrengtheningLevel,
      iconKey: row.iconKey,
    );
  }

  Future<Map<String, Object?>> _snapshotJson(
    LocalNationalFocusCard row, {
    String? failureSourceCardId,
    _PlannedNationalFocusCascade? cascadeAttribution,
  }) async {
    // 快照只冻结卡片当时的结构与规则：强化档位的当时值直接取卡上的
    // active_strengthening_level，不再依赖已删除的版本记录表。
    final activeLevel = row.activeStrengtheningLevel;
    LocalNationalFocusStrengtheningLevel? strengths;
    if (activeLevel != null) {
      strengths =
          await (database.select(database.localNationalFocusStrengtheningLevels)
                ..where(
                  (level) =>
                      level.userId.equals(userId) &
                      level.cardId.equals(row.id) &
                      level.levelNumber.equals(activeLevel),
                ))
              .getSingleOrNull();
    }
    return {
      'id': row.id,
      'name': row.name,
      'iconKey': row.iconKey,
      'triggerCondition': row.triggerCondition,
      'action': row.action,
      'effectiveTriggerCondition':
          strengths?.triggerConditionOverride ?? row.triggerCondition,
      'effectiveAction': strengths?.actionOverride ?? row.action,
      'activeStrengtheningLevel': activeLevel,
      'scope': row.scope,
      'exceptionNotes': row.exceptionNotes,
      'isInTree': row.isInTree,
      'parentId': row.parentId,
      'groupId': row.groupId,
      'parentGroupId': row.parentGroupId,
      'state': row.state,
      'successfulDays': row.successfulDays,
      'currentConsecutiveDays': row.currentConsecutiveDays,
      'bestConsecutiveDays': row.bestConsecutiveDays,
      'maintenanceCycleStarted': row.maintenanceCycleStarted,
      'failureReason': row.failureReason,
      'cascadeSourceCardId': cascadeAttribution != null
          ? cascadeAttribution.cascadeSourceCardId
          : row.cascadeSourceCardId,
      'cascadeSourceGroupId': cascadeAttribution != null
          ? cascadeAttribution.cascadeSourceGroupId
          : row.cascadeSourceGroupId,
      'cascadePriorState': cascadeAttribution != null
          ? cascadeAttribution.cascadePriorState.storageValue
          : row.cascadePriorState,
      'failureSourceCardId': failureSourceCardId,
      'createdAt': row.createdAt.toUtc().toIso8601String(),
      'updatedAt': row.updatedAt.toUtc().toIso8601String(),
    };
  }

  NationalFocusFailure _failureFromRow(LocalNationalFocusFailure row) {
    final decoded = jsonDecode(row.treeSnapshot);
    if (decoded is! Map<String, dynamic>) {
      // v5 起快照固定为 {"cards": [...], "groups": [...]}；裸数组属于已废弃
      // 的 v4 形状，测试期按脏数据直接拒绝，不做兼容读取。
      throw StateError('国策历史快照不是 v5 结构；请重置开发数据库。');
    }
    final groups = decodeNationalFocusSnapshotGroups(decoded['groups']);
    final snapshot = (decoded['cards'] as List<dynamic>)
        .map((value) {
          final item = value as Map<String, dynamic>;
          return NationalFocusCardSnapshot(
            id: item['id'] as String,
            name: item['name'] as String,
            triggerCondition: item['triggerCondition'] as String,
            action: item['action'] as String,
            scope: item['scope'] as String?,
            exceptionNotes: item['exceptionNotes'] as String?,
            isInTree: item['isInTree'] as bool,
            parentId: item['parentId'] as String?,
            groupId: item['groupId'] as String?,
            parentGroupId: item['parentGroupId'] as String?,
            state: NationalFocusCardState.fromStorage(item['state'] as String),
            successfulDays: item['successfulDays'] as int,
            currentConsecutiveDays: item['currentConsecutiveDays'] as int,
            bestConsecutiveDays: item['bestConsecutiveDays'] as int,
            maintenanceCycleStarted: item['maintenanceCycleStarted'] as bool,
            failureReason: item['failureReason'] as String?,
            cascadeSourceCardId: item['cascadeSourceCardId'] as String?,
            cascadePriorState: item['cascadePriorState'] == null
                ? null
                : NationalFocusCardState.fromStorage(
                    item['cascadePriorState'] as String,
                  ),
            cascadeSourceGroupId: item['cascadeSourceGroupId'] as String?,
            failureSourceCardId: item['failureSourceCardId'] as String?,
            activeStrengtheningLevel: item['activeStrengtheningLevel'] as int?,
            iconKey: item['iconKey'] as String?,
            effectiveTriggerCondition:
                item['effectiveTriggerCondition'] as String?,
            effectiveAction: item['effectiveAction'] as String?,
            createdAt: DateTime.parse(item['createdAt'] as String),
            updatedAt: DateTime.parse(item['updatedAt'] as String),
          );
        })
        .toList(growable: false);
    return NationalFocusFailure(
      id: row.id,
      batchId: row.batchId,
      cardId: row.cardId,
      checkpointAt: row.checkpointAt,
      cause: NationalFocusFailureCause.fromStorage(row.cause),
      failureReason: row.failureReason,
      sharedExplanation: row.sharedExplanation,
      treeSnapshot: snapshot,
      treeGroups: groups,
      reviewedAt: row.reviewedAt,
    );
  }

  String _requiredText(String value, String label) {
    final normalized = value.trim();
    if (normalized.isEmpty) throw ArgumentError('$label不能为空。');
    return normalized;
  }

  String? _optionalText(String? value) {
    final normalized = value?.trim();
    return normalized == null || normalized.isEmpty ? null : normalized;
  }

  DateTime _nextTimestamp([DateTime? previous]) {
    final candidate = _trustedNow();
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

/// 树上节点的统一引用：卡片或国策组。
class _NationalFocusTreeRef {
  const _NationalFocusTreeRef.card(LocalNationalFocusCard this.card)
    : group = null,
      isCard = true;

  const _NationalFocusTreeRef.group(LocalNationalFocusGroup this.group)
    : card = null,
      isCard = false;

  final LocalNationalFocusCard? card;
  final LocalNationalFocusGroup? group;
  final bool isCard;

  String get id => isCard ? card!.id : group!.id;

  String? get parentCardId => isCard ? card!.parentId : group!.parentCardId;

  String? get parentGroupId =>
      isCard ? card!.parentGroupId : group!.parentGroupId;
}

/// 祖先链遍历结果：chain 由近到远，broken 表示链条断裂（节点已不在树上）。
class _NationalFocusAncestorWalk {
  const _NationalFocusAncestorWalk({required this.chain, required this.broken});

  final List<_NationalFocusTreeRef> chain;
  final bool broken;
}

/// 向下遍历的结果：下游卡片与下游组。
class _NationalFocusDownstream {
  const _NationalFocusDownstream({required this.cards, required this.groups});

  final List<LocalNationalFocusCard> cards;
  final List<LocalNationalFocusGroup> groups;
}

/// 一次事务内用到的树结构索引：卡片、组、父子映射与派生指标。
class _NationalFocusTreeIndex {
  _NationalFocusTreeIndex({
    required List<LocalNationalFocusCard> cards,
    required List<LocalNationalFocusGroup> groups,
  }) : cardsById = {for (final card in cards) card.id: card},
       groupsById = {for (final group in groups) group.id: group} {
    for (final card in cards) {
      if (card.deletedAt != null) continue;
      final groupId = card.groupId;
      if (groupId != null) {
        membersByGroup.putIfAbsent(groupId, () => []).add(card);
      } else if (card.parentId != null) {
        childCardsByCard.putIfAbsent(card.parentId!, () => []).add(card);
      } else if (card.parentGroupId != null) {
        childCardsByGroup.putIfAbsent(card.parentGroupId!, () => []).add(card);
      }
    }
    for (final group in groups) {
      final parentCardId = group.parentCardId;
      if (parentCardId != null) {
        childGroupsByCard.putIfAbsent(parentCardId, () => []).add(group);
      } else if (group.parentGroupId != null) {
        childGroupsByGroup
            .putIfAbsent(group.parentGroupId!, () => [])
            .add(group);
      }
    }
  }

  final Map<String, LocalNationalFocusCard> cardsById;
  final Map<String, LocalNationalFocusGroup> groupsById;

  /// 结算期间的状态覆盖：写库前先在内存里推进整棵树，再一次性落盘。
  final Map<String, NationalFocusCardState> stateOverrides = {};
  final Map<String, List<LocalNationalFocusCard>> membersByGroup = {};
  final Map<String, List<LocalNationalFocusCard>> childCardsByCard = {};
  final Map<String, List<LocalNationalFocusCard>> childCardsByGroup = {};
  final Map<String, List<LocalNationalFocusGroup>> childGroupsByCard = {};
  final Map<String, List<LocalNationalFocusGroup>> childGroupsByGroup = {};

  /// 用假想的父指针计算组的祖先链（重挂前的循环与熄灭判定）。
  _NationalFocusAncestorWalk ancestorsOfGroupAt({
    required String groupId,
    required String? parentCardId,
    required String? parentGroupId,
  }) {
    final chain = <_NationalFocusTreeRef>[];
    final visited = <String>{groupId};
    String? nextCardId = parentCardId;
    String? nextGroupId = parentGroupId;
    while (nextCardId != null || nextGroupId != null) {
      final cardId = nextCardId;
      if (cardId != null) {
        if (!visited.add(cardId)) {
          return _NationalFocusAncestorWalk(chain: chain, broken: true);
        }
        final card = cardsById[cardId];
        if (card == null) {
          return _NationalFocusAncestorWalk(chain: chain, broken: true);
        }
        chain.add(_NationalFocusTreeRef.card(card));
        nextCardId = card.parentId;
        nextGroupId = card.parentGroupId;
      } else {
        final groupKey = nextGroupId!;
        if (!visited.add(groupKey)) {
          return _NationalFocusAncestorWalk(chain: chain, broken: true);
        }
        final group = groupsById[groupKey];
        if (group == null) {
          return _NationalFocusAncestorWalk(chain: chain, broken: true);
        }
        chain.add(_NationalFocusTreeRef.group(group));
        nextCardId = group.parentCardId;
        nextGroupId = group.parentGroupId;
      }
    }
    return _NationalFocusAncestorWalk(chain: chain, broken: false);
  }

  /// 从 [ref] 的直接父开始向上一路取引用；组成员跳过自身所属组，从组的父继续上行。
  _NationalFocusAncestorWalk ancestorsOf(_NationalFocusTreeRef ref) {
    final chain = <_NationalFocusTreeRef>[];
    final visited = <String>{ref.id};
    String? parentCardId;
    String? parentGroupId;
    final refCard = ref.card;
    if (refCard != null && refCard.groupId != null) {
      final ownGroup = groupsById[refCard.groupId!];
      if (ownGroup == null) {
        return _NationalFocusAncestorWalk(chain: chain, broken: true);
      }
      visited.add(ownGroup.id);
      parentCardId = ownGroup.parentCardId;
      parentGroupId = ownGroup.parentGroupId;
    } else {
      parentCardId = ref.parentCardId;
      parentGroupId = ref.parentGroupId;
    }
    while (parentCardId != null || parentGroupId != null) {
      final cardId = parentCardId;
      if (cardId != null) {
        if (!visited.add(cardId)) {
          return _NationalFocusAncestorWalk(chain: chain, broken: true);
        }
        final card = cardsById[cardId];
        if (card == null) {
          return _NationalFocusAncestorWalk(chain: chain, broken: true);
        }
        chain.add(_NationalFocusTreeRef.card(card));
        parentCardId = card.parentId;
        parentGroupId = card.parentGroupId;
      } else {
        final groupId = parentGroupId!;
        if (!visited.add(groupId)) {
          return _NationalFocusAncestorWalk(chain: chain, broken: true);
        }
        final group = groupsById[groupId];
        if (group == null) {
          return _NationalFocusAncestorWalk(chain: chain, broken: true);
        }
        chain.add(_NationalFocusTreeRef.group(group));
        parentCardId = group.parentCardId;
        parentGroupId = group.parentGroupId;
      }
    }
    return _NationalFocusAncestorWalk(chain: chain, broken: false);
  }

  /// 卡片当前状态（含结算期内的内存推进）。
  NationalFocusCardState stateOf(LocalNationalFocusCard card) =>
      stateOverrides[card.id] ?? NationalFocusCardState.fromStorage(card.state);

  /// 祖先链上的卡片（由近到远，穿透国策组）。
  List<LocalNationalFocusCard> ancestorCardsOf(LocalNationalFocusCard card) => [
    for (final ref in ancestorsOf(_NationalFocusTreeRef.card(card)).chain)
      if (ref.card != null) ref.card!,
  ];

  /// 祖先链是否阻挡手动点亮／确认及其具体原因；全为已点亮时返回 `null`。
  NationalFocusAncestorBlockReason? ancestorBlockReason(
    List<_NationalFocusTreeRef> chain,
  ) {
    var hasPending = false;
    for (final ref in chain) {
      final card = ref.card;
      final state = card != null
          ? stateOf(card)
          : metricsFor(ref.id).derivedState;
      if (state == NationalFocusCardState.extinguished) {
        return NationalFocusAncestorBlockReason.extinguished;
      }
      if (state == NationalFocusCardState.pendingTodayConfirmation) {
        hasPending = true;
      }
    }
    return hasPending
        ? NationalFocusAncestorBlockReason.pendingTodayConfirmation
        : null;
  }

  /// 祖先链上是否存在熄灭或待今日确认的卡片或国策组。
  bool isBlockedByAncestor(List<_NationalFocusTreeRef> chain) =>
      ancestorBlockReason(chain) != null;

  /// [ref] 本身或它的祖先链上是否出现节点 [nodeId]（卡片或组）。
  ///
  /// 祖先链断裂时返回真：结构无效的树一律拒绝重挂，不再猜测。
  bool pathContains(_NationalFocusTreeRef ref, String nodeId) {
    if (ref.id == nodeId) return true;
    final walk = ancestorsOf(ref);
    if (walk.broken) return true;
    return walk.chain.any((ancestor) => ancestor.id == nodeId);
  }

  /// 卡片名下整支下游：私有子卡、挂在卡片下的子组及其下游。
  ///
  /// [includeGroupMembers] 为真时，途经国策组的组内成员也算下游——上游
  /// 卡片熄灭会穿透国策组，把成员一起带走（Q9）。
  List<LocalNationalFocusCard> descendantCardsOf(
    String cardId, {
    bool includeGroupMembers = false,
  }) => _walkTree(
    start: _NationalFocusTreeRef.card(cardsById[cardId]!),
    includeGroupMembers: includeGroupMembers,
  ).cards;

  /// 卡片名下所有下游国策组（不含成员所在的组本身）。
  List<LocalNationalFocusGroup> descendantGroupsOfCard(String cardId) =>
      _walkTree(
        start: _NationalFocusTreeRef.card(cardsById[cardId]!),
        includeGroupMembers: false,
      ).groups;

  /// 组的下游卡片：挂在组下的卡片、下游组下的卡片，以及它们的整支子树。
  ///
  /// 组内成员不算下游——容错边界只在组外生效（Q4）。
  List<LocalNationalFocusCard> downstreamCardsOfGroup(String groupId) =>
      _walkTree(
        start: _NationalFocusTreeRef.group(groupsById[groupId]!),
        includeGroupMembers: false,
      ).cards;

  List<LocalNationalFocusGroup> downstreamGroupsOfGroup(String groupId) =>
      _walkTree(
        start: _NationalFocusTreeRef.group(groupsById[groupId]!),
        includeGroupMembers: false,
      ).groups;

  /// 组下面整支分支：下游卡片、下游组，以及沿途每个子组的成员。
  _NationalFocusDownstream downstreamBranchOfGroup(String groupId) => _walkTree(
    start: _NationalFocusTreeRef.group(groupsById[groupId]!),
    includeGroupMembers: true,
  );

  /// 从 [start] 向下遍历整棵树：卡片子节点、卡片下的子组、组下挂的卡片与
  /// 子组、以及组内成员（可关闭）。返回下游卡片与下游组。
  _NationalFocusDownstream _walkTree({
    required _NationalFocusTreeRef start,
    required bool includeGroupMembers,
  }) {
    final cards = <LocalNationalFocusCard>[];
    final groups = <LocalNationalFocusGroup>[];
    final seenCards = <String>{start.id};
    final seenGroups = <String>{};
    final pendingCards = <String>[];
    final pendingGroups = <String>[];

    if (start.isCard) {
      pendingCards.add(start.id);
    } else {
      seenGroups.add(start.id);
      pendingGroups.add(start.id);
    }

    void visitCard(LocalNationalFocusCard card) {
      if (!seenCards.add(card.id)) return;
      cards.add(card);
      pendingCards.add(card.id);
    }

    void visitGroup(LocalNationalFocusGroup group) {
      if (!seenGroups.add(group.id)) return;
      groups.add(group);
      pendingGroups.add(group.id);
    }

    while (pendingCards.isNotEmpty || pendingGroups.isNotEmpty) {
      if (pendingCards.isNotEmpty) {
        final current = pendingCards.removeLast();
        for (final child in childCardsByCard[current] ?? const []) {
          visitCard(child);
        }
        for (final group in childGroupsByCard[current] ?? const []) {
          visitGroup(group);
        }
      } else {
        final current = pendingGroups.removeLast();
        if (includeGroupMembers || current != start.id) {
          for (final member in membersByGroup[current] ?? const []) {
            visitCard(member);
          }
        }
        for (final child in childCardsByGroup[current] ?? const []) {
          visitCard(child);
        }
        for (final group in childGroupsByGroup[current] ?? const []) {
          visitGroup(group);
        }
      }
    }
    return _NationalFocusDownstream(cards: cards, groups: groups);
  }

  /// 树内卡片按父先子后的顺序排列；国策组作为一层容器参与排序。
  List<LocalNationalFocusCard> treeCardsInTopologicalOrder() {
    final ordered = <LocalNationalFocusCard>[];
    final seenCards = <String>{};
    final seenGroups = <String>{};
    final roots = <_NationalFocusTreeRef>[
      for (final card in cardsById.values)
        if (card.isInTree &&
            card.deletedAt == null &&
            card.groupId == null &&
            card.parentId == null &&
            card.parentGroupId == null)
          _NationalFocusTreeRef.card(card),
      for (final group in groupsById.values)
        if (group.parentCardId == null && group.parentGroupId == null)
          _NationalFocusTreeRef.group(group),
    ]..sort(_compareRefs);

    final stack = <_NationalFocusTreeRef>[...roots.reversed];
    while (stack.isNotEmpty) {
      final current = stack.removeLast();
      if (current.isCard) {
        if (!seenCards.add(current.id)) continue;
        ordered.add(current.card!);
        stack.addAll(_childrenOfCard(current.id).reversed);
      } else {
        if (!seenGroups.add(current.id)) continue;
        stack.addAll(_childrenOfGroup(current.id).reversed);
      }
    }
    return ordered;
  }

  List<_NationalFocusTreeRef> _childrenOfCard(String cardId) =>
      <_NationalFocusTreeRef>[
        for (final card in childCardsByCard[cardId] ?? const [])
          _NationalFocusTreeRef.card(card),
        for (final group in childGroupsByCard[cardId] ?? const [])
          _NationalFocusTreeRef.group(group),
      ]..sort(_compareRefs);

  /// 组内成员必须排在所有组外下游（子卡／子组）之前，以便自顶向下批量确认时
  /// 先完成成员确认再评估组的派生状态与下游解锁。
  List<_NationalFocusTreeRef> _childrenOfGroup(String groupId) {
    final members = <_NationalFocusTreeRef>[
      for (final member in membersByGroup[groupId] ?? const [])
        _NationalFocusTreeRef.card(member),
    ]..sort(_compareRefs);
    final downstream = <_NationalFocusTreeRef>[
      for (final card in childCardsByGroup[groupId] ?? const [])
        _NationalFocusTreeRef.card(card),
      for (final group in childGroupsByGroup[groupId] ?? const [])
        _NationalFocusTreeRef.group(group),
    ]..sort(_compareRefs);
    return [...members, ...downstream];
  }

  int _compareRefs(_NationalFocusTreeRef left, _NationalFocusTreeRef right) {
    final leftCreated = left.card?.createdAt ?? left.group!.createdAt;
    final rightCreated = right.card?.createdAt ?? right.group!.createdAt;
    final byCreated = leftCreated.compareTo(rightCreated);
    return byCreated != 0 ? byCreated : left.id.compareTo(right.id);
  }

  NationalFocusGroupDerivedMetrics metricsFor(
    String groupId, {
    int? allowedFailuresOverride,
    Map<String, NationalFocusCardState> extraMemberStates = const {},
    Set<String> excludeCardIds = const {},
  }) {
    final storedAllowedFailures =
        allowedFailuresOverride ?? groupsById[groupId]?.allowedFailures ?? 0;
    var memberCount = 0;
    var litCount = 0;
    var pendingCount = 0;
    var extinguishedCount = 0;
    void count(NationalFocusCardState state) {
      memberCount++;
      switch (state) {
        case NationalFocusCardState.lit:
          litCount++;
        case NationalFocusCardState.pendingTodayConfirmation:
          pendingCount++;
        case NationalFocusCardState.extinguished:
          extinguishedCount++;
      }
    }

    for (final member in membersByGroup[groupId] ?? const []) {
      if (excludeCardIds.contains(member.id)) continue;
      count(extraMemberStates[member.id] ?? stateOf(member));
    }
    for (final entry in extraMemberStates.entries) {
      if (excludeCardIds.contains(entry.key)) continue;
      if (cardsById[entry.key]?.groupId == groupId) continue;
      count(entry.value);
    }
    final effectiveAllowedFailures = math.min(
      math.max(0, storedAllowedFailures),
      math.max(0, memberCount - 1),
    );
    return NationalFocusGroupDerivedMetrics(
      memberCount: memberCount,
      litCount: litCount,
      pendingCount: pendingCount,
      extinguishedCount: extinguishedCount,
      effectiveAllowedFailures: effectiveAllowedFailures,
      minRequiredCount: memberCount == 0
          ? 0
          : math.max(1, memberCount - effectiveAllowedFailures),
    );
  }
}

/// 国策组改动会连带熄灭下游时抛出的确认信号。
///
/// UI 捕获它以后向用户确认；确认后带上 `confirmDownstreamCascade: true`
/// 重新调用同一个方法即可完成级联。
class NationalFocusCascadeConfirmationRequired extends StateError {
  NationalFocusCascadeConfirmationRequired(super.message);
}

class _PlannedNationalFocusFailure {
  const _PlannedNationalFocusFailure(this.cause, this.failureReason);

  final NationalFocusFailureCause cause;
  final String? failureReason;
}

class _PlannedNationalFocusCascade {
  const _PlannedNationalFocusCascade({
    required this.cascadeSourceCardId,
    required this.cascadeSourceGroupId,
    required this.cascadePriorState,
  });

  final String? cascadeSourceCardId;
  final String? cascadeSourceGroupId;
  final NationalFocusCardState cascadePriorState;
}

class UnavailableNationalFocusRepository implements NationalFocusRepository {
  const UnavailableNationalFocusRepository();

  @override
  Stream<List<NationalFocusCard>> watchTreeCards() =>
      Stream.value(const <NationalFocusCard>[]);

  @override
  Stream<List<NationalFocusCard>> watchLibraryCards() =>
      Stream.value(const <NationalFocusCard>[]);

  @override
  Stream<List<NationalFocusCard>> watchDeletedCards() =>
      Stream.value(const <NationalFocusCard>[]);

  @override
  Future<List<NationalFocusCard>> getTreeCards() async => const [];

  @override
  Future<List<NationalFocusCard>> getLibraryCards() async => const [];

  @override
  Future<List<NationalFocusCard>> getDeletedCards() async => const [];

  @override
  Future<NationalFocusCard> getCard(String cardId) => _unavailable();

  @override
  Future<NationalFocusCard> createCard(NationalFocusCardDraft draft) =>
      _unavailable();

  @override
  Future<void> updateCard({
    required String cardId,
    required NationalFocusCardDraft draft,
  }) => _unavailable();

  @override
  Future<void> renameCard({required String cardId, required String name}) =>
      _unavailable();

  @override
  Future<NationalFocusStrengtheningLevel> saveStrengtheningLevel({
    required String cardId,
    int? levelNumber,
    required NationalFocusStrengtheningLevelDraft draft,
  }) => _unavailable();

  @override
  Future<void> selectStrengtheningLevel({
    required String cardId,
    required int? levelNumber,
  }) => _unavailable();

  @override
  Stream<List<NationalFocusGroup>> watchTreeGroups() =>
      Stream.value(const <NationalFocusGroup>[]);

  @override
  Future<List<NationalFocusGroup>> getTreeGroups() async =>
      const <NationalFocusGroup>[];

  @override
  Future<NationalFocusGroup> getGroup(String groupId) => _unavailable();

  @override
  Future<NationalFocusGroup> createGroup({
    required NationalFocusGroupDraft draft,
    required List<String> memberCardIds,
    String? parentCardId,
    String? parentGroupId,
    bool lightUnlitMembers = false,
    bool confirmDownstreamCascade = false,
  }) => _unavailable();

  @override
  Future<NationalFocusGroup> upgradeCardToGroup({
    required String cardId,
    required NationalFocusGroupDraft draft,
  }) => _unavailable();

  @override
  Future<NationalFocusGroup> updateGroup({
    required String groupId,
    required NationalFocusGroupDraft draft,
    String? parentCardId,
    String? parentGroupId,
    bool clearParent = false,
    bool confirmDownstreamCascade = false,
  }) => _unavailable();

  @override
  Future<void> addCardToGroup({
    required String cardId,
    required String groupId,
    bool lightImmediately = false,
    bool confirmDownstreamCascade = false,
  }) => _unavailable();

  @override
  Future<void> removeCardFromGroup({
    required String cardId,
    bool moveToLibrary = false,
  }) => _unavailable();

  @override
  Future<void> disbandGroup(String groupId) => _unavailable();

  @override
  Future<void> moveGroupBranchToLibrary(String groupId) => _unavailable();

  @override
  Future<void> placeCard({
    required String cardId,
    String? parentId,
    String? parentGroupId,
  }) => _unavailable();

  @override
  Future<void> moveCardToLibrary(String cardId) => _unavailable();

  @override
  Future<NationalFocusCardDeletion> deleteCard(String cardId) => _unavailable();

  @override
  Future<void> restoreDeletedCard(String cardId) => _unavailable();

  @override
  Future<void> lightCard(
    String cardId, {
    DateTime? expectedConfirmationCheckpoint,
  }) => _unavailable();

  @override
  Future<void> extinguishCard({
    required String cardId,
    String? failureReason,
    DateTime? expectedConfirmationCheckpoint,
  }) => _unavailable();

  @override
  Future<int> confirmToday({DateTime? expectedConfirmationCheckpoint}) =>
      _unavailable();

  @override
  Future<void> settleDueCheckpoints() async {}

  @override
  Stream<List<NationalFocusFailure>> watchFailures() => Stream.value(const []);

  @override
  Future<List<NationalFocusFailure>> getFailures({String? cardId}) async =>
      const [];

  @override
  Future<void> updateFailureExplanation({
    required String batchId,
    required String? explanation,
  }) => _unavailable();

  @override
  Future<void> markFailureReviewed({required String batchId}) => _unavailable();

  @override
  Future<void> dispose() async {}

  Future<T> _unavailable<T>() async {
    throw StateError('当前用户的国策卡片存储尚未配置。');
  }
}

Map<String, dynamic> _nationalFocusSourceToJson(
  NationalFocusSyncSource source, {
  required String userId,
}) => {
  'source_id': source.sourceId,
  'user_id': userId,
  'device_id': source.deviceId,
  'entity_type': 'national_focus_tree',
  'entity_id': _nationalFocusTreeEntityId,
  'parent_source_id': source.parentSourceIds.isEmpty
      ? null
      : source.parentSourceIds.first,
  'parent_source_ids': source.parentSourceIds,
  'occurred_at': source.occurredAt.toUtc().toIso8601String(),
  'payload': jsonDecode(source.payload),
};

NationalFocusSyncSource _nationalFocusSourceFromJson(
  Map<String, dynamic> json,
) {
  final primaryParent = json['parent_source_id'] as String?;
  final rawParents = json['parent_source_ids'];
  final parentIds = <String>{};
  if (rawParents is List) parentIds.addAll(rawParents.whereType<String>());
  if (primaryParent != null) parentIds.add(primaryParent);
  return NationalFocusSyncSource(
    sourceId: json['source_id'] as String,
    deviceId: json['device_id'] as String,
    parentSourceIds: parentIds.toList()..sort(),
    occurredAt: DateTime.parse(json['occurred_at'] as String).toUtc(),
    payload: jsonEncode(json['payload']),
  );
}

Map<String, dynamic> _nationalFocusPayload(NationalFocusSyncSource source) =>
    Map<String, dynamic>.from(jsonDecode(source.payload) as Map);

List<String> _decodeNationalFocusSourceParents(
  String? primaryParentId,
  String encodedParents,
) {
  final decoded = jsonDecode(encodedParents);
  final parentIds = <String>{};
  if (decoded is List) parentIds.addAll(decoded.whereType<String>());
  if (primaryParentId != null) parentIds.add(primaryParentId);
  return parentIds.toList()..sort();
}

List<NationalFocusSyncSource> _nationalFocusSourceHeads(
  List<NationalFocusSyncSource> sources,
) {
  final sourceIds = sources.map((source) => source.sourceId).toSet();
  final parentedIds = <String>{
    for (final source in sources)
      for (final parentId in source.parentSourceIds)
        if (sourceIds.contains(parentId)) parentId,
  };
  final heads =
      sources.where((source) => !parentedIds.contains(source.sourceId)).toList()
        ..sort((left, right) => left.sourceId.compareTo(right.sourceId));
  return heads;
}
