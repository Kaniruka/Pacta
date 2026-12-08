import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/national_focus/national_focus_checkpoint_scheduler.dart';
import 'package:pacta/src/national_focus/national_focus_models.dart';

NationalFocusCard _cardWithSuccessfulDays(int days) => NationalFocusCard(
  id: 'card',
  name: '晨光校准',
  triggerCondition: '',
  action: '打开床边灯',
  isInTree: false,
  state: NationalFocusCardState.extinguished,
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
  successfulDays: days,
);

void main() {
  group('内化进度与判定', () {
    test('显示四舍五入为100%不能提前计为已内化', () {
      final almost = _cardWithSuccessfulDays(179);
      expect(almost.internalizationProgress.toStringAsFixed(0), '100');
      expect(almost.isInternalized, isFalse);
      expect(_cardWithSuccessfulDays(180).isInternalized, isTrue);
      expect(_cardWithSuccessfulDays(365).isInternalized, isTrue);
    });

    test('累计成功180 天达到内化终点，熄灭及入库不改变判定', () {
      expect(_cardWithSuccessfulDays(0).internalizationProgress, 0);
      expect(
        _cardWithSuccessfulDays(60).internalizationProgress,
        closeTo(66.524, 0.001),
      );
      expect(
        _cardWithSuccessfulDays(179).internalizationProgress,
        lessThan(100),
      );
      expect(_cardWithSuccessfulDays(180).internalizationProgress, 100);
      expect(_cardWithSuccessfulDays(365).internalizationProgress, 100);
    });
  });

  group('NationalFocusCheckpointScheduler', () {
    testWidgets('settles at the next checkpoint while app remains open', (
      tester,
    ) async {
      var now = DateTime.utc(2026, 9, 26, 19, 59);
      var settleCount = 0;
      final scheduler = NationalFocusCheckpointScheduler(
        now: () => now,
        settleDueCheckpoints: () async {
          settleCount++;
        },
      );

      scheduler.start();
      now = DateTime.utc(2026, 9, 26, 20);
      await tester.pump(const Duration(minutes: 1));
      await tester.pump();

      expect(settleCount, 1);
      scheduler.dispose();
    });

    testWidgets('dispose cancels the pending checkpoint refresh', (
      tester,
    ) async {
      var settleCount = 0;
      final scheduler = NationalFocusCheckpointScheduler(
        now: () => DateTime.utc(2026, 9, 26, 19, 59),
        settleDueCheckpoints: () async {
          settleCount++;
        },
      );

      scheduler.start();
      scheduler.dispose();
      await tester.pump(const Duration(minutes: 1));

      expect(settleCount, 0);
    });
  });
}
