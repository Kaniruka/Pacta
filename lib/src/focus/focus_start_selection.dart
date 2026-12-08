import 'focus_models.dart';

/// 选择任务页回传给专注链的结果：开始的对象 + 它的任务标题。
///
/// 标题为 null 表示对象来自「恢复已有流程」，此时由专注链按 taskId 回查。
sealed class FocusStartSelection {
  const FocusStartSelection({this.taskTitle});

  final String? taskTitle;

  static FocusStartSelection? fromObject(Object? value, {String? taskTitle}) =>
      switch (value) {
        FocusSession session => FocusSessionStartSelection(
          session,
          taskTitle: taskTitle,
        ),
        AppointmentPreparation appointment => FocusAppointmentStartSelection(
          appointment,
          taskTitle: taskTitle,
        ),
        _ => null,
      };
}

final class FocusSessionStartSelection extends FocusStartSelection {
  const FocusSessionStartSelection(this.session, {super.taskTitle});

  final FocusSession session;
}

final class FocusAppointmentStartSelection extends FocusStartSelection {
  const FocusAppointmentStartSelection(this.appointment, {super.taskTitle});

  final AppointmentPreparation appointment;
}
