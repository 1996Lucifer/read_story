import 'package:flutter/material.dart';

import '../design_system.dart';
import '../l10n/app_localizations.dart';

/// Shows a dialog when new stories and game words have been synced from Remote Config.
class NewContentSyncPopup {
  static Future<void> show(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    if (l10n == null) return;

    final title = l10n.newContentSynced;
    final message = l10n.newContentSyncedMessage;

    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierColor: Colors.black.withValues(alpha: 0.5),
      builder: (context) => AlertDialog(
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(20))),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppDesign.primaryGreen.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.cloud_done_rounded,
                color: AppDesign.primaryGreen,
                size: 28,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(title)),
          ],
        ),
        content: Text(message, style: AppDesign.bodyMedium),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            style: FilledButton.styleFrom(
              backgroundColor: AppDesign.primaryGreen,
              foregroundColor: Colors.white,
            ),
            child: Text(l10n.ok),
          ),
        ],
      ),
    );
  }
}
