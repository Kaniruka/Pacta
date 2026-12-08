import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/focus/effective_duration_text.dart';
import 'package:pacta/src/open_capabilities/open_capabilities_access.dart';
import 'package:pacta/src/ui/pacta_date_format.dart';

void main() {
  group('formatPactaRelativePast', () {
    final now = DateTime.utc(2026, 11, 26, 10, 0, 0);

    test('formats sub-minute, minutes, hours, days, and old dates', () {
      expect(
        formatPactaRelativePast(
          now.subtract(const Duration(seconds: 20)),
          now: now,
        ),
        '刚刚',
      );
      expect(
        formatPactaRelativePast(
          now.subtract(const Duration(minutes: 5)),
          now: now,
        ),
        '5 分钟前',
      );
      expect(
        formatPactaRelativePast(
          now.subtract(const Duration(hours: 3, minutes: 40)),
          now: now,
        ),
        '3 小时前',
      );
      expect(
        formatPactaRelativePast(
          now.subtract(const Duration(days: 6)),
          now: now,
        ),
        '6 天前',
      );
      expect(
        formatPactaRelativePast(
          DateTime.utc(2026, 9, 15, 2, 0),
          now: now,
          timeZoneId: 'Asia/Shanghai',
        ),
        '9月15日',
      );
      expect(
        formatPactaRelativePast(
          DateTime.utc(2025, 12, 31, 2, 0),
          now: now,
          timeZoneId: 'Asia/Shanghai',
        ),
        '2025-12-31',
      );
    });
  });

  group('formatPactaCompactRemaining', () {
    test(
      'uses natural Chinese units and omits lower units at higher scales',
      () {
        expect(formatPactaCompactRemaining(Duration.zero), '已到期');
        expect(
          formatPactaCompactRemaining(const Duration(seconds: 42)),
          '42 秒后',
        );
        expect(
          formatPactaCompactRemaining(const Duration(minutes: 45, seconds: 19)),
          '45 分钟后',
        );
        expect(
          formatPactaCompactRemaining(
            const Duration(hours: 18, minutes: 16, seconds: 30),
          ),
          '18 小时 16 分钟后',
        );
        expect(
          formatPactaCompactRemaining(
            const Duration(days: 7, hours: 18, minutes: 16),
          ),
          '7 天 18 小时后',
        );
        expect(
          formatPactaCompactRemaining(const Duration(days: 45, hours: 10)),
          '45 天后',
        );
      },
    );
  });

  group('formatEffectiveDuration & formatExactEffectiveDuration', () {
    test('omits seconds at 10 minutes or above while exact keeps seconds', () {
      expect(formatEffectiveDuration(0), '0 分钟');
      expect(formatEffectiveDuration(45), '45 秒');
      expect(formatEffectiveDuration(185), '3 分 5 秒');
      expect(formatEffectiveDuration(300), '5 分钟');
      expect(formatEffectiveDuration(599), '9 分 59 秒');
      expect(formatEffectiveDuration(600), '10 分钟');
      expect(formatEffectiveDuration(645), '10 分钟');
      expect(formatEffectiveDuration(3903), '1 小时 5 分');
      expect(formatEffectiveDuration(7200), '2 小时');

      expect(formatExactEffectiveDuration(600), '10 分 00 秒');
      expect(formatExactEffectiveDuration(3903), '1 小时 05 分 03 秒');
    });

    test('compact focus duration omits seconds at 10 minutes or above', () {
      expect(formatCompactFocusDuration(0), '0 分');
      expect(formatCompactFocusDuration(45), '45 秒');
      expect(formatCompactFocusDuration(185), '3 分 5 秒');
      expect(formatCompactFocusDuration(645), '10 分');
      expect(formatCompactFocusDuration(4498), '1 小时 14 分');
    });
  });

  group('parseCustomNationalFocusTtl', () {
    test('validates bounds across minutes, hours, and days', () {
      expect(
        parseCustomNationalFocusTtl('30', NationalFocusAiCustomTtlUnit.minutes),
        const Duration(minutes: 30),
      );
      expect(
        parseCustomNationalFocusTtl('12', NationalFocusAiCustomTtlUnit.hours),
        const Duration(hours: 12),
      );
      expect(
        parseCustomNationalFocusTtl('14', NationalFocusAiCustomTtlUnit.days),
        const Duration(days: 14),
      );
      expect(
        parseCustomNationalFocusTtl('0', NationalFocusAiCustomTtlUnit.days),
        isNull,
      );
      expect(
        parseCustomNationalFocusTtl('3651', NationalFocusAiCustomTtlUnit.days),
        isNull,
      );
      expect(
        parseCustomNationalFocusTtl('abc', NationalFocusAiCustomTtlUnit.hours),
        isNull,
      );
    });
  });

  group('formatPactaDateTimeInZone & formatPactaTimeInZone', () {
    test('按账号时区格式化日期时间与时刻', () {
      final instant = DateTime.utc(2026, 9, 25, 20, 30);
      expect(
        formatPactaDateTimeInZone(instant, timeZoneId: 'Asia/Tokyo'),
        '2026-09-26 05:30',
      );
      expect(formatPactaTimeInZone(instant, timeZoneId: 'Asia/Tokyo'), '05:30');
      expect(
        formatPactaDateTimeInZone(instant, timeZoneId: 'America/New_York'),
        '2026-09-25 16:30',
      );
      expect(formatPactaTimeInZone(instant, timeZoneId: 'Etc/UTC'), '20:30');
    });

    test('时区缺失或未知时退回本机时区', () {
      final instant = DateTime.utc(2026, 9, 25, 20, 30);
      final local = instant.toLocal();
      final expected =
          '${local.year}-${local.month.toString().padLeft(2, '0')}-'
          '${local.day.toString().padLeft(2, '0')} '
          '${local.hour.toString().padLeft(2, '0')}:'
          '${local.minute.toString().padLeft(2, '0')}';
      expect(formatPactaDateTimeInZone(instant), expected);
      expect(
        formatPactaDateTimeInZone(instant, timeZoneId: 'Mars/Olympus'),
        expected,
      );
      expect(formatPactaDateTime(instant), expected);
    });

    test('夏令时口径跟随 IANA 规则', () {
      expect(
        formatPactaTimeInZone(
          DateTime.utc(2026, 1, 15, 4),
          timeZoneId: 'Europe/London',
        ),
        '04:00',
      );
      expect(
        formatPactaTimeInZone(
          DateTime.utc(2026, 7, 15, 3),
          timeZoneId: 'Europe/London',
        ),
        '04:00',
      );
    });
  });
}
