import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_localizations.dart';
import '../theme/app_theme.dart';

// --- CONFIGURATION DE LA VERSION ACTUELLE ---
const int CURRENT_APP_BUILD_NUMBER = 1;
const String CURRENT_APP_VERSION_NAME = "1.0.0";

// URLs des Stores (NutriZen)
const String ANDROID_STORE_URL =
    "https://play.google.com/store/apps/details?id=com.parrel.nutrizen";
const String IOS_STORE_URL =
    "https://apps.apple.com/app/idXXXXXXXXX"; // Remplacer par votre ID App Store réel

String getDefaultStoreUrl() {
  if (!kIsWeb && Platform.isIOS) {
    return IOS_STORE_URL;
  }
  return ANDROID_STORE_URL;
}

class SecurityLockdownState {
  final bool isMaintenance;
  final String message;
  final String storeUrl;
  final String minVersion;

  const SecurityLockdownState({
    required this.isMaintenance,
    required this.message,
    required this.storeUrl,
    required this.minVersion,
  });
}

/// Intercepteur d'urgence côté Cloud Function : verrouille immédiatement l'application
/// si le serveur rejette une requête avec VERSION_OBSOLETE ou SERVEUR_EN_MAINTENANCE.
class GlobalSecurityHandler {
  static final ValueNotifier<SecurityLockdownState?> lockdownNotifier =
      ValueNotifier<SecurityLockdownState?>(null);

  static void triggerLockdown({
    bool isMaintenance = false,
    String? message,
    String? storeUrl,
    String? minVersion,
  }) {
    lockdownNotifier.value = SecurityLockdownState(
      isMaintenance: isMaintenance,
      message: message ?? '',
      storeUrl: storeUrl ?? getDefaultStoreUrl(),
      minVersion: minVersion ?? '',
    );
  }

  static void handleFunctionsError(Object error) {
    if (error is FirebaseFunctionsException) {
      final msg = (error.message ?? '').toUpperCase();
      if (msg.contains('SERVEUR_EN_MAINTENANCE')) {
        triggerLockdown(isMaintenance: true);
      } else if (msg.contains('VERSION_OBSOLETE')) {
        triggerLockdown(isMaintenance: false);
      }
    }
  }
}

/// Enveloppe de sécurité globale (Force Update, Soft Update & Maintenance).
class ForceUpdateGate extends StatefulWidget {
  final Widget child;
  final GlobalKey<NavigatorState> navigatorKey;

  const ForceUpdateGate({
    super.key,
    required this.child,
    required this.navigatorKey,
  });

  @override
  State<ForceUpdateGate> createState() => _ForceUpdateGateState();
}

class _ForceUpdateGateState extends State<ForceUpdateGate> {
  bool _hasShownSoftDialog = false;

