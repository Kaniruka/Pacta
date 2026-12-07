import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/national_focus/national_focus_models.dart';
import 'package:pacta/src/national_focus/national_focus_tree_engine.dart';

void main() {
  final baseTime = DateTime.utc(2026, 11, 1, 8);

  NationalFocusTreeCardNode card(
    String id, {
    bool isInTree = true,
    NationalFocusCardState state = NationalFocusCardState.lit,
    String? parentId,
    String? groupId,
    String? parentGroupId,
    bool maintenanceCycleStarted = true,
    String? failureReason,
    String? cascadeSourceCardId,
    String? cascadeSourceGroupId,
    NationalFocusCardState? cascadePriorState,
    int orderOffsetSeconds = 0,
  }) => NationalFocusTreeCardNode(
    id: id,
    isInTree: isInTree,
    state: state,
    createdAt: baseTime.add(Duration(seconds: orderOffsetSeconds)),
    parentId: parentId,
    groupId: groupId,
    parentGroupId: parentGroupId,
    maintenanceCycleStarted: maintenanceCycleStarted,
    failureReason: failureReason,
    cascadeSourceCardId: cascadeSourceCardId,
    cascadeSourceGroupId: cascadeSourceGroupId,
    cascadePriorState: cascadePriorState,
  );

  NationalFocusTreeGroupNode groupNode(
    String id, {
    int allowedFailures = 0,
    String? parentCardId,
    String? parentGroupId,
    int orderOffsetSeconds = 0,
  }) => NationalFocusTreeGroupNode(
    id: id,
    allowedFailures: allowedFailures,
    createdAt: baseTime.add(Duration(seconds: orderOffsetSeconds)),
    parentCardId: parentCardId,
    parentGroupId: parentGroupId,
  );

  group('N-of-M group derivation', () {
    test(
      'derives lit, pending, and extinguished states from allowedFailures',
      () {
        final index = NationalFocusTreeIndex(
          groups: [groupNode('g1', allowedFailures: 1)],
          cards: [
            card('m1', groupId: 'g1', state: NationalFocusCardState.lit),
            card('m2', groupId: 'g1', state: NationalFocusCardState.lit),
            card(
              'm3',
              groupId: 'g1',
              state: NationalFocusCardState.extinguished,
            ),
          ],
        );

        final healthy = index.metricsFor('g1');
        expect(healthy.memberCount, 3);
        expect(healthy.effectiveAllowedFailures, 1);
        expect(healthy.minRequiredCount, 2);
        expect(healthy.derivedState, NationalFocusCardState.lit);

        final pending = index.metricsFor(
          'g1',
          extraMemberStates: {
            'm2': NationalFocusCardState.pendingTodayConfirmation,
          },
        );
        expect(
          pending.derivedState,
          NationalFocusCardState.pendingTodayConfirmation,
        );

        final extinguished = index.metricsFor(
          'g1',
          extraMemberStates: {'m2': NationalFocusCardState.extinguished},
        );
        expect(extinguished.isExtinguished, isTrue);
        expect(extinguished.derivedState, NationalFocusCardState.extinguished);
      },
    );

    test(
      'clamps allowedFailures to memberCount - 1 so at least 1 is required',
      () {
        final index = NationalFocusTreeIndex(
          groups: [groupNode('g1', allowedFailures: 5)],
          cards: [
            card('m1', groupId: 'g1', state: NationalFocusCardState.lit),
            card(
              'm2',
              groupId: 'g1',
              state: NationalFocusCardState.extinguished,
            ),
          ],
        );

        final metrics = index.metricsFor('g1');
        expect(metrics.effectiveAllowedFailures, 1);
        expect(metrics.minRequiredCount, 1);
        expect(metrics.derivedState, NationalFocusCardState.lit);

        final afterRemove = index.metricsFor('g1', excludeCardIds: {'m1'});
        expect(afterRemove.memberCount, 1);
        expect(afterRemove.effectiveAllowedFailures, 0);
        expect(afterRemove.minRequiredCount, 1);
        expect(afterRemove.isExtinguished, isTrue);
      },
    );
  });

  group('Ancestor walks, block checks, and topological ordering', () {
    test('group member skips own group during ancestor walk and inherits group parent', () {
      final root = card(
        'root',
        state: NationalFocusCardState.pendingTodayConfirmation,
      );
      final g1 = groupNode('g1', parentCardId: 'root', allowedFailures: 0);
      final m1 = card(
        'm1',
        groupId: 'g1',
        state: NationalFocusCardState.extinguished,
      );
      final child = card(
        'child',
        parentGroupId: 'g1',
        state: NationalFocusCardState.pendingTodayConfirmation,
      );
      final index = NationalFocusTreeIndex(
        cards: [root, m1, child],
        groups: [g1],
      );

      final memberWalk = index.ancestorsOf(NationalFocusTreeRef.card(m1));
      expect(memberWalk.broken, isFalse);
      expect(memberWalk.chain.map((ref) => ref.id).toList(), ['root']);
      expect(
        index.ancestorBlockReason(memberWalk.chain),
        NationalFocusAncestorBlockReason.pendingTodayConfirmation,
      );

      final childWalk = index.ancestorsOf(NationalFocusTreeRef.card(child));
      expect(childWalk.chain.map((ref) => ref.id).toList(), ['g1', 'root']);
      expect(
        index.ancestorBlockReason(childWalk.chain),
        NationalFocusAncestorBlockReason.extinguished,
      );
      expect(index.isBlockedForConfirmation(child), isTrue);
    });

    test('detects broken chains and cycles in ancestorsOfGroupAt', () {
      final g1 = groupNode('g1', parentGroupId: 'g2');
      final g2 = groupNode('g2', parentGroupId: 'g1');
      final index = NationalFocusTreeIndex(cards: const [], groups: [g1, g2]);

      final walk = index.ancestorsOfGroupAt(
        groupId: 'g1',
        parentCardId: null,
        parentGroupId: 'g2',
      );
      expect(walk.broken, isTrue);
    });

    test('orders group members strictly before group downstream cards', () {
      final g1 = groupNode('g1', orderOffsetSeconds: 1);
      final downstream = card(
        'downstream',
        parentGroupId: 'g1',
        orderOffsetSeconds: 2,
      );
      final member = card('member', groupId: 'g1', orderOffsetSeconds: 10);
      final index = NationalFocusTreeIndex(
        cards: [downstream, member],
        groups: [g1],
      );

      expect(
        index.treeCardsInTopologicalOrder().map((node) => node.id).toList(),
        ['member', 'downstream'],
      );
    });
  });

  group('Checkpoint failure and cascade planning', () {
    test('upstream card failure penetrates group members while group failure only cascades outside group', () {
      final root = card(
        'root',
        state: NationalFocusCardState.pendingTodayConfirmation,
        orderOffsetSeconds: 1,
      );
      final g1 = groupNode('g1', parentCardId: 'root', allowedFailures: 0);
      final m1 = card('m1', groupId: 'g1', orderOffsetSeconds: 2);
      final m2 = card('m2', groupId: 'g1', orderOffsetSeconds: 3);
      final leaf = card('leaf', parentGroupId: 'g1', orderOffsetSeconds: 4);
      final index = NationalFocusTreeIndex(
        cards: [root, m1, m2, leaf],
        groups: [g1],
      );

      final planned = planIndependentNationalFocusFailures([
        root,
        m1,
        m2,
        leaf,
      ], index);
      expect(planned.keys, {'root'});
      expect(
        planned['root']!.cause,
        NationalFocusFailureCause.missedConfirmation,
      );

      final sources = computeNationalFocusFailureSourceCardIds(
        [root, m1, m2, leaf],
        index,
        planned,
      );
      expect(sources, {
        'root': 'root',
        'm1': 'root',
        'm2': 'root',
        'leaf': 'root',
      });

      final cascades = planSettledNationalFocusCascades(
        index,
        failedCardIds: {'root'},
      );
      expect(cascades.keys, {'m1', 'm2', 'leaf'});
      expect(cascades['m1']!.cascadeSourceCardId, 'root');
      expect(cascades['m1']!.cascadeSourceGroupId, isNull);
    });

    test('exceeding group allowedFailures cascades to downstream without extinguishing healthy sibling', () {
      final g1 = groupNode('g1', allowedFailures: 0);
      final failing = card(
        'm1',
        groupId: 'g1',
        state: NationalFocusCardState.extinguished,
        failureReason: '主动熄灭',
        orderOffsetSeconds: 1,
      );
      final healthy = card('m2', groupId: 'g1', orderOffsetSeconds: 2);
      final downstream = card(
        'child',
        parentGroupId: 'g1',
        orderOffsetSeconds: 3,
      );
      final index = NationalFocusTreeIndex(
        cards: [failing, healthy, downstream],
        groups: [g1],
      );

      final planned = planIndependentNationalFocusFailures([
        failing,
        healthy,
        downstream,
      ], index);
      expect(planned.keys, {'m1'});
      expect(planned['m1']!.cause, NationalFocusFailureCause.activeExtinguish);

      final sources = computeNationalFocusFailureSourceCardIds(
        [failing, healthy, downstream],
        index,
        planned,
      );
      expect(sources, {'m1': 'm1', 'child': 'm1'});
      expect(sources.containsKey('m2'), isFalse);

      final cascades = planSettledNationalFocusCascades(
        index,
        failedCardIds: {'m1'},
      );
      expect(cascades.keys, {'child'});
      expect(cascades['child']!.cascadeSourceCardId, isNull);
      expect(cascades['child']!.cascadeSourceGroupId, 'g1');
      expect(cascades['child']!.cascadePriorState, NationalFocusCardState.lit);
    });

    test('preserves child missed-confirmation obligation and promotes orphaned cascades', () {
      final restoredParent = card('parent', state: NationalFocusCardState.lit);
      final orphanedChild = card(
        'child',
        parentId: 'parent',
        state: NationalFocusCardState.extinguished,
        cascadeSourceCardId: 'parent',
        cascadePriorState: NationalFocusCardState.lit,
        orderOffsetSeconds: 1,
      );
      final missedPrior = card(
        'missed',
        parentId: 'parent',
        state: NationalFocusCardState.extinguished,
        cascadeSourceCardId: 'parent',
        cascadePriorState: NationalFocusCardState.pendingTodayConfirmation,
        orderOffsetSeconds: 2,
      );
      final index = NationalFocusTreeIndex(
        cards: [restoredParent, orphanedChild, missedPrior],
        groups: const [],
      );

      final planned = planIndependentNationalFocusFailures([
        restoredParent,
        orphanedChild,
        missedPrior,
      ], index);
      expect(
        planned['missed']!.cause,
        NationalFocusFailureCause.missedConfirmation,
      );
      expect(
        planned['child']!.cause,
        NationalFocusFailureCause.activeExtinguish,
      );
    });
  });
}
