import 'package:flutter/material.dart';
import 'package:timezone/timezone.dart' as timezone;

import '../theme/pacta_icon_sizes.dart';
import '../time/account_time_zone.dart';
import '../time/pacta_time_zones.dart';
import '../ui/pacta_grouped_list.dart';
import 'profile_time_zone_page.dart';

/// 账号级时区：一行可编辑摘要 + 行内 ⓘ 说明。
///
/// 各设备共享同一值；这里只放可编辑的常见城市，完整的 IANA 校验仍由
/// [PactaTimeZones] 承担（导入事件的原始时区不因此收窄）。选择本身不写库，
/// 选完仍要点「保存」——与其它字段同一套语义。
class ProfileTimeZoneSection extends StatelessWidget {
  const ProfileTimeZoneSection({
    super.key,
    required this.selectedTimeZoneId,
    required this.enabled,
    required this.onPick,
  });

  final String? selectedTimeZoneId;
  final bool enabled;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selected = selectedTimeZoneId;
    final summary = profileTimeZoneSummary(selected);
    final zoneLabel = selected ?? '未设置';
    final referenceUtc = DateTime.now().toUtc();
    // 账号时区与本机设备时区不一致时，ⓘ 里补上与二级页同一句的结算对照：
    // 结算点固定是账号当地的 04:00，但它在设备上可能是另一个时刻。偏移一致
    // 时对照句只有一个与标题重复的 04:00，因此不并入说明。
    final deviceComparison = _deviceCheckpointComparison(
      selected,
      referenceUtc: referenceUtc,
    );
    final explanation = <String>[
      '时区 ID：$zoneLabel',
      '时区属于账号资料：各设备显示同一时区，城市按夏令时规则换算。',
      '国策检查点按账号时区的 04:00 结算，时区改变后结算时刻随之移动。',
      ?deviceComparison,
    ].join('\n');
    // 低频设置收成一行摘要：17 个城市胶囊原本在表单正中间平铺近半页，把
    // 「保存」与「账号安全」整体推到首屏之外。
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PactaSectionHeader(
          title: '显示时区',
          // 只留 ⓘ：摘要已经由下方那一行的副标题承担，标题右侧再写一遍是
          // 同一句话在一屏里出现两次。
          trailing: Tooltip(
            triggerMode: TooltipTriggerMode.tap,
            message: explanation,
            child: Icon(
              Icons.info_outline,
              size: PactaIconSizes.sm,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        PactaGroupedList(
          children: [
            PactaSettingsTile(
              tileKey: const ValueKey('profile-timezone-entry'),
              leading: const Icon(Icons.public, size: PactaIconSizes.md),
              title: '显示时区',
              subtitle: summary,
              subtitleMaxLines: 1,
              onTap: enabled ? onPick : null,
            ),
          ],
        ),
      ],
    );
  }
}

/// 账号（或本页当前选择）时区与设备时区不一致时，返回与二级页同一句的
/// 结算对照；偏移一致时返回 null。
///
/// 判定口径与 [AccountTimeZones.formatCheckpointComparison] 相同：结算点取
/// 账号时区的下一个 04:00，设备偏移取本机；只是提前知道两者是否不同，
/// 以便一致时不把「每日结算：04:00」重复塞进 ⓘ。
String? _deviceCheckpointComparison(
  String? timeZoneId, {
  required DateTime referenceUtc,
}) {
  final checkpointUtc = AccountTimeZones.nextCheckpointUtc(
    accountTimeZoneId: timeZoneId,
    referenceUtc: referenceUtc,
  );
  final accountOffset = timezone.TZDateTime.from(
    checkpointUtc,
    PactaTimeZones.location(AccountTimeZones.checkpointTimeZoneId(timeZoneId)),
  ).timeZoneOffset;
  if (accountOffset == referenceUtc.toLocal().timeZoneOffset) return null;
  return AccountTimeZones.formatCheckpointComparison(
    accountTimeZoneId: timeZoneId,
    referenceUtc: referenceUtc,
  );
}