  void _showSoftUpdateDialog(
    String message,
    String storeUrl,
    String newVersion,
  ) {
    if (_hasShownSoftDialog) return;
    _hasShownSoftDialog = true;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final navContext = widget.navigatorKey.currentContext;
      if (navContext == null) {
        _hasShownSoftDialog = false;
        return;
      }

      showDialog(
        context: navContext,
        barrierDismissible: true,
        builder: (ctx) {
          final l10n = AppLocalizations.of(ctx);
          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: Row(
              children: [
                const Icon(
                  Icons.system_update_rounded,
                  color: AppTheme.primaryLight,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l10n?.updateAvailableTitle ?? "Mise à jour disponible",
                  ),
                ),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  message.isNotEmpty
                      ? message
                      : (l10n?.updateSoftMessage(newVersion) ??
                          "Une nouvelle version ($newVersion) de NutriZen est disponible avec des nouveautés et corrections !"),
                  style: const TextStyle(fontSize: 14, height: 1.4),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(l10n?.commonLater ?? "Plus tard"),
              ),
              ElevatedButton(
                onPressed: () async {
                  Navigator.pop(ctx);
                  final uri = Uri.parse(storeUrl);
                  if (await canLaunchUrl(uri)) {
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  }
                },
                child: Text(l10n?.updateBtn ?? "Mettre à jour"),
              ),
            ],
          );
        },
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<SecurityLockdownState?>(
      valueListenable: GlobalSecurityHandler.lockdownNotifier,
      builder: (context, lockdown, _) {
        if (lockdown != null) {
          return ForceUpdateScreen(
            message: lockdown.message,
            storeUrl: lockdown.storeUrl,
            isMaintenance: lockdown.isMaintenance,
            minVersion: lockdown.minVersion,
          );
        }

        return StreamBuilder<DocumentSnapshot>(
          stream: FirebaseFirestore.instance
              .collection('config')
              .doc('app_version')
              .snapshots(),
          builder: (context, snapshot) {
            if (!snapshot.hasData || !snapshot.data!.exists) {
              return widget.child;
            }

            final data =
                snapshot.data!.data() as Map<String, dynamic>? ?? {};
            final int minRequiredBuildNumber =
                (data['minRequiredBuildNumber'] as num?)?.toInt() ?? 1;
            final int latestBuildNumber =
                (data['latestBuildNumber'] as num?)?.toInt() ??
                minRequiredBuildNumber;
            final l10n = AppLocalizations.of(context);
            final bool isMaintenance = data['isMaintenance'] == true;
            final String rawUpdateMessage =
                (data['updateMessage'] as String?) ?? '';
            final String hardUpdateMessage =
                rawUpdateMessage.isNotEmpty
                    ? rawUpdateMessage
                    : (isMaintenance
                        ? (l10n?.maintenanceDefaultMessage ??
                            "NutriZen est temporairement en maintenance. Veuillez réessayer dans quelques instants.")
                        : (l10n?.updateHardDefaultMessage ??
                            "Une nouvelle version de NutriZen est disponible ! Vous devez mettre à jour l'application pour continuer."));

            final String defaultStoreUrl = getDefaultStoreUrl();
            final String? platformUrl =
                (!kIsWeb && Platform.isIOS)
                    ? data['storeUrlIos'] as String?
                    : data['storeUrlAndroid'] as String?;
            final String storeUrl =
                (platformUrl != null && platformUrl.isNotEmpty)
                    ? platformUrl
                    : ((data['storeUrl'] as String?)?.isNotEmpty == true
                        ? data['storeUrl'] as String
                        : defaultStoreUrl);

            final String minVersionName =
                (data['minRequiredVersionName'] as String?) ??
                (l10n?.updateLatestVersion ?? "Dernière version");
            final String latestVersionName =
                (data['latestVersionName'] as String?) ?? minVersionName;

            // 1. CAS BLOQUANT : Version obsolète ou maintenance activée
            if (CURRENT_APP_BUILD_NUMBER < minRequiredBuildNumber ||
                isMaintenance) {
              return ForceUpdateScreen(
                message: hardUpdateMessage,
                storeUrl: storeUrl,
                isMaintenance: isMaintenance,
                minVersion: minVersionName,
              );
            }

            // 2. CAS RECOMMANDÉ : Mise à jour disponible mais non obligatoire
            if (CURRENT_APP_BUILD_NUMBER < latestBuildNumber) {
              _showSoftUpdateDialog(
                rawUpdateMessage,
                storeUrl,
                latestVersionName,
              );
            }

            return widget.child;
          },
        );
      },
    );
  }
}

/// Écran de blocage total (Hard Update / Maintenance).
class ForceUpdateScreen extends StatelessWidget {
  final String message;
  final String storeUrl;
  final bool isMaintenance;
  final String minVersion;

  const ForceUpdateScreen({
    super.key,
    required this.message,
    required this.storeUrl,
    required this.isMaintenance,
    required this.minVersion,
  });

  Future<void> _openStore() async {
    final uri = Uri.parse(storeUrl);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accentColor = isMaintenance ? Colors.orange : AppTheme.primaryLight;
    final effectiveMessage =
        message.isNotEmpty
            ? message
            : (isMaintenance
                ? (l10n?.maintenanceDefaultMessage ??
                    "NutriZen est temporairement en maintenance. Veuillez réessayer dans quelques instants.")
                : (l10n?.versionObsoleteMessage ??
                    "Cette version de NutriZen n'est plus supportée. Veuillez installer la dernière version pour continuer."));
    final effectiveMinVersion =
        minVersion.isNotEmpty
            ? minVersion
            : (l10n?.updateLatestVersion ?? "Dernière version");

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor:
            isDark ? AppTheme.darkBackground : AppTheme.lightBackground,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    isMaintenance
                        ? Icons.construction_rounded
                        : Icons.system_update_rounded,
                    size: 72,
                    color: accentColor,
                  ),
                ),
                const SizedBox(height: 28),
                Text(
                  isMaintenance
                      ? (l10n?.maintenanceTitle ?? "Maintenance en cours")
                      : (l10n?.updateRequiredTitle ?? "Mise à jour requise"),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  effectiveMessage,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    height: 1.4,
                    color: isDark ? Colors.white70 : Colors.black87,
                  ),
                ),
                const SizedBox(height: 10),
                if (!isMaintenance)
                  Chip(
                    label: Text(
                      l10n?.updateMinVersionRequired(effectiveMinVersion) ??
                          "Version minimale requise : $effectiveMinVersion",
                    ),
                    backgroundColor:
                        AppTheme.primaryLight.withValues(alpha: 0.1),
                  ),
                const SizedBox(height: 36),
                if (!isMaintenance)
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton.icon(
                      onPressed: _openStore,
                      icon: const Icon(
                        Icons.download_rounded,
                        color: Colors.white,
                      ),
                      label: Text(
                        l10n?.updateNowBtn ?? "Mettre à jour maintenant",
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primaryLight,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: 4,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
