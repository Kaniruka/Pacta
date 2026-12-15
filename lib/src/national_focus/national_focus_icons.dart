import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/pacta_theme.dart';
import '../ui/pacta_modal_sheet.dart';

part 'national_focus_icons_lucide_part.dart';
part 'national_focus_icons_tabler_part.dart';
part 'national_focus_icons_material_part.dart';
part 'national_focus_icons_cupertino_part.dart';

/// 国策卡自定义图标的四套离线矢量图标库。
///
/// 每套图标都来自开源字体包，随 App 一起打包，不联网、不缓存远端资源：
/// - 默认（Lucide）：lucide_icons_flutter，前缀 'lucide:'
/// - Tabler：flutter_tabler_icons，前缀 'tabler:'
/// - Material：Flutter 内置 Icons，前缀 'material:'
/// - Cupertino：Flutter 内置 CupertinoIcons，前缀 'cupertino:'
///
/// 键是对图标常量的 kebab-case 投影（如 'lucide:book-open'），存储的是这段
/// 短字符串而不是字体码位，跨端同步与换包升级都不会把图标读成私用区豆腐块。
const String nationalFocusIconPrefixLucide = 'lucide:';
const String nationalFocusIconPrefixTabler = 'tabler:';
const String nationalFocusIconPrefixMaterial = 'material:';
const String nationalFocusIconPrefixCupertino = 'cupertino:';

/// 未设图标时的默认图标：Lucide 灯泡。
const IconData nationalFocusDefaultIcon = LucideIcons.lightbulb;

/// 「恢复默认」在 [showNationalFocusIconPicker] 的返回值里用空串表达。
const String nationalFocusIconResetSelection = '';

/// 一枚可选图标：稳定键、中文标签与真实 [IconData]。
class NationalFocusIconOption {
  const NationalFocusIconOption({
    required this.key,
    required this.label,
    required this.icon,
  });

  final String key;
  final String label;
  final IconData icon;
}

/// 一套图标库：分页标题、键前缀与全部选项。
class NationalFocusIconSet {
  const NationalFocusIconSet({
    required this.id,
    required this.title,
    required this.prefix,
    required this.options,
  });

  final String id;
  final String title;
  final String prefix;
  final List<NationalFocusIconOption> options;
}

/// 四套分页图标库；顺序即选择器的页签顺序。
/// 四套分页图标库；顺序即选择器的页签顺序。
const List<NationalFocusIconSet> nationalFocusIconSets = [
  ...nationalFocusIconLucideSet,
  ...nationalFocusIconTablerSet,
  ...nationalFocusIconMaterialSet,
  ...nationalFocusIconCupertinoSet,
];

/// 全部选项的按键索引；未知键查不到，安全回落默认图标。
final Map<String, NationalFocusIconOption> nationalFocusIconOptionsByKey = {
  for (final set in nationalFocusIconSets)
    for (final option in set.options) option.key: option,
};

/// 解析图标键；空值、未知前缀或未知键一律返回 null。
NationalFocusIconOption? nationalFocusIconOption(String? iconKey) {
  final normalized = iconKey?.trim();
  if (normalized == null || normalized.isEmpty) return null;
  return nationalFocusIconOptionsByKey[normalized];
}

/// 渲染用图标：空值/未知键回落 [nationalFocusDefaultIcon]（Lucide 灯泡）。
IconData nationalFocusIconData(String? iconKey) =>
    nationalFocusIconOption(iconKey)?.icon ?? nationalFocusDefaultIcon;

/// 图标键对应的中文标签；未设图标时返回「默认」。
String nationalFocusIconLabel(String? iconKey) =>
    nationalFocusIconOption(iconKey)?.label ?? '默认';

/// 打开四套分页图标选择器。
///
/// 返回值：选中的图标键；点「恢复默认」返回
/// [nationalFocusIconResetSelection]（空串，调用方据此把 iconKey 置空）；
/// 直接关闭返回 null，表示不改变当前选择。
Future<String?> showNationalFocusIconPicker(
  BuildContext context, {
  String? selectedKey,
}) {
  final platform = Theme.of(context).platform;
  final useSheet =
      platform == TargetPlatform.android ||
      platform == TargetPlatform.iOS ||
      platform == TargetPlatform.fuchsia;
  if (useSheet) {
    return showPactaModalSheet<String>(
      context: context,
      builder: (sheetContext) => PactaModalSheet(
        title: '选择图标',
        fixedHeightFactor: 0.72,
        scrollable: false,
        contentPadding: EdgeInsets.zero,
        headerActions: [
          TextButton(
            key: const ValueKey('national-focus-icon-reset'),
            onPressed: () =>
                Navigator.of(sheetContext).pop(nationalFocusIconResetSelection),
            child: const Text('恢复默认'),
          ),
        ],
        child: _NationalFocusIconPickerTabs(selectedKey: selectedKey),
      ),
    );
  }
  return showDialog<String>(
    context: context,
    builder: (dialogContext) => Dialog(
      insetPadding: const EdgeInsets.all(PactaSpacing.xl),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 560),
        child: SizedBox(
          width: 520,
          height: 520,
          child: _NationalFocusIconPickerDialog(selectedKey: selectedKey),
        ),
      ),
    ),
  );
}

