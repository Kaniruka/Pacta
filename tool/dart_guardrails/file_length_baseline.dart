/// Ratcheting line-count ceiling for handwritten production Dart files (`lib/`).
///
/// New files under `lib/` must stay within [defaultMaxProductionFileLines].
/// Existing oversized files are tracked in [productionFileLengthBaseline] with
/// their current line ceilings; as refactors shrink or split a file, lower its
/// entry (or remove it once at or below 600 lines). Stale entries fail the check
/// so the baseline only ratchets downward.
const int defaultMaxProductionFileLines = 600;

const Map<String, int> productionFileLengthBaseline = <String, int>{
  'lib/src/national_focus/national_focus_group_widgets.dart': 797,
  'lib/src/national_focus/national_focus_repository.dart': 747,
  'lib/src/national_focus/national_focus_strengthening_page.dart': 727,
  'lib/src/notifications/focus_notification_service.dart': 876,
  'lib/src/notifications/focus_notification_settings_page.dart': 872,
  'lib/src/personal_memory/personal_memory_history_page.dart': 802,
  'lib/src/personal_memory/personal_memory_repository.dart': 750,
  'lib/src/plan/goal_task_cards.dart': 977,
  'lib/src/plan/plan_page.dart': 942,
  'lib/src/profile/profile_edit_page.dart': 820,
  'lib/src/profile/profile_repository.dart': 631,
  'lib/src/tasks/task_database.dart': 853,
  'lib/src/ui/pacta_hold_action_reorder.dart': 608,
};
