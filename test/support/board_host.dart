import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pacta/main.dart';
import 'package:pacta/src/focus/focus_repository.dart';
import 'package:pacta/src/national_focus/national_focus_repository.dart';
import 'package:pacta/src/profile/profile_repository.dart';
import 'package:pacta/src/schedules/schedule_repository.dart';
import 'package:pacta/src/tasks/task_repository.dart';

import 'fake_auth_repository.dart';

/// 直接挂载看板组合的宿主。
///
/// 07 起「数据」目的地只读，看板的置顶目标区块不再经外壳出现；需要覆盖
/// 看板自身的置顶排序与布局能力时，用这个宿主直接挂 [BoardPage]，不经过
/// 目的地导航。
Widget boardHost({
  required TaskRepository taskRepository,
  required FocusRepository focusRepository,
  NationalFocusRepository? nationalFocusRepository,
  ScheduleRepository? scheduleRepository,
  ProfileRepository? profileRepository,
  DateTime Function()? now,
  String userId = 'board-host-user',
  bool readOnly = false,
  VoidCallback? onOpenNationalFocus,
  VoidCallback? onOpenPlan,
  ValueChanged<DateTime>? onOpenPlanDay,
  double bottomPadding = 28,
}) {
  return ProviderScope(
    overrides: [
      authRepositoryProvider.overrideWithValue(
        FakeAuthRepository()..signedInUser = userId,
      ),
      taskRepositoryFactoryProvider.overrideWithValue((_) => taskRepository),
      focusRepositoryFactoryProvider.overrideWithValue((_) => focusRepository),
      if (nationalFocusRepository != null)
        nationalFocusRepositoryFactoryProvider.overrideWithValue(
          (_) => nationalFocusRepository,
        ),
      if (scheduleRepository != null)
        scheduleRepositoryFactoryProvider.overrideWithValue(
          (_) => scheduleRepository,
        ),
      if (profileRepository != null)
        profileRepositoryFactoryProvider.overrideWithValue(
          (_) => profileRepository,
        ),
      displayClockProvider.overrideWithValue(
        now ?? () => DateTime.utc(2026, 11, 12, 10),
      ),
    ],
    child: MaterialApp(
      theme: pactaTheme(Brightness.light),
      home: Scaffold(
        body: BoardPage(
          readOnly: readOnly,
          onOpenNationalFocus: onOpenNationalFocus ?? () {},
          onOpenPlan: onOpenPlan,
          onOpenPlanDay: onOpenPlanDay,
          bottomPadding: bottomPadding,
        ),
      ),
    ),
  );
}