class _NationalFocusIconPickerDialog extends StatelessWidget {
  const _NationalFocusIconPickerDialog({required this.selectedKey});

  final String? selectedKey;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            PactaSpacing.modalSheetHorizontalPadding,
            PactaSpacing.md,
            PactaSpacing.modalSheetHeaderEndPadding,
            PactaSpacing.modalHeaderContentGap,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: PactaSpacing.modalSheetHeaderMinHeight,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Text('选择图标', style: pactaPageTitleStyle(context)),
                ),
                TextButton(
                  key: const ValueKey('national-focus-icon-reset'),
                  onPressed: () =>
                      Navigator.of(context)
                          .pop(nationalFocusIconResetSelection),
                  child: const Text('恢复默认'),
                ),
                IconButton(
                  tooltip: '关闭',
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(
                    Icons.close,
                    size: PactaIconSizes.md,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
        Expanded(child: _NationalFocusIconPickerTabs(selectedKey: selectedKey)),
      ],
    );
  }
}

class _NationalFocusIconPickerTabs extends StatefulWidget {
  const _NationalFocusIconPickerTabs({required this.selectedKey});

  final String? selectedKey;

  @override
  State<_NationalFocusIconPickerTabs> createState() =>
      _NationalFocusIconPickerTabsState();
}

class _NationalFocusIconPickerTabsState
    extends State<_NationalFocusIconPickerTabs> {
  late final String? _selectedKey = widget.selectedKey;

  void _commit(String key) => Navigator.of(context).pop(key);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return DefaultTabController(
      length: nationalFocusIconSets.length,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TabBar(
            // 四套库的名字长短不一（默认 / Tabler / Material / Cupertino）：
            // 可滚动页签让窄屏也不把 Cupertino 截成省略号，宽屏仍能一次看全。
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelPadding: const EdgeInsets.symmetric(
              horizontal: PactaSpacing.md,
            ),
            tabs: [
              for (final set in nationalFocusIconSets) Tab(text: set.title),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                for (final set in nationalFocusIconSets)
                  _NationalFocusIconGrid(
                    set: set,
                    selectedKey: _selectedKey,
                    onSelect: _commit,
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              PactaSpacing.modalSheetHorizontalPadding,
              PactaSpacing.xs,
              PactaSpacing.modalSheetHorizontalPadding,
              PactaSpacing.sm,
            ),
            child: Text(
              '全部图标随 App 离线内置，不联网加载。',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NationalFocusIconGrid extends StatelessWidget {
  const _NationalFocusIconGrid({
    required this.set,
    required this.selectedKey,
    required this.onSelect,
  });

  final NationalFocusIconSet set;
  final String? selectedKey;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return GridView.builder(
      key: ValueKey('national-focus-icon-grid-${set.id}'),
      padding: const EdgeInsets.fromLTRB(
        PactaSpacing.modalSheetHorizontalPadding,
        PactaSpacing.sm,
        PactaSpacing.modalSheetHorizontalPadding,
        PactaSpacing.sm,
      ),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 84,
        mainAxisExtent: 84,
        crossAxisSpacing: PactaSpacing.sm,
        mainAxisSpacing: PactaSpacing.sm,
      ),
      itemCount: set.options.length,
      itemBuilder: (context, index) {
        final option = set.options[index];
        final selected = option.key == selectedKey;
        return InkWell(
          key: ValueKey('national-focus-icon-${option.key}'),
          borderRadius: BorderRadius.circular(14),
          onTap: () => onSelect(option.key),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: selected ? colors.primary : colors.outlineVariant,
                    width: selected ? 2 : 1,
                  ),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Icon(
                      option.icon,
                      size: PactaIconSizes.md,
                      color: selected
                          ? colors.primary
                          : colors.onSurfaceVariant,
                    ),
                    if (selected)
                      Positioned(
                        right: 0,
                        top: 0,
                        child: Icon(
                          Icons.check_circle,
                          size: PactaIconSizes.micro,
                          color: colors.primary,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: PactaSpacing.xxs),
              Text(
                option.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: selected ? colors.primary : colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
