import 'dart:async';

import 'national_focus_models.dart';

/// 国策树、卡片库与失败回顾的仓储契约。
///
/// 单独成文件让实现文件保持在体量上限内；`national_focus_repository.dart`
/// 继续导出本接口，既有导入路径不变。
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

  /// 应用内整批删除失败记录；只供 App 调用，绝不进入 MCP 能力。
  ///
  /// 删除该批 `local_national_focus_failures` 行（热力图失败标记与当日回顾
  /// 摘要随之消失），并解除只被这一批冻结快照引用的软删除卡片的硬删除锁。
  /// 已结算的连续天数、成功日与当前点亮状态绝不由删除回滚。
  Future<void> deleteFailureBatch({required String batchId});
  Future<void> dispose();
}
