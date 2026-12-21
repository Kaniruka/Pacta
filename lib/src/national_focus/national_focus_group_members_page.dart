import 'package:flutter/material.dart';

import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../theme/pacta_surfaces.dart';
import '../ui/pacta_circle_icon_button.dart';
import '../ui/pacta_expressive_loading_indicator.dart';
import '../ui/pacta_grouped_list.dart';
import 'national_focus_group_widgets.dart';
import 'national_focus_models.dart';
import 'national_focus_repository.dart';
import 'national_focus_shared_widgets.dart';

/// 国策组成员管理二级页面。
///
/// 从组详情上拉抽屉拆出成员列表，抽屉本身固定为紧凑入口；组内无论有几名
/// 成员，增删与单卡跳转都在本页闭环完成，不再把底部抽屉拉长到挤压动作栏。
class NationalFocusGroupMembersPage extends StatefulWidget {
  const NationalFocusGroupMembersPage({
    super.key,
    required this.repository,
    required this.groupId,
    required this.onAddMember,
    required this.onRemoveMember,
    required this.onOpenMember,
  });

  final NationalFocusRepository repository;
  final String groupId;
  final Future<void> Function(NationalFocusGroup group) onAddMember;
  final Future<void> Function(NationalFocusGroup group, NationalFocusCard card)
  onRemoveMember;
  final Future<void> Function(
    NationalFocusCard card,
    NationalFocusTreeStructure structure,
  )
  onOpenMember;

  @override
  State<NationalFocusGroupMembersPage> createState() =>
      _NationalFocusGroupMembersPageState();
}

class _NationalFocusGroupMembersPageState
    extends State<NationalFocusGroupMembersPage> {
  bool _busy = false;
  bool _popping = false;

  Future<void> _runBusy(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _schedulePop() {
    if (_popping) return;
    _popping = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context).maybePop();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return PactaSurfaces.wrapIfMissing(
      context,
      StreamBuilder<List<NationalFocusGroup>>(
        stream: widget.repository.watchTreeGroups(),
        builder: (context, groupSnapshot) => StreamBuilder<List<NationalFocusCard>>(
          stream: widget.repository.watchTreeCards(),
          builder: (context, treeSnapshot) => StreamBuilder<List<NationalFocusCard>>(
            stream: widget.repository.watchLibraryCards(),
            builder: (context, librarySnapshot) {
              if (!groupSnapshot.hasData || !treeSnapshot.hasData) {
                return Scaffold(
                  appBar: AppBar(
                    leading: const PactaBackButton(),
                    title: const Text('管理成员'),
                  ),
                  body: const PactaPageLoadingIndicator(),
                );
              }
              final structure = NationalFocusTreeStructure(
                cards: treeSnapshot.data!,
                groups: groupSnapshot.data!,
                libraryCards: librarySnapshot.data ?? const [],
              );
              final group = structure.groupsById[widget.groupId];
              if (group == null) {
                // 移出最后一名成员时仓储会自动解散整组，自动返回国策树。
                _schedulePop();
                return Scaffold(
                  appBar: AppBar(
                    leading: const PactaBackButton(),
                    title: const Text('管理成员'),
                  ),
                  body: const SizedBox.shrink(),
                );
              }
              final members = structure.membersOf(group.id);
              final metrics = structure.metricsOf(group.id);
              return Scaffold(
                appBar: AppBar(
                  leading: const PactaBackButton(),
                  title: const Text('管理成员'),
                ),
                floatingActionButton: FloatingActionButton.extended(
                  key: const ValueKey('national-focus-group-add-member-action'),
                  onPressed: _busy
                      ? null
                      : () => _runBusy(() => widget.onAddMember(group)),
                  icon: const Icon(
                    Icons.group_add_outlined,
                    size: PactaIconSizes.sm,
                  ),
                  label: const Text('添加成员'),
                ),
                body: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 800),
                    child: ListView(
                      padding: PactaSpacing.pageInsets(
                        context,
                        bottom: PactaSpacing.fabScrollBottomPadding(context),
                      ),
                      children: [
                        Row(
                          children: [
                            NationalFocusGroupHeaderIcon(
                              iconKey: group.iconKey,
                            ),
                            const SizedBox(width: PactaSpacing.sm),
                            Expanded(
                              child: Text(
                                group.name,
                                style: theme.textTheme.headlineSmall,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: PactaSpacing.sm),
                        NationalFocusGroupMetricPills(
                          metrics: metrics,
                          showPending: true,
                        ),
                        PactaSectionHeader(title: '成员（${members.length}）'),
                        if (members.isEmpty)
                          // 空态也用与成员行同一张分段卡：标题下不会出现一段
                          // 悬空的说明文字，添加成员后行样式原地接续。
                          PactaGroupedList(
                            children: [
                              ListTile(
                                leading: Icon(
                                  Icons.group_outlined,
                                  size: PactaIconSizes.md,
                                  color: colors.onSurfaceVariant,
                                ),
                                title: Text(
                                  '这个国策组还没有成员。',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                                onTap: _busy
                                    ? null
                                    : () => _runBusy(
                                        () => widget.onAddMember(group),
                                      ),
                              ),
                            ],
                          )
                        else
                          PactaGroupedList(
                            children: [
                              for (final member in members)
                                ListTile(
                                  key: ValueKey(
                                    'national-focus-group-member-row-${member.id}',
                                  ),
                                  leading: NationalFocusCardIconWell(
                                    iconKey: member.iconKey,
                                    diameter: PactaIconSizes.lg,
                                  ),
                                  title: Text(
                                    member.name,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  subtitle: Text(
                                    nationalFocusGroupStateLabel(member.state),
                                  ),
                                  trailing: TextButton(
                                    key: ValueKey(
                                      'national-focus-group-remove-member-${member.id}',
                                    ),
                                    style: TextButton.styleFrom(
                                      minimumSize: const Size(48, 48),
                                      foregroundColor: colors.onSurfaceVariant,
                                    ),
                                    onPressed: _busy
                                        ? null
                                        : () => _runBusy(
                                            () => widget.onRemoveMember(
                                              group,
                                              member,
                                            ),
                                          ),
                                    child: const Text('移出'),
                                  ),
                                  onTap: _busy
                                      ? null
                                      : () async {
                                          Navigator.of(context).pop();
                                          await widget.onOpenMember(
                                            member,
                                            structure,
                                          );
                                        },
                                ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
