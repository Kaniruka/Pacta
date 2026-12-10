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

    testWidgets('reschedule 按新账号时区把检查点推迟到更晚的 04:00', (tester) async {
      // 2026-09-26 19:59Z：北京时间已近 04:00（1 分钟后），洛杉矶 04:00
      // 还要等 15 小时。切换时区后旧定时器必须取消，不能按北京时间开火。
      var timeZoneId = 'Asia/Shanghai';
      var settleCount = 0;
      final scheduler = NationalFocusCheckpointScheduler(
        now: () => DateTime.utc(2026, 9, 26, 19, 59),
        timeZoneIdReader: () async => timeZoneId,
        settleDueCheckpoints: () async {
          settleCount++;
        },
      );

      scheduler.start();
      // 先让首次排程完成，明确装上 1 分钟后开火的北京时间定时器。
      await tester.pump();
      timeZoneId = 'America/Los_Angeles';
      scheduler.reschedule();
      await tester.pump();
      await tester.pump(const Duration(minutes: 1));

      expect(settleCount, 0, reason: '旧时区的检查点已被取消，洛杉矶 04:00 尚未到');
      scheduler.dispose();
    });

    testWidgets('reschedule 按新账号时区把检查点提前到更近的 04:00', (tester) async {
      // 反向验证：先按洛杉矶排程（15 小时后），再切回北京时间，
      // 新定时器必须在 1 分钟内开火，而不是等旧的 15 小时。
      var timeZoneId = 'America/Los_Angeles';
      var settleCount = 0;
      final scheduler = NationalFocusCheckpointScheduler(
        now: () => DateTime.utc(2026, 9, 26, 19, 59),
        timeZoneIdReader: () async => timeZoneId,
        settleDueCheckpoints: () async {
          settleCount++;
        },
      );

      scheduler.start();
      await tester.pump();
      timeZoneId = 'Asia/Shanghai';
      scheduler.reschedule();
      await tester.pump();
      await tester.pump(const Duration(minutes: 1));

      expect(settleCount, 1, reason: '重算后北京时间 04:00 在 1 分钟内触发');
      scheduler.dispose();
    });

    testWidgets('读取账号时区抛错时回退北京时间继续排程', (tester) async {
      var settleCount = 0;
      final scheduler = NationalFocusCheckpointScheduler(
        now: () => DateTime.utc(2026, 9, 26, 19, 59),
        timeZoneIdReader: () async => throw StateError('profile unavailable'),
        settleDueCheckpoints: () async {
          settleCount++;
        },
      );

      scheduler.start();
      await tester.pump();
      await tester.pump(const Duration(minutes: 1));

      expect(settleCount, 1, reason: '读时区失败不能停掉倒计时，仍按北京时间 04:00 结算');
      scheduler.dispose();
    });
  });
}
