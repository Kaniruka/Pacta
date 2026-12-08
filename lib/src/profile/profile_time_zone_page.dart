import 'package:flutter/material.dart';

import '../theme/pacta_fonts.dart';
import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../theme/pacta_surfaces.dart';
import '../time/account_time_zone.dart';
import '../ui/pacta_grouped_list.dart';

/// 打开账号显示时区的选择页。
///
/// 返回用户按下「确定」时的选择；直接返回（系统返回键 / 左上角返回）得到
/// null，调用方据此保持原值，不会把「取消」误当成「清空时区」。
Future<String?> showProfileTimeZonePage(
  BuildContext context, {
  required String? initialTimeZoneId,
}) {
  return Navigator.of(context).push<String>(
    MaterialPageRoute<String>(
      builder: (_) => ProfileTimeZonePage(initialTimeZoneId: initialTimeZoneId),
    ),
  );
}

/// 账号显示时区的选择页。
///
/// 时区是低频设置：一年改一次都算多。把它内联在「编辑资料」表单中间会让
/// 17 个城市胶囊占掉近半页，把「保存」和「账号安全」全部推到首屏之外——
/// 改个昵称也要先滑过一整页地区标签。收成二级页后，表单里只留一行摘要。
///
/// 选择只是「本页的当前选择」，不写库：确定后把值交回编辑页，由那一页的
/// 「保存」统一提交，语义与其它字段一致（改了不等于存了）。
class ProfileTimeZonePage extends StatefulWidget {
  const ProfileTimeZonePage({super.key, required this.initialTimeZoneId});

  /// 打开时的当前选择；null 表示账号还没设过时区。
  final String? initialTimeZoneId;

  @override
  State<ProfileTimeZonePage> createState() => _ProfileTimeZonePageState();
}

class _ProfileTimeZonePageState extends State<ProfileTimeZonePage> {
  late String? _selected;

