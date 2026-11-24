import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_localizations.dart';

/// Service de gestion du popup de notation Play Store aux moments stratégiques.
class AppRatingService {
  static const String _keyNeverShow = 'app_rating_never_show';
  static const String _keyRemindAfter = 'app_rating_remind_after';
  static const String _keyPositiveActions = 'app_rating_positive_actions';
  static const String _playStorePackageId = 'com.parrel.nutrizen';

  static bool _isDialogOpen = false;

  /// Enregistre une action positive et affiche le popup si les conditions sont réunies.
  /// [forceThreshold] permet d'afficher immédiatement (ex: badge débloqué, jeûne réussi)
  /// tout en respectant "Ne plus afficher" et le délai "Plus tard".
  static Future<void> recordPositiveActionAndMaybePrompt(
    BuildContext context, {
    bool forceThreshold = false,
  }) async {
    if (_isDialogOpen || !context.mounted) return;

    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_keyNeverShow) ?? false) return;

    final int remindAfter = prefs.getInt(_keyRemindAfter) ?? 0;
    final int nowMs = DateTime.now().millisecondsSinceEpoch;
    if (remindAfter > nowMs) return;

    final int actions = (prefs.getInt(_keyPositiveActions) ?? 0) + 1;
    await prefs.setInt(_keyPositiveActions, actions);

    // Attendre au moins 5 actions positives pour les actions courantes,
    // ou déclencher dès 2 actions sur un moment fort (badge, objectif, jeûne réussi).
    final int requiredActions = forceThreshold ? 2 : 5;
    if (actions < requiredActions) return;

    if (!context.mounted) return;
    await showRatingDialog(context);
  }

  /// Ouvre la fiche Play Store de NutriZen.
  static Future<void> openPlayStoreListing() async {
    final Uri marketUri = Uri.parse('market://details?id=$_playStorePackageId');
    final Uri webUri = Uri.parse(
      'https://play.google.com/store/apps/details?id=$_playStorePackageId',
    );
    if (await canLaunchUrl(marketUri)) {
      await launchUrl(marketUri, mode: LaunchMode.externalApplication);
    } else {
      await launchUrl(webUri, mode: LaunchMode.externalApplication);
    }
  }

  /// Affiche la boîte de dialogue de notation.
  static Future<void> showRatingDialog(BuildContext context) async {
    if (_isDialogOpen || !context.mounted) return;
    _isDialogOpen = true;

    int selectedStars = 0;

    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: true,
        builder: (ctx) {
          return StatefulBuilder(
            builder: (dialogCtx, setDialogState) {
              final l10n = AppLocalizations.of(dialogCtx);
              final theme = Theme.of(dialogCtx);
              final bool isFiveStars = selectedStars == 5;

              return AlertDialog(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                title: Row(
                  children: [
                    Icon(
                      Icons.star_rounded,
                      color: Colors.amber.shade600,
                      size: 30,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        l10n?.ratingTitle ?? 'Vous aimez NutriZen ?',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      l10n?.ratingBody ??
                          'Votre avis nous aide énormément à améliorer l\'application ! Quelle note nous donneriez-vous ?',
                      style: theme.textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(5, (index) {
                        final int star = index + 1;
                        final bool filled = star <= selectedStars;
                        return IconButton(
                          onPressed: () {
                            setDialogState(() => selectedStars = star);
                          },
                          icon: Icon(
                            filled
                                ? Icons.star_rounded
                                : Icons.star_outline_rounded,
                            color:
                                filled
                                    ? Colors.amber.shade600
                                    : theme.colorScheme.outline,
                            size: 36,
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          constraints: const BoxConstraints(),
                        );
                      }),
                    ),
                    if (selectedStars > 0) ...[
                      const SizedBox(height: 10),
                      Text(
                        isFiveStars
                            ? (l10n?.ratingFiveStarsHint ??
                                'Merci ! Touchez ci-dessous pour noter 5★ sur le Play Store.')
                            : (l10n?.ratingFeedbackHint ??
                                'Merci pour votre retour ! Vos suggestions nous aident à progresser.'),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          color:
                              isFiveStars
                                  ? Colors.green.shade600
                                  : theme.colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ],
                ),
                actionsAlignment: MainAxisAlignment.spaceBetween,
                actions: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextButton(
                        onPressed: () async {
                          final prefs = await SharedPreferences.getInstance();
                          await prefs.setBool(_keyNeverShow, true);
                          if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                        },
                        child: Text(l10n?.ratingNeverShow ?? 'Ne plus afficher'),
                      ),
                      TextButton(
                        onPressed: () async {
                          final prefs = await SharedPreferences.getInstance();
                          await prefs.setInt(
                            _keyRemindAfter,
                            DateTime.now()
                                .add(const Duration(days: 3))
                                .millisecondsSinceEpoch,
                          );
                          if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                        },
                        child: Text(l10n?.commonLater ?? 'Plus tard'),
                      ),
                    ],
                  ),
                  if (selectedStars > 0)
                    ElevatedButton.icon(
                      onPressed: () async {
                        final prefs = await SharedPreferences.getInstance();
                        await prefs.setBool(_keyNeverShow, true);
                        final thankYouText =
                            l10n?.ratingThankYou ?? 'Merci pour votre avis !';
                        if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                        if (isFiveStars) {
                          await openPlayStoreListing();
                        } else if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(thankYouText),
                              backgroundColor: Colors.teal,
                            ),
                          );
                        }
                      },
                      icon: Icon(
                        isFiveStars ? Icons.open_in_new : Icons.check,
                        size: 18,
                      ),
                      label: Text(
                        isFiveStars
                            ? (l10n?.ratingRateFiveStars ??
                                'Noter 5★ (Play Store)')
                            : (l10n?.commonSend ?? 'Envoyer'),
                      ),
                    ),
                ],
              );
            },
          );
        },
      );
    } finally {
      _isDialogOpen = false;
    }
  }
}
