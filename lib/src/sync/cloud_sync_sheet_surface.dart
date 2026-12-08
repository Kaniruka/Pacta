import 'package:flutter/material.dart';

Widget cloudSyncSheetSurface(BuildContext context, AlertDialog dialog) {
  return Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .85,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DefaultTextStyle(
              style: Theme.of(context).textTheme.titleLarge!,
              child: dialog.title!,
            ),
            const SizedBox(height: 16),
            Flexible(child: dialog.content ?? const SizedBox.shrink()),
            const SizedBox(height: 16),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 8,
              children: dialog.actions ?? const <Widget>[],
            ),
          ],
        ),
      ),
    ),
  );
}
