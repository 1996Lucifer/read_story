import 'package:flutter/material.dart';

import '../design_system.dart';
import '../l10n/app_localizations.dart';
import '../services/app_version_service.dart';

/// Shows a rich dialog for app version: force update (single "Update" button) or
/// optional update ("Update" and "Later"). Displays current and new version numbers.
class AppVersionPopup {
  /// [onDismiss] is called when the dialog is closed (after "Later" or after "Update" when store is opened).
  static Future<void> show(
    BuildContext context, {
    required AppVersionInfo info,
    VoidCallback? onDismiss,
  }) async {
    final l10n = AppLocalizations.of(context);
    if (l10n == null) return;

    final isForce = info.forceUpdate;
    final accentColor = isForce ? AppDesign.accentOrange : AppDesign.primaryPurple;
    final title = isForce ? l10n.updateRequired : l10n.updateAvailable;
    final message =
        isForce ? l10n.updateRequiredMessage : l10n.updateAvailableMessage;

    await showDialog<void>(
      context: context,
      barrierDismissible: !isForce,
      barrierColor: Colors.black.withValues(alpha: 0.6),
      builder: (context) => PopScope(
        canPop: !isForce,
        child: Dialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          insetPadding: const EdgeInsets.symmetric(horizontal: 24),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 400),
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
            color: Colors.white,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Icon in gradient circle
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        accentColor,
                        accentColor.withValues(alpha: 0.8),
                      ],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: accentColor.withValues(alpha: 0.35),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Icon(
                    isForce ? Icons.warning_rounded : Icons.system_update_rounded,
                    color: Colors.white,
                    size: 36,
                  ),
                ),
                const SizedBox(height: 20),

                // Title — black/dark on white
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: AppDesign.textPrimary,
                  ),
                ),
                const SizedBox(height: 20),

                // Version comparison: Current → New (light container, dark text)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                  decoration: BoxDecoration(
                    color: AppDesign.bgGray,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppDesign.border),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Expanded(
                        child: _VersionBadge(
                          label: l10n.updateVersionCurrent,
                          version: info.currentVersion,
                          isHighlight: false,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Icon(
                          Icons.arrow_forward_rounded,
                          color: accentColor,
                          size: 22,
                        ),
                      ),
                      Expanded(
                        child: _VersionBadge(
                          label: l10n.updateVersionNew,
                          version: info.latestVersion,
                          isHighlight: true,
                          accentColor: accentColor,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // Message — dark on white
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 15,
                    color: AppDesign.textPrimary,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 24),

                // Actions
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (!isForce)
                      TextButton(
                        onPressed: () {
                          Navigator.of(context).pop();
                          onDismiss?.call();
                        },
                        style: TextButton.styleFrom(
                          foregroundColor: AppDesign.primaryPurple,
                        ),
                        child: Text(l10n.later),
                      ),
                    if (!isForce) const SizedBox(width: 12),
                    FilledButton.icon(
                      onPressed: () async {
                        Navigator.of(context).pop();
                        await AppVersionService.openStore(info.storeUrl);
                        onDismiss?.call();
                      },
                      icon: const Icon(Icons.download_rounded, size: 20),
                      label: Text(l10n.update),
                      style: FilledButton.styleFrom(
                        backgroundColor: accentColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _VersionBadge extends StatelessWidget {
  final String label;
  final String version;
  final bool isHighlight;
  final Color? accentColor;

  const _VersionBadge({
    required this.label,
    required this.version,
    required this.isHighlight,
    this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final color = isHighlight && accentColor != null
        ? accentColor!
        : AppDesign.primaryPurple;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: isHighlight
            ? color.withValues(alpha: 0.1)
            : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isHighlight ? color.withValues(alpha: 0.5) : AppDesign.border,
          width: isHighlight ? 1.5 : 1,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: isHighlight ? color : AppDesign.textSecondary,
              letterSpacing: 0.2,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            version,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppDesign.textPrimary,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }
}
