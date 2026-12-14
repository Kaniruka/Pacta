import 'package:flutter/material.dart';

import '../theme/pacta_spacing.dart';
import '../ui/pacta_modal_sheet.dart';

Widget cloudSyncSheetSurface(
  BuildContext context,
  AlertDialog dialog, {
  bool showCloseButton = true,
  VoidCallback? onClose,
}) {
  final actions = dialog.actions ?? const <Widget>[];
  return PactaModalSheet(
    titleWidget: dialog.title,
    showCloseButton: showCloseButton,
    onClose: onClose,
    scrollable: dialog.content is! ScrollView,
    contentPadding: const EdgeInsets.fromLTRB(
      PactaSpacing.modalSheetHorizontalPadding,
      0,
      PactaSpacing.modalSheetHorizontalPadding,
      PactaSpacing.md,
    ),
    footerPadding: const EdgeInsets.fromLTRB(
      PactaSpacing.modalSheetHorizontalPadding,
      PactaSpacing.xs,
      PactaSpacing.modalSheetHorizontalPadding,
      PactaSpacing.xl,
    ),
    footer: actions.isEmpty
        ? null
        : Wrap(
            alignment: WrapAlignment.end,
            spacing: PactaSpacing.sm,
            runSpacing: PactaSpacing.sm,
            children: actions,
          ),
    child: dialog.content ?? const SizedBox.shrink(),
  );
}
