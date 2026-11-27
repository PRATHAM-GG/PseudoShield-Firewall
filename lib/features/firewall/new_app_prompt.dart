import 'package:flutter/material.dart';

import 'package:pseudoshield/features/firewall/app_rule_screen.dart';
import 'package:pseudoshield/core/theme/tokens.dart';

/// In-app prompt shown when a newly installed package is default-denied.
///
/// Renders "[package] installed — BLOCKED until you allow." with a [REVIEW]
/// button that navigates to that app's rule screen ([AppRuleScreen]) and a
/// [CANCEL] button that dismisses the prompt.
///
/// The prompt is callback-driven so it can be shown either standalone (the
/// defaults navigate/dismiss) or inside a dialog via [showDialog], where
/// [AppShell] supplies callbacks that pop the dialog before navigating.
class NewAppPromptScreen extends StatelessWidget {
  const NewAppPromptScreen({
    super.key,
    required this.packageName,
    this.onReview,
    this.onCancel,
  });

  /// The package that was just installed and default-denied.
  final String packageName;

  /// Invoked when the user taps [REVIEW]. Defaults to pushing
  /// [AppRuleScreen] for [packageName].
  final VoidCallback? onReview;

  /// Invoked when the user taps [CANCEL]. Defaults to
  /// [Navigator.maybePop] (dismisses an enclosing dialog).
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final review = onReview ?? () {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => AppRuleScreen(package: packageName, name: packageName),
        ),
      );
    };
    final cancel = onCancel ?? () => Navigator.of(context).maybePop();

    return Card(
      color: PsColors.surface,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$packageName installed',
              style: PsType.headlineMd.copyWith(color: PsColors.onSurface),
            ),
            const SizedBox(height: 8),
            Text(
              '$packageName installed — BLOCKED until you allow.',
              style: PsType.bodyMd.copyWith(color: PsColors.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: TextButton(
                      onPressed: cancel,
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: StadiumBorder(
                          side: BorderSide(color: PsColors.border, width: 1),
                        ),
                      ),
                      child: const Text('CANCEL'),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: FilledButton(
                      onPressed: review,
                      style: FilledButton.styleFrom(
                        backgroundColor: PsColors.primary,
                        foregroundColor: const Color(0xFF1A1A1C),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: const StadiumBorder(),
                      ),
                      child: const Text('REVIEW'),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
