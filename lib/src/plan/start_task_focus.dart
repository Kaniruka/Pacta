import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/app_providers.dart';
import '../app/focus_flow_routes.dart';
import '../focus/focus_flow_helpers.dart';
import '../focus/focus_models.dart';
import '../focus/focus_session_pages.dart';
import '../focus/focus_setup_dialog.dart';
import '../tasks/task_models.dart';
import '../tasks/task_repository.dart';

/// 开始专注的唯一起点：任务行右侧按钮与任务长按菜单共用同一条路径。
///
/// 已有活动预约/进行中的专注优先交接，其次才打开新的专注设置；这里不写
/// 任务完成状态，专注结束仍由 09/11 的结算逻辑处理。
Future<void> startFocusForTask({
  required BuildContext context,
  required WidgetRef ref,
  required TaskRepository repository,
  required Task task,
}) async {
  final focusRepository = ref.read(focusRepositoryProvider);
  final activeAppointment = await focusRepository.getActiveAppointment();
  if (!context.mounted) return;
  if (activeAppointment != null) {
    final goals = await repository.getGoals(includeDeleted: true);
    if (!context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: RouteSettings(
          name: appointmentPreparationRouteName(activeAppointment.id),
        ),
        builder: (_) => AppointmentPreparationPage(
          appointment: activeAppointment,
          taskTitle: findTaskTitle(goals, activeAppointment.taskId) ?? '原预约任务',
        ),
      ),
    );
    return;
  }
  final activeSession = await focusRepository.getActiveSession();
  if (!context.mounted) return;
  if (activeSession != null) {
    final goals = await repository.getGoals(includeDeleted: true);
    if (!context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: RouteSettings(name: focusSessionRouteName(activeSession.id)),
        builder: (_) => FocusSessionPage(
          session: activeSession,
          taskTitle: findTaskTitle(goals, activeSession.taskId) ?? '原任务',
        ),
      ),
    );
    return;
  }
  if (!context.mounted) return;
  final result = await showDialog<Object>(
    context: context,
    builder: (_) => FocusSetupDialog(task: task),
  );
  if (result is FocusSession && context.mounted) {
    var taskTitle = task.title;
    if (result.taskId != task.id) {
      final goals = await repository.getGoals(includeDeleted: true);
      if (!context.mounted) return;
      taskTitle = findTaskTitle(goals, result.taskId) ?? '原任务';
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: RouteSettings(name: focusSessionRouteName(result.id)),
        builder: (_) => FocusSessionPage(session: result, taskTitle: taskTitle),
      ),
    );
  }
  if (result is AppointmentPreparation && context.mounted) {
    var taskTitle = task.title;
    if (result.taskId != task.id) {
      final goals = await repository.getGoals(includeDeleted: true);
      if (!context.mounted) return;
      taskTitle = findTaskTitle(goals, result.taskId) ?? '原任务';
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: RouteSettings(
          name: appointmentPreparationRouteName(result.id),
        ),
        builder: (_) => AppointmentPreparationPage(
          appointment: result,
          taskTitle: taskTitle,
        ),
      ),
    );
  }
}
