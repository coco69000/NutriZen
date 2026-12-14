import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../l10n/app_localizations.dart';

/// Service de partage de l'application et de collecte de retours utilisateurs.
class AppShareService {
  static const String playStoreUrl =
      'https://play.google.com/store/apps/details?id=com.parrel.nutrizen';

  /// Ouvre la feuille de partage native pour recommander NutriZen.
  static Future<void> shareApp(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final String message = l10n.shareAppMessage(playStoreUrl);
    final String subject = l10n.shareAppSubject;

    await SharePlus.instance.share(
      ShareParams(text: message, subject: subject),
    );
  }

  /// Affiche une boîte de dialogue dédiée pour envoyer une suggestion ou un retour.
  static Future<void> showFeedbackDialog(
    BuildContext context, {
    String? userId,
  }) async {
    final l10n = AppLocalizations.of(context)!;
    final TextEditingController controller = TextEditingController();
    String selectedCategory = 'suggestion';
    String? errorText;
    bool isSending = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogCtx, setDialogState) {
            final theme = Theme.of(dialogCtx);
            final categories = <String, String>{
              'suggestion': l10n.feedbackCategorySuggestion,
              'bug': l10n.feedbackCategoryBug,
              'question': l10n.feedbackCategoryQuestion,
              'other': l10n.feedbackCategoryOther,
            };

            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: Row(
                children: [
                  Icon(
                    Icons.feedback_outlined,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      l10n.feedbackDialogTitle,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.feedbackDialogSubtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children:
                          categories.entries.map((entry) {
                            final selected = selectedCategory == entry.key;
                            return ChoiceChip(
                              label: Text(entry.value),
                              selected: selected,
                              onSelected:
                                  isSending
                                      ? null
                                      : (_) => setDialogState(
                                        () => selectedCategory = entry.key,
                                      ),
                            );
                          }).toList(),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: controller,
                      maxLines: 4,
                      minLines: 3,
                      enabled: !isSending,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        hintText: l10n.feedbackMessageHint,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        errorText: errorText,
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSending ? null : () => Navigator.pop(dialogCtx),
                  child: Text(l10n.cancel),
                ),
                ElevatedButton.icon(
                  onPressed:
                      isSending
                          ? null
                          : () async {
                            final msg = controller.text.trim();
                            if (msg.isEmpty) {
                              setDialogState(
                                () => errorText = l10n.feedbackEmptyError,
                              );
                              return;
                            }
                            setDialogState(() {
                              isSending = true;
                              errorText = null;
                            });
                            try {
                              if (userId != null && userId.isNotEmpty) {
                                await FirebaseFirestore.instance
                                    .collection('users')
                                    .doc(userId)
                                    .collection('feedback')
                                    .add({
                                      'userId': userId,
                                      'category': selectedCategory,
                                      'message': msg,
                                      'platform':
                                          kIsWeb
                                              ? 'web'
                                              : Platform.operatingSystem,
                                      'locale':
                                          Localizations.localeOf(
                                            dialogCtx,
                                          ).languageCode,
                                      'createdAt': FieldValue.serverTimestamp(),
                                    });
                              } else {
                                await FirebaseFirestore.instance
                                    .collection('app_feedback')
                                    .add({
                                      'userId': userId,
                                      'category': selectedCategory,
                                      'message': msg,
                                      'platform':
                                          kIsWeb
                                              ? 'web'
                                              : Platform.operatingSystem,
                                      'locale':
                                          Localizations.localeOf(
                                            dialogCtx,
                                          ).languageCode,
                                      'createdAt': FieldValue.serverTimestamp(),
                                    });
                              }
                              if (dialogCtx.mounted) {
                                Navigator.pop(dialogCtx);
                              }
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(l10n.feedbackSentSuccess),
                                    backgroundColor: Colors.teal,
                                  ),
                                );
                              }
                            } catch (e) {
                              debugPrint('Feedback submit error: $e');
                              setDialogState(() => isSending = false);
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(l10n.feedbackSentError),
                                    backgroundColor: Colors.redAccent,
                                  ),
                                );
                              }
                            }
                          },
                  icon:
                      isSending
                          ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                          : const Icon(Icons.send_rounded, size: 18),
                  label: Text(l10n.commonSend),
                ),
              ],
            );
          },
        );
      },
    );
    controller.dispose();
  }
}
