import 'national_focus_models.dart';
import 'national_focus_repository.dart';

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
  Future<void> deleteFailureBatch({required String batchId}) => _unavailable();

  @override
  Future<void> dispose() async {}

  Future<T> _unavailable<T>() async {
    throw StateError('当前用户的国策卡片存储尚未配置。');
  }
}