  @override
  void initState() {
    super.initState();
    _selected = widget.initialTimeZoneId;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PopScope<String>(
      // 选中即确定：返回时把当前选择带回编辑页，不再有独立的「确定」按钮。
      // 是否真的提交仍由编辑页的「保存」决定，所以这里只是「选择完成」，
      // 不是「已经保存」。
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        Navigator.of(context).pop(_selected);
      },
      child: PactaSurfaces.wrapIfMissing(
        context,
        Scaffold(
          appBar: AppBar(title: const Text('显示时区')),
          body: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                children: [
                  Text(
                    '时区属于账号资料：各设备显示同一时区，城市按夏令时规则换算。'
                    '国策检查点按账号时区的 04:00 结算。',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: PactaSpacing.md),
                  PactaGroupedList(children: [_checkpointComparison(context)]),
                  for (final (index, group) in _timeZoneGroups().indexed) ...[
                    PactaSectionHeader(
                      title: group.label,
                      padding: EdgeInsets.fromLTRB(
                        4,
                        index == 0 ? PactaSpacing.lg : PactaSpacing.md,
                        4,
                        8,
                      ),
                    ),
                    _timeZoneGrid(group.cities),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 等宽网格：每颗胶囊占满一列，不靠 `Wrap` 的自然换行。
  ///
  /// `Wrap` 按每颗胶囊的文字宽度排布，行尾剩余空隙塞不下下一颗就换行，于是
  /// 「首尔」「洛杉矶」这类短名会单独掉成孤行。等宽列让每行数量固定，视觉上
  /// 是整齐的矩阵，也不再有孤行。
  Widget _timeZoneGrid(List<DisplayTimeZoneCity> cities) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 520 ? 3 : 2;
        const spacing = PactaSpacing.sm;
        final itemWidth =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final city in cities)
              SizedBox(width: itemWidth, child: _timeZoneChip(context, city)),
          ],
        );
      },
    );
  }

  /// 账号结算点与本机墙钟的对照。
  ///
  /// 选中即预览：`_selected` 是「当前选择」而不是「已保存值」，所以点一颗
  /// 尚未保存的城市也会立刻换算。偏移一致时对照行只说账号当地的 04:00，
  /// 不一致时才补上它落在本机几点——否则用户会以为结算漏了一天。
  Widget _checkpointComparison(BuildContext context) {
    final theme = Theme.of(context);
    final comparison = AccountTimeZones.formatCheckpointComparison(
      accountTimeZoneId: _selected,
      referenceUtc: DateTime.now().toUtc(),
    );
    return Padding(
      key: const ValueKey('profile-timezone-checkpoint-comparison'),
      padding: const EdgeInsets.symmetric(
        horizontal: PactaSpacing.lg,
        vertical: PactaSpacing.md,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.schedule,
            size: PactaIconSizes.sm,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(width: PactaSpacing.sm),
          Expanded(
            child: Text(
              comparison,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _timeZoneChip(BuildContext context, DisplayTimeZoneCity city) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final selected = _selected == city.timeZoneId;
    return ChoiceChip(
      key: ValueKey('profile-timezone-chip-${city.timeZoneId}'),
      label: SizedBox(
        width: double.infinity,
        child: Text(city.label, textAlign: TextAlign.center),
      ),
      tooltip: city.timeZoneId,
      selected: selected,
      showCheckmark: false,
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      shape: const StadiumBorder(),
      selectedColor: colors.primaryContainer,
      backgroundColor: colors.surfaceContainerLow,
      side: BorderSide(
        color: selected ? colors.primary : colors.outlineVariant,
      ),
      labelStyle: theme.textTheme.labelLarge?.copyWith(
        color: selected ? colors.onPrimaryContainer : colors.onSurface,
        fontWeight: selected ? PactaFonts.medium : PactaFonts.regular,
      ),
      // 选中即改本页状态；是否提交由编辑页的「保存」决定。
      onSelected: (_) => setState(() => _selected = city.timeZoneId),
    );
  }

  /// 把 17 个城市拆成 4 个大区组，避免所有胶囊挤成一团。
  List<({String label, List<DisplayTimeZoneCity> cities})> _timeZoneGroups() {
    const regionDefs = <(String, Set<String>)>[
      (
        '亚太',
        {
          'Asia/Shanghai',
          'Asia/Hong_Kong',
          'Asia/Singapore',
          'Asia/Tokyo',
          'Asia/Seoul',
        },
      ),
      ('澳新', {'Australia/Sydney', 'Australia/Melbourne', 'Pacific/Auckland'}),
      (
        '欧洲与 UTC',
        {'Europe/London', 'Europe/Paris', 'Europe/Berlin', 'Etc/UTC'},
      ),
      (
        '北美',
        {
          'America/Toronto',
          'America/Vancouver',
          'America/New_York',
          'America/Chicago',
          'America/Los_Angeles',
        },
      ),
    ];
    final byId = <String, DisplayTimeZoneCity>{
      for (final city in AccountTimeZones.cities) city.timeZoneId: city,
    };
    final matched = <String>{};
    final groups = <({String label, List<DisplayTimeZoneCity> cities})>[];
    for (final (label, ids) in regionDefs) {
      final list = <DisplayTimeZoneCity>[
        for (final city in AccountTimeZones.cities)
          if (ids.contains(city.timeZoneId)) city,
      ];
      if (list.isNotEmpty) {
        groups.add((label: label, cities: list));
        matched.addAll(ids);
      }
    }
    // 账号上的时区若不在预设城市里，单独列一颗「当前时区」：否则用户打开
    // 这一页会看不到自己的当前值，只能猜。`cities` 里本来就有 Etc/UTC，
    // 所以这里只补真正不在名单里的 IANA 值。
    final offListId = _selected;
    final remaining = <DisplayTimeZoneCity>[
      for (final id in byId.keys)
        if (!matched.contains(id)) byId[id]!,
      if (offListId != null &&
          !byId.containsKey(offListId) &&
          AccountTimeZones.isKnown(offListId))
        DisplayTimeZoneCity(label: '当前时区', timeZoneId: offListId),
    ];
    if (remaining.isNotEmpty) {
      groups.add((label: '其他时区', cities: remaining));
    }
    return groups;
  }
}

/// 一行摘要：把账号当前时区显示成「北京（Asia/Shanghai）」这样的可读文本。
///
/// 编辑页与选择页共用同一套措辞，避免两处文案漂移。
String profileTimeZoneSummary(String? timeZoneId) {
  if (timeZoneId == null) return '未设置';
  final city = AccountTimeZones.cityFor(timeZoneId);
  if (city == null) return timeZoneId;
  return '${city.label}（${city.timeZoneId}）';
}
