// Adapted from Lichess Mobile 08d3fda1828bc35ac4c0544214505d30ae16b3bb.
// GPL-3.0; source and adaptations: ../UPSTREAM.md.
//
// widgets/yes_no_dialog.dart, with a Material AlertDialog in place of
// PlatformAlertDialog (Android only), scrollable for large text.
import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';

class YesNoDialog extends StatelessWidget {
  const YesNoDialog({super.key, this.title, this.content, required this.onYes, required this.onNo});

  final Widget? title;
  final Widget? content;
  final VoidCallback onYes;
  final VoidCallback onNo;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'));
    return AlertDialog(
      scrollable: true,
      title: title,
      content: content,
      actions: [
        TextButton(onPressed: onNo, child: Text(l10n.no)),
        TextButton(onPressed: onYes, child: Text(l10n.yes)),
      ],
    );
  }
}
