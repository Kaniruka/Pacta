/// Ratcheting line-count ceiling for handwritten production Dart files (`lib/`).
///
/// New files under `lib/` must stay within [defaultMaxProductionFileLines].
/// Existing oversized files are tracked in [productionFileLengthBaseline] with
/// their current line ceilings; as refactors shrink or split a file, lower its
/// entry (or remove it once at or below 600 lines). Stale entries fail the check
/// so the baseline only ratchets downward.
const int defaultMaxProductionFileLines = 600;

const Map<String, int> productionFileLengthBaseline = <String, int>{
  'lib/src/board/board_page.dart': 681,
  'lib/src/board/focus_national_calendar_card.dart': 1949,
  'lib/src/calendar/calendar_repository.dart': 1133,
  'lib/src/focus/chain_signals_card.dart': 809,
  'lib/src/focus/focus_chain_page.dart': 2724,
  'lib/src/focus/focus_repository.dart': 3655,
  'lib/src/focus/focus_session_pages.dart': 1165,
  'lib/src/national_focus/national_focus_ai_analysis_page.dart': 1868,
  'lib/src/national_focus/national_focus_failure_pages.dart': 1469,
  'lib/src/national_focus/national_focus_group_dialogs.dart': 1226,
  'lib/src/national_focus/national_focus_group_widgets.dart': 797,
  'lib/src/national_focus/national_focus_icons.dart': 1372,
  'lib/src/national_focus/national_focus_library_page.dart': 1495,
  'lib/src/national_focus/national_focus_repository.dart': 4092,
  'lib/src/national_focus/national_focus_shared_widgets.dart': 1132,
  'lib/src/national_focus/national_focus_strengthening_page.dart': 727,
  'lib/src/national_focus/national_focus_tree_page.dart': 3155,
  'lib/src/notifications/focus_notification_service.dart': 2554,
  'lib/src/notifications/focus_notification_settings_page.dart': 872,
  'lib/src/personal_memory/personal_memory_history_page.dart': 802,
  'lib/src/personal_memory/personal_memory_page.dart': 1514,
  'lib/src/personal_memory/personal_memory_repository.dart': 750,
  'lib/src/plan/goal_task_cards.dart': 977,
  'lib/src/plan/plan_calendar_view.dart': 1412,
  'lib/src/plan/plan_page.dart': 942,
  'lib/src/plan/schedule_editor_dialogs.dart': 1323,
  'lib/src/profile/profile_edit_page.dart': 820,
  'lib/src/profile/profile_repository.dart': 631,
  'lib/src/schedules/schedule_repository.dart': 1802,
  'lib/src/sync/cloud_snapshot_repository.dart': 2427,
  'lib/src/sync/cloud_sync_card.dart': 1691,
  'lib/src/tasks/task_database.dart': 1621,
  'lib/src/tasks/task_repository.dart': 1094,
  'lib/src/ui/pacta_hold_action_reorder.dart': 608,
};
