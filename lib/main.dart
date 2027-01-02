//main.dart
import 'dart:io';

import 'package:flutter/material.dart';
import 'l10n/app_localizations.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:url_launcher/url_launcher.dart';
import 'screens/menu_planning_tab.dart';

import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'dart:async';
import 'dart:math';
import 'package:image_picker/image_picker.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screens/activities/exercise_library_screen.dart';
import 'services/app_version_guard.dart';
import 'services/ai_service.dart';
import 'services/service_locator.dart';
import 'services/notification_service.dart';
import 'services/habit_service.dart';
import 'services/long_term_memory_service.dart';
import 'onboarding_flow_screen.dart';
import 'models/badge_model.dart';
import 'services/badge_service.dart';
import 'screens/badges_screen.dart';
import 'services/social_service.dart';
import 'screens/social_tab.dart';
import 'models/ranking_models.dart';
import 'services/ranking_service.dart';

// Firebase imports
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'firebase_options.dart';
import 'utils/helpers.dart' hide isSameDay;
export 'utils/helpers.dart';

import 'models/food_entry.dart';
import 'models/meal_type.dart';
import 'models/meal_plan_entry.dart';
import 'models/user_profile.dart';
import 'services/app_rating_service.dart';
import 'services/app_share_service.dart';
import 'services/usage_tracker_service.dart';
import 'theme/app_theme.dart';
import 'ui/modern_components.dart';
import 'widgets/app_walkthrough.dart';

export 'models/food_entry.dart';
export 'models/meal_type.dart';
export 'models/meal_plan_entry.dart';
export 'models/user_profile.dart';
export 'services/usage_tracker_service.dart';

// Notifier global pour le mode de thème (Clair / Sombre / Système)
final ValueNotifier<ThemeMode> appThemeNotifier = ValueNotifier(
  ThemeMode.system,
);
final ValueNotifier<FastingSession?> activeFastingNotifier = ValueNotifier(
  null,
);
final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

// Future d'initialisation RevenueCat (non bloquante au démarrage)
Future<void>? _revenueCatInitFuture;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // 1. Activation de Play Integrity / App Attest via Firebase App Check
  try {
    await FirebaseAppCheck.instance.activate(
      providerAndroid:
          kReleaseMode
              ? const AndroidPlayIntegrityProvider()
              : const AndroidDebugProvider(),
      providerApple:
          kReleaseMode
              ? const AppleAppAttestWithDeviceCheckFallbackProvider()
              : const AppleDebugProvider(),
    );
  } catch (e) {
    debugPrint("Erreur FirebaseAppCheck: $e");
  }

  // 2. Initialisation de RevenueCat en parallèle (ne bloque pas l'affichage)
  if (!kIsWeb) {
    _revenueCatInitFuture = _initRevenueCat();
  }

  final prefsFuture = SharedPreferences.getInstance();
  final deviceLocaleTag = PlatformDispatcher.instance.locale.toString();
  final dateFmtFuture = initializeDateFormatting(
    deviceLocaleTag,
    null,
  ).catchError((_) => initializeDateFormatting('en_US', null));
  final prefs = await prefsFuture;
  await dateFmtFuture;
  // Charger les autres locales en arrière-plan sans bloquer le démarrage
  unawaited(initializeDateFormatting(null, null));
  bool onboardingCompleted = prefs.getBool('onboardingCompleted') ?? false;
  if (!onboardingCompleted && FirebaseAuth.instance.currentUser != null) {
    onboardingCompleted = true;
    await prefs.setBool('onboardingCompleted', true);
  }

  // Charger le thème depuis les préférences
  final String? savedTheme = prefs.getString('app_theme_mode');
  if (savedTheme == 'light') {
    appThemeNotifier.value = ThemeMode.light;
  } else if (savedTheme == 'dark') {
    appThemeNotifier.value = ThemeMode.dark;
  } else {
    appThemeNotifier.value = ThemeMode.system;
  }

  // Initialiser le notifier de jeûne actif pour le Dashboard dès le démarrage
  final bool isFastingActive = prefs.getBool('isFastingActive') ?? false;
  if (isFastingActive) {
    final startMs = prefs.getInt('fastStartTime');
    final targetSec = prefs.getInt('targetDurationForActiveFast');
    final activePlanId = prefs.getString('activePlanId');
    if (startMs != null && targetSec != null) {
      final startTime = DateTime.fromMillisecondsSinceEpoch(startMs);
      final targetDuration = Duration(seconds: targetSec);
      activeFastingNotifier.value = FastingSession(
        startTime: startTime,
        endTime: startTime.add(targetDuration),
        duration: targetDuration,
        targetDuration: targetDuration,
        notes: 'Plan: ${activePlanId ?? "Ad-hoc"}',
      );
    }
  }

  runApp(NutritionApp(onboardingCompleted: onboardingCompleted));

  // Initialiser les notifications après le lancement de l'UI (sans bloquer l'écran)
  SL.initAll().catchError((e) {
    debugPrint("Erreur init services: $e");
  });
}

Future<void> _initRevenueCat() async {
  if (kIsWeb) return;
  try {
    await Purchases.setLogLevel(kReleaseMode ? LogLevel.warn : LogLevel.debug);

    PurchasesConfiguration? configuration;
    if (Platform.isAndroid) {
      configuration = PurchasesConfiguration(
        "goog_HVIfiZfbRqOIwijjumdYlaQVkPy",
      );
    } else if (Platform.isIOS) {
      const iosKey = String.fromEnvironment(
        'REVENUECAT_IOS_KEY',
        defaultValue: 'appl_WxvuoZGOIYRsnzxNiMAKxHeDkVd',
      );
      if (iosKey.startsWith("appl_") && iosKey.length > 10) {
        configuration = PurchasesConfiguration(iosKey);
      } else {
        debugPrint("RevenueCat iOS: clé d'API en attente de configuration.");
        return;
      }
    } else {
      return;
    }

    await Purchases.configure(configuration);
  } catch (e) {
    debugPrint("Erreur initialisation RevenueCat: $e");
  }
}

class NutritionApp extends StatelessWidget {
  final bool onboardingCompleted;

  const NutritionApp({super.key, required this.onboardingCompleted});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: appThemeNotifier,
      builder: (context, currentMode, _) {
        return MaterialApp(
          navigatorKey: appNavigatorKey,
          onGenerateTitle:
              (context) => AppLocalizations.of(context)?.appTitle ?? 'NutriZen',
          debugShowCheckedModeBanner: false,
          builder: (context, child) {
            return _KeyboardDismissWrapper(
              child: ForceUpdateGate(
                navigatorKey: appNavigatorKey,
                child: child ?? const SizedBox.shrink(),
              ),
            );
          },
          themeMode: currentMode,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          localeResolutionCallback: (locale, supportedLocales) {
            if (locale != null) {
              for (final supported in supportedLocales) {
                if (supported.languageCode == locale.languageCode) {
                  return supported;
                }
              }
            }
            return const Locale('en');
          },

          // --- THÈME CLAIR & SOMBRE MODERNISÉS ---
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),

          home:
              onboardingCompleted
                  ? const AuthWrapper()
                  : const OnboardingFlowScreen(),
        );
      },
    );
  }
}

class _KeyboardDismissWrapper extends StatelessWidget {
  final Widget child;

  const _KeyboardDismissWrapper({required this.child});

  static String _doneLabelFor(BuildContext context) {
    final code = Localizations.maybeLocaleOf(context)?.languageCode ?? 'fr';
    const labels = <String, String>{
      'fr': 'Terminer',
      'en': 'Done',
      'es': 'Listo',
      'de': 'Fertig',
      'it': 'Fine',
      'pt': 'Concluído',
      'nl': 'Gereed',
      'pl': 'Gotowe',
      'ro': 'Gata',
      'cs': 'Hotovo',
      'da': 'Færdig',
      'el': 'Τέλος',
      'fi': 'Valmis',
      'no': 'Ferdig',
      'sv': 'Klar',
      'ja': '完了',
      'ko': '완료',
    };
    return labels[code] ?? 'Done';
  }

  @override
  Widget build(BuildContext context) {
    final double bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final bool showIosBar =
        !kIsWeb &&
        defaultTargetPlatform == TargetPlatform.iOS &&
        bottomInset > 0;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () {
        final focus = FocusManager.instance.primaryFocus;
        if (focus != null && focus.hasPrimaryFocus) {
          focus.unfocus();
        }
      },
      child: Stack(
        children: [
          child,
          if (showIosBar)
            Positioned(
              left: 0,
              right: 0,
              bottom: bottomInset,
              child: Material(
                elevation: 2,
                color:
                    isDark
                        ? const Color(0xFF2C2C2E)
                        : const Color(0xFFF2F2F7),
                child: Container(
                  height: 44,
                  decoration: BoxDecoration(
                    border: Border(
                      top: BorderSide(
                        color:
                            isDark
                                ? Colors.white.withValues(alpha: 0.12)
                                : Colors.black.withValues(alpha: 0.12),
                        width: 0.5,
                      ),
                    ),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton.icon(
                        onPressed: () {
                          FocusManager.instance.primaryFocus?.unfocus();
                        },
                        icon: const Icon(
                          Icons.keyboard_hide_rounded,
                          size: 18,
                        ),
                        label: Text(
                          _doneLabelFor(context),
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                          ),
                        ),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  Stream<User?> get user => _auth.authStateChanges();

  Future<UserCredential?> signInWithEmailAndPassword(
    String email,
    String password,
  ) async {
    try {
      UserCredential userCredential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      await SL.notificationService.updateDeviceToken();
      return userCredential;
    } on FirebaseAuthException catch (e) {
      debugPrint('Sign-in error: ${e.message}');
      rethrow;
    }
  }

  Future<UserCredential?> registerWithEmailAndPassword(
    String email,
    String password,
  ) async {
    try {
      UserCredential userCredential = await _auth
          .createUserWithEmailAndPassword(email: email, password: password);

      final subService = SubscriptionService(userId: userCredential.user!.uid);
      await subService.syncUser();
      await SL.notificationService.updateDeviceToken();

      return userCredential;
    } on FirebaseAuthException catch (e) {
      debugPrint('Registration error: ${e.message}');
      rethrow;
    }
  }

  static bool _googleInitialized = false;
  static final ValueNotifier<bool> isVerifyingAuth = ValueNotifier<bool>(false);
  // Web client ID (OAuth type 3) du projet Firebase, requis par Google Sign-In.
  static const String googleServerClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
    defaultValue:
        '135868371432-3ba4bhnc8bnvkhoao6itbujvn42s69st.apps.googleusercontent.com',
  );

  /// Connexion / inscription Google. Retourne null si l'utilisateur annule.
  /// Si [allowCreate] est false (écran de connexion), refuse les comptes inexistants sans créer de compte.
  Future<UserCredential?> signInWithGoogle({bool allowCreate = true}) async {
    if (!allowCreate) isVerifyingAuth.value = true;
    try {
      final UserCredential cred;
      if (kIsWeb) {
        cred = await _auth.signInWithPopup(GoogleAuthProvider());
      } else {
        if (!_googleInitialized) {
          await GoogleSignIn.instance.initialize(
            serverClientId:
                googleServerClientId.isEmpty ? null : googleServerClientId,
          );
          _googleInitialized = true;
        }
        final account = await GoogleSignIn.instance.authenticate();
        final idToken = account.authentication.idToken;
        final credential = GoogleAuthProvider.credential(idToken: idToken);
        cred = await _auth.signInWithCredential(credential);
      }

      final uid = cred.user?.uid;
      final isNew = cred.additionalUserInfo?.isNewUser == true;

      if (!allowCreate) {
        bool hasProfile = false;
        if (!isNew && uid != null) {
          try {
            final profileDoc =
                await FirebaseFirestore.instance
                    .collection('users')
                    .doc(uid)
                    .collection('profile')
                    .doc('userProfile')
                    .get();
            hasProfile = profileDoc.exists;
          } catch (_) {
            hasProfile = false;
          }
        }
        if (isNew || !hasProfile) {
          if (isNew) {
            try {
              await cred.user?.delete();
            } catch (_) {}
          }
          try {
            if (!kIsWeb && _googleInitialized) {
              await GoogleSignIn.instance.signOut();
            }
          } catch (_) {}
          await _auth.signOut();
          throw FirebaseAuthException(
            code: 'account-not-found',
            message:
                "Ce compte n'existe pas encore. Veuillez créer un compte en passant par le questionnaire.",
          );
        }
      }

      if (uid != null) {
        await SubscriptionService(userId: uid).syncUser();
      }
      await SL.notificationService.updateDeviceToken();
      return cred;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      debugPrint('Google sign-in error: $e');
      rethrow;
    } finally {
      if (!allowCreate) isVerifyingAuth.value = false;
    }
  }

  Future<void> signOut() async {
    try {
      if (!kIsWeb && _googleInitialized) await GoogleSignIn.instance.signOut();
    } catch (_) {}
    await SL.notificationService.deleteDeviceToken();
    try {
      if (!kIsWeb) {
        if (_revenueCatInitFuture != null) await _revenueCatInitFuture;
        await Purchases.logOut();
      }
    } catch (_) {}
    activeFastingNotifier.value = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      final keysToRemove = prefs.getKeys().where(
        (k) =>
            k == 'isFastingActive' ||
            k == 'fastStartTime' ||
            k == 'targetDurationForActiveFast' ||
            k == 'activePlanId' ||
            k == 'global_ai_date' ||
            k == 'global_ai_result' ||
            k == 'lastLoginDate' ||
            k == 'loginStreak' ||
            k.startsWith('daily_challenge_') ||
            k.startsWith('fasting_'),
      );
      for (final key in keysToRemove) {
        await prefs.remove(key);
      }
      await HabitService.clearAll();
      await LongTermMemoryService.clearAll();
    } catch (e) {
      debugPrint('Erreur nettoyage cache local au signOut: $e');
    }
    await _auth.signOut();
  }
}

class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final String? userId;

  FirestoreService({required this.userId});

  // Base collection reference for the current user
  CollectionReference<T> _userCollection<T>(
    String collectionName,
    T Function(Map<String, dynamic>, String) fromFirestore,
    Map<String, dynamic> Function(T) toFirestore,
  ) {
    if (userId == null) {
      throw Exception("User is not authenticated. Cannot access Firestore.");
    }
    return _db
        .collection('users')
        .doc(userId)
        .collection(collectionName)
        .withConverter<T>(
          fromFirestore:
              (snapshot, _) => fromFirestore(snapshot.data()!, snapshot.id),
          toFirestore: (model, _) => toFirestore(model),
        );
  }

  // Generic methods for CRUD operations
  Future<List<T>> getCollection<T>(
    String collectionName,
    T Function(Map<String, dynamic>, String) fromFirestore,
    Map<String, dynamic> Function(T) toFirestore,
  ) async {
    if (userId == null) return [];
    try {
      final snapshot =
          await _db
              .collection('users')
              .doc(userId)
              .collection(collectionName)
              .get();
      final results = <T>[];
      for (final doc in snapshot.docs) {
        try {
          results.add(fromFirestore(doc.data(), doc.id));
        } catch (e) {
          debugPrint("Document ignoré dans $collectionName (${doc.id}): $e");
        }
      }
      return results;
    } catch (e) {
      debugPrint("Error fetching $collectionName: $e");
      return [];
    }
  }

  Future<List<T>> getCollectionForMonth<T>(
    String collectionName,
    DateTime focusMonth,
    T Function(Map<String, dynamic>, String) fromFirestore,
    Map<String, dynamic> Function(T) toFirestore, {
    String dateFieldName = 'timestamp',
  }) async {
    if (userId == null) return [];
    try {
      final startOfMonth =
          (collectionName == 'activities' || collectionName == 'foodEntries')
              ? DateTime(
                focusMonth.year,
                focusMonth.month,
                1,
              ).subtract(const Duration(days: 7))
              : DateTime(focusMonth.year, focusMonth.month, 1);
      final endOfMonth = DateTime(
        focusMonth.year,
        focusMonth.month + 1,
        0,
        23,
        59,
        59,
      );

      final snapshot =
          await _db
              .collection('users')
              .doc(userId)
              .collection(collectionName)
              .where(
                dateFieldName,
                isGreaterThanOrEqualTo: Timestamp.fromDate(startOfMonth),
              )
              .where(
                dateFieldName,
                isLessThanOrEqualTo: Timestamp.fromDate(endOfMonth),
              )
              .get();

      final results = <T>[];
      for (final doc in snapshot.docs) {
        try {
          results.add(fromFirestore(doc.data(), doc.id));
        } catch (e) {
          debugPrint(
            "Document ignoré dans $collectionName (${doc.id}): $e",
          );
        }
      }
      return results;
    } catch (e) {
      debugPrint("Error fetching paginated $collectionName: $e");
      return [];
    }
  }

  Future<void> addDocument<T>(
    String collectionName,
    T data,
    Map<String, dynamic> Function(T) toFirestore,
  ) async {
    if (userId == null) return;
    try {
      final map = toFirestore(data);
      final docId = map['id'] as String?;
      if (docId != null && docId.isNotEmpty) {
        await _db
            .collection('users')
            .doc(userId)
            .collection(collectionName)
            .doc(docId)
            .set(map);
      } else {
        await _db
            .collection('users')
            .doc(userId)
            .collection(collectionName)
            .add(map);
      }
    } catch (e) {
      print("Error adding document to $collectionName: $e");
      rethrow;
    }
  }

  Future<void> setDocument<T>(
    String collectionName,
    String docId,
    T data,
    T Function(Map<String, dynamic>, String) fromFirestore,
    Map<String, dynamic> Function(T) toFirestore,
  ) async {
    if (userId == null) return;
    try {
      await _db
          .collection('users')
          .doc(userId)
          .collection(collectionName)
          .doc(docId)
          .set(toFirestore(data));
    } catch (e) {
      debugPrint("Error setting document in $collectionName (ID: $docId): $e");
      rethrow;
    }
  }

  Future<void> updateDocument<T>(
    String collectionName,
    String docId,
    Map<String, dynamic> data,
    T Function(Map<String, dynamic>, String) fromFirestore,
    Map<String, dynamic> Function(T) toFirestore,
  ) async {
    try {
      await _userCollection<T>(
        collectionName,
        fromFirestore,
        toFirestore,
      ).doc(docId).update(data);
    } catch (e) {
      debugPrint("Error updating document in $collectionName (ID: $docId): $e");
      rethrow;
    }
  }

  Future<void> deleteDocument<T>(
    String collectionName,
    String docId,
    T Function(Map<String, dynamic>, String) fromFirestore,
    Map<String, dynamic> Function(T) toFirestore,
  ) async {
    try {
      await _userCollection<T>(
        collectionName,
        fromFirestore,
        toFirestore,
      ).doc(docId).delete();
    } catch (e) {
      debugPrint("Error deleting document from $collectionName (ID: $docId): $e");
      rethrow;
    }
  }

  // Specific method for daily goals (usually a single document per user)
  Future<DailyGoal?> getDailyGoals() async {
    if (userId == null) return null;
    final doc =
        await _db
            .collection('users')
            .doc(userId)
            .collection('goals')
            .doc('currentGoals')
            .get();
    if (doc.exists) {
      return DailyGoal.fromFirestore(doc.data()!, doc.id);
    }
    return null;
  }

  Future<void> updateDailyGoals(DailyGoal goals) async {
    if (userId == null) return;
    try {
      await _db
          .collection('users')
          .doc(userId)
          .collection('goals')
          .doc('currentGoals')
          .set(goals.toFirestore());
    } catch (e) {
      debugPrint("Error updating daily goals: $e");
      rethrow;
    }
  }

  // User Profile
  Future<UserProfile?> getUserProfile() async {
    if (userId == null) return null;
    final user = FirebaseAuth.instance.currentUser;
    final email = user?.email ?? '';

    final doc =
        await _db
            .collection('users')
            .doc(userId)
            .collection('profile')
            .doc('userProfile')
            .get();

    if (doc.exists) {
      var profile = UserProfile.fromFirestore(doc.data()!, doc.id);
      profile.email = email;
      return profile;
    }
    return null;
  }

  Future<void> updateUserProfile(UserProfile profile) async {
    if (userId == null) return;
    try {
      await _db
          .collection('users')
          .doc(userId)
          .collection('profile')
          .doc('userProfile')
          .set(profile.toFirestore());
    } catch (e) {
      debugPrint("Error updating user profile: $e");
      rethrow;
    }
  }

  // Onboarding status
  Future<bool> getOnboardingStatus() async {
    if (userId == null) return false;
    try {
      final doc = await _db.collection('users').doc(userId).get();
      return doc.data()?['onboardingComplete'] ?? false;
    } catch (e) {
      print("Error getting onboarding status: $e");
      return false;
    }
  }

  // main.dart

  // ... dans la classe FirestoreService

  Future<void> setOnboardingComplete() async {
    if (userId == null) return;
    try {
      // CORRECTION: Utiliser .set avec merge:true au lieu de .update
      // Cela crée le document s'il n'existe pas, ou met à jour le champ s'il existe.
      await _db.collection('users').doc(userId).set({
        'onboardingComplete': true,
      }, SetOptions(merge: true));
      print("Onboarding status set to TRUE for user $userId");
    } catch (e) {
      print("Error setting onboarding complete: $e");
      // Il est bon de relancer l'erreur pour que le code appelant puisse la gérer si nécessaire
      rethrow;
    }
  }

  /// Supprime définitivement le compte utilisateur et toutes les données associées (Conformité Apple 5.1.1(v), Google Play & RGPD)
  Future<void> deleteEntireUserAccount({
    bool skipFreshnessCheck = false,
  }) async {
    if (userId == null) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    // Vérifier la fraîcheur de la connexion AVANT de supprimer les données (évite une perte partielle si requires-recent-login)
    final lastSignIn = user.metadata.lastSignInTime;
    if (!skipFreshnessCheck &&
        lastSignIn != null &&
        DateTime.now().difference(lastSignIn).inMinutes > 5) {
      throw FirebaseAuthException(
        code: 'requires-recent-login',
        message:
            'Pour des raisons de sécurité, veuillez vous reconnecter avant de supprimer votre compte.',
      );
    }

    try {
      // 1. Tenter d'abord la suppression serveur (Admin SDK) qui libère le pseudo,
      //    supprime les défis actifs/terminés, liens d'amis réciproques et sous-collections protégées.
      //    Vérifie aussi la fraîcheur de l'authentification (<= 5 min) avant toute suppression.
      bool serverDeleted = false;
      try {
        await FirebaseFunctions.instance
            .httpsCallable('deleteUserAccountData')
            .call({});
        serverDeleted = true;
      } on FirebaseFunctionsException catch (e) {
        if ((e.message ?? '').contains('requires-recent-login')) {
          throw FirebaseAuthException(
            code: 'requires-recent-login',
            message:
                'Pour des raisons de sécurité, veuillez vous reconnecter avant de supprimer votre compte.',
          );
        }
        debugPrint("Fallback suppression locale (CF indisponible): $e");
      } catch (e) {
        debugPrint("Fallback suppression locale (CF): $e");
      }

      // 2. Nettoyer les fichiers Firebase Storage (photos de progression, avatars, etc.)
      try {
        final storage = FirebaseStorage.instance;
        final userStorageRef = storage.ref('users/$userId');

        Future<void> deleteStorageFolder(Reference ref) async {
          final listResult = await ref.listAll();
          for (final item in listResult.items) {
            await item.delete();
          }
          for (final prefix in listResult.prefixes) {
            await deleteStorageFolder(prefix);
          }
        }

        await deleteStorageFolder(userStorageRef);
      } catch (e) {
        debugPrint("Erreur suppression Firebase Storage: $e");
      }

      // 3. Fallback suppression client si la Cloud Function n'était pas encore déployée
      if (!serverDeleted) {
        final List<String> subcollections = [
          'profile',
          'foodEntries',
          'activities',
          'weightEntries',
          'waterEntries',
          'fastingSessions',
          'fastingPrograms',
          'scannedProducts',
          'mealPlans',
          'mealPlanEntries',
          'customRecipes',
          'friends',
          'goals',
          'progressPhotos',
          'userTabs',
          'blocked',
          'scoreHistory',
          'encouragements',
        ];
        for (final sub in subcollections) {
          try {
            final snapshot =
                await _db.collection('users').doc(userId).collection(sub).get();
            for (final doc in snapshot.docs) {
              await doc.reference.delete();
            }
          } catch (e) {
            debugPrint("Erreur suppression sous-collection $sub: $e");
          }
        }
        try {
          await _db.collection('public_profiles').doc(userId).delete();
        } catch (_) {}
        try {
          final feedSnap =
              await _db
                  .collection('social_feed')
                  .where('userId', isEqualTo: userId)
                  .get();
          for (final doc in feedSnap.docs) {
            await doc.reference.delete();
          }
        } catch (_) {}
        try {
          await _db.collection('users').doc(userId).delete();
        } catch (_) {}
      }

      // 4. Supprimer le token FCM avant suppression Auth
      await SL.notificationService.deleteDeviceToken();

      // 5. Supprimer le compte Firebase Auth
      await user.delete();

      // 6. Déconnecter Google, RevenueCat & vider le cache local
      try {
        if (!kIsWeb && AuthService._googleInitialized) {
          await GoogleSignIn.instance.signOut();
        }
      } catch (_) {}
      try {
        if (!kIsWeb) {
          if (_revenueCatInitFuture != null) await _revenueCatInitFuture;
          await Purchases.logOut();
        }
      } catch (_) {}
      activeFastingNotifier.value = null;
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.clear();
        await HabitService.clearAll();
        await LongTermMemoryService.clearAll();
      } catch (e) {
        debugPrint("Erreur vidage SharedPreferences: $e");
      }
    } catch (e) {
      debugPrint("Erreur suppression de compte: $e");
      rethrow;
    }
  }
}

class SubscriptionService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final String userId;
  static const String entitlementId = "premium";

  SubscriptionService({required this.userId});

  /// Synchronise explicitement l'identifiant Firebase avec RevenueCat
  Future<void> syncUser() async {
    if (kIsWeb) return;
    try {
      if (_revenueCatInitFuture != null) {
        await _revenueCatInitFuture;
      }
      final currentAppUserId = await Purchases.appUserID;
      if (currentAppUserId != userId) {
        await Purchases.logIn(userId);
      }
    } catch (e) {
      debugPrint("Erreur RevenueCat logIn: $e");
    }
  }

  bool _isFirestoreSubActive(Map<String, dynamic>? data) {
    if (data == null || data['isPremium'] != true) return false;
    final exp = data['expirationDate'];
    if (exp is Timestamp) {
      return exp.toDate().isAfter(DateTime.now());
    }
    return true;
  }

  /// Vérifie le statut Premium (Firestore fait foi pour le backend; fallback SDK si besoin)
  Future<bool> getIsPremium() async {
    try {
      final doc =
          await _db
              .collection('users')
              .doc(userId)
              .collection('subscription')
              .doc('status')
              .get();
      if (doc.exists && _isFirestoreSubActive(doc.data())) {
        return true;
      }
    } catch (_) {}

    if (kIsWeb) return false;
    try {
      if (_revenueCatInitFuture != null) {
        await _revenueCatInitFuture;
      }
      final info = await Purchases.getCustomerInfo();
      return info.entitlements.all[entitlementId]?.isActive ??
          info.entitlements.active.isNotEmpty;
    } catch (e) {
      debugPrint("Erreur vérification RevenueCat: $e");
      return false;
    }
  }

  Stream<bool> get isPremiumStream {
    return _db
        .collection('users')
        .doc(userId)
        .collection('subscription')
        .doc('status')
        .snapshots()
        .map((doc) => doc.exists && _isFirestoreSubActive(doc.data()));
  }
}

class ScannedProduct {
  final String id;
  final String name;
  final String barcode;
  final String? imageUrl;
  final String? nutriScore;
  final DateTime scannedDate;
  final Map<String, dynamic>? rawData; // Store as Map for flexibility

  ScannedProduct({
    String? id,
    required this.name,
    required this.barcode,
    this.imageUrl,
    this.nutriScore,
    required this.scannedDate,
    this.rawData,
  }) : id = id ?? uuid.v4();

  Map<String, dynamic> toFirestore() {
    final rawEco =
        rawData?['ecoscore_grade']?.toString().trim().toUpperCase();
    final String? normalizedEco =
        (rawEco != null && ['A', 'B', 'C', 'D', 'E'].contains(rawEco))
            ? rawEco
            : null;
    final String? normalizedNutri =
        nutriScore?.trim().toUpperCase();
    return {
      'id': id,
      'name': name,
      'barcode': barcode,
      'imageUrl': imageUrl,
      'nutriScore': normalizedNutri,
      if (normalizedEco != null) 'ecoScore': normalizedEco,
      'scannedDate': Timestamp.fromDate(scannedDate),
      'rawData': rawData,
    };
  }

  factory ScannedProduct.fromFirestore(
    Map<String, dynamic> json,
    String docId,
  ) => ScannedProduct(
    id: docId.isNotEmpty ? docId : (json['id']?.toString() ?? ''),
    name: json['name']?.toString() ?? 'Produit',
    barcode: json['barcode']?.toString() ?? '',
    imageUrl: json['imageUrl']?.toString(),
    nutriScore: json['nutriScore']?.toString(),
    scannedDate:
        json['scannedDate'] is Timestamp
            ? (json['scannedDate'] as Timestamp).toDate()
            : DateTime.now(),
    rawData:
        json['rawData'] is Map
            ? Map<String, dynamic>.from(json['rawData'] as Map)
            : null,
  );
}

class FastingSession {
  final String id;
  final DateTime startTime;
  final DateTime endTime;
  final Duration duration;
  final String notes;
  final Duration? targetDuration; // New: for tracking if target was met

  FastingSession({
    String? id,
    required this.startTime,
    required this.endTime,
    required this.duration,
    this.notes = '',
    this.targetDuration,
  }) : id = id ?? uuid.v4();

  bool get isTargetReached =>
      targetDuration != null && duration >= targetDuration!;

  Map<String, dynamic> toFirestore() => {
    'id': id,
    'startTime': Timestamp.fromDate(startTime),
    'endTime': Timestamp.fromDate(endTime),
    'durationSeconds': duration.inSeconds,
    'notes': notes,
    'targetDurationSeconds': targetDuration?.inSeconds,
  };

  factory FastingSession.fromFirestore(
    Map<String, dynamic> json,
    String docId,
  ) => FastingSession(
    id: docId.isNotEmpty ? docId : (json['id']?.toString() ?? ''),
    startTime:
        json['startTime'] is Timestamp
            ? (json['startTime'] as Timestamp).toDate()
            : DateTime.now(),
    endTime:
        json['endTime'] is Timestamp
            ? (json['endTime'] as Timestamp).toDate()
            : DateTime.now(),
    duration: Duration(
      seconds: (json['durationSeconds'] as num?)?.toInt() ?? 0,
    ),
    notes: json['notes']?.toString() ?? '',
    targetDuration:
        json['targetDurationSeconds'] is num
            ? Duration(
              seconds: (json['targetDurationSeconds'] as num).toInt(),
            )
            : null,
  );
}

// NEW: Fasting Program (Premium)
enum FastingProgramType { beginner, regular, expert, custom }

class FastingProgram {
  final String id;
  final String name;
  final FastingProgramType type;
  final String description;
  final List<Duration>
  durationsPerDay; // e.g., [Duration(hours: 16), Duration(hours: 18)] for a week
  final bool isPremium;

  FastingProgram({
    String? id,
    required this.name,
    required this.type,
    required this.description,
    required this.durationsPerDay,
    this.isPremium = false,
  }) : id = id ?? uuid.v4();

  Map<String, dynamic> toFirestore() => {
    'id': id,
    'name': name,
    'type': type.name,
    'description': description,
    'durationsPerDaySeconds': durationsPerDay.map((d) => d.inSeconds).toList(),
    'isPremium': isPremium,
  };

  factory FastingProgram.fromFirestore(
    Map<String, dynamic> json,
    String docId,
  ) => FastingProgram(
    id: json['id'] ?? docId,
    name: json['name'],
    type: FastingProgramType.values.firstWhere(
      (e) => e.name == json['type'],
      orElse: () => FastingProgramType.custom,
    ),
    description: json['description'],
    durationsPerDay:
        (json['durationsPerDaySeconds'] as List<dynamic>)
            .map((e) => Duration(seconds: e as int))
            .toList(),
    isPremium: json['isPremium'] ?? false,
  );
}

class SetNewGoalScreen extends StatefulWidget {
  final UserProfile userProfile;
  final DailyGoal currentGoals;
  final FirestoreService firestoreService;
  final VoidCallback onGoalSet;

  const SetNewGoalScreen({
    super.key,
    required this.userProfile,
    required this.currentGoals,
    required this.firestoreService,
    required this.onGoalSet,
  });

  @override
  State<SetNewGoalScreen> createState() => _SetNewGoalScreenState();
}

class _SetNewGoalScreenState extends State<SetNewGoalScreen> {
  late String _goalType;
  late double _targetWeight;
  final _formKey = GlobalKey<FormState>();
  final _targetWeightController = TextEditingController();

  String? _recommendationMessage;

  @override
  void initState() {
    super.initState();
    // Recommandation intelligente pour le prochain objectif
    if (widget.userProfile.isOverweight) {
      _goalType = 'lose';
      _targetWeight =
          widget.userProfile.weight * 0.95; // Proposer une perte de 5%
    } else {
      _goalType = 'maintain';
      _targetWeight = widget.userProfile.weight;
    }
    _targetWeightController.text = _targetWeight.toStringAsFixed(1);
    _validateTargetWeight(_targetWeightController.text);
  }

  @override
  void dispose() {
    _targetWeightController.dispose();
    super.dispose();
  }

  void _validateTargetWeight(String value) {
    final target = parseLocalizedDouble(value);
    if (target == null) return;

    setState(() {
      _recommendationMessage = null; // Reset
      final currentBmi = widget.userProfile.bmi;
      final targetBmi =
          target /
          ((widget.userProfile.height / 100) *
              (widget.userProfile.height / 100));

      if (currentBmi >= 30 && targetBmi < 25) {
        // Obésité -> Normal
        _recommendationMessage =
            "C'est un super objectif ! Pour y arriver plus sereinement, que diriez-vous de viser d'abord le seuil de surpoids (autour de ${widget.userProfile.maxNormalWeight.toStringAsFixed(1)} kg) ?";
      } else if (currentBmi >= 25 && targetBmi < 18.5) {
        // Surpoids -> Maigreur
        _recommendationMessage =
            "Attention, cet objectif vous placerait en situation de maigreur. Il serait plus prudent de viser le bas de la fourchette de poids normal (autour de ${widget.userProfile.minNormalWeight.toStringAsFixed(1)} kg).";
      }
    });
  }

  Future<void> _saveNewGoal() async {
    if (!_formKey.currentState!.validate()) return;
    _formKey.currentState!.save();

    final updatedHistory = List<GoalHistoryEntry>.from(
      widget.userProfile.goalHistory,
    );

    // Créer le nouvel objectif
    final newGoal = GoalHistoryEntry(
      goalType: _goalType,
      startWeight: widget.userProfile.weight,
      targetWeight: _targetWeight,
      startDate: DateTime.now(),
    );
    updatedHistory.add(newGoal);

    // Recalculer TDEE, calories cibles et macros pour le nouvel objectif
    double bmr;
    if (widget.userProfile.gender == 'male') {
      bmr =
          (10 * widget.userProfile.weight) +
          (6.25 * widget.userProfile.height) -
          (5 * widget.userProfile.age) +
          5;
    } else {
      bmr =
          (10 * widget.userProfile.weight) +
          (6.25 * widget.userProfile.height) -
          (5 * widget.userProfile.age) -
          161;
    }
    double activityMultiplier = 1.55;
    switch (widget.userProfile.activityLevel) {
      case 'sedentary':
        activityMultiplier = 1.2;
        break;
      case 'light':
      case 'lightly_active':
        activityMultiplier = 1.375;
        break;
      case 'moderate':
      case 'moderately_active':
        activityMultiplier = 1.55;
        break;
      case 'active':
        activityMultiplier = 1.725;
        break;
      case 'very_active':
        activityMultiplier = 1.9;
        break;
    }
    final double tdee = bmr * activityMultiplier;
    double newCal = tdee;
    if (_goalType == 'lose')
      newCal = tdee - 500;
    else if (_goalType == 'gain')
      newCal = tdee + 300;
    final double minFloor =
        widget.userProfile.gender == 'male' ? 1500.0 : 1200.0;
    newCal = newCal.clamp(minFloor, 5000.0);

    final double pro =
        widget.userProfile.weight * (_goalType == 'gain' ? 2.0 : 1.8);
    final double fat = widget.userProfile.weight * 0.9;
    final double carb = ((newCal - (pro * 4) - (fat * 9)) / 4).clamp(
      20.0,
      1000.0,
    );

    final updatedProfile = widget.userProfile.copyWith(
      goalHistory: updatedHistory,
    );
    final updatedGoals = widget.currentGoals.copyWith(
      weightGoalType: _goalType,
      targetWeight: _targetWeight,
      targetCalories: newCal.round(),
      targetProteins: pro,
      targetFats: fat,
      targetCarbs: carb,
      targetMuscleGain:
          _goalType == 'gain'
              ? (_targetWeight - widget.userProfile.weight)
              : null,
    );

    try {
      await widget.firestoreService.updateUserProfile(updatedProfile);
      await widget.firestoreService.updateDailyGoals(updatedGoals);
      widget.onGoalSet();
      if (mounted) Navigator.pop(context);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context)!.evolutionNewGoalSaved),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Erreur: $e"), backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool canLose = widget.userProfile.bmi >= 18.5;
    if (!canLose && _goalType == 'lose') {
      _goalType = 'maintain';
    }
    final items = <DropdownMenuItem<String>>[
      if (canLose)
        DropdownMenuItem(
          value: 'lose',
          child: Text(AppLocalizations.of(context)!.goalLose),
        ),
      DropdownMenuItem(
        value: 'maintain',
        child: Text(AppLocalizations.of(context)!.goalMaintain),
      ),
      DropdownMenuItem(
        value: 'gain',
        child: Text(AppLocalizations.of(context)!.goalGain),
      ),
    ];

    return PopScope(
      canPop: false,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: Text(AppLocalizations.of(context)!.evolutionSetNewGoal),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  AppLocalizations.of(context)!.mainNextChallengeCongrats,
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 32),
                DropdownButtonFormField<String>(
                  initialValue: _goalType,
                  decoration: InputDecoration(
                    labelText:
                        AppLocalizations.of(context)!.profileGoalTypeLabel,
                    border: const OutlineInputBorder(),
                  ),
                  items: items,
                  onChanged: (v) {
                    if (v == null) return;
                    setState(() {
                      _goalType = v;
                      if (_goalType == 'lose') {
                        _targetWeight = widget.userProfile.weight * 0.95;
                      } else if (_goalType == 'gain') {
                        _targetWeight = widget.userProfile.weight * 1.05;
                      } else {
                        _targetWeight = widget.userProfile.weight;
                      }
                      _targetWeightController.text = _targetWeight
                          .toStringAsFixed(1);
                      _validateTargetWeight(_targetWeightController.text);
                    });
                  },
                ),
                const SizedBox(height: 20),
                TextFormField(
                  controller: _targetWeightController,
                  decoration: InputDecoration(
                    labelText:
                        AppLocalizations.of(context)!.profileTargetWeightKg,
                    border: OutlineInputBorder(),
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: _validateTargetWeight,
                  validator: (v) {
                    if (v == null || v.isEmpty) {
                      return AppLocalizations.of(context)!.commonFieldRequired;
                    }
                    final target = parseLocalizedDouble(v);
                    if (target == null) {
                      return AppLocalizations.of(
                        context,
                      )!.onboardingTargetWeightInvalid;
                    }
                    if (_goalType == 'lose' &&
                        target >= widget.userProfile.weight) {
                      return AppLocalizations.of(
                        context,
                      )!.onboardingTargetWeightLoseError;
                    }
                    if (_goalType == 'gain' &&
                        target <= widget.userProfile.weight) {
                      return AppLocalizations.of(
                        context,
                      )!.onboardingTargetWeightGainError;
                    }
                    return null;
                  },
                  onSaved:
                      (v) =>
                          _targetWeight =
                              parseLocalizedDouble(v) ??
                              widget.userProfile.weight,
                ),
                if (_recommendationMessage != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 16.0),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.blue.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: Colors.blue.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Text(
                        _recommendationMessage!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.blue),
                      ),
                    ),
                  ),
                const SizedBox(height: 32),
                ElevatedButton(
                  onPressed: _saveNewGoal,
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 50),
                  ),
                  child: Text(
                    AppLocalizations.of(context)!.commonValidateAndContinue,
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

class ActivityEntry {
  final String id;
  final String description;
  final double caloriesBurned;
  final Duration duration;
  final String activityType;
  final DateTime timestamp;
  final bool isAiEstimated;
  final int? steps;

  ActivityEntry({
    String? id,
    required this.description,
    required this.caloriesBurned,
    required this.duration,
    required this.activityType,
    required this.timestamp,
    this.isAiEstimated = false,
    this.steps,
  }) : id = id ?? uuid.v4();

  Map<String, dynamic> toFirestore() => {
    'id': id,
    'description': description,
    'caloriesBurned': caloriesBurned,
    'durationSeconds': duration.inSeconds,
    'activityType': activityType,
    'timestamp': Timestamp.fromDate(timestamp),
    'isAiEstimated': isAiEstimated,
    if (steps != null) 'steps': steps,
  };

  factory ActivityEntry.fromFirestore(
    Map<String, dynamic> json,
    String docId,
  ) => ActivityEntry(
    id: docId.isNotEmpty ? docId : (json['id']?.toString() ?? ''),
    description: json['description']?.toString() ?? 'Activité',
    caloriesBurned: (json['caloriesBurned'] as num?)?.toDouble() ?? 0.0,
    duration: Duration(
      seconds: (json['durationSeconds'] as num?)?.toInt() ?? 0,
    ),
    activityType: json['activityType']?.toString() ?? 'Autre',
    timestamp:
        json['timestamp'] is Timestamp
            ? (json['timestamp'] as Timestamp).toDate()
            : DateTime.now(),
    isAiEstimated: json['isAiEstimated'] == true,
    steps: (json['steps'] as num?)?.toInt(),
  );
}

class WeightEntry {
  final String id;
  final DateTime date;
  final double weight; // en kg

  WeightEntry({String? id, required this.date, required this.weight})
    : id = id ?? uuid.v4();

  Map<String, dynamic> toFirestore() => {
    'id': id,
    'date': Timestamp.fromDate(date),
    'timestamp': Timestamp.fromDate(date),
    'weight': weight,
  };

  factory WeightEntry.fromFirestore(Map<String, dynamic> json, String docId) =>
      WeightEntry(
        id: docId.isNotEmpty ? docId : (json['id'] ?? ''),
        date: ((json['date'] ?? json['timestamp']) as Timestamp).toDate(),
        weight: (json['weight'] as num).toDouble(),
      );
}

class WaterEntry {
  final String id;
  final DateTime timestamp;
  final double amount; // en litres

  WaterEntry({String? id, required this.timestamp, required this.amount})
    : id = id ?? uuid.v4();

  Map<String, dynamic> toFirestore() => {
    'id': id,
    'timestamp': Timestamp.fromDate(timestamp),
    'amount': amount,
  };

  factory WaterEntry.fromFirestore(Map<String, dynamic> json, String docId) =>
      WaterEntry(
        id: docId.isNotEmpty ? docId : (json['id'] ?? ''),
        timestamp: (json['timestamp'] as Timestamp).toDate(),
        amount: (json['amount'] as num).toDouble(),
      );
}

class UserTab {
  final String id;
  final String title;
  final IconData icon;
  final WidgetBuilder builder; // Builder function for the tab content
  bool isVisible;

  UserTab({
    required this.id,
    required this.title,
    required this.icon,
    required this.builder,
    this.isVisible = true,
  });

  Map<String, dynamic> toFirestore() => {
    'id': id,
    'title': title,
    'iconCodePoint': icon.codePoint,
    'isVisible': isVisible,
  };

  static IconData getIconForTabId(String? id) {
    switch (id) {
      case 'dashboard':
        return Icons.dashboard;
      case 'calories':
        return Icons.timeline;
      case 'fasting':
        return Icons.watch_later_outlined;
      case 'activities':
        return Icons.fitness_center;
      case 'evolution':
        return Icons.show_chart;
      case 'scan_history':
        return Icons.qr_code_scanner;
      case 'menu_planning':
        return Icons.restaurant_menu;
      case 'subscription':
        return Icons.workspace_premium;
      case 'social':
        return Icons.groups;
      default:
        return Icons.tab;
    }
  }

  factory UserTab.fromFirestore(
    Map<String, dynamic> json,
    String docId,
    Map<String, WidgetBuilder> availableBuilders,
  ) {
    final tabId = json['id'] ?? docId;
    if (!availableBuilders.containsKey(tabId)) {
      throw Exception(
        "Builder for tab ID '$tabId' not found. Cannot restore tab.",
      );
    }
    return UserTab(
      id: tabId,
      title: json['title'] ?? '',
      icon: getIconForTabId(tabId),
      builder: availableBuilders[tabId]!,
      isVisible: json['isVisible'] ?? true,
    );
  }

  UserTab copyWith({
    bool? isVisible,
    String? id,
    String? title,
    IconData? icon,
    WidgetBuilder? builder,
  }) {
    return UserTab(
      id: id ?? this.id,
      title: title ?? this.title,
      icon: icon ?? this.icon,
      builder: builder ?? this.builder,
      isVisible: isVisible ?? this.isVisible,
    );
  }
}

extension UserTabLocalization on UserTab {
  String getLocalizedTitle(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (l10n != null) {
      switch (id) {
        case 'dashboard':
          return l10n.dashboard;
        case 'calories':
          return l10n.calories;
        case 'fasting':
          return l10n.fasting;
        case 'activities':
          return l10n.activities;
        case 'evolution':
          return l10n.evolution;
        case 'scan_history':
          return l10n.scanHistory;
        case 'menu_planning':
          return l10n.menuPlanning;
        case 'subscription':
          return l10n.subscription;
        case 'social':
          return l10n.social;
      }
    }
    return title;
  }
}

// =============================================================================
// AUTHENTIFICATION & WRAPPER
// =============================================================================

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: AuthService.isVerifyingAuth,
      builder: (context, isVerifying, _) {
        return StreamBuilder<User?>(
          stream: AuthService().user,
          builder: (context, snapshot) {
            if (isVerifying) {
              return const AuthScreen();
            }
            if (snapshot.connectionState == ConnectionState.active) {
              final user = snapshot.data;
              if (user == null) {
                return const AuthScreen();
              } else {
                return MyAppTabsWrapper(
                  key: ValueKey(user.uid),
                  userId: user.uid,
                );
              }
            }
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          },
        );
      },
    );
  }
}

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final AuthService _auth = AuthService();
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  String _email = '';
  String _password = '';
  String _errorMessage = '';
  // SUPPRIMÉ: La variable _isLogin n'est plus nécessaire, cet écran ne gère que la connexion.
  bool _isLoading = false;
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  // CORRECTION: La fonction ne gère plus que la connexion.
  // Dans main.dart, à l'intérieur de class _AuthScreenState

  void _submitAuthForm() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    _formKey.currentState!.save();
    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    try {
      // 1. On tente la connexion
      UserCredential? userCredential = await _auth.signInWithEmailAndPassword(
        _email,
        _password,
      );

      // 2. Si ça réussit et que le widget est toujours affiché
      if (userCredential != null && userCredential.user != null && mounted) {
        // IMPORTANT : On signale que l'onboarding est fini (pour les prochaines ouvertures d'app)
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('onboardingCompleted', true);

        // Le StreamBuilder de AuthWrapper gère automatiquement le passage à MyAppTabsWrapper.
        // Si AuthScreen a été empilé au-dessus d'un autre écran, on le dépile simplement.
        if (mounted && Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        }
      }
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      String msg;
      switch (e.code) {
        case 'user-not-found':
          msg = AppLocalizations.of(context)!.authUserNotFound;
          break;
        case 'wrong-password':
        case 'invalid-credential':
          msg = AppLocalizations.of(context)!.authWrongPassword;
          break;
        case 'invalid-email':
          msg = AppLocalizations.of(context)!.authInvalidEmailCode;
          break;
        case 'user-disabled':
          msg = AppLocalizations.of(context)!.authUserDisabled;
          break;
        case 'too-many-requests':
          msg = AppLocalizations.of(context)!.authTooManyRequests;
          break;
        default:
          msg = e.message ?? AppLocalizations.of(context)!.authGenericError;
      }
      setState(() {
        _errorMessage = msg;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Une erreur inattendue est survenue: $e';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _signInWithApple() async {
    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });
    AuthService.isVerifyingAuth.value = true;
    try {
      final appleProvider = AppleAuthProvider()
        ..addScope('email')
        ..addScope('name');
      final cred = await FirebaseAuth.instance.signInWithProvider(appleProvider);
      if (cred.user != null) {
        await SubscriptionService(userId: cred.user!.uid).syncUser();
      }
      if (!mounted) return;
      if (cred.additionalUserInfo?.isNewUser == true) {
        AuthService.isVerifyingAuth.value = false;
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const OnboardingFlowScreen()),
        );
        return;
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('onboardingCompleted', true);
      if (mounted && Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        setState(() => _errorMessage = e.message ?? 'Erreur Apple Sign-In');
      }
    } catch (e) {
      if (mounted) setState(() => _errorMessage = 'Erreur Apple Sign-In: $e');
    } finally {
      AuthService.isVerifyingAuth.value = false;
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _signInWithGoogle() async {
    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });
    try {
      final cred = await _auth.signInWithGoogle(allowCreate: false);
      if (cred == null || !mounted) return;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('onboardingCompleted', true);
      if (mounted && Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        setState(
          () =>
              _errorMessage =
                  e.code == 'account-not-found'
                      ? "Ce compte n'existe pas encore. Veuillez créer un compte en passant par le questionnaire."
                      : (e.message ?? 'Erreur Google Sign-In'),
        );
      }
    } catch (e) {
      if (mounted) setState(() => _errorMessage = 'Erreur Google Sign-In: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: AnimatedEntrance(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 76,
                      height: 76,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [primary, theme.colorScheme.secondary],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: primary.withValues(alpha: 0.35),
                            blurRadius: 20,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.spa_rounded,
                        color: Colors.white,
                        size: 40,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      AppLocalizations.of(context)!.appTitle,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      l10n?.signIn ??
                          AppLocalizations.of(context)!.authSignInSubtitle,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 28),
                    ModernCard(
                      padding: const EdgeInsets.all(24),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            TextFormField(
                              key: const ValueKey('email'),
                              controller: _emailController,
                              keyboardType: TextInputType.emailAddress,
                              decoration: InputDecoration(
                                labelText:
                                    l10n?.email ??
                                    AppLocalizations.of(context)!.email,
                                prefixIcon: const Icon(Icons.email_outlined),
                              ),
                              validator: (value) {
                                if (value == null ||
                                    value.isEmpty ||
                                    !value.contains('@')) {
                                  return AppLocalizations.of(
                                    context,
                                  )!.authInvalidEmail;
                                }
                                return null;
                              },
                              onChanged: (value) {
                                _email = value.trim();
                              },
                              onSaved: (value) {
                                _email = value!.trim();
                              },
                            ),
                            const SizedBox(height: 16),
                            TextFormField(
                              key: const ValueKey('password'),
                              obscureText: _obscurePassword,
                              decoration: InputDecoration(
                                labelText:
                                    l10n?.password ??
                                    AppLocalizations.of(context)!.password,
                                prefixIcon: const Icon(Icons.lock_outline),
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    _obscurePassword
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      _obscurePassword = !_obscurePassword;
                                    });
                                  },
                                ),
                              ),
                              validator: (value) {
                                if (value == null || value.length < 6) {
                                  return AppLocalizations.of(
                                    context,
                                  )!.authPasswordMinLength;
                                }
                                return null;
                              },
                              onSaved: (value) {
                                _password = value!;
                              },
                            ),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                onPressed: () async {
                                  final messenger = ScaffoldMessenger.of(
                                    context,
                                  );
                                  final loc = AppLocalizations.of(context)!;
                                  final emailCtrl = TextEditingController(
                                    text: _emailController.text.trim(),
                                  );
                                  final confirmedEmail = await showDialog<
                                    String
                                  >(
                                    context: context,
                                    builder: (ctx) {
                                      String? dialogError;
                                      return StatefulBuilder(
                                        builder:
                                            (
                                              ctx,
                                              setDialogState,
                                            ) => AlertDialog(
                                              title: Text(
                                                loc.authForgotPasswordTitle,
                                              ),
                                              content: TextField(
                                                controller: emailCtrl,
                                                keyboardType:
                                                    TextInputType.emailAddress,
                                                autofocus: true,
                                                decoration: InputDecoration(
                                                  labelText: loc.authYourEmail,
                                                  errorText: dialogError,
                                                ),
                                                onChanged: (_) {
                                                  if (dialogError != null) {
                                                    setDialogState(
                                                      () => dialogError = null,
                                                    );
                                                  }
                                                },
                                              ),
                                              actions: [
                                                TextButton(
                                                  onPressed:
                                                      () => Navigator.pop(ctx),
                                                  child: Text(loc.cancel),
                                                ),
                                                ElevatedButton(
                                                  onPressed: () {
                                                    final trimmed =
                                                        emailCtrl.text.trim();
                                                    if (trimmed.isEmpty ||
                                                        !trimmed.contains(
                                                          '@',
                                                        ) ||
                                                        !trimmed.contains(
                                                          '.',
                                                        )) {
                                                      setDialogState(() {
                                                        dialogError =
                                                            loc.authInvalidEmail;
                                                      });
                                                      return;
                                                    }
                                                    Navigator.pop(ctx, trimmed);
                                                  },
                                                  child: Text(loc.commonSend),
                                                ),
                                              ],
                                            ),
                                      );
                                    },
                                  );
                                  WidgetsBinding.instance.addPostFrameCallback((
                                    _,
                                  ) {
                                    emailCtrl.dispose();
                                  });
                                  if (confirmedEmail != null &&
                                      confirmedEmail.isNotEmpty) {
                                    try {
                                      final callable = FirebaseFunctions
                                          .instance
                                          .httpsCallable(
                                            'sendPasswordResetEmailBrevo',
                                          );
                                      await callable.call({
                                        'email': confirmedEmail,
                                      });
                                      if (!mounted) return;
                                      messenger.showSnackBar(
                                        SnackBar(
                                          content: Text(loc.authResetEmailSent),
                                          backgroundColor: Colors.green,
                                        ),
                                      );
                                    } on FirebaseFunctionsException catch (e) {
                                      if (!mounted) return;
                                      String errMsg;
                                      switch (e.code) {
                                        case 'invalid-argument':
                                          errMsg = loc.authInvalidEmailCode;
                                          break;
                                        case 'resource-exhausted':
                                          errMsg = loc.authTooManyRequests;
                                          break;
                                        default:
                                          errMsg = loc.authResetEmailError;
                                      }
                                      messenger.showSnackBar(
                                        SnackBar(
                                          content: Text(errMsg),
                                          backgroundColor: Colors.red,
                                        ),
                                      );
                                    } on FirebaseAuthException catch (e) {
                                      if (!mounted) return;
                                      String errMsg;
                                      switch (e.code) {
                                        case 'invalid-email':
                                          errMsg = loc.authInvalidEmailCode;
                                          break;
                                        case 'too-many-requests':
                                          errMsg = loc.authTooManyRequests;
                                          break;
                                        default:
                                          errMsg = loc.authResetEmailError;
                                      }
                                      messenger.showSnackBar(
                                        SnackBar(
                                          content: Text(errMsg),
                                          backgroundColor: Colors.red,
                                        ),
                                      );
                                    } catch (e) {
                                      if (!mounted) return;
                                      messenger.showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            loc.authResetEmailError,
                                          ),
                                          backgroundColor: Colors.red,
                                        ),
                                      );
                                    }
                                  }
                                },
                                child: Text(
                                  AppLocalizations.of(
                                    context,
                                  )!.authForgotPassword,
                                ),
                              ),
                            ),
                            if (_errorMessage.isNotEmpty)
                              Container(
                                margin: const EdgeInsets.only(bottom: 14),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.error.withValues(
                                    alpha: 0.1,
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: theme.colorScheme.error.withValues(
                                      alpha: 0.3,
                                    ),
                                  ),
                                ),
                                child: Text(
                                  _errorMessage,
                                  style: TextStyle(
                                    color: theme.colorScheme.error,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            const SizedBox(height: 6),
                            _isLoading
                                ? Center(
                                  child: Padding(
                                    padding: EdgeInsets.all(12),
                                    child: CircularProgressIndicator(),
                                  ),
                                )
                                : ScaleTap(
                                  child: ElevatedButton(
                                    onPressed: _submitAuthForm,
                                    style: ElevatedButton.styleFrom(
                                      minimumSize: const Size(
                                        double.infinity,
                                        52,
                                      ),
                                    ),
                                    child: Text(
                                      l10n?.signIn ??
                                          AppLocalizations.of(context)!.signIn,
                                    ),
                                  ),
                                ),
                            const SizedBox(height: 16),
                            Row(
                              children: const [
                                Expanded(child: Divider()),
                                Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 12),
                                  child: Text('ou'),
                                ),
                                Expanded(child: Divider()),
                              ],
                            ),
                            const SizedBox(height: 16),
                            OutlinedButton.icon(
                              onPressed: _isLoading ? null : _signInWithGoogle,
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(double.infinity, 52),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              icon: const Text(
                                'G',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF4285F4),
                                ),
                              ),
                              label: const Text('Continuer avec Google'),
                            ),
                            if (!kIsWeb && Platform.isIOS) ...[
                              const SizedBox(height: 10),
                              ElevatedButton.icon(
                                onPressed: _isLoading ? null : _signInWithApple,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.black,
                                  foregroundColor: Colors.white,
                                  minimumSize: const Size(double.infinity, 52),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                icon: const Icon(Icons.apple, size: 22),
                                label: const Text('Continuer avec Apple'),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextButton(
                      onPressed: () {
                        Navigator.of(context).pushReplacement(
                          MaterialPageRoute(
                            builder: (context) => const OnboardingFlowScreen(),
                          ),
                        );
                      },
                      child: Text(
                        'Pas encore de compte ? ${l10n?.signUp ?? "S\'inscrire"}',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class MyAppTabsWrapper extends StatefulWidget {
  final String userId;

  const MyAppTabsWrapper({super.key, required this.userId});

  @override
  State<MyAppTabsWrapper> createState() => _MyAppTabsWrapperState();
}

class _MyAppTabsWrapperState extends State<MyAppTabsWrapper>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  TabController? _tabController;
  bool _tabsInitialized = false;
  bool _tabsLoading = true;

  // Firebase Services
  late FirestoreService _firestoreService;
  late SubscriptionService _subscriptionService;
  late UsageTrackerService _usageTrackerService;
  late BadgeService _badgeService;
  late SocialService _socialService;
  late RankingService _rankingService;

  // Global state for the app (fetched from Firebase)
  List<FoodEntry> _allFoodEntries = [];
  List<FastingSession> _allFastingSessions = [];
  List<ScannedProduct> _allScannedProducts = [];
  DailyGoal _currentGoals = DailyGoal();
  List<MealPlanEntry> _mealPlans = [];
  List<ActivityEntry> _allActivities = [];
  List<WeightEntry> _allWeightEntries = [];
  List<WaterEntry> _allWaterEntries = [];
  UserProfile? _userProfile; // NEW: User Profile
  bool _isPremium = false; // Subscription status
  int _currentStreak = 0;
  int _currentSteps = 0;

  // NOUVEAU: Liste dynamique des onglets
  List<UserTab> _userTabs = [];
  StreamSubscription<bool>? _premiumSubscription;
  StreamSubscription<int>? _stepsSubscription;
  int _lastSyncedStepsToCloud = 0;
  bool _isPersistingSteps = false;
  DateTime? _dashboardActiveMonth;

  // Map des builders disponibles (pour recréer les onglets à partir de Firestore)
  late Map<String, WidgetBuilder> _availableTabBuilders;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _firestoreService = FirestoreService(userId: widget.userId);
    _subscriptionService = SubscriptionService(userId: widget.userId);
    _usageTrackerService = UsageTrackerService(userId: widget.userId);
    _badgeService = BadgeService(userId: widget.userId);
    _socialService = SocialService(
      userId: widget.userId,
      notificationService: SL.notificationService,
      memoryService: SL.memoryService,
    );
    _rankingService = RankingService(userId: widget.userId);

    _stepsSubscription = SL.activityService.todayStepsStream.listen((steps) {
      if (!mounted) return;
      if (steps != _currentSteps) {
        setState(() => _currentSteps = steps);
      }
      if (steps > 0 && (steps - _lastSyncedStepsToCloud).abs() >= 25) {
        _lastSyncedStepsToCloud = steps;
        unawaited(_persistTodayStepsActivity(steps));
      }
    });

    _initializeAppData();

    // Listen to subscription changes
    _premiumSubscription = _subscriptionService.isPremiumStream.listen(
      (isPremium) async {
        if (!mounted) return;
        // Si Firestore renvoie false temporairement (ex: webhook en cours de transit),
        // on vérifie si RevenueCat a déjà validé l'abonnement en local pour ne pas écraser.
        if (!isPremium) {
          final rcActive = await _subscriptionService.getIsPremium();
          if (rcActive) {
            isPremium = true;
          }
        }
        if (!mounted) return;
        setState(() {
          _isPremium = isPremium;
        });
      },
      onError: (e) {
        debugPrint('Erreur stream abonnement Firestore: $e');
      },
    );
  }

  DateTime? _lastBadgeCheck;

  Future<void> _checkBadges({bool force = false}) async {
    final now = DateTime.now();
    if (!force &&
        _lastBadgeCheck != null &&
        now.difference(_lastBadgeCheck!).inSeconds < 5) {
      return;
    }
    _lastBadgeCheck = now;

    try {
      final callable = FirebaseFunctions.instance.httpsCallable(
        'evaluateAndAwardBadges',
      );
      final result = await callable.call({
        'clientBuildNumber': CURRENT_APP_BUILD_NUMBER,
      });

      if (result.data['success'] == true) {
        final awarded = List<String>.from(result.data['awarded'] ?? []);
        if (awarded.isNotEmpty && mounted) {
          final l10n = AppLocalizations.of(context)!;
          final catalog = {
            for (var b in BadgeCatalog.allBadges) b.id: b.localizedTitle(l10n),
          };
          final titles = awarded.map((id) => catalog[id] ?? id).join(', ');
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(l10n.badgesNewUnlocked(titles)),
              backgroundColor: Colors.amber.shade700,
            ),
          );
          unawaited(
            AppRatingService.recordPositiveActionAndMaybePrompt(
              context,
              forceThreshold: true,
            ),
          );
        }
      }
    } catch (e) {
      GlobalSecurityHandler.handleFunctionsError(e);
      debugPrint('Erreur évaluation badges: $e');
    }
  }

  // --- Gestionnaires d'état pour les listes (avec Firebase) ---
  Future<void> _addFoodEntry(FoodEntry entry) async {
    await _firestoreService.addDocument(
      'foodEntries',
      entry,
      (e) => e.toFirestore(),
    );
    await _loadFoodEntries(); // Reload data

    // NOUVEAU : Analyse "Juste-à-Temps" par l'IA locale
    await SL.expertSystem.analyzeMealForSpike(entry.carbs);
    await SL.habitService.recordMealTime(entry.name, DateTime.now());

    // Détection automatique des surplus du vendredi pour alimenter la mémoire long-terme de l'IA
    if (DateTime.now().weekday == DateTime.friday) {
      final todayCalories = _allFoodEntries
          .where((f) => isSameDay(f.timestamp, DateTime.now()))
          .fold(0.0, (s, f) => s + f.calories);
      if (_currentGoals.targetCalories > 0 &&
          todayCalories > (_currentGoals.targetCalories + 300)) {
        await SL.memoryService.recordFridayCaloricSurplus();
      }
    }

    await _checkBadges();
    _publishRankingStats();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)!.mainFoodAdded(entry.name),
          ),
          backgroundColor: Colors.green,
        ),
      );
      unawaited(AppRatingService.recordPositiveActionAndMaybePrompt(context));
    }
  }

  Future<void> _updateFoodEntry(FoodEntry entry) async {
    await _firestoreService.setDocument(
      'foodEntries',
      entry.id,
      entry,
      FoodEntry.fromFirestore,
      (e) => e.toFirestore(),
    );
    await _loadFoodEntries();
    _publishRankingStats();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(
              context,
            )!.foodUpdatedToast(entry.name, '${entry.calories}'),
          ),
          backgroundColor: Colors.teal,
        ),
      );
    }
  }

  Future<void> _deleteFoodEntry(String id) async {
    await _firestoreService.deleteDocument(
      'foodEntries',
      id,
      FoodEntry.fromFirestore,
      (e) => e.toFirestore(),
    );
    await _loadFoodEntries();
    _publishRankingStats();
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)!.mainFoodDeleted),
          backgroundColor: Colors.red,
        ),
      );
  }

  Future<void> _addFastingSession(FastingSession session) async {
    await _firestoreService.addDocument(
      'fastingSessions',
      session,
      (s) => s.toFirestore(),
    );
    await _loadFastingSessions();
    await _checkBadges();
    _publishRankingStats();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)!.mainFastingSaved),
          backgroundColor: Colors.green,
        ),
      );
      if (session.targetDuration != null &&
          session.duration >= session.targetDuration!) {
        unawaited(
          AppRatingService.recordPositiveActionAndMaybePrompt(
            context,
            forceThreshold: true,
          ),
        );
      }
    }
  }

  Future<void> _deleteFastingSession(String id) async {
    await _firestoreService.deleteDocument(
      'fastingSessions',
      id,
      FastingSession.fromFirestore,
      (s) => s.toFirestore(),
    );
    await _loadFastingSessions();
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)!.mainFastingDeleted),
          backgroundColor: Colors.red,
        ),
      );
  }

  Future<void> _addScannedProduct(ScannedProduct product) async {
    final existingIdx = _allScannedProducts.indexWhere(
      (p) => p.barcode == product.barcode && product.barcode.isNotEmpty,
    );
    if (existingIdx != -1) {
      final existingId = _allScannedProducts[existingIdx].id;
      await _firestoreService.setDocument(
        'scannedProducts',
        existingId,
        product,
        ScannedProduct.fromFirestore,
        (p) => p.toFirestore(),
      );
    } else {
      await _firestoreService.addDocument(
        'scannedProducts',
        product,
        (p) => p.toFirestore(),
      );
    }
    await _loadScannedProducts();
    await _checkBadges();
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            existingIdx != -1
                ? '"${product.name}" mis à jour dans l\'historique des scans.'
                : '"${product.name}" ajouté à l\'historique des scans.',
          ),
          backgroundColor: Colors.blue,
        ),
      );
  }

  Future<void> _deleteScannedProduct(String id) async {
    await _firestoreService.deleteDocument(
      'scannedProducts',
      id,
      ScannedProduct.fromFirestore,
      (p) => p.toFirestore(),
    );
    await _loadScannedProducts();
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)!.mainScanDeleted),
          backgroundColor: Colors.red,
        ),
      );
  }

  Future<void> _addMealPlanEntry(MealPlanEntry entry) async {
    await _firestoreService.addDocument(
      'mealPlans',
      entry,
      (e) => e.toFirestore(),
    );
    await _loadMealPlans();
    unawaited(_checkBadges());
  }

  Future<void> _deleteMealPlanEntry(String id) async {
    await _firestoreService.deleteDocument(
      'mealPlans',
      id,
      MealPlanEntry.fromFirestore,
      (e) => e.toFirestore(),
    );
    await _loadMealPlans();
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)!.mainMealPlanDeleted),
          backgroundColor: Colors.red,
        ),
      );
  }

  Future<void> _updateActivityEntry(ActivityEntry entry) async {
    await _firestoreService.setDocument(
      'activities',
      entry.id,
      entry,
      ActivityEntry.fromFirestore,
      (e) => e.toFirestore(),
    );
    await _loadActivities();
    _publishRankingStats();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '"${entry.description}" mis à jour (${entry.caloriesBurned.toStringAsFixed(0)} kcal).',
          ),
          backgroundColor: Colors.teal,
        ),
      );
    }
  }

  Future<void> _addActivityEntry(ActivityEntry entry) async {
    await _firestoreService.addDocument(
      'activities',
      entry,
      (e) => e.toFirestore(),
    );
    await _loadActivities();
    await _checkBadges();
    _publishRankingStats();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)!.mainActivityAdded(entry.description),
          ),
          backgroundColor: Colors.green,
        ),
      );
      unawaited(AppRatingService.recordPositiveActionAndMaybePrompt(context));
    }
  }

  Future<void> _updateAndGetStreak() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    // Charger d'abord le cache local pour un affichage immédiat même hors-ligne
    final prefs = await SharedPreferences.getInstance();
    final cachedStreak = prefs.getInt('loginStreak') ?? 0;
    if (cachedStreak > 0 && _currentStreak == 0 && mounted) {
      setState(() => _currentStreak = cachedStreak);
      _usageTrackerService.currentStreak = cachedStreak;
    }

    try {
      final callable = FirebaseFunctions.instance.httpsCallable(
        'updateUserStreak',
      );
      final clientDate = DateFormat('yyyy-MM-dd').format(DateTime.now());
      final result = await callable.call({
        'clientDate': clientDate,
        'clientBuildNumber': CURRENT_APP_BUILD_NUMBER,
      });

      final int newStreak = (result.data['streak'] as num?)?.toInt() ?? 0;

      if (mounted) {
        setState(() {
          _currentStreak = newStreak;
        });
      }
      _usageTrackerService.currentStreak = newStreak;

      // Mise à jour locale pour cohérence immédiate de l'UI
      await prefs.setInt('loginStreak', newStreak);
      await prefs.setString(
        'lastLoginDate',
        DateTime.now().toIso8601String().split('T')[0],
      );
    } catch (e) {
      GlobalSecurityHandler.handleFunctionsError(e);
      debugPrint('Erreur mise à jour série sécurisée: $e');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_syncHealthData());
    }
  }

  Future<void> _persistTodayStepsActivity(int steps) async {
    if (steps <= 0 || _isPersistingSteps) return;
    _isPersistingSteps = true;
    try {
      final now = DateTime.now();
      final deterministicId =
          'marche_auto_${DateFormat('yyyy-MM-dd').format(now)}';
      final existingStepEntries =
          _allActivities
              .where(
                (a) => isSameDay(a.timestamp, now) && a.activityType == 'Marche_Auto',
              )
              .toList();
      final double caloriesFromSteps = steps * 0.04;
      final updatedEntry = ActivityEntry(
        id: deterministicId,
        description: 'Marche quotidienne ($steps pas)',
        caloriesBurned: caloriesFromSteps,
        duration: Duration(minutes: (steps / 100).round()),
        activityType: 'Marche_Auto',
        timestamp: now,
        isAiEstimated: false,
        steps: steps,
      );
      await _firestoreService.setDocument(
        'activities',
        deterministicId,
        updatedEntry,
        ActivityEntry.fromFirestore,
        (e) => e.toFirestore(),
      );
      // Nettoyer d'éventuels anciens doublons UUID du jour
      for (final dup in existingStepEntries) {
        if (dup.id != deterministicId) {
          try {
            await _firestoreService.deleteDocument(
              'activities',
              dup.id,
              ActivityEntry.fromFirestore,
              (e) => e.toFirestore(),
            );
          } catch (_) {}
        }
      }
      await _loadActivities();
    } catch (e) {
      debugPrint('Erreur sauvegarde pas Marche_Auto: $e');
    } finally {
      _isPersistingSteps = false;
    }
  }

  Future<void> _syncHealthData() async {
    try {
      final hasPermissions = await SL.activityService.requestPermissions();
      if (!hasPermissions) return;

      final steps = await SL.activityService.getTodaySteps();
      if (mounted) {
        setState(() {
          _currentSteps = steps;
        });
      }
      if (steps <= 0) return;
      _lastSyncedStepsToCloud = steps;
      await _persistTodayStepsActivity(steps);
    } catch (e) {
      debugPrint('Erreur de synchronisation Health/Podomètre: $e');
    }
  }

  Future<void> _deleteActivityEntry(String id) async {
    await _firestoreService.deleteDocument(
      'activities',
      id,
      ActivityEntry.fromFirestore,
      (e) => e.toFirestore(),
    );
    await _loadActivities();
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)!.mainActivityDeleted),
          backgroundColor: Colors.red,
        ),
      );
  }

  Future<void> _addWeightEntry(WeightEntry entry) async {
    final existingEntry = _allWeightEntries.firstWhereOrNull(
      (e) => isSameDay(e.date, entry.date),
    );
    if (existingEntry != null) {
      await _firestoreService.setDocument(
        'weightEntries',
        existingEntry.id,
        entry,
        WeightEntry.fromFirestore,
        (e) => e.toFirestore(),
      );
    } else {
      await _firestoreService.addDocument(
        'weightEntries',
        entry,
        (e) => e.toFirestore(),
      );
    }
    await _loadWeightEntries();
    await _checkBadges();
    _publishRankingStats();

    // Mettre à jour UserProfile.weight si c'est la pesée la plus récente
    if (_userProfile != null && _allWeightEntries.isNotEmpty) {
      final latest = _allWeightEntries.last;
      if (_userProfile!.weight != latest.weight) {
        final updatedProfile = _userProfile!.copyWith(weight: latest.weight);
        await _firestoreService.updateUserProfile(updatedProfile);
        if (mounted) setState(() => _userProfile = updatedProfile);
      }
    }

    _checkGoalAchievement(entry.weight);

    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(
              context,
            )!.mainWeightSaved(entry.weight.toStringAsFixed(1)),
          ),
          backgroundColor: Colors.green,
        ),
      );
  }

  // AJOUTEZ ces nouvelles méthodes dans la classe _MyAppTabsWrapperState
  void _checkGoalAchievement(double newWeight) {
    if (_userProfile == null) return;

    final inProgressGoal = _userProfile!.goalHistory.firstWhereOrNull(
      (g) => g.status == GoalStatus.inProgress,
    );
    if (inProgressGoal == null) return;

    bool goalAchieved = false;
    if (inProgressGoal.goalType == 'lose' &&
        newWeight <= inProgressGoal.targetWeight) {
      goalAchieved = true;
    } else if (inProgressGoal.goalType == 'gain' &&
        newWeight >= inProgressGoal.targetWeight) {
      goalAchieved = true;
    }

    if (goalAchieved) {
      final updatedHistory = List<GoalHistoryEntry>.from(
        _userProfile!.goalHistory,
      );
      final index = updatedHistory.indexWhere((g) => g.id == inProgressGoal.id);
      if (index != -1) {
        updatedHistory[index] = GoalHistoryEntry(
          id: inProgressGoal.id,
          goalType: inProgressGoal.goalType,
          startWeight: inProgressGoal.startWeight,
          targetWeight: inProgressGoal.targetWeight,
          startDate: inProgressGoal.startDate,
          endDate: DateTime.now(),
          status: GoalStatus.achieved,
        );

        final updatedProfile = _userProfile!.copyWith(
          goalHistory: updatedHistory,
        );

        _firestoreService.updateUserProfile(updatedProfile).then((_) {
          _loadUserProfile(); // Recharger le profil pour que l'UI soit à jour
          _showGoalAchievedDialog();
        });
      }
    }
  }

  Future<void> _showGoalAchievedDialog() async {
    // S'assurer que le contexte est toujours valide
    if (!mounted) return;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder:
          (ctx) => AlertDialog(
            title: Text(AppLocalizations.of(context)!.evolutionCongratulations),
            content: Text(
              AppLocalizations.of(context)!.mainGoalReachedKeepGoing,
            ),
            actions: [
              ElevatedButton(
                child: Text(AppLocalizations.of(context)!.streakKeepGoingBtn),
                onPressed: () {
                  Navigator.pop(ctx);
                  _proposeNewGoal();
                },
              ),
            ],
          ),
    );
  }

  void _proposeNewGoal() {
    if (!mounted || _userProfile == null) return;

    // Affiche le nouvel écran minimaliste au lieu de l'écran de profil complet
    Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (context) => SetNewGoalScreen(
              userProfile: _userProfile!,
              currentGoals: _currentGoals,
              firestoreService: _firestoreService,
              onGoalSet:
                  _onUserProfileUpdated, // La fonction de rafraîchissement est passée en callback
            ),
      ),
    );
  }

  Future<void> _deleteWeightEntry(String id) async {
    await _firestoreService.deleteDocument(
      'weightEntries',
      id,
      WeightEntry.fromFirestore,
      (w) => w.toFirestore(),
    );
    await _loadWeightEntries();
    await _checkBadges();
    _publishRankingStats();
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)!.mainWeightDeleted),
          backgroundColor: Colors.red,
        ),
      );
  }

  Future<void> _addWaterEntry(WaterEntry entry) async {
    await _firestoreService.addDocument(
      'waterEntries',
      entry,
      (e) => e.toFirestore(),
    );
    await _loadWaterEntries();
    if (_dashboardActiveMonth != null) {
      await _loadMonthData(_dashboardActiveMonth!);
    }
    await _checkBadges();
    _publishRankingStats();
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(
              context,
            )!.mainWaterAdded(entry.amount.toStringAsFixed(1)),
          ),
          backgroundColor: Colors.lightBlue,
        ),
      );
  }

  Future<void> _handleScanProduct(String source) async {
    // 1. On attend une List<String> au lieu d'un String
    final List<String>? scannedBarcodes = await Navigator.push<List<String>>(
      context,
      MaterialPageRoute(builder: (context) => const ScannerPage()),
    );

    if (scannedBarcodes == null || scannedBarcodes.isEmpty || !mounted) return;

    // 2. Si un seul produit a été scanné, comportement classique
    // Les utilisateurs Free peuvent scanner librement (données OpenFoodFacts sans appel IA).
    if (scannedBarcodes.length == 1) {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder:
              (context) => ProductDetailPage(
                barcode: scannedBarcodes.first,
                onProductScanned: _addScannedProduct,
                onAddFoodEntry: _addFoodEntry,
                isPremiumUser: _isPremium,
                usageTrackerService: _usageTrackerService,
              ),
        ),
      );
    } else {
      // Traiter réellement chaque code-barres scanné en lot via Open Food Facts
      int addedCount = 0;
      for (final code in scannedBarcodes) {
        try {
          final resp = await http
              .get(
                Uri.parse(
                  'https://world.openfoodfacts.org/api/v2/product/$code.json',
                ),
              )
              .timeout(const Duration(seconds: 6));
          if (resp.statusCode == 200) {
            final data = json.decode(resp.body);
            if (data['status'] == 1 && data['product'] != null) {
              final p = data['product'];
              await _addScannedProduct(
                ScannedProduct(
                  barcode: code,
                  name:
                      (p['product_name_fr'] ??
                              p['product_name'] ??
                              'Produit $code')
                          .toString(),
                  nutriScore: p['nutriscore_grade']?.toString().toUpperCase(),
                  scannedDate: DateTime.now(),
                  imageUrl: p['image_front_small_url']?.toString(),
                  rawData: Map<String, dynamic>.from(p as Map),
                ),
              );
              addedCount++;
            }
          }
        } catch (e) {
          debugPrint('Erreur scan lot $code: $e');
        }
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(
                context,
              )!.mainProductsAddedHistory(addedCount, scannedBarcodes.length),
            ),
            backgroundColor: Colors.teal,
          ),
        );
      }
    }
  }

  // --- Fonctions de chargement des données depuis Firestore ---
  DateTime _selectedMonth = DateTime(
    DateTime.now().year,
    DateTime.now().month,
    1,
  );
  List<FoodEntry>? _dashboardFoodEntries;
  List<ActivityEntry>? _dashboardActivities;
  List<WaterEntry>? _dashboardWaterEntries;

  DateTime get _currentMonthStart {
    final now = DateTime.now();
    return DateTime(now.year, now.month, 1);
  }

  Future<void> _loadFoodEntries() async {
    final entries = await _firestoreService.getCollectionForMonth<FoodEntry>(
      'foodEntries',
      _currentMonthStart,
      FoodEntry.fromFirestore,
      (e) => e.toFirestore(),
    );
    if (mounted) {
      setState(() {
        _allFoodEntries = entries;
        if (_selectedMonth.year == _currentMonthStart.year &&
            _selectedMonth.month == _currentMonthStart.month) {
          _dashboardFoodEntries = null;
        }
      });
    }
  }

  Future<void> _loadFoodEntriesForMonth(DateTime month) async {
    final targetMonth = DateTime(month.year, month.month, 1);
    final entries = await _firestoreService.getCollectionForMonth<FoodEntry>(
      'foodEntries',
      targetMonth,
      FoodEntry.fromFirestore,
      (e) => e.toFirestore(),
    );
    if (mounted) setState(() => _dashboardFoodEntries = entries);
  }

  Future<void> _loadFastingSessions() async {
    final sessions = await _firestoreService.getCollection<FastingSession>(
      'fastingSessions',
      FastingSession.fromFirestore,
      (s) => s.toFirestore(),
    );
    if (mounted) setState(() => _allFastingSessions = sessions);
  }

  Future<void> _loadScannedProducts() async {
    final products = await _firestoreService.getCollection<ScannedProduct>(
      'scannedProducts',
      ScannedProduct.fromFirestore,
      (p) => p.toFirestore(),
    );
    if (mounted) setState(() => _allScannedProducts = products);
  }

  Future<void> _loadDailyGoals() async {
    try {
      final goals = await _firestoreService.getDailyGoals();
      if (goals != null) {
        if (mounted) setState(() => _currentGoals = goals);
      } else {
        await _firestoreService.updateDailyGoals(_currentGoals);
      }
    } catch (e) {
      debugPrint("Erreur chargement objectifs (aucun écrasement): $e");
    }
  }

  Future<void> _loadMealPlans() async {
    final plans = await _firestoreService.getCollection<MealPlanEntry>(
      'mealPlans',
      MealPlanEntry.fromFirestore,
      (e) => e.toFirestore(),
    );
    if (mounted) setState(() => _mealPlans = plans);
  }

  Future<void> _loadActivities() async {
    final activities = await _firestoreService
        .getCollectionForMonth<ActivityEntry>(
          'activities',
          _currentMonthStart,
          ActivityEntry.fromFirestore,
          (e) => e.toFirestore(),
        );
    if (mounted) {
      setState(() {
        _allActivities = activities;
        if (_selectedMonth.year == _currentMonthStart.year &&
            _selectedMonth.month == _currentMonthStart.month) {
          _dashboardActivities = null;
        }
      });
    }
  }

  Future<void> _loadActivitiesForMonth(DateTime month) async {
    final targetMonth = DateTime(month.year, month.month, 1);
    final activities = await _firestoreService
        .getCollectionForMonth<ActivityEntry>(
          'activities',
          targetMonth,
          ActivityEntry.fromFirestore,
          (e) => e.toFirestore(),
        );
    if (mounted) setState(() => _dashboardActivities = activities);
  }

  Future<void> _loadWeightEntries() async {
    final weightEntries = await _firestoreService.getCollection<WeightEntry>(
      'weightEntries',
      WeightEntry.fromFirestore,
      (e) => e.toFirestore(),
    );
    weightEntries.sort((a, b) => a.date.compareTo(b.date));
    if (mounted) setState(() => _allWeightEntries = weightEntries);
  }

  Future<void> _loadWaterEntries() async {
    final waterEntries = await _firestoreService
        .getCollectionForMonth<WaterEntry>(
          'waterEntries',
          _currentMonthStart,
          WaterEntry.fromFirestore,
          (e) => e.toFirestore(),
        );
    if (mounted) {
      setState(() {
        _allWaterEntries = waterEntries;
        if (_selectedMonth.year == _currentMonthStart.year &&
            _selectedMonth.month == _currentMonthStart.month) {
          _dashboardWaterEntries = null;
        }
      });
    }
  }

  Future<void> _loadWaterEntriesForMonth(DateTime month) async {
    final targetMonth = DateTime(month.year, month.month, 1);
    final waterEntries = await _firestoreService
        .getCollectionForMonth<WaterEntry>(
          'waterEntries',
          targetMonth,
          WaterEntry.fromFirestore,
          (e) => e.toFirestore(),
        );
    if (mounted) setState(() => _dashboardWaterEntries = waterEntries);
  }

  Future<void> _loadMonthData(DateTime month) async {
    _selectedMonth = DateTime(month.year, month.month, 1);
    final current = _currentMonthStart;
    if (_selectedMonth.year == current.year &&
        _selectedMonth.month == current.month) {
      if (mounted) {
        setState(() {
          _dashboardFoodEntries = null;
          _dashboardActivities = null;
          _dashboardWaterEntries = null;
        });
      }
      return;
    }
    await Future.wait([
      _loadFoodEntriesForMonth(_selectedMonth),
      _loadActivitiesForMonth(_selectedMonth),
      _loadWaterEntriesForMonth(_selectedMonth),
    ]);
  }

  Future<void> _loadUserProfile() async {
    try {
      final profile = await _firestoreService.getUserProfile();
      if (profile != null) {
        if (mounted) setState(() => _userProfile = profile);
      } else {
        final defaultProfile = UserProfile(
          age: 25,
          weight: 70.0,
          height: 170.0,
          gender: 'male',
          activityLevel: 'moderate',
        );
        await _firestoreService.updateUserProfile(defaultProfile);
        if (mounted) setState(() => _userProfile = defaultProfile);
      }
    } catch (e) {
      debugPrint("Erreur chargement profil (aucun écrasement): $e");
    }
  }

  /// Publie les statistiques complètes de progression pour les classements
  Future<void> _publishRankingStats() async {
    try {
      final badges = await _badgeService.getUserBadges();
      final badgesUnlocked = badges.where((b) => b.isUnlocked).length;

      double goalProgress = 0;
      double weightDelta = 0;
      double currentWeight = _userProfile?.weight ?? 70.0;
      String goalType = _currentGoals.weightGoalType;

      if (_userProfile != null) {
        final goal = _userProfile!.goalHistory.firstWhereOrNull(
          (g) => g.status == GoalStatus.inProgress,
        );
        if (goal != null) {
          goalType = goal.goalType;
          if (_allWeightEntries.isNotEmpty) {
            final sortedWeights = List<WeightEntry>.from(_allWeightEntries)
              ..sort((a, b) => a.date.compareTo(b.date));
            currentWeight = sortedWeights.last.weight;
          }
          weightDelta = currentWeight - goal.startWeight;

          if (goal.goalType == 'lose' && goal.startWeight > goal.targetWeight) {
            goalProgress =
                ((goal.startWeight - currentWeight) /
                        (goal.startWeight - goal.targetWeight) *
                        100)
                    .clamp(0, 100)
                    .toDouble();
          } else if (goal.goalType == 'gain' &&
              goal.targetWeight > goal.startWeight) {
            goalProgress =
                ((currentWeight - goal.startWeight) /
                        (goal.targetWeight - goal.startWeight) *
                        100)
                    .clamp(0, 100)
                    .toDouble();
          } else if (goal.goalType == 'maintain') {
            goalProgress =
                (100 - ((currentWeight - goal.targetWeight).abs() * 10))
                    .clamp(0, 100)
                    .toDouble();
          }
        }
      }

      final now = DateTime.now();
      final todayMidnight = DateTime(now.year, now.month, now.day);
      final startOfWeek = todayMidnight.subtract(
        Duration(days: now.weekday - 1),
      );
      final weeklyKcal = _allActivities
          .where((a) => !a.timestamp.isBefore(startOfWeek))
          .fold(0.0, (s, a) => s + a.caloriesBurned);

      // Calcul des données d'adhérence & engagement
      double waterAdherence =
          _currentGoals.targetWater > 0
              ? ((_allWaterEntries
                              .where(
                                (w) =>
                                    w.timestamp.year == now.year &&
                                    w.timestamp.month == now.month &&
                                    w.timestamp.day == now.day,
                              )
                              .fold(0.0, (s, w) => s + w.amount) /
                          _currentGoals.targetWater) *
                      100)
                  .clamp(0, 100)
                  .toDouble()
              : 0;

      final sevenDaysAgo = DateTime.now().subtract(const Duration(days: 7));
      final recentEntries =
          _allFoodEntries
              .where(
                (f) =>
                    f.timestamp.isAfter(sevenDaysAgo) &&
                    !isSameDay(f.timestamp, now),
              )
              .toList();

      double nutritionAdherence = 70.0;
      if (recentEntries.isNotEmpty && _currentGoals.targetCalories > 0) {
        final Map<String, double> dailyCals = {};
        for (final f in recentEntries) {
          final key =
              '${f.timestamp.year}-${f.timestamp.month}-${f.timestamp.day}';
          dailyCals[key] = (dailyCals[key] ?? 0.0) + f.calories;
        }
        final avgDailyCal =
            dailyCals.values.fold(0.0, (s, c) => s + c) / dailyCals.length;
        nutritionAdherence =
            (100 -
                    ((avgDailyCal - _currentGoals.targetCalories).abs() /
                        _currentGoals.targetCalories *
                        100))
                .clamp(0, 100)
                .toDouble();
      }

      final todayFood = _allFoodEntries.where(
        (f) =>
            f.timestamp.year == now.year &&
            f.timestamp.month == now.month &&
            f.timestamp.day == now.day,
      );

      final fallbackName =
          FirebaseAuth.instance.currentUser?.email?.split('@').first ??
          'NutriZen User';

      final input = UserStatsInput(
        displayName:
            (_userProfile?.fullName.isNotEmpty == true)
                ? _userProfile!.fullName
                : fallbackName,
        countryCode: _userProfile?.countryCode ?? 'FR',
        nutritionAdherence: nutritionAdherence,
        mealsLogged: todayFood.length,
        waterAdherence: waterAdherence,
        weeklyKcal: weeklyKcal,
        steps: _currentSteps,
        workoutsCount:
            _allActivities
                .where((a) => a.timestamp.isAfter(startOfWeek))
                .length,
        fastingSessions: _allFastingSessions.length,
        fastingAdherence: 80.0,
        goalProgress: goalProgress,
        goalType: goalType,
        weightDelta: weightDelta,
        currentWeight: currentWeight,
        streak: _currentStreak,
        badgesUnlocked: badgesUnlocked,
        aiAnalyses: _mealPlans.length,
        scansCount: _allScannedProducts.length,
        ecoScore: 60.0,
      );

      await _rankingService.publishMyStats(
        input,
        privacyFriends: _userProfile?.friendsRankingVisible,
        privacyWorld: _userProfile?.worldRankingVisible,
      );
    } catch (e) {
      debugPrint('Erreur publication stats classement: $e');
    }
  }

  // NOUVEAU: Initialisation des onglets par défaut
  List<UserTab> _getDefaultTabs() {
    AppLocalizations? l10n;
    if (mounted) {
      try {
        l10n = AppLocalizations.of(context);
      } catch (_) {
        l10n = null;
      }
    }

    return [
      UserTab(
        id: 'dashboard',
        title: l10n?.dashboard ?? 'Tableau de Bord',
        icon: Icons.dashboard,
        builder:
            (context) => DashboardTab(
              allFoodEntries: _dashboardFoodEntries ?? _allFoodEntries,
              allFastingSessions: _allFastingSessions,
              currentGoals: _currentGoals,
              allScannedProducts: _allScannedProducts,
              allActivities: _dashboardActivities ?? _allActivities,
              allWeightEntries: _allWeightEntries,
              allWaterEntries: _dashboardWaterEntries ?? _allWaterEntries,
              addWaterEntry: _addWaterEntry,
              onScanProduct: _handleScanProduct,
              onMonthChanged: (selectedMonth) async {
                _dashboardActiveMonth = selectedMonth;
                await _loadMonthData(selectedMonth);
              },
              onViewScanHistory: () {
                if (_tabController != null &&
                    _userTabs.any((tab) => tab.id == 'scan_history')) {
                  final visibleTabs =
                      _userTabs.where((tab) => tab.isVisible).toList();
                  final index = visibleTabs.indexWhere(
                    (tab) => tab.id == 'scan_history',
                  );
                  if (index != -1) _tabController!.animateTo(index);
                }
              },
              foodEntriesCount: _allFoodEntries.length,
              activityEntriesCount: _allActivities.length,
              userProfile: _userProfile,
              isPremiumUser: _isPremium,
              usageTrackerService: _usageTrackerService,
              onUpdateGoals: (newGoals) async {
                await _firestoreService.updateDailyGoals(newGoals);
                if (mounted) {
                  setState(() => _currentGoals = newGoals);
                }
              },
            ),
      ),
      UserTab(
        id: 'calories',
        title: l10n?.calories ?? 'Calories',
        icon: Icons.timeline,
        builder:
            (context) => CaloriesTab(
              foodLog: _allFoodEntries,
              scannedProductsHistory: _allScannedProducts,
              addFoodEntry: _addFoodEntry,
              deleteFoodEntry: _deleteFoodEntry,
              onScanProduct: _handleScanProduct,
              isPremiumUser: _isPremium,
              usageTrackerService: _usageTrackerService,
            ),
      ),
      UserTab(
        id: 'fasting',
        title: l10n?.fasting ?? 'Jeûne',
        icon: Icons.watch_later_outlined,
        builder:
            (context) =>
                _userProfile == null
                    ? Center(child: CircularProgressIndicator())
                    : FastingTab(
                      fastingHistory: _allFastingSessions,
                      addFastingSession: _addFastingSession,
                      deleteFastingSession: _deleteFastingSession,
                      isPremiumUser: _isPremium,
                      currentGoals: _currentGoals,
                      firestoreService: _firestoreService,
                      userProfile: _userProfile!,
                    ),
      ),
      UserTab(
        id: 'activities',
        title: l10n?.activities ?? 'Activités',
        icon: Icons.fitness_center,
        builder:
            (context) => ActivitiesTab(
              activities: _allActivities,
              addActivity: _addActivityEntry,
              deleteActivity: _deleteActivityEntry,
              isPremiumUser: _isPremium,
              usageTrackerService: _usageTrackerService,
              userProfile: _userProfile,
              currentGoals: _currentGoals,
            ),
      ),
      UserTab(
        id: 'evolution',
        title: l10n?.evolution ?? 'Évolution',
        icon: Icons.show_chart,
        builder:
            (context) => EvolutionTab(
              allWeightEntries: _allWeightEntries,
              addWeightEntry: _addWeightEntry,
              deleteWeightEntry: _deleteWeightEntry,
              currentGoals: _currentGoals,
              isPremiumUser: _isPremium,
              usageTrackerService: _usageTrackerService,
              // PARAMÈTRES CORRIGÉS
              userProfile: _userProfile,
              allFoodEntries: _allFoodEntries,
            ),
      ),
      UserTab(
        id: 'scan_history',
        title: l10n?.scanHistory ?? 'Historique Scans',
        icon: Icons.qr_code_scanner,
        builder:
            (context) => ScanHistoryTab(
              scannedProducts: _allScannedProducts,
              deleteScannedProduct: _deleteScannedProduct,
              onRescanProduct: _handleScanProduct,
              isPremiumUser: _isPremium,
              usageTrackerService: _usageTrackerService,
            ),
      ),
      UserTab(
        id: 'menu_planning',
        title: l10n?.menuPlanning ?? 'Menus & IA',
        icon: Icons.restaurant_menu,
        builder:
            (context) =>
                _userProfile == null
                    ? Center(child: CircularProgressIndicator())
                    : MenuPlanningTab(
                      mealPlans: _mealPlans,
                      allFoodEntries: _allFoodEntries,
                      addMealPlanEntry: _addMealPlanEntry,
                      deleteMealPlanEntry: _deleteMealPlanEntry,
                      addFoodEntryToTracker: _addFoodEntry,
                      currentGoals: _currentGoals,
                      isPremiumUser: _isPremium,
                      usageTrackerService: _usageTrackerService,
                      userProfile: _userProfile!,
                    ),
      ),
      UserTab(
        id: 'subscription',
        title: l10n?.subscription ?? 'Abonnement',
        icon: Icons.workspace_premium,
        builder:
            (context) => SubscriptionPage(
              isPremiumUser: _isPremium,
              subscriptionService: _subscriptionService,
              usageTrackerService: _usageTrackerService,
            ),
      ),
      UserTab(
        id: 'social',
        title: l10n?.social ?? 'Social & Défis',
        icon: Icons.groups,
        builder:
            (context) => SocialTab(
              socialService: _socialService,
              rankingService: _rankingService,
              myUid: widget.userId,
              myCountryCode: _userProfile?.countryCode ?? 'FR',
              friendsRankingVisible:
                  _userProfile?.friendsRankingVisible ?? false,
              worldRankingVisible: _userProfile?.worldRankingVisible ?? false,
              onRankingVisibilityChanged: (friends, world) async {
                if (_userProfile == null) return;
                final updated = _userProfile!.copyWith(
                  friendsRankingVisible: friends,
                  worldRankingVisible: world,
                );
                if (mounted) setState(() => _userProfile = updated);
                await _firestoreService.updateUserProfile(updated);
              },
              onPublishRankingStats: _publishRankingStats,
              userCurrentSteps: _currentSteps.toDouble(),
              userTargetSteps:
                  _userProfile?.activityLevel == 'very_active'
                      ? 12000.0
                      : 10000.0,
              userCaloriesBurned: _allActivities.fold(
                0.0,
                (s, a) => s + a.caloriesBurned,
              ),
              userWeight: _userProfile?.weight ?? 70.0,
            ),
      ),
    ];
  }

  Future<void> _initializeAppData() async {
    if (!_tabsLoading && _tabsInitialized) return;

    try {
      // Mise à jour non bloquante de lastActive
      unawaited(
        FirebaseFirestore.instance
            .collection('users')
            .doc(widget.userId)
            .set({
              'lastActive': FieldValue.serverTimestamp(),
            }, SetOptions(merge: true))
            .catchError((e) => debugPrint('Erreur mise à jour lastActive: $e')),
      );

      _availableTabBuilders = {
        'dashboard':
            (context) => DashboardTab(
              allFoodEntries: _dashboardFoodEntries ?? _allFoodEntries,
              allFastingSessions: _allFastingSessions,
              currentGoals: _currentGoals,
              allScannedProducts: _allScannedProducts,
              allActivities: _dashboardActivities ?? _allActivities,
              allWeightEntries: _allWeightEntries,
              allWaterEntries: _dashboardWaterEntries ?? _allWaterEntries,
              addWaterEntry: _addWaterEntry,
              onScanProduct: _handleScanProduct,
              onMonthChanged: (selectedMonth) async {
                _dashboardActiveMonth = selectedMonth;
                await _loadMonthData(selectedMonth);
              },
              onViewScanHistory: () {
                if (_tabController != null &&
                    _userTabs.any((tab) => tab.id == 'scan_history')) {
                  final visibleTabs =
                      _userTabs.where((tab) => tab.isVisible).toList();
                  final index = visibleTabs.indexWhere(
                    (tab) => tab.id == 'scan_history',
                  );
                  if (index != -1) _tabController!.animateTo(index);
                }
              },
              foodEntriesCount: _allFoodEntries.length,
              activityEntriesCount: _allActivities.length,
              userProfile: _userProfile,
              isPremiumUser: _isPremium,
              usageTrackerService: _usageTrackerService,
              onUpdateGoals: (newGoals) async {
                await _firestoreService.updateDailyGoals(newGoals);
                if (mounted) {
                  setState(() => _currentGoals = newGoals);
                }
              },
            ),
        'calories':
            (context) => CaloriesTab(
              foodLog: _allFoodEntries,
              scannedProductsHistory: _allScannedProducts,
              addFoodEntry: _addFoodEntry,
              updateFoodEntry: _updateFoodEntry,
              deleteFoodEntry: _deleteFoodEntry,
              onScanProduct: _handleScanProduct,
              isPremiumUser: _isPremium,
              usageTrackerService: _usageTrackerService,
            ),
        'fasting':
            (context) =>
                _userProfile == null
                    ? const Center(child: CircularProgressIndicator())
                    : FastingTab(
                      fastingHistory: _allFastingSessions,
                      addFastingSession: _addFastingSession,
                      deleteFastingSession: _deleteFastingSession,
                      isPremiumUser: _isPremium,
                      currentGoals: _currentGoals,
                      firestoreService: _firestoreService,
                      userProfile: _userProfile!,
                    ),
        'activities':
            (context) => ActivitiesTab(
              activities: _allActivities,
              addActivity: _addActivityEntry,
              updateActivity: _updateActivityEntry,
              deleteActivity: _deleteActivityEntry,
              isPremiumUser: _isPremium,
              usageTrackerService: _usageTrackerService,
              userProfile: _userProfile,
              currentGoals: _currentGoals,
            ),
        'evolution':
            (context) => EvolutionTab(
              allWeightEntries: _allWeightEntries,
              addWeightEntry: _addWeightEntry,
              deleteWeightEntry: _deleteWeightEntry,
              currentGoals: _currentGoals,
              isPremiumUser: _isPremium,
              usageTrackerService: _usageTrackerService,
              userProfile: _userProfile,
              allFoodEntries: _allFoodEntries,
              onPhotoAdded: () => _checkBadges(force: true),
            ),
        'scan_history':
            (context) => ScanHistoryTab(
              scannedProducts: _allScannedProducts,
              deleteScannedProduct: _deleteScannedProduct,
              onRescanProduct: _handleScanProduct,
              addFoodEntry: _addFoodEntry,
              isPremiumUser: _isPremium,
              usageTrackerService: _usageTrackerService,
            ),
        'menu_planning':
            (context) =>
                _userProfile == null
                    ? const Center(child: CircularProgressIndicator())
                    : MenuPlanningTab(
                      mealPlans: _mealPlans,
                      allFoodEntries: _allFoodEntries,
                      addMealPlanEntry: _addMealPlanEntry,
                      deleteMealPlanEntry: _deleteMealPlanEntry,
                      addFoodEntryToTracker: _addFoodEntry,
                      deleteFoodEntryFromTracker: _deleteFoodEntry,
                      currentGoals: _currentGoals,
                      isPremiumUser: _isPremium,
                      usageTrackerService: _usageTrackerService,
                      userProfile: _userProfile!,
                    ),
        'subscription':
            (context) => SubscriptionPage(
              isPremiumUser: _isPremium,
              subscriptionService: _subscriptionService,
              usageTrackerService: _usageTrackerService,
            ),
        'social':
            (context) => SocialTab(
              socialService: _socialService,
              rankingService: _rankingService,
              myUid: widget.userId,
              myCountryCode: _userProfile?.countryCode ?? 'FR',
              friendsRankingVisible:
                  _userProfile?.friendsRankingVisible ?? false,
              worldRankingVisible: _userProfile?.worldRankingVisible ?? false,
              onRankingVisibilityChanged: (friends, world) async {
                if (_userProfile == null) return;
                final updated = _userProfile!.copyWith(
                  friendsRankingVisible: friends,
                  worldRankingVisible: world,
                );
                if (mounted) setState(() => _userProfile = updated);
                await _firestoreService.updateUserProfile(updated);
              },
              onPublishRankingStats: _publishRankingStats,
              onSocialActionCompleted: () => _checkBadges(force: true),
              userCurrentSteps: _currentSteps.toDouble(),
              userTargetSteps:
                  _userProfile?.activityLevel == 'very_active'
                      ? 12000.0
                      : 10000.0,
              userCaloriesBurned: _allActivities.fold(
                0.0,
                (s, a) => s + a.caloriesBurned,
              ),
              userWeight: _userProfile?.weight ?? 70.0,
            ),
      };

      // Charger toutes les données essentielles en parallèle (sans bloquer sur Cloud Functions ou Health)
      await Future.wait([
        _loadUserProfile(),
        _loadFoodEntries(),
        _loadFastingSessions(),
        _loadScannedProducts(),
        _loadDailyGoals(),
        _loadMealPlans(),
        _loadActivities(),
        _loadWeightEntries(),
        _loadWaterEntries(),
        _loadUserTabs(),
      ]);
    } catch (e) {
      debugPrint('Erreur lors de l\'initialisation des données: $e');
      if (_userTabs.isEmpty) {
        _userTabs = _getDefaultTabs();
      }
    } finally {
      _recreateTabController();
      if (mounted) {
        setState(() {
          _tabsLoading = false;
          _tabsInitialized = true;
        });

        // Lancer les tâches réseau lentes (Premium, Streak, Badges, Health, Classement) en arrière-plan
        unawaited(_runPostStartupTasks());

        // Si l'utilisateur a atteint son dernier objectif mais n'en a pas encore défini un nouveau
        // (ex: appli fermée avant d'avoir validé SetNewGoalScreen), on repropose de façon bloquante.
        final profile = _userProfile;
        if (profile != null &&
            profile.goalHistory.isNotEmpty &&
            !profile.goalHistory.any(
              (g) => g.status == GoalStatus.inProgress,
            )) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _proposeNewGoal();
          });
        } else {
          WidgetsBinding.instance.addPostFrameCallback((_) async {
            if (!mounted) return;
            if (await AppWalkthroughService.shouldShowWalkthrough() &&
                mounted) {
              _launchWalkthrough();
            }
          });
        }
      }
    }
  }

  Future<void> _runPostStartupTasks() async {
    try {
      await _subscriptionService.syncUser();
      final isPrem = await _subscriptionService.getIsPremium();
      if (mounted && isPrem != _isPremium) {
        setState(() => _isPremium = isPrem);
      }
    } catch (e) {
      debugPrint('Erreur post-startup premium: $e');
    }
    try {
      await _updateAndGetStreak();
    } catch (e) {
      debugPrint('Erreur post-startup streak: $e');
    }
    try {
      await _syncHealthData();
    } catch (e) {
      debugPrint('Erreur post-startup health: $e');
    }
    try {
      await _checkBadges();
    } catch (e) {
      debugPrint('Erreur post-startup badges: $e');
    }
    try {
      await _publishRankingStats();
    } catch (e) {
      debugPrint('Erreur post-startup ranking: $e');
    }
  }

  Future<void> _loadUserTabs() async {
    try {
      final querySnapshot =
          await FirebaseFirestore.instance
              .collection('users')
              .doc(widget.userId)
              .collection('userTabs')
              .orderBy('orderIndex')
              .get();

      List<UserTab> loadedTabs = [];
      if (querySnapshot.docs.isNotEmpty) {
        for (var doc in querySnapshot.docs) {
          try {
            loadedTabs.add(
              UserTab.fromFirestore(doc.data(), doc.id, _availableTabBuilders),
            );
          } catch (e) {
            print("Error loading tab from Firestore: $e, data: ${doc.data()}");
          }
        }
      }

      if (loadedTabs.isEmpty) {
        _userTabs =
            _getDefaultTabs()
                .map(
                  (tab) => UserTab(
                    id: tab.id,
                    title: tab.title,
                    icon: tab.icon,
                    builder: _availableTabBuilders[tab.id] ?? tab.builder,
                    isVisible: tab.isVisible,
                  ),
                )
                .toList();
        try {
          await _saveUserTabs();
        } catch (e) {
          debugPrint("Error saving default tabs: $e");
        }
      } else {
        final defaultTabs = _getDefaultTabs();
        final Map<String, UserTab> defaultTabMap = {
          for (var tab in defaultTabs) tab.id: tab,
        };

        List<UserTab> finalTabs = [];
        for (var loadedTab in loadedTabs) {
          if (defaultTabMap.containsKey(loadedTab.id)) {
            final defTab = defaultTabMap[loadedTab.id]!;
            finalTabs.add(
              UserTab(
                id: loadedTab.id,
                title: defTab.title,
                icon: defTab.icon,
                builder: _availableTabBuilders[loadedTab.id] ?? defTab.builder,
                isVisible: loadedTab.isVisible,
              ),
            );
            defaultTabMap.remove(loadedTab.id);
          }
        }
        finalTabs.addAll(
          defaultTabMap.values.map(
            (tab) => UserTab(
              id: tab.id,
              title: tab.title,
              icon: tab.icon,
              builder: _availableTabBuilders[tab.id] ?? tab.builder,
              isVisible: true,
            ),
          ),
        );

        _userTabs = finalTabs;
      }
    } catch (e) {
      debugPrint("Erreur chargement onglets Firestore: $e");
      _userTabs = _getDefaultTabs();
    }
  }

  Future<void> _saveUserTabs() async {
    final batch = FirebaseFirestore.instance.batch();
    final userTabsCollection = FirebaseFirestore.instance
        .collection('users')
        .doc(widget.userId)
        .collection('userTabs');

    final existingTabs = await userTabsCollection.get();
    for (var doc in existingTabs.docs) {
      batch.delete(doc.reference);
    }

    for (int i = 0; i < _userTabs.length; i++) {
      final tab = _userTabs[i];
      batch.set(userTabsCollection.doc(tab.id), {
        ...tab.toFirestore(),
        'orderIndex': i,
      });
    }
    await batch.commit();
  }

  void _recreateTabController() {
    if (!mounted) return;

    final visibleTabs = _userTabs.where((tab) => tab.isVisible).toList();
    final oldController = _tabController;
    final int targetLength = visibleTabs.isEmpty ? 1 : visibleTabs.length;
    final int previousIndex =
        oldController != null
            ? oldController.index.clamp(0, targetLength - 1)
            : 0;

    _tabController = TabController(
      length: targetLength,
      initialIndex: previousIndex,
      vsync: this,
    );

    if (oldController != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        oldController.dispose();
      });
    }
  }

  void _updateUserTabs(List<UserTab> updatedTabs) {
    setState(() {
      _userTabs = updatedTabs;
      _recreateTabController();
      _saveUserTabs();
    });
  }

  void _showThemeSettings(BuildContext context) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(AppLocalizations.of(context)!.profileAppTheme),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.brightness_auto),
                title: Text(AppLocalizations.of(context)!.commonSystem),
                onTap: () async {
                  appThemeNotifier.value = ThemeMode.system;
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.setString('app_theme_mode', 'system');
                  if (mounted) Navigator.pop(context);
                },
              ),
              ListTile(
                leading: const Icon(Icons.light_mode),
                title: Text(AppLocalizations.of(context)!.commonLight),
                onTap: () async {
                  appThemeNotifier.value = ThemeMode.light;
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.setString('app_theme_mode', 'light');
                  if (mounted) Navigator.pop(context);
                },
              ),
              ListTile(
                leading: const Icon(Icons.dark_mode),
                title: Text(AppLocalizations.of(context)!.commonDark),
                onTap: () async {
                  appThemeNotifier.value = ThemeMode.dark;
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.setString('app_theme_mode', 'dark');
                  if (mounted) Navigator.pop(context);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                AppLocalizations.of(context)!.commonClose.toUpperCase(),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showRewardsDialog() {
    showDialog(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: Row(
              children: [
                Text('🔥 '),
                Text(
                  AppLocalizations.of(
                    context,
                  )!.dashboardCurrentStreak(_currentStreak),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(AppLocalizations.of(context)!.dashboardKeepStreakHint),
                const SizedBox(height: 16),
                _buildRewardItem(
                  3,
                  '1 appel IA bonus / jour',
                  _currentStreak >= 3,
                ),
                _buildRewardItem(
                  7,
                  '3 appels IA bonus / jour',
                  _currentStreak >= 7,
                ),
                _buildRewardItem(
                  15,
                  '5 appels IA bonus / jour',
                  _currentStreak >= 15,
                ),
                _buildRewardItem(
                  30,
                  'Badge Utilisateur Assidu',
                  _currentStreak >= 30,
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(AppLocalizations.of(context)!.commonClose),
              ),
            ],
          ),
    );
  }

  Widget _buildRewardItem(int days, String reward, bool unlocked) {
    return ListTile(
      leading: Icon(
        unlocked ? Icons.check_circle : Icons.lock,
        color: unlocked ? Colors.green : Colors.grey,
      ),
      title: Text(
        reward,
        style: TextStyle(
          fontWeight: unlocked ? FontWeight.bold : FontWeight.normal,
          color:
              unlocked ? Theme.of(context).colorScheme.onSurface : Colors.grey,
        ),
      ),
      subtitle: Text(AppLocalizations.of(context)!.streakReachDays('$days')),
    );
  }

  Future<void> _onUserProfileUpdated() async {
    if (!mounted) return;
    setState(() {
      _tabsLoading = true;
    });
    await _initializeAppData();
    if (!mounted) return;
    setState(() {
      _tabsLoading = false;
    });
  }

  void _focusTabById(String tabId) {
    if (!mounted || _tabController == null) return;
    final visibleTabs = _userTabs.where((tab) => tab.isVisible).toList();
    final idx = visibleTabs.indexWhere((tab) => tab.id == tabId);
    if (idx != -1 && idx < _tabController!.length) {
      _tabController!.animateTo(idx);
    }
  }

  void _launchWalkthrough() {
    if (!mounted) return;
    showAppWalkthrough(context, onFocusTab: _focusTabById);
  }

  @override
  Widget build(BuildContext context) {
    if (_tabsLoading || _tabController == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    // Mettre à jour le streak dans le tracker d'usage
    _usageTrackerService.currentStreak = _currentStreak;

    final List<UserTab> visibleTabs =
        _userTabs.where((tab) => tab.isVisible).toList();

    if (visibleTabs.isEmpty) {
      return Scaffold(
        appBar: AppBar(
          title: Text(AppLocalizations.of(context)!.appTitle),
          leading: IconButton(
            icon: const Icon(Icons.person),
            onPressed: () async {
              final profile = _userProfile;
              if (profile == null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Chargement du profil en cours...'),
                  ),
                );
                return;
              }
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder:
                      (context) => UserProfileScreen(
                        userId: widget.userId,
                        firestoreService: _firestoreService,
                        onProfileUpdated: _onUserProfileUpdated,
                        initialProfile: profile,
                        initialGoals: _currentGoals,
                        allWeightEntries: _allWeightEntries,
                        isPremiumUser: _isPremium,
                        usageTrackerService: _usageTrackerService,
                        onReplayWalkthrough: _launchWalkthrough,
                      ),
                ),
              );
            },
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.brightness_6),
              onPressed: () => _showThemeSettings(context),
            ),
            IconButton(
              icon: const Icon(Icons.menu),
              onPressed: () async {
                final result = await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder:
                        (context) => TabManagementScreen(
                          allTabs: _userTabs,
                          availableTabBuilders: _availableTabBuilders,
                        ),
                  ),
                );
                if (result != null && result is List<UserTab>) {
                  _updateUserTabs(result);
                }
              },
            ),
            IconButton(
              icon: const Icon(Icons.logout),
              onPressed: () async {
                await AuthService().signOut();
              },
            ),
          ],
        ),
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(20.0),
            child: Text(
              AppLocalizations.of(context)!.mainNoVisibleTabs,
              style: TextStyle(fontSize: 18, color: Colors.grey),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Text(AppLocalizations.of(context)!.appTitle),
        leading: Padding(
          padding: const EdgeInsets.only(left: 8.0),
          child: IconButton(
            icon: CircleAvatar(
              radius: 16,
              backgroundColor: Colors.white.withValues(
                alpha: isDark ? 0.12 : 0.2,
              ),
              child: const Icon(
                Icons.person_rounded,
                size: 20,
                color: Colors.white,
              ),
            ),
            tooltip: AppLocalizations.of(context)!.profileTitle,
            onPressed: () async {
              final profile = _userProfile;
              if (profile == null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Chargement du profil en cours...'),
                  ),
                );
                return;
              }
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder:
                      (context) => UserProfileScreen(
                        userId: widget.userId,
                        firestoreService: _firestoreService,
                        onProfileUpdated: _onUserProfileUpdated,
                        initialProfile: profile,
                        initialGoals: _currentGoals,
                        allWeightEntries: _allWeightEntries,
                        isPremiumUser: _isPremium,
                        usageTrackerService: _usageTrackerService,
                        onReplayWalkthrough: _launchWalkthrough,
                      ),
                ),
              );
            },
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4.0),
            child: Center(
              child: InkWell(
                onTap: _showRewardsDialog,
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.amber.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: Colors.amber.withValues(alpha: 0.45),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('🔥', style: TextStyle(fontSize: 14)),
                      const SizedBox(width: 4),
                      Text(
                        '$_currentStreak j',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.military_tech_rounded),
            tooltip: AppLocalizations.of(context)!.badgesMyBadges,
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => BadgesScreen(badgeService: _badgeService),
                ),
              );
            },
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded),
            tooltip: AppLocalizations.of(context)!.commonOptions,
            onSelected: (value) async {
              switch (value) {
                case 'theme':
                  _showThemeSettings(context);
                  break;
                case 'tabs':
                  final result = await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder:
                          (context) => TabManagementScreen(
                            allTabs: _userTabs,
                            availableTabBuilders: _availableTabBuilders,
                          ),
                    ),
                  );
                  if (result != null && result is List<UserTab>) {
                    _updateUserTabs(result);
                  }
                  break;
                case 'walkthrough':
                  _launchWalkthrough();
                  break;
                case 'rate':
                  await AppRatingService.openPlayStoreListing();
                  break;
                case 'share':
                  if (context.mounted) {
                    await AppShareService.shareApp(context);
                  }
                  break;
                case 'feedback':
                  if (context.mounted) {
                    await AppShareService.showFeedbackDialog(
                      context,
                      userId: widget.userId,
                    );
                  }
                  break;
                case 'logout':
                  await AuthService().signOut();
                  break;
              }
            },
            itemBuilder:
                (context) => [
                  PopupMenuItem(
                    value: 'tabs',
                    child: ListTile(
                      leading: const Icon(Icons.tune_rounded),
                      title: Text(
                        AppLocalizations.of(context)!.settingsCustomizeTabs,
                      ),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                  PopupMenuItem(
                    value: 'theme',
                    child: ListTile(
                      leading: const Icon(Icons.brightness_6_rounded),
                      title: Text(AppLocalizations.of(context)!.profileTheme),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                  PopupMenuItem(
                    value: 'walkthrough',
                    child: ListTile(
                      leading: const Icon(Icons.explore_outlined),
                      title: Text(
                        AppLocalizations.of(context)!.walkthroughMenuLabel,
                      ),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                  PopupMenuItem(
                    value: 'rate',
                    child: ListTile(
                      leading: Icon(
                        Icons.star_rounded,
                        color: Colors.amber.shade600,
                      ),
                      title: Text(
                        AppLocalizations.of(context)!.settingsRateAppTitle,
                      ),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                  PopupMenuItem(
                    value: 'share',
                    child: ListTile(
                      leading: const Icon(
                        Icons.share_rounded,
                        color: AppTheme.primaryLight,
                      ),
                      title: Text(
                        AppLocalizations.of(context)!.settingsShareAppTitle,
                      ),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                  PopupMenuItem(
                    value: 'feedback',
                    child: ListTile(
                      leading: const Icon(
                        Icons.feedback_outlined,
                        color: AppTheme.secondaryLight,
                      ),
                      title: Text(
                        AppLocalizations.of(context)!.settingsFeedbackTitle,
                      ),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                  const PopupMenuDivider(),
                  PopupMenuItem(
                    value: 'logout',
                    child: ListTile(
                      leading: const Icon(
                        Icons.logout_rounded,
                        color: Colors.red,
                      ),
                      title: Text(
                        AppLocalizations.of(context)!.logout,
                        style: const TextStyle(color: Colors.red),
                      ),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ],
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              border: Border(
                bottom: BorderSide(
                  color: theme.colorScheme.outline.withValues(alpha: 0.6),
                  width: 1,
                ),
              ),
            ),
            child: TabBar(
              controller: _tabController,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              dividerColor: Colors.transparent,
              indicatorSize: TabBarIndicatorSize.tab,
              splashBorderRadius: BorderRadius.circular(20),
              indicator: BoxDecoration(
                color: theme.colorScheme.primary,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: theme.colorScheme.primary.withValues(alpha: 0.28),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              labelColor: theme.colorScheme.onPrimary,
              unselectedLabelColor: theme.colorScheme.onSurface.withValues(
                alpha: 0.65,
              ),
              labelStyle: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13.5,
              ),
              unselectedLabelStyle: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13.5,
              ),
              labelPadding: const EdgeInsets.symmetric(horizontal: 14),
              tabs:
                  visibleTabs
                      .map(
                        (tab) => Tab(
                          height: 38,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(tab.icon, size: 17),
                              const SizedBox(width: 6),
                              Text(tab.getLocalizedTitle(context)),
                            ],
                          ),
                        ),
                      )
                      .toList(),
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children:
                  visibleTabs
                      .map(
                        (tab) => KeyedSubtree(
                          key: ValueKey(tab.id),
                          child: tab.builder(context),
                        ),
                      )
                      .toList(),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stepsSubscription?.cancel();
    _premiumSubscription?.cancel();
    _tabController?.dispose();
    super.dispose();
  }
}
// =============================================================================
// NOUVEAU: Page de gestion des onglets
// =============================================================================

class TabManagementScreen extends StatefulWidget {
  final List<UserTab> allTabs;
  final Map<String, WidgetBuilder> availableTabBuilders;

  const TabManagementScreen({
    super.key,
    required this.allTabs,
    required this.availableTabBuilders,
  });

  @override
  State<TabManagementScreen> createState() => _TabManagementScreenState();
}

class _TabManagementScreenState extends State<TabManagementScreen> {
  late List<UserTab> _currentTabs;

  @override
  void initState() {
    super.initState();
    _currentTabs = widget.allTabs.map((tab) => tab.copyWith()).toList();
  }

  void _onReorder(int oldIndex, int newIndex) {
    setState(() {
      final visibleTabs = _currentTabs.where((tab) => tab.isVisible).toList();
      if (oldIndex < 0 || oldIndex >= visibleTabs.length) return;
      if (newIndex > oldIndex) {
        newIndex -= 1;
      }
      if (newIndex < 0 || newIndex >= visibleTabs.length) return;

      final movedTab = visibleTabs[oldIndex];
      final targetTab = visibleTabs[newIndex];
      final realOldIndex = _currentTabs.indexWhere((t) => t.id == movedTab.id);
      if (realOldIndex == -1) return;
      final UserTab item = _currentTabs.removeAt(realOldIndex);
      final realNewIndex = _currentTabs.indexWhere((t) => t.id == targetTab.id);
      if (realNewIndex == -1) {
        _currentTabs.add(item);
      } else {
        _currentTabs.insert(
          oldIndex < newIndex ? realNewIndex + 1 : realNewIndex,
          item,
        );
      }
    });
  }

  void _toggleTabVisibility(String tabId, bool isVisible) {
    setState(() {
      final index = _currentTabs.indexWhere((tab) => tab.id == tabId);
      if (index != -1) {
        _currentTabs[index] = _currentTabs[index].copyWith(
          isVisible: isVisible,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final List<UserTab> visibleTabs =
        _currentTabs.where((tab) => tab.isVisible).toList();
    final List<UserTab> hiddenTabs =
        _currentTabs.where((tab) => !tab.isVisible).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(AppLocalizations.of(context)!.settingsCustomizeTabs),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              children: [
                ModernSectionHeader(
                  title: 'Onglets actifs',
                  icon: Icons.visibility_rounded,
                  trailing: Text(
                    AppLocalizations.of(context)!.profileDragToReorder,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
                ReorderableListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  buildDefaultDragHandles: false,
                  itemCount: visibleTabs.length,
                  onReorder: _onReorder,
                  itemBuilder: (context, index) {
                    final tab = visibleTabs[index];
                    return Container(
                      key: ValueKey(tab.id),
                      margin: const EdgeInsets.symmetric(vertical: 5),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surface,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: theme.colorScheme.outline),
                      ),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 4,
                        ),
                        leading: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primary.withValues(
                              alpha: 0.12,
                            ),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            tab.icon,
                            color: theme.colorScheme.primary,
                            size: 20,
                          ),
                        ),
                        title: Text(
                          tab.getLocalizedTitle(context),
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Switch(
                              value: tab.isVisible,
                              onChanged:
                                  (val) => _toggleTabVisibility(tab.id, val),
                            ),
                            ReorderableDragStartListener(
                              index: index,
                              child: Padding(
                                padding: const EdgeInsets.only(left: 4),
                                child: Icon(
                                  Icons.drag_indicator_rounded,
                                  color: theme.colorScheme.onSurface.withValues(
                                    alpha: 0.45,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                if (hiddenTabs.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  ModernSectionHeader(
                    title: AppLocalizations.of(context)!.profileHiddenTabs,
                    icon: Icons.visibility_off_rounded,
                    iconColor: theme.colorScheme.onSurface.withValues(
                      alpha: 0.6,
                    ),
                  ),
                  ...hiddenTabs.map((tab) {
                    return Container(
                      key: ValueKey(tab.id),
                      margin: const EdgeInsets.symmetric(vertical: 5),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surface.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: theme.colorScheme.outline.withValues(
                            alpha: 0.6,
                          ),
                        ),
                      ),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 4,
                        ),
                        leading: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            tab.icon,
                            color: theme.colorScheme.onSurface.withValues(
                              alpha: 0.5,
                            ),
                            size: 20,
                          ),
                        ),
                        title: Text(
                          tab.getLocalizedTitle(context),
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: theme.colorScheme.onSurface.withValues(
                              alpha: 0.65,
                            ),
                          ),
                        ),
                        trailing: Switch(
                          value: tab.isVisible,
                          onChanged: (val) => _toggleTabVisibility(tab.id, val),
                        ),
                      ),
                    );
                  }),
                ],
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: ScaleTap(
                child: ElevatedButton.icon(
                  onPressed: () => Navigator.pop(context, _currentTabs),
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 52),
                  ),
                  icon: const Icon(Icons.check_rounded),
                  label: Text(AppLocalizations.of(context)!.commonApplyChanges),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// Onglet Tableau de Bord (DashboardTab)
// =============================================================================
// =============================================================================
// Onglet Tableau de Bord (DashboardTab) - VERSION COMPLÈTE RÉÉCRITE
// =============================================================================
class DashboardTab extends StatefulWidget {
  final List<FoodEntry> allFoodEntries;
  final List<FastingSession> allFastingSessions;
  final DailyGoal currentGoals;
  final List<ScannedProduct> allScannedProducts;
  final List<ActivityEntry> allActivities;
  final List<WeightEntry> allWeightEntries;
  final List<WaterEntry> allWaterEntries;
  final Function(WaterEntry) addWaterEntry;
  final Function(String) onScanProduct;
  final VoidCallback onViewScanHistory;
  final ValueChanged<DateTime> onMonthChanged;
  final int foodEntriesCount;
  final int activityEntriesCount;
  final UserProfile? userProfile;
  final bool isPremiumUser;
  final UsageTrackerService usageTrackerService;
  final Future<void> Function(DailyGoal)? onUpdateGoals;

  const DashboardTab({
    super.key,
    required this.allFoodEntries,
    required this.allFastingSessions,
    required this.currentGoals,
    required this.allScannedProducts,
    required this.allActivities,
    required this.allWeightEntries,
    required this.allWaterEntries,
    required this.addWaterEntry,
    required this.onScanProduct,
    required this.onViewScanHistory,
    required this.onMonthChanged,
    required this.foodEntriesCount,
    required this.activityEntriesCount,
    required this.userProfile,
    required this.isPremiumUser,
    required this.usageTrackerService,
    this.onUpdateGoals,
  });

  @override
  State<DashboardTab> createState() => _DashboardTabState();
}

class _DashboardTabState extends State<DashboardTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  DateTime _focusedDay = DateTime.now();
  DateTime? _selectedDay;

  // NOUVEAU: États pour l'analyse IA Globale
  bool _isAnalyzingGlobal = false;
  Map<String, dynamic>? _globalAiAnalysisResult;

  // NOUVEAU: États pour le défi du jour par l'IA
  bool _isLoadingDailyChallenge = false;
  Map<String, dynamic>? _dailyChallengeResult;
  bool _isDailyChallengeCompleted = false;

  @override
  void initState() {
    super.initState();
    _selectedDay = _focusedDay;
    _loadDailyChallengeState();
    _loadGlobalAiAnalysis();

    // 🚀 BRANCHEMENT SYSTÈME EXPERT (Prévention comportementale)
    SL.expertSystem.predictiveCravingSupport();
    SL.expertSystem.evaluateBehavioralRisk(
      sleepHours: widget.userProfile?.sleepHours ?? 7,
    );
  }

  Future<void> _loadGlobalAiAnalysis() async {
    final prefs = await SharedPreferences.getInstance();
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final savedDate = prefs.getString('global_ai_date');
    if (savedDate == today) {
      final raw = prefs.getString('global_ai_result');
      if (raw != null && mounted) {
        setState(() {
          _globalAiAnalysisResult = json.decode(raw);
        });
      }
    }
  }

  Future<void> _saveGlobalAiAnalysis(Map<String, dynamic> result) async {
    final prefs = await SharedPreferences.getInstance();
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    await prefs.setString('global_ai_date', today);
    await prefs.setString('global_ai_result', json.encode(result));
  }

  Future<Map<String, dynamic>?> _getActiveFastingData() async {
    final prefs = await SharedPreferences.getInstance();
    final isActive = prefs.getBool('isFastingActive') ?? false;
    if (!isActive) return null;

    final startMs = prefs.getInt('fastStartTime');
    final targetSec = prefs.getInt('targetDurationForActiveFast');
    if (startMs == null || targetSec == null) return null;

    final startTime = DateTime.fromMillisecondsSinceEpoch(startMs);
    final targetDuration = Duration(seconds: targetSec);
    final endTime = startTime.add(targetDuration);

    return {
      'startTime': startTime,
      'endTime': endTime,
      'targetDuration': targetDuration,
    };
  }

  Future<void> _loadDailyChallengeState() async {
    final prefs = await SharedPreferences.getInstance();
    final String? lastDateStr = prefs.getString('daily_challenge_date');
    if (lastDateStr != null) {
      final lastDate = DateTime.parse(lastDateStr);
      final now = DateTime.now();

      if (lastDate.year == now.year &&
          lastDate.month == now.month &&
          lastDate.day == now.day) {
        final String? challengeJson = prefs.getString('daily_challenge_result');
        if (challengeJson != null && mounted) {
          setState(() {
            _dailyChallengeResult = json.decode(challengeJson);
            _isDailyChallengeCompleted =
                prefs.getBool('daily_challenge_completed') ?? false;
          });
        }
      } else {
        await prefs.remove('daily_challenge_date');
        await prefs.remove('daily_challenge_result');
        await prefs.remove('daily_challenge_completed');
      }
    }
  }

  Future<void> _saveDailyChallengeState() async {
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now();
    await prefs.setString('daily_challenge_date', now.toIso8601String());
    if (_dailyChallengeResult != null) {
      await prefs.setString(
        'daily_challenge_result',
        json.encode(_dailyChallengeResult),
      );
    }
    await prefs.setBool(
      'daily_challenge_completed',
      _isDailyChallengeCompleted,
    );
  }

  Map<String, dynamic> _getGoalAdherence() {
    double percentage = 0.0;
    String message =
        "Commencez à suivre vos données pour voir votre progression !";
    bool goalReached = false;

    if (widget.userProfile != null) {
      GoalHistoryEntry? currentGoal =
          widget.userProfile!.goalHistory.isNotEmpty
              ? widget.userProfile!.goalHistory.lastWhereOrNull(
                (g) => g.status == GoalStatus.inProgress,
              )
              : null;

      // Fallback sur le dernier objectif atteint si pas d'objectif en cours
      currentGoal ??=
          widget.userProfile!.goalHistory.isNotEmpty
              ? widget.userProfile!.goalHistory.lastWhereOrNull(
                (g) => g.status == GoalStatus.achieved,
              )
              : null;

      double currentWeight = widget.userProfile!.weight;
      if (widget.allWeightEntries.isNotEmpty) {
        final sortedEntries = List<WeightEntry>.from(widget.allWeightEntries)
          ..sort((a, b) => a.date.compareTo(b.date));
        currentWeight = sortedEntries.last.weight;
      }

      // Toujours respecter le type d'objectif et le poids cible actifs dans currentGoals
      final String activeGoalType = widget.currentGoals.weightGoalType;
      final double targetWeight =
          widget.currentGoals.targetWeight > 0
              ? widget.currentGoals.targetWeight
              : (currentGoal?.targetWeight ?? currentWeight);
      final double startWeight =
          (currentGoal != null && currentGoal.goalType == activeGoalType)
              ? currentGoal.startWeight
              : (widget.allWeightEntries.isNotEmpty
                  ? (List<WeightEntry>.from(widget.allWeightEntries)
                    ..sort((a, b) => a.date.compareTo(b.date))).first.weight
                  : widget.userProfile!.weight);

      if (activeGoalType == 'lose') {
        if (startWeight > targetWeight) {
          percentage =
              ((startWeight - currentWeight) /
                      (startWeight - targetWeight) *
                      100)
                  .clamp(0, 100)
                  .toDouble();
        } else if (currentWeight <= targetWeight) {
          percentage = 100.0;
        }
        if (currentWeight <= targetWeight) goalReached = true;
      } else if (activeGoalType == 'gain') {
        if (targetWeight > startWeight) {
          percentage =
              ((currentWeight - startWeight) /
                      (targetWeight - startWeight) *
                      100)
                  .clamp(0, 100)
                  .toDouble();
        } else if (currentWeight >= targetWeight) {
          percentage = 100.0;
        }
        if (currentWeight >= targetWeight) goalReached = true;
      } else {
        // Objectif 'maintain' : score de stabilité autour du poids cible (±1kg = >=90%)
        final diff = (currentWeight - targetWeight).abs();
        percentage = (100 - (diff * 10)).clamp(0, 100).toDouble();
        if (diff <= 0.5) {
          message =
              "Équilibre parfait ! Vous maintenez votre poids idéal (${targetWeight.toStringAsFixed(1)} kg).";
        } else if (diff <= 1.2) {
          message =
              "Très bon maintien ! Vous restez proche de votre cible (±${diff.toStringAsFixed(1)} kg).";
        } else {
          message =
              "Écart de ${diff.toStringAsFixed(1)} kg par rapport à votre poids de maintien (${targetWeight.toStringAsFixed(1)} kg).";
        }
        goalReached = false;
      }

      if (goalReached && activeGoalType != 'maintain') {
        message = AppLocalizations.of(context)!.evolutionCongratulations;
        percentage = 100.0;
      } else if (activeGoalType != 'maintain') {
        if (percentage >= 85) {
          message =
              "Excellent ! Vous êtes très proche de votre objectif final.";
        } else if (percentage >= 50) {
          message = "Vous avez fait plus de la moitié du chemin. Continuez !";
        } else if (percentage > 0) {
          message = "Vous êtes sur la bonne voie. Restez motivé !";
        } else {
          message =
              "Objectif : ${targetWeight.toStringAsFixed(1)} kg. Enregistrez vos pesées pour suivre votre avancée !";
        }
      }
    }

    return {
      'percentage': percentage,
      'delayDays': 0,
      'message': message,
      'goalReached': goalReached,
    };
  }

  // NOUVEAU: Logique pour estimer le temps avant d'atteindre l'objectif de poids
  String _getGoalTimeProjection() {
    if (widget.userProfile == null) {
      return 'Données insuffisantes.';
    }
    final goalType = widget.currentGoals.weightGoalType;
    if (goalType == 'maintain') {
      return "Maintien stable (${widget.currentGoals.targetWeight.toStringAsFixed(1)} kg)";
    }
    if (widget.allWeightEntries.length < 2) {
      return 'Ajoutez 2 pesées pour estimer.';
    }

    final sortedEntries = List<WeightEntry>.from(widget.allWeightEntries)
      ..sort((a, b) => a.date.compareTo(b.date));
    final currentWeight = sortedEntries.last.weight;

    // Calcul du rythme de progression réel basé sur les 2 dernières semaines (ou depuis la première pesée)
    double weeklyChangeRate = 0;
    final twoWeeksAgo = DateTime.now().subtract(const Duration(days: 14));
    final entryRef =
        sortedEntries.lastWhereOrNull((e) => e.date.isBefore(twoWeeksAgo)) ??
        sortedEntries.first;
    final weightDiff = currentWeight - entryRef.weight;
    final daysDiff = sortedEntries.last.date.difference(entryRef.date).inDays;
    if (daysDiff >= 1) {
      weeklyChangeRate = ((weightDiff / daysDiff) * 7).clamp(-1.5, 1.5);
    }

    // Si pas de changement récent, on prend une valeur saine par défaut pour la projection
    if (weeklyChangeRate == 0) {
      weeklyChangeRate =
          goalType == 'lose' ? -0.5 : (goalType == 'gain' ? 0.2 : 0);
    }

    if (goalType == 'lose') {
      final targetWeight = widget.currentGoals.targetWeight;
      final weightToLose = currentWeight - targetWeight;
      if (weightToLose <= 0) return "Objectif atteint !";
      if (weeklyChangeRate >= 0) return "Rythme insuffisant";
      final weeksNeeded = (weightToLose / weeklyChangeRate.abs()).ceil();
      return "Atteint dans env. $weeksNeeded sem.";
    } else if (goalType == 'gain') {
      final activeGoal = widget.userProfile!.goalHistory.lastWhereOrNull(
        (g) => g.status == GoalStatus.inProgress && g.goalType == 'gain',
      );
      final double targetWeight =
          widget.currentGoals.targetWeight > 0
              ? widget.currentGoals.targetWeight
              : (activeGoal?.targetWeight ??
                  (activeGoal != null &&
                          widget.currentGoals.targetMuscleGain != null
                      ? activeGoal.startWeight +
                          widget.currentGoals.targetMuscleGain!
                      : currentWeight));
      final double muscleToGain = targetWeight - currentWeight;
      if (muscleToGain <= 0) return "Objectif atteint !";
      if (weeklyChangeRate <= 0) return "Rythme insuffisant";
      final weeksNeeded = (muscleToGain / weeklyChangeRate.abs()).ceil();
      return "Atteint dans env. $weeksNeeded sem.";
    } else {
      return "Maintien en cours";
    }
  }

  // NOUVEAU: Logique pour la dépense énergétique hebdomadaire
  Map<String, double> _getWeeklyEnergyExpenditure() {
    final now = DateTime.now();
    final todayMidnight = DateTime(now.year, now.month, now.day);
    final startOfWeek = todayMidnight.subtract(Duration(days: now.weekday - 1));

    final caloriesBurnedThisWeek = widget.allActivities
        .where((a) => !a.timestamp.isBefore(startOfWeek))
        .fold(0.0, (sum, item) => sum + item.caloriesBurned);

    final goal = widget.currentGoals.weeklyEnergyExpenditureGoal ?? 2500;

    return {'burned': caloriesBurnedThisWeek, 'goal': goal};
  }

  Map<String, double> _getDailyNutritionSummary(DateTime day) {
    final List<FoodEntry> dailyEntries =
        widget.allFoodEntries
            .where((entry) => isSameDay(entry.timestamp, day))
            .toList();

    double currentCalories = 0;
    double currentProteins = 0;
    double currentCarbs = 0;
    double currentFats = 0;

    for (var entry in dailyEntries) {
      currentCalories += entry.calories;
      currentProteins += entry.proteins;
      currentCarbs += entry.carbs;
      currentFats += entry.fats;
    }

    return {
      'calories': currentCalories,
      'proteins': currentProteins,
      'carbs': currentCarbs,
      'fats': currentFats,
    };
  }

  double _getDailyWaterConsumption(DateTime day) {
    return widget.allWaterEntries
        .where((entry) => isSameDay(entry.timestamp, day))
        .fold(0.0, (sum, item) => sum + item.amount);
  }

  double _getDailyCaloriesBurned(DateTime day) {
    return widget.allActivities
        .where((activity) => isSameDay(activity.timestamp, day))
        .fold(0.0, (sum, item) => sum + item.caloriesBurned);
  }

  Map<String, dynamic> _getEnvironmentalImpactSummary(DateTime day) {
    final List<ScannedProduct> dailyScans =
        widget.allScannedProducts
            .where((product) => isSameDay(product.scannedDate, day))
            .toList();

    if (dailyScans.isEmpty) {
      return {'hasData': false, 'co2_kg': 0.0, 'eco_score_grade': 'N/A'};
    }

    final int goodScores =
        dailyScans
            .where((p) => (p.nutriScore == 'A' || p.nutriScore == 'B'))
            .length;
    final int badScores =
        dailyScans
            .where((p) => (p.nutriScore == 'D' || p.nutriScore == 'E'))
            .length;

    double baseCo2;
    String ecoScoreGrade;

    if (goodScores > badScores * 2) {
      baseCo2 = 3.5;
      ecoScoreGrade = (goodScores >= 3) ? 'A' : 'B';
    } else if (badScores > goodScores * 2) {
      baseCo2 = 9.0;
      ecoScoreGrade = (badScores >= 3) ? 'E' : 'D';
    } else {
      baseCo2 = 6.0;
      ecoScoreGrade = 'C';
    }

    final double co2 = double.parse(
      (baseCo2 * (1.0 + (dailyScans.length - 1) * 0.15)).toStringAsFixed(2),
    );
    return {'hasData': true, 'co2_kg': co2, 'eco_score_grade': ecoScoreGrade};
  }

  int _calculateManualLifestyleScore() {
    final numDailyFoods =
        widget.allFoodEntries
            .where((e) => isSameDay(e.timestamp, _selectedDay!))
            .length;
    final numDailyActivities =
        widget.allActivities
            .where((a) => isSameDay(a.timestamp, _selectedDay!))
            .length;

    final dailyWater = _getDailyWaterConsumption(_selectedDay!);
    final hasFasting = widget.allFastingSessions.any(
      (s) => isSameDay(s.endTime, _selectedDay!),
    );

    if (numDailyFoods == 0 &&
        numDailyActivities == 0 &&
        dailyWater == 0 &&
        !hasFasting) {
      return 0;
    }

    int score = 0;
    score += (numDailyFoods * 5).clamp(0, 30);
    score += (numDailyActivities * 7).clamp(0, 25);

    if (dailyWater >= widget.currentGoals.targetWater) {
      score += 15;
    } else {
      score += (dailyWater / widget.currentGoals.targetWater * 15)
          .toInt()
          .clamp(0, 15);
    }

    final numDailyFasts =
        widget.allFastingSessions
            .where((s) => isSameDay(s.endTime, _selectedDay!))
            .length;
    if (numDailyFasts > 0) score += 10;

    final envSummary = _getEnvironmentalImpactSummary(_selectedDay!);
    if (envSummary['hasData']) {
      final ecoScoreGrade = envSummary['eco_score_grade'];
      if (ecoScoreGrade == 'A') {
        score += 20;
      } else if (ecoScoreGrade == 'B')
        score += 15;
      else if (ecoScoreGrade == 'C')
        score += 10;
      else if (ecoScoreGrade == 'D')
        score += 5;
    }

    return score.clamp(0, 100);
  }

  Map<String, dynamic> _getAILifestyleScore() {
    // Si une véritable analyse IA globale du jour est disponible et qu'on consulte aujourd'hui
    if (_globalAiAnalysisResult != null &&
        (_selectedDay == null || isSameDay(_selectedDay, DateTime.now()))) {
      return {
        'hasData': true,
        'score':
            _globalAiAnalysisResult!['score'] ??
            _calculateManualLifestyleScore(),
        'comment': _globalAiAnalysisResult!['comment'] ?? "Aucun commentaire.",
        'reliability': '95', // L'IA DeepSeek est très fiable
        'isRealAI': true,
      };
    }

    final manualScore = _calculateManualLifestyleScore();
    if (manualScore == 0) {
      return {
        'hasData': false,
        'score': 0,
        'comment': AppLocalizations.of(context)!.dashboardAddDataForAnalysis,
        'reliability': '0',
        'isRealAI': false,
      };
    }

    // Affichage d'un conseil générique en attendant la vraie IA
    String genericComment;
    if (manualScore > 80) {
      genericComment =
          "Excellent ! Vos indicateurs récents sont très positifs.";
    } else if (manualScore > 60)
      genericComment =
          "Bon niveau. Quelques ajustements pourraient vous faire progresser.";
    else if (manualScore > 40)
      genericComment =
          "Niveau moyen. Essayez d'améliorer votre alimentation ou activité.";
    else
      genericComment =
          "Attention, vos données indiquent qu'un meilleur suivi serait bénéfique.";

    return {
      'hasData': true,
      'score': manualScore,
      'comment': genericComment,
      'reliability': 'Basée sur un calcul basique.',
      'isRealAI': false,
    };
  }

  Future<void> _generateGlobalAIAnalysis() async {
    final manualScore = _calculateManualLifestyleScore();
    if (manualScore == 0) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              "Oups, veuillez ajouter quelques données (repas, eau, etc.) avant de lancer l'analyse IA.",
            ),
          ),
        );
      return;
    }

    if (!widget.isPremiumUser) {
      final dailyCalls = await widget.usageTrackerService.getAiApiCallCount();
      if (dailyCalls >= widget.usageTrackerService.aiLimit) {
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                "Limite d'appels IA atteinte pour aujourd'hui. Passez Premium !",
              ),
              backgroundColor: Colors.red,
            ),
          );
        return;
      }
    }

    setState(() => _isAnalyzingGlobal = true);

    try {
      // Construction d'un prompt exhaustif
      final info = widget.userProfile;
      final profileStr =
          info != null
              ? "${info.age} ans, ${info.gender}, ${info.weight}kg pour ${info.height}cm."
              : "Profil non renseigné.";
      final goalStr = widget.currentGoals.weightGoalType;

      // Extraction de toutes les données du jour pour les envoyer à l'IA
      final dailyNutritionSummary = _getDailyNutritionSummary(
        _selectedDay ?? DateTime.now(),
      );
      final dailyWaterActivity = _getDailyWaterConsumption(
        _selectedDay ?? DateTime.now(),
      );
      final caloriesBurned = _getDailyCaloriesBurned(
        _selectedDay ?? DateTime.now(),
      );

      final activeFast = await _getActiveFastingData();
      if (!mounted) return;
      final String fastingStateStr =
          activeFast != null
              ? "En cours jusqu'à ${DateFormat('HH:mm').format(activeFast['endTime'] as DateTime)}"
              : AppLocalizations.of(context)!.fastingNoActive;

      final String prompt = '''
      Tu es l'IA globale de l'application de santé. Tu croises toutes les données de l'utilisateur pour lui fournir un bilan quotidien pointu.
      
      PROFIL: $profileStr
      OBJECTIF ACTUEL: $goalStr (Calories visées: ${widget.currentGoals.targetCalories} kcal)
      
      BILAN DU JOUR (CROSS-ONGLETS) :
      - Nutrition : ${dailyNutritionSummary['calories']?.toInt()} kcal consommées (Protéines: ${dailyNutritionSummary['proteins']?.toInt()}g, Glucides: ${dailyNutritionSummary['carbs']?.toInt()}g, Lipides: ${dailyNutritionSummary['fats']?.toInt()}g)
      - Eau bue : $dailyWaterActivity Litres sur un objectif de ${widget.currentGoals.targetWater}L
      - Sport/Activité : $caloriesBurned kcal brûlées
      - Jeûne : $fastingStateStr
      
      CONSIGNES STRICTES:
      - Sois TRÈS CONCIS : maximum 2 à 3 phrases courtes (45 mots maximum au total).
      - Résume le point fort du jour + 1 action concrète pour demain.
      - Donne une note globale sur 100 juste et réaliste.
      
      Retourne un JSON strict comme ceci:
      {
         "score": <entier_entre_0_et_100>,
         "comment": "<2 à 3 phrases courtes maximum>"
      }
      ''';

      final result = await SL.aiService.fetchJSONResponse(
        prompt: prompt,
        temperature: 0.6,
      );

      if (result != null) {
        if (mounted) {
          setState(() {
            _globalAiAnalysisResult = result;
          });
        }
        await _saveGlobalAiAnalysis(result);
      } else {
        throw Exception('Réponse IA vide');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AIService.formatErrorMessage(
                e,
                fallback: AppLocalizations.of(context)!.dashboardAiError('$e'),
              ),
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isAnalyzingGlobal = false);
    }
  }

  // NOUVELLE FONCTIONNALITÉ: Génération du défi quotidien par l'IA
  Future<void> _generateDailyChallengeWithAI() async {
    if (!widget.isPremiumUser) {
      final dailyCalls = await widget.usageTrackerService.getAiApiCallCount();
      if (dailyCalls >= widget.usageTrackerService.aiLimit) {
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                AppLocalizations.of(context)!.dashboardAiLimitToday,
              ),
              backgroundColor: Colors.red,
            ),
          );
        return;
      }
    }

    setState(() => _isLoadingDailyChallenge = true);

    try {
      final info = widget.userProfile;
      final profileStr =
          info != null ? "${info.age} ans, ${info.gender}" : "Inconnu";
      final goalStr = widget.currentGoals.weightGoalType;

      final String prompt = '''
      Tu es un coach sportif et bien-être motivant. Rédige en français parfait, fluide, soigné et direct (sans aucune faute ni répétition).
      Profil : $profileStr, Objectif : $goalStr.
      
      Propose un UNIQUE défi quotidien bien-être / santé, réalisable aujourd'hui en moins de 5 minutes.
      Exemples de formats attendus :
      - "Boire 1 grand verre d'eau citronnée au réveil"
      - "Faire 15 flexions de jambes avant le déjeuner"
      - "Remplacer le dessert sucré par une pomme ou une poire"
      - "Prendre les escaliers au lieu de l'ascenseur toute la journée"
      
      Retourne STRICTEMENT du JSON valide au format suivant :
      {
        "title": "Titre court, clair et motivant",
        "description": "Consigne simple et précise en 1 ou 2 phrases concrètes",
        "difficulty": "Facile, Moyen ou Difficile"
      }
      ''';

      // ✅ Baisse de la température de 0.8 à 0.4 pour garantir une grammaire et un français impeccables
      final result = await SL.aiService.fetchJSONResponse(
        prompt: prompt,
        temperature: 0.4,
      );

      if (result != null) {
        if (mounted) {
          setState(() {
            _dailyChallengeResult = result;
            _isDailyChallengeCompleted = false;
          });
        }
        await _saveDailyChallengeState();
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              SL.aiService.lastErrorMessage?.isNotEmpty == true
                  ? SL.aiService.lastErrorMessage!
                  : AppLocalizations.of(context)!.aiErrorNetworkOrMaintenance,
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      debugPrint("Erreur création défi: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AIService.formatErrorMessage(e)),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoadingDailyChallenge = false);
    }
  }

  Widget _heroStatPill(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: Colors.white.withValues(alpha: 0.92)),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final dailyNutritionSummary = _getDailyNutritionSummary(_selectedDay!);
    final dailyWaterConsumption = _getDailyWaterConsumption(_selectedDay!);
    final dailyCaloriesBurned = _getDailyCaloriesBurned(_selectedDay!);
    final loc = AppLocalizations.of(context);
    final envSummary = _getEnvironmentalImpactSummary(_selectedDay!);
    final aiLifestyleData = _getAILifestyleScore();
    final manualLifestyleScore = _calculateManualLifestyleScore();
    // NOUVEAU: Récupération des données hebdomadaires
    final weeklyEnergyData = _getWeeklyEnergyExpenditure();
    final goalAdherenceData = _getGoalAdherence();

    final int consumedCalories = dailyNutritionSummary['calories']!.toInt();
    final int targetCalories = widget.currentGoals.targetCalories;
    final int netCalories = consumedCalories - dailyCaloriesBurned.toInt();

    final FastingSession? activeFastingSession = widget.allFastingSessions
        .firstWhereOrNull(
          (session) =>
              session.startTime.isBefore(DateTime.now()) &&
              session.endTime.isAfter(DateTime.now()),
        );

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final double calorieRatio =
        targetCalories > 0
            ? (consumedCalories / targetCalories).clamp(0.0, 1.0)
            : 0.0;

    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          // En-tête héro moderne : date, kcal net, jauge & scanner
          AnimatedEntrance(
            child: Container(
              margin: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(28),
                gradient: LinearGradient(
                  colors:
                      isDark
                          ? [
                            const Color(0xFF0F3D3E),
                            const Color(0xFF134E4A),
                            const Color(0xFF1E293B),
                          ]
                          : [
                            AppTheme.primaryLight,
                            const Color(0xFF0F766E),
                            const Color(0xFF0E7490),
                          ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.primaryLight.withValues(
                      alpha: isDark ? 0.2 : 0.28,
                    ),
                    blurRadius: 20,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      DateFormat(
                        'EEEE d MMMM',
                        Localizations.localeOf(context).toString(),
                      ).format(_selectedDay!),
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    '$netCalories kcal',
                    style: theme.textTheme.displaySmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    loc?.netCalories ??
                        AppLocalizations.of(context)!.netCalories,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: Colors.white.withValues(alpha: 0.8),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _heroStatPill(
                        Icons.restaurant_rounded,
                        '$consumedCalories ${loc?.consumed ?? AppLocalizations.of(context)!.consumed}',
                      ),
                      const SizedBox(width: 10),
                      _heroStatPill(
                        Icons.local_fire_department_rounded,
                        '${dailyCaloriesBurned.toInt()} ${loc?.burned ?? AppLocalizations.of(context)!.burned}',
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  AnimatedProgressBar(
                    value: calorieRatio,
                    height: 8,
                    color: Colors.white,
                    backgroundColor: Colors.white.withValues(alpha: 0.2),
                  ),
                  const SizedBox(height: 18),
                  ScaleTap(
                    onTap: () => widget.onScanProduct('from_dashboard_fab'),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.qr_code_scanner_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            loc?.scanProduct ??
                                AppLocalizations.of(context)!.scanProduct,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AnimatedEntrance(
                  delay: const Duration(milliseconds: 60),
                  child: _buildCalendar(),
                ),
                const SizedBox(height: 20),
                // Le défi du jour généré par IA
                AnimatedEntrance(
                  delay: const Duration(milliseconds: 110),
                  child: _buildDailyChallengeCard(context),
                ),
                const SizedBox(height: 20),
                // Suivi du programme
                AnimatedEntrance(
                  delay: const Duration(milliseconds: 150),
                  child: _buildGoalAdherenceCard(
                    context,
                    percentage: goalAdherenceData['percentage'],
                    delayDays: goalAdherenceData['delayDays'],
                    message: goalAdherenceData['message'],
                    goalReached: goalAdherenceData['goalReached'] ?? false,
                  ),
                ),
                const SizedBox(height: 24),
                ModernSectionHeader(
                  title:
                      loc?.dailyRecap ??
                      AppLocalizations.of(context)!.dailyRecap,
                  icon: Icons.insights_rounded,
                ),
                _buildDailyRecapCard(
                  context: context,
                  caloriesConsumed: consumedCalories,
                  caloriesBurned: dailyCaloriesBurned.toInt(),
                  waterConsumed: dailyWaterConsumption,
                  waterTarget: widget.currentGoals.targetWater,
                  ecoScoreGrade: envSummary['eco_score_grade'],
                ),
                const SizedBox(height: 20),
                _buildWeeklyExpenditureCard(context, weeklyEnergyData),
                const SizedBox(height: 24),
                ModernSectionHeader(
                  title:
                      loc?.nutritionalProgress ??
                      AppLocalizations.of(context)!.nutritionalProgress,
                  icon: Icons.pie_chart_rounded,
                ),
                _buildCaloriesProgressCard(
                  context,
                  consumedCalories,
                  targetCalories,
                ),
                const SizedBox(height: 12),
                _buildMacrosGraphCard(
                  context,
                  dailyNutritionSummary['proteins']!,
                  widget.currentGoals.targetProteins,
                  dailyNutritionSummary['carbs']!,
                  widget.currentGoals.targetCarbs,
                  dailyNutritionSummary['fats']!,
                  widget.currentGoals.targetFats,
                ),
                const SizedBox(height: 24),
                ModernSectionHeader(
                  title: AppLocalizations.of(context)!.dashboardGoalsAndImpact,
                  icon: Icons.eco_rounded,
                  iconColor: AppTheme.ecoColor,
                ),
                const SizedBox(height: 16),
                _buildWeightGoalCard(context),
                const SizedBox(height: 16),
                _buildImpactCard(context, envSummary),
                const SizedBox(height: 16),
                ValueListenableBuilder<FastingSession?>(
                  valueListenable: activeFastingNotifier,
                  builder:
                      (context, activeFromPrefs, _) => _buildFastingSummaryCard(
                        context,
                        activeFromPrefs ?? activeFastingSession,
                      ),
                ),
                const SizedBox(height: 24),
                _buildLifestyleScoreCard(
                  context: context,
                  hasData: aiLifestyleData['hasData'],
                  aiScore: aiLifestyleData['score'],
                  aiComment: aiLifestyleData['comment'],
                  aiReliability: aiLifestyleData['reliability'],
                  manualScore: manualLifestyleScore,
                  isRealAI: aiLifestyleData['isRealAI'] ?? false,
                ),
              ],
            ),
          ),
          const SizedBox(height: 80),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_dashboard',
        onPressed: widget.onViewScanHistory,
        icon: const Icon(Icons.history),
        label: Text(AppLocalizations.of(context)!.scanHistory),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
    );
  }

  // NOUVELLE FONCTIONNALITÉ: Le widget du Défi du Jour Gamifié
  Widget _buildDailyChallengeCard(BuildContext context) {
    if (_dailyChallengeResult == null && !_isLoadingDailyChallenge) {
      return Card(
        elevation: 4.0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        color: Colors.purple.withValues(alpha: 0.1),
        child: InkWell(
          onTap: _generateDailyChallengeWithAI,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: Colors.purple.shade100,
                  radius: 25,
                  child: const Icon(Icons.flash_on, color: Colors.purple),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppLocalizations.of(context)!.dailyChallenge,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.purple,
                        ),
                      ),
                      Text(
                        AppLocalizations.of(
                          context,
                        )!.dashboardClickToGenerateChallenge,
                        style: TextStyle(
                          color: Color(0xFF6A1B9A), // purple.shade800
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.arrow_forward_ios, color: Colors.purple),
              ],
            ),
          ),
        ),
      );
    }

    if (_isLoadingDailyChallenge) {
      return Card(
        elevation: 4.0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.all(32.0),
          child: Center(
            child: Column(
              children: [
                const CircularProgressIndicator(color: Colors.purple),
                const SizedBox(height: 16),
                Text(
                  AppLocalizations.of(context)!.dashboardAiPreparingChallenge,
                  style: const TextStyle(color: Colors.grey),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final title =
        _dailyChallengeResult!['title'] ??
        AppLocalizations.of(context)!.dashboardMysteryChallenge;
    final desc = _dailyChallengeResult!['description'] ?? "";
    final diff = _dailyChallengeResult!['difficulty'] ?? "Moyen";

    return AnimatedContainer(
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeInOut,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          colors:
              _isDailyChallengeCompleted
                  ? [Colors.green.shade400, Colors.green.shade600]
                  : [Colors.purple.shade400, Colors.purple.shade700],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: const [
          BoxShadow(
            color: Colors.black26,
            offset: Offset(0, 4),
            blurRadius: 10,
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(
                      _isDailyChallengeCompleted
                          ? Icons.emoji_events
                          : Icons.local_fire_department,
                      color: Colors.amber,
                      size: 28,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      AppLocalizations.of(context)!.dashboardDailyChallenge,
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black26,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    diff,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              desc,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15,
                height: 1.3,
              ),
            ),
            const SizedBox(height: 20),
            Center(
              child: ElevatedButton.icon(
                onPressed:
                    _isDailyChallengeCompleted
                        ? null
                        : () async {
                          setState(() {
                            _isDailyChallengeCompleted = true;
                          });
                          await _saveDailyChallengeState();
                          if (!mounted) return;
                          if (mounted)
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  AppLocalizations.of(
                                    context,
                                  )!.dashboardChallengeDoneToast,
                                ),
                                backgroundColor: Colors.green,
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                        },
                icon: Icon(
                  _isDailyChallengeCompleted ? Icons.check_circle : Icons.done,
                ),
                label: Text(
                  _isDailyChallengeCompleted
                      ? AppLocalizations.of(context)!.dashboardChallengeDone
                      : "Je l'ai fait !",
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor:
                      _isDailyChallengeCompleted
                          ? Colors.green
                          : Colors.purple.shade700,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 12,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGoalAdherenceCard(
    BuildContext context, {
    required double percentage,
    required int delayDays,
    required String message,
    bool goalReached = false,
  }) {
    Color progressColor;
    if (goalReached) {
      progressColor = Colors.green.shade600;
    } else if (percentage >= 85) {
      progressColor = Colors.blue.shade600;
    } else if (percentage >= 50) {
      progressColor = Colors.orange.shade600;
    } else {
      progressColor = Colors.red.shade600;
    }

    return Card(
      elevation: 4.0,
      color: progressColor.withOpacity(0.1),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  goalReached
                      ? Icons.workspace_premium
                      : Icons.flag_circle_outlined,
                  color: progressColor,
                  size: 28,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    "Progression vers l'objectif",
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              message,
              style: TextStyle(
                fontSize: 15,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: LinearProgressIndicator(
                    value: percentage / 100,
                    minHeight: 10,
                    backgroundColor:
                        Theme.of(context).brightness == Brightness.dark
                            ? Colors.grey.shade700
                            : Colors.grey.shade300,
                    valueColor: AlwaysStoppedAnimation<Color>(progressColor),
                    borderRadius: BorderRadius.circular(5),
                  ),
                ),
                const SizedBox(width: 16),
                Text(
                  "${percentage.toStringAsFixed(0)}%",
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: progressColor,
                  ),
                ),
              ],
            ),
            if (goalReached)
              Padding(
                padding: const EdgeInsets.only(top: 16.0),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      _proposeNewGoalWithAI(context);
                    },
                    icon: const Icon(Icons.auto_awesome),
                    label: Text(
                      AppLocalizations.of(context)!.profileDeduceGoalAi,
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green.shade600,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _proposeNewGoalWithAI(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (routeContext) => GoalsTab(
              currentGoals: widget.currentGoals,
              userProfile: widget.userProfile,
              updateGoals: (newGoals) async {
                if (widget.onUpdateGoals != null) {
                  await widget.onUpdateGoals!(newGoals);
                } else {
                  await FirestoreService(
                    userId: FirebaseAuth.instance.currentUser?.uid,
                  ).updateDailyGoals(newGoals);
                }
                if (routeContext.mounted) {
                  Navigator.of(routeContext).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        AppLocalizations.of(context)!.profileGoalsUpdated,
                      ),
                      backgroundColor: Colors.green,
                    ),
                  );
                }
              },
              allWeightEntries: widget.allWeightEntries,
              isPremiumUser: widget.isPremiumUser,
              usageTrackerService: widget.usageTrackerService,
            ),
      ),
    );
  }

  Widget _buildCalendar() {
    return Card(
      elevation: 4.0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.0)),
      child: Padding(
        padding: const EdgeInsets.all(8.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8.0, 6.0, 8.0, 0),
              child: Row(
                children: [
                  Icon(
                    Icons.history,
                    size: 18,
                    color: Theme.of(context).primaryColor,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    AppLocalizations.of(context)!.dashboardDailyHistory,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8.0, 4.0, 8.0, 4.0),
              child: Text(
                AppLocalizations.of(context)!.dashboardTouchDayHint,
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              ),
            ),
            TableCalendar(
              locale: Localizations.maybeLocaleOf(context)?.toString(),
              firstDay: DateTime.utc(2020, 1, 1),
              lastDay: DateTime.utc(2030, 12, 31),
              focusedDay: _focusedDay,
              selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
              onDaySelected: (selectedDay, focusedDay) {
                setState(() {
                  _selectedDay = selectedDay;
                  _focusedDay = focusedDay;
                });
              },
              onPageChanged: (focusedDay) {
                setState(() {
                  _focusedDay = focusedDay;
                  // Sélectionne automatiquement le 1er jour du nouveau mois affiché
                  _selectedDay = focusedDay;
                });
                widget.onMonthChanged(
                  DateTime(focusedDay.year, focusedDay.month, 1),
                );
              },
              calendarStyle: CalendarStyle(
                todayDecoration: BoxDecoration(
                  color: Colors.grey.shade400,
                  shape: BoxShape.circle,
                ),
                selectedDecoration: BoxDecoration(
                  color: Theme.of(context).primaryColor,
                  shape: BoxShape.circle,
                ),
                weekendTextStyle: TextStyle(color: Colors.red.shade400),
                outsideTextStyle: TextStyle(color: Colors.grey.shade400),
              ),
              headerStyle: HeaderStyle(
                formatButtonVisible: false,
                titleCentered: true,
                titleTextStyle: Theme.of(context).textTheme.titleLarge!,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // placeholder to separate from menu planning's _buildCalendar

  Widget _buildDailyRecapCard({
    required BuildContext context,
    required int caloriesConsumed,
    required int caloriesBurned,
    required double waterConsumed,
    required double waterTarget,
    required String? ecoScoreGrade,
  }) {
    Color waterColor =
        waterConsumed >= waterTarget
            ? Colors.blue.shade700
            : Colors.lightBlue.shade300;
    String waterStatus =
        waterConsumed >= waterTarget
            ? AppLocalizations.of(context)!.fastingGoalReached
            : 'Manque ${(waterTarget - waterConsumed).toStringAsFixed(1)} L';

    Color ecoColor = Colors.grey;
    if (ecoScoreGrade != null) {
      switch (ecoScoreGrade) {
        case 'A':
          ecoColor = Colors.green.shade600;
          break;
        case 'B':
          ecoColor = Colors.lightGreen.shade600;
          break;
        case 'C':
          ecoColor = Colors.orange.shade600;
          break;
        case 'D':
          ecoColor = Colors.deepOrange.shade600;
          break;
        case 'E':
          ecoColor = Colors.red.shade600;
          break;
      }
    }

    return Card(
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppLocalizations.of(context)!.dashboardDaySummary,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const Divider(height: 24),
            _RecapItem(
              icon: Icons.fastfood,
              label: AppLocalizations.of(context)!.caloriesConsumed,
              value: '$caloriesConsumed kcal',
              color: Theme.of(context).colorScheme.primary,
            ),
            _RecapItem(
              icon: Icons.local_fire_department,
              label: AppLocalizations.of(context)!.caloriesBurned,
              value: '$caloriesBurned kcal',
              color: Colors.orange.shade700,
            ),
            _RecapItem(
              icon: Icons.water_drop,
              label: AppLocalizations.of(context)!.waterConsumption,
              value:
                  '${waterConsumed.toStringAsFixed(1)} L sur ${waterTarget.toStringAsFixed(1)} L',
              color: waterColor,
              subtext: waterStatus,
              onTap: () async {
                double? amount = await _showAddWaterDialog(context);
                if (amount != null && amount > 0) {
                  widget.addWaterEntry(
                    WaterEntry(timestamp: _selectedDay!, amount: amount),
                  );
                }
              },
            ),
            _RecapItem(
              icon: Icons.eco,
              label: 'Eco-Score Quotidien',
              value: ecoScoreGrade ?? 'N/A',
              color: ecoColor,
            ),
          ],
        ),
      ),
    );
  }

  // NOUVEAU: Widget pour la carte de dépense énergétique hebdomadaire
  Widget _buildWeeklyExpenditureCard(
    BuildContext context,
    Map<String, double> weeklyData,
  ) {
    final loc = AppLocalizations.of(context);
    final double burned = weeklyData['burned']!;
    final double goal = weeklyData['goal']!;
    final double progress = (goal > 0) ? (burned / goal).clamp(0.0, 1.0) : 0.0;

    return Card(
      elevation: 4.0,
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              loc?.weeklyExpenditure ??
                  AppLocalizations.of(context)!.weeklyExpenditure,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(
                  Icons.local_fire_department_outlined,
                  color: Colors.orange.shade700,
                  size: 28,
                ),
                const SizedBox(width: 12),
                Text(
                  "${burned.toStringAsFixed(0)} / ${goal.toStringAsFixed(0)} kcal",
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: progress,
              minHeight: 10,
              backgroundColor: Colors.grey.shade300,
              valueColor: AlwaysStoppedAnimation<Color>(
                progress >= 1.0
                    ? Colors.green.shade600
                    : Colors.orange.shade600,
              ),
              borderRadius: BorderRadius.circular(5),
            ),
          ],
        ),
      ),
    );
  }

  Future<double?> _showAddWaterDialog(BuildContext context) async {
    return showDialog<double>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: Text(
              AppLocalizations.of(context)!.dashboardAddWater,
              textAlign: TextAlign.center,
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    ElevatedButton.icon(
                      icon: const Icon(Icons.local_drink, color: Colors.blue),
                      label: const Text('+ 250 ml'),
                      onPressed: () => Navigator.pop(ctx, 0.25),
                    ),
                    ElevatedButton.icon(
                      icon: const Icon(Icons.water_drop, color: Colors.blue),
                      label: const Text('+ 500 ml'),
                      onPressed: () => Navigator.pop(ctx, 0.5),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                TextButton(
                  onPressed: () => Navigator.pop(ctx, 1.0),
                  child: Text(AppLocalizations.of(context)!.dashboardAdd1Liter),
                ),
              ],
            ),
          ),
    );
  }

  Widget _buildCaloriesProgressCard(
    BuildContext context,
    int current,
    int goal,
  ) {
    final loc = AppLocalizations.of(context);
    final rawPercentage = (goal > 0) ? (current / goal) : 0.0;
    final percentage = rawPercentage.clamp(0.0, 1.0);
    return Card(
      elevation: 4.0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.0)),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          children: [
            Text(
              loc?.calories ?? AppLocalizations.of(context)!.caloriesDailyTitle,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: 150,
              height: 150,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CircularProgressIndicator(
                    value: percentage,
                    strokeWidth: 12,
                    backgroundColor: Colors.grey.shade300,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      rawPercentage > 1.0
                          ? Colors.red.shade600
                          : Colors.green.shade600,
                    ),
                  ),
                  Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '$current',
                          style: Theme.of(context).textTheme.headlineMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          '${loc?.onTarget ?? AppLocalizations.of(context)!.onTarget} $goal kcal',
                          style: const TextStyle(color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMacrosGraphCard(
    BuildContext context,
    double p,
    double pGoal,
    double c,
    double cGoal,
    double f,
    double fGoal,
  ) {
    final loc = AppLocalizations.of(context);
    return Card(
      elevation: 4.0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.0)),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              loc?.macronutrients ??
                  AppLocalizations.of(context)!.macronutrients,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 20),
            _MacroProgressIndicator(
              label: loc?.proteins ?? AppLocalizations.of(context)!.proteins,
              currentValue: p,
              goalValue: pGoal,
              color: Colors.blue.shade600,
            ),
            const SizedBox(height: 16),
            _MacroProgressIndicator(
              label: loc?.carbs ?? AppLocalizations.of(context)!.carbs,
              currentValue: c,
              goalValue: cGoal,
              color: Colors.orange.shade600,
            ),
            const SizedBox(height: 16),
            _MacroProgressIndicator(
              label: loc?.fats ?? AppLocalizations.of(context)!.fats,
              currentValue: f,
              goalValue: fGoal,
              color: Colors.purple.shade600,
            ),
          ],
        ),
      ),
    );
  }

  // MODIFIÉ: Carte d'objectif de poids pour inclure la projection
  Widget _buildWeightGoalCard(BuildContext context) {
    final sortedWeights = List<WeightEntry>.from(widget.allWeightEntries)
      ..sort((a, b) => a.date.compareTo(b.date));
    final double currentWeight =
        sortedWeights.isNotEmpty
            ? sortedWeights.last.weight
            : (widget.userProfile?.weight ?? 70.0);
    final targetWeight = widget.currentGoals.targetWeight;
    final String goalType = widget.currentGoals.weightGoalType;
    final String timeProjection = _getGoalTimeProjection();

    String goalText;
    Color goalColor;
    IconData goalIcon;

    if (goalType == 'lose') {
      goalText = 'Perte de poids';
      goalColor = Colors.red.shade600;
      goalIcon = Icons.arrow_downward;
    } else if (goalType == 'gain') {
      goalText = 'Prise de muscle';
      goalColor = Colors.blue.shade600;
      goalIcon = Icons.fitness_center;
    } else {
      goalText = 'Maintien';
      goalColor = Colors.green.shade600;
      goalIcon = Icons.balance;
    }

    return Card(
      elevation: 4.0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.0)),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(goalIcon, color: goalColor),
                const SizedBox(width: 10),
                Text(
                  AppLocalizations.of(context)!.mainGoalWithLabel(goalText),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ],
            ),
            const Divider(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _ImpactStat(
                  score: currentWeight.toStringAsFixed(1),
                  label: 'Actuel (kg)',
                  color: Colors.grey.shade700,
                ),
                Icon(
                  Icons.arrow_right_alt,
                  color: Colors.grey.shade400,
                  size: 30,
                ),
                _ImpactStat(
                  score: targetWeight.toStringAsFixed(1),
                  label: 'Cible (kg)',
                  color: goalColor,
                ),
              ],
            ),
            const SizedBox(height: 16),
            Center(
              child: Chip(
                avatar: const Icon(
                  Icons.timelapse,
                  color: Colors.white,
                  size: 20,
                ),
                label: Text(
                  timeProjection,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                backgroundColor: Colors.blue.shade400,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildImpactCard(
    BuildContext context,
    Map<String, dynamic> envSummary,
  ) {
    if (envSummary['hasData'] == false) {
      return Card(
        elevation: 4.0,
        color: Colors.grey.shade200,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16.0),
        ),
        child: const Padding(
          padding: EdgeInsets.all(20.0),
          child: Center(
            child: Text(
              "Scannez des produits pour voir votre impact environnemental journalier.",
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, color: Colors.grey),
            ),
          ),
        ),
      );
    }

    final String ecoScoreGrade = envSummary['eco_score_grade'];
    final double co2 = envSummary['co2_kg'];
    String impactMessage;
    Color impactColor;

    switch (ecoScoreGrade) {
      case 'A':
        impactMessage =
            "Excellent ! Votre consommation a un très faible impact environnemental.";
        impactColor = Colors.green.shade600;
        break;
      case 'B':
        impactMessage =
            "Bon travail ! L'impact de votre consommation est faible.";
        impactColor = Colors.lightGreen.shade600;
        break;
      case 'C':
        impactMessage =
            "Moyen. Des améliorations sont possibles pour réduire votre empreinte.";
        impactColor = Colors.orange.shade600;
        break;
      case 'D':
        impactMessage =
            "Élevé. Il serait bénéfique de revoir vos choix pour l'environnement.";
        impactColor = Colors.deepOrange.shade600;
        break;
      case 'E':
        impactMessage =
            "Très élevé. Un effort important est nécessaire pour réduire votre impact.";
        impactColor = Colors.red.shade600;
        break;
      default:
        impactMessage = "Impossible d'évaluer l'impact pour ce jour.";
        impactColor = Colors.grey.shade600;
        break;
    }

    return Card(
      elevation: 4.0,
      color: impactColor.withOpacity(0.1),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.0)),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Impact Environnemental Journalier',
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(color: impactColor),
            ),
            const SizedBox(height: 12),
            Text(
              impactMessage,
              style: TextStyle(color: impactColor.darken(0.2), height: 1.4),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _ImpactStat(
                  score: ecoScoreGrade,
                  label: AppLocalizations.of(context)!.dashboardEcoScoreDay,
                  color: impactColor,
                ),
                _ImpactStat(
                  score: co2.toStringAsFixed(1),
                  label: 'kg CO₂eq / jour',
                  color: impactColor,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFastingSummaryCard(
    BuildContext context,
    FastingSession? activeFastingSession,
  ) {
    Widget activeFastingWidget = const SizedBox.shrink();
    if (activeFastingSession != null) {
      final Duration remainingTime = activeFastingSession.endTime.difference(
        DateTime.now(),
      );
      final bool isOverTime =
          remainingTime.isNegative; // ✅ CORRECTION : Détection du dépassement

      activeFastingWidget = Column(
        children: [
          _RecapItem(
            icon: isOverTime ? Icons.warning_amber_rounded : Icons.timer,
            label:
                isOverTime
                    ? AppLocalizations.of(context)!.fastingOvertimeTitle
                    : AppLocalizations.of(context)!.fastingActive,
            value:
                isOverTime
                    ? AppLocalizations.of(
                      context,
                    )!.fastingOvertimeBy(_formatDuration(remainingTime.abs()))
                    : _formatDuration(remainingTime),
            color: isOverTime ? Colors.red : Colors.lightGreen.shade700,
            subtext: AppLocalizations.of(context)!.fastingStartedOn(
              DateFormat(
                'd MMM HH:mm',
                Localizations.maybeLocaleOf(context)?.toString(),
              ).format(activeFastingSession.startTime),
            ),
          ),
          const Divider(height: 16),
        ],
      );
    }

    final List<FastingSession> recentSessions =
        widget.allFastingSessions
            .where(
              (session) => session.endTime.isAfter(
                DateTime.now().subtract(const Duration(days: 7)),
              ),
            )
            .toList();

    if (recentSessions.isEmpty && activeFastingSession == null) {
      return const SizedBox.shrink();
    }

    Duration longestFast = Duration.zero;
    Duration totalFastDuration = Duration.zero;
    int sessionsMetTarget = 0;

    for (var session in recentSessions) {
      if (session.duration > longestFast) {
        longestFast = session.duration;
      }
      totalFastDuration += session.duration;
      if (session.isTargetReached) {
        sessionsMetTarget++;
      }
    }
    final Duration averageFast =
        recentSessions.isNotEmpty
            ? totalFastDuration ~/ recentSessions.length
            : Duration.zero;

    return Card(
      elevation: 4.0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.0)),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppLocalizations.of(context)!.fastingSummaryTitle,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const Divider(height: 24),
            activeFastingWidget,
            if (recentSessions.isNotEmpty) ...[
              Text(
                AppLocalizations.of(context)!.dashboardLast7Days,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _ImpactStat(
                    score: '${recentSessions.length}',
                    label: AppLocalizations.of(context)!.fastingSessions,
                    color: Colors.blue.shade600,
                  ),
                  _ImpactStat(
                    score: _formatDuration(averageFast),
                    label: AppLocalizations.of(context)!.intensityMedium,
                    color: Colors.blue.shade600,
                  ),
                  _ImpactStat(
                    score: _formatDuration(longestFast),
                    label: AppLocalizations.of(context)!.dashboardLongestStreak,
                    color: Colors.blue.shade600,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _RecapItem(
                icon: Icons.check_circle_outline,
                label: AppLocalizations.of(context)!.fastingGoalsReached,
                value: '$sessionsMetTarget / ${recentSessions.length}',
                color:
                    sessionsMetTarget == recentSessions.length
                        ? Colors.green
                        : Colors.orange,
              ),
            ] else if (activeFastingSession == null) ...[
              Center(
                child: Text(
                  AppLocalizations.of(context)!.fastingNoRecent,
                  style: TextStyle(color: Colors.grey),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _formatDuration(Duration d) {
    if (d.isNegative) return "0h 0min";
    final hours = d.inHours;
    final minutes = d.inMinutes.remainder(60);
    if (hours > 0) return '${hours}h ${minutes}min';
    if (minutes > 0) return '${minutes}min';
    return '${d.inSeconds}s';
  }

  Widget _buildLifestyleScoreCard({
    required BuildContext context,
    required bool hasData,
    required int aiScore,
    required String aiComment,
    required String aiReliability,
    required int manualScore,
    required bool isRealAI,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (!hasData) {
      return Card(
        elevation: 4.0,
        color:
            isDark
                ? Theme.of(context).colorScheme.surfaceContainerHighest
                : Colors.grey.shade200,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16.0),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Center(
            child: Text(
              AppLocalizations.of(context)!.dashboardAddDataForScore,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                color: isDark ? Colors.grey.shade300 : Colors.grey.shade700,
              ),
            ),
          ),
        ),
      );
    }

    Color scoreColor(int score) {
      if (score > 80) return Colors.green.shade700;
      if (score > 60) return Colors.lightGreen.shade700;
      if (score > 40) return Colors.orange.shade700;
      return Colors.red.shade700;
    }

    return Card(
      elevation: 4.0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.0)),
      color:
          isRealAI
              ? scoreColor(aiScore).withOpacity(0.15)
              : (isDark
                  ? Theme.of(context).colorScheme.surfaceContainerHighest
                  : Colors.grey.shade50),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  isRealAI ? Icons.psychology : Icons.star_border,
                  color:
                      isRealAI ? Colors.purple.shade600 : scoreColor(aiScore),
                  size: 30,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    isRealAI
                        ? 'Bilan Global de l\'IA'
                        : 'Note Quotidienne (Manuel)',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                if (!isRealAI)
                  _isAnalyzingGlobal
                      ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                      : IconButton(
                        icon: const Icon(
                          Icons.auto_awesome,
                          color: Colors.amber,
                        ),
                        onPressed: _generateGlobalAIAnalysis,
                        tooltip:
                            AppLocalizations.of(context)!.dashboardAskAiReview,
                      ),
              ],
            ),
            if (isRealAI)
              Padding(
                padding: const EdgeInsets.only(top: 4.0, bottom: 8.0),
                child: Text(
                  'Note IA: $aiScore/100',
                  style: TextStyle(
                    color:
                        isDark
                            ? Colors.greenAccent.shade200
                            : scoreColor(aiScore).darken(0.1),
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
              ),
            const Divider(height: 20),
            Text(
              aiComment,
              style: TextStyle(
                fontSize: 14.5,
                height: 1.45,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            if (!isRealAI) ...[
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed:
                      _isAnalyzingGlobal ? null : _generateGlobalAIAnalysis,
                  icon: const Icon(Icons.auto_awesome, color: Colors.amber),
                  label: Text(
                    AppLocalizations.of(context)!.dashboardFullAiReview,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _RecapItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final String? subtext;
  final VoidCallback? onTap;

  const _RecapItem({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    this.subtext,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 4.0),
        child: Row(
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: Theme.of(context).textTheme.titleMedium),
                  if (subtext != null)
                    Text(
                      subtext!,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Colors.grey.shade600,
                      ),
                    ),
                ],
              ),
            ),
            Text(
              value,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ActivitiesTab extends StatefulWidget {
  final List<ActivityEntry> activities;
  final Function(ActivityEntry) addActivity;
  final Function(ActivityEntry)? updateActivity;
  final Function(String) deleteActivity;
  final bool isPremiumUser;
  final UsageTrackerService usageTrackerService;
  final DailyGoal currentGoals;
  final UserProfile? userProfile;

  const ActivitiesTab({
    super.key,
    required this.activities,
    required this.addActivity,
    this.updateActivity,
    required this.deleteActivity,
    required this.isPremiumUser,
    required this.usageTrackerService,
    required this.currentGoals,
    this.userProfile,
  });

  @override
  State<ActivitiesTab> createState() => _ActivitiesTabState();
}

class _ActivitiesTabState extends State<ActivitiesTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  final TextEditingController _promptController = TextEditingController();
  DateTime _selectedDate = DateTime.now();
  List<dynamic> _generatedWorkout = [];
  bool _isWorkoutLoading = false;
  bool _isActivityAiLoading = false;

  @override
  void dispose() {
    _promptController.dispose();
    super.dispose();
  }

  // Calcule le début de la semaine (Lundi minuit)
  DateTime get _startOfWeek {
    final now = DateTime.now();
    final todayMidnight = DateTime(now.year, now.month, now.day);
    return todayMidnight.subtract(Duration(days: now.weekday - 1));
  }

  // Calcule les calories brûlées depuis le début de la semaine
  double get _caloriesBurnedThisWeek {
    final start = _startOfWeek;
    return widget.activities
        .where((a) => !a.timestamp.isBefore(start))
        .fold(0.0, (sum, item) => sum + item.caloriesBurned);
  }

  // Fonction pour estimer les calories d'une activité via l'IA
  Future<void> _analyzeActivityWithIA() async {
    if (_promptController.text.isEmpty) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)!.activitiesDescribeRequired,
            ),
            backgroundColor: Colors.orange,
          ),
        );
      return;
    }

    if (!widget.isPremiumUser) {
      final dailyCalls = await widget.usageTrackerService.getAiApiCallCount();
      if (dailyCalls >= widget.usageTrackerService.aiLimit) {
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                "Limite d'appels IA atteinte pour aujourd'hui (version Free).",
              ),
              backgroundColor: Colors.red,
            ),
          );
        return;
      }
    }

    if (!mounted) return;
    setState(() => _isActivityAiLoading = true);

    final userText = _promptController.text.trim();
    final double userWeight = widget.userProfile?.weight ?? 70.0;
    final prompt = '''
    En tant qu'expert coach sportif et physiologiste de l'effort, analyse la description d'activité suivante.
    Description exacte : "$userText".

    Informations utilisateur :
    - Poids : ${userWeight.toStringAsFixed(1)} kg
    - Âge : ${widget.userProfile?.age ?? 30} ans
    - Sexe : ${widget.userProfile?.gender ?? 'male'}
    - Niveau d'activité : ${widget.userProfile?.activityLevel ?? 'moderate'}

    Règles strictes :
    1. Calcule les calories réalistes avec la formule scientifique MET : kcal = MET * poids(kg) * durée(heures).
       Exemples de MET : Marche sur plat modérée = 3.5 MET (~365 kcal pour 90 min à 70 kg), Marche rapide = 4.5 MET, Course modérée = 8.5 MET, Vélo modéré = 6.5 MET, Musculation = 5.0 MET, Natation = 7.0 MET, Yoga = 2.8 MET.
    2. "activity_name" : un nom complet, propre et bien orthographié en français (ne tronque JAMAIS le premier mot).
    3. "activity_type" : choisis EXACTEMENT la bonne catégorie parmi : "Course", "Marche", "Musculation", "Vélo", "Yoga", "Natation", "Autre". Ne mets JAMAIS "Course" si l'utilisateur parle de "marche" ou "randonnée" -> mets "Marche".
    4. "duration_minutes" : durée totale en minutes (ex: "1h30" = 90).

    Réponds UNIQUEMENT en JSON strict :
    {
      "activity_name": "Marche sur plat",
      "estimated_calories": 370,
      "duration_minutes": 90,
      "activity_type": "Marche"
    }
    ''';

    try {
      final result = await SL.aiService.fetchJSONResponse(
        prompt: prompt,
        temperature: 0.2,
      );

      if (result != null) {
        if (!mounted) return;
        final lowerInput = userText.toLowerCase();
        String activityName =
            result['activity_name']?.toString().trim() ??
            AppLocalizations.of(context)!.commonActivity;
        String activityType =
            result['activity_type']?.toString().trim() ?? 'Autre';
        int durationMinutes = safeParseInt(result['duration_minutes']);
        double caloriesBurned = safeParseDouble(result['estimated_calories']);

        // Garde-fous contre les erreurs d'extraction LLM (catégorie, troncature, durée/kcal)
        if (durationMinutes <= 0) {
          final hMatch = RegExp(
            r'(\d+)\s*h(?:\s*(\d+))?',
          ).firstMatch(lowerInput);
          if (hMatch != null) {
            durationMinutes =
                (int.tryParse(hMatch.group(1) ?? '0') ?? 0) * 60 +
                (int.tryParse(hMatch.group(2) ?? '0') ?? 0);
          } else {
            final mMatch = RegExp(r'(\d+)\s*min').firstMatch(lowerInput);
            durationMinutes = int.tryParse(mMatch?.group(1) ?? '') ?? 30;
          }
        }
        if ((lowerInput.contains('marche') || lowerInput.contains('randonn')) &&
            !lowerInput.contains('course') &&
            !lowerInput.contains('courir')) {
          activityType = 'Marche';
          if (activityName.toLowerCase().startsWith('arche')) {
            activityName = 'M$activityName';
          }
        } else if (lowerInput.contains('vélo') ||
            lowerInput.contains('velo') ||
            lowerInput.contains('cycl')) {
          activityType = 'Vélo';
        } else if (lowerInput.contains('natation') ||
            lowerInput.contains('nager')) {
          activityType = 'Natation';
        } else if (lowerInput.contains('yoga')) {
          activityType = 'Yoga';
        } else if (lowerInput.contains('muscu') ||
            lowerInput.contains('fitness')) {
          activityType = 'Musculation';
        }
        // Vérification calorique minimale réaliste (MET >= 2.5 pour marche/yoga)
        final double minRealisticKcal =
            (activityType == 'Marche' ? 3.2 : 2.5) *
            userWeight *
            (durationMinutes / 60.0);
        if (caloriesBurned < minRealisticKcal * 0.75) {
          caloriesBurned = (minRealisticKcal).roundToDouble();
        }

        widget.addActivity(
          ActivityEntry(
            description: activityName,
            caloriesBurned: caloriesBurned,
            duration: Duration(minutes: durationMinutes),
            activityType: activityType,
            timestamp: _selectedDate,
            isAiEstimated: true,
          ),
        );

        final bool isIntense = caloriesBurned > 400;
        SL.expertSystem.adjustFastingWindow(isIntense);

        _promptController.clear();
      } else {
        throw Exception('Réponse IA vide');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AIService.formatErrorMessage(
                e,
                fallback:
                    AppLocalizations.of(context)!.commonServerConnectionError,
              ),
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isActivityAiLoading = false);
      }
    }
  }

  // Fonction pour générer un plan d'entraînement avec l'IA
  Future<void> _generateWorkoutPlanWithIA({
    bool isWeekly = false,
    bool isAtGym = false,
  }) async {
    if (!widget.isPremiumUser) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context)!.subPremiumOnly),
            backgroundColor: Colors.amber,
          ),
        );
      return;
    }

    // AJOUTÉ: Vérification pour s'assurer que le profil est bien chargé
    if (widget.userProfile == null) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              "Le profil utilisateur n'a pas pu être chargé, impossible de générer un plan.",
            ),
            backgroundColor: Colors.red,
          ),
        );
      return;
    }

    setState(() => _isWorkoutLoading = true);

    final prompt = '''
    En tant qu'entraîneur personnel d'élite, crée un plan d'entraînement pour un utilisateur avec le profil suivant :
    - Objectif: ${widget.currentGoals.weightGoalType == 'gain' ? 'Prise de muscle' : (widget.currentGoals.weightGoalType == 'lose' ? 'Perte de poids' : 'Maintien')}
    - Sports aimés: ${widget.userProfile!.likedSports}
    - Sports détestés: ${widget.userProfile!.dislikedSports}

    ${isAtGym ? "ATTENTION : L'utilisateur est ACTUELLEMENT À LA SALLE DE SPORT. Utilise les machines disponibles (poulies, haltères, machines guidées) pour un maximum d'efficacité." : "Équipement disponible: ${widget.userProfile!.gymMode ? 'Salle complète' : widget.userProfile!.availableEquipment.join(', ')}"}

    Tâche : générer un plan détaillé adapté UNIQUEMENT au matériel disponible pour ${isWeekly ? 'la semaine complète (7 jours)' : 'la séance du jour'}.
    Renvoie UNIQUEMENT un JSON strict avec la structure suivante :
    {
      "workout_plan": [
        {
          "day_index": 0,
          "day_name": "Lundi",
          "focus": "Haut du corps",
          "duration_minutes": 45,
          "estimated_calories": 320,
          "exercises": [
            {
              "name": "Pompes",
              "sets": 3,
              "reps": "12",
              "rest_seconds": 60
            }
          ]
        }
      ]
    }
    ''';

    try {
      final result = await SL.aiService.fetchJSONResponse(
        prompt: prompt,
        temperature: 0.7,
      );

      if (result != null) {
        final List<dynamic> plan = result['workout_plan'] ?? [];
        setState(() => _generatedWorkout = plan);
      } else {
        throw Exception('Réponse IA vide');
      }
    } on SocketException {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Pas de connexion internet. Enregistrez manuellement pour l\'instant !',
            ),
            backgroundColor: Colors.red,
          ),
        );
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(
                context,
              )!.commonErrorWithDetails(e.toString()),
            ),
            backgroundColor: Colors.red,
          ),
        );
    } finally {
      if (mounted) {
        setState(() => _isWorkoutLoading = false);
      }
    }
  }

  // Fonction pour ajouter une activité manuellement
  Future<void> _addActivityManually() async {
    final descController = TextEditingController();
    final calController = TextEditingController();
    final durController = TextEditingController();
    final sportNameController = TextEditingController();
    String activityType = 'Course';
    String intensity = 'Moyenne';

    await showDialog(
      context: context,
      builder:
          (ctx) => StatefulBuilder(
            builder: (ctx, setStateBuilder) {
              final l10n = AppLocalizations.of(ctx)!;
              final activityTypeLabels = <String, String>{
                'Course': l10n.activityTypeRunning,
                'Marche': l10n.activityTypeWalking,
                'Musculation': l10n.activityTypeStrength,
                'Vélo': l10n.activityTypeCycling,
                'Yoga': l10n.activityTypeYoga,
                'Natation': l10n.activityTypeSwimming,
                'Autre': l10n.genderOther,
              };
              final intensityLabels = <String, String>{
                'Faible': l10n.intensityLow,
                'Moyenne': l10n.intensityMedium,
                'Élevée': l10n.intensityHigh,
              };
              return AlertDialog(
                title: Text(l10n.activitiesAddManually),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        controller: descController,
                        decoration: InputDecoration(
                          labelText: l10n.activityDescriptionLabel,
                        ),
                      ),
                      DropdownButtonFormField<String>(
                        initialValue: activityType,
                        decoration: InputDecoration(
                          labelText: l10n.activitiesActivityType,
                        ),
                        items:
                            activityTypeLabels.entries
                                .map(
                                  (entry) => DropdownMenuItem(
                                    value: entry.key,
                                    child: Text(entry.value),
                                  ),
                                )
                                .toList(),
                        onChanged:
                            (value) => setStateBuilder(
                              () => activityType = value ?? 'Autre',
                            ),
                      ),
                      if (activityType == 'Autre')
                        TextField(
                          controller: sportNameController,
                          decoration: InputDecoration(
                            labelText: l10n.activitySportNameOptional,
                          ),
                        ),
                      TextField(
                        controller: durController,
                        decoration: InputDecoration(
                          labelText: l10n.durationMinutes,
                        ),
                        keyboardType: TextInputType.number,
                      ),
                      DropdownButtonFormField<String>(
                        initialValue: intensity,
                        items:
                            intensityLabels.entries
                                .map(
                                  (e) => DropdownMenuItem(
                                    value: e.key,
                                    child: Text(e.value),
                                  ),
                                )
                                .toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setStateBuilder(() => intensity = val);
                          }
                        },
                        decoration: InputDecoration(labelText: l10n.intensity),
                      ),
                      TextField(
                        controller: calController,
                        decoration: InputDecoration(
                          labelText: l10n.caloriesBurnedOptional,
                          hintText: l10n.mainAiCalculatedOtherwise,
                        ),
                        keyboardType: TextInputType.number,
                      ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(l10n.cancel),
                  ),
                  ElevatedButton(
                    onPressed: () {
                      final duration = int.tryParse(durController.text);
                      double? calories = parseLocalizedDouble(
                        calController.text,
                      );

                      if (descController.text.trim().isNotEmpty &&
                          duration != null &&
                          duration > 0 &&
                          (calories == null || calories >= 0)) {
                        if (calories == null) {
                          double met = 5.0; // Moyenne
                          if (intensity == 'Faible') {
                            met = 3.5;
                          } else if (intensity == 'Élevée') {
                            met = 6.0;
                          }
                          final userWeight = widget.userProfile?.weight ?? 70.0;
                          calories = met * userWeight * (duration / 60.0);
                        }

                        String finalActivityType = activityType;
                        if (activityType == 'Autre' &&
                            sportNameController.text.isNotEmpty) {
                          finalActivityType = sportNameController.text;
                        }

                        widget.addActivity(
                          ActivityEntry(
                            description: descController.text,
                            caloriesBurned: calories,
                            duration: Duration(minutes: duration),
                            activityType: finalActivityType,
                            timestamp: _selectedDate,
                          ),
                        );

                        // 🚀 AJUSTEMENT DU JEÛNE SI SPORT INTENSE
                        bool isIntense = calories > 400;
                        SL.expertSystem.adjustFastingWindow(isIntense);

                        Navigator.pop(ctx);
                      } else {
                        if (mounted)
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(l10n.activitiesFillRequired),
                              backgroundColor: Colors.red,
                            ),
                          );
                      }
                    },
                    child: Text(l10n.commonAdd),
                  ),
                ],
              );
            },
          ),
    );
  }

  // Fonction pour confirmer la suppression
  void _showDeleteActivityDialog(ActivityEntry activity) {
    showDialog(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: Text(AppLocalizations.of(context)!.activitiesDeleteQuestion),
            content: Text(
              'Voulez-vous vraiment supprimer "${activity.description}" ?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(AppLocalizations.of(context)!.cancel),
              ),
              ElevatedButton(
                onPressed: () {
                  widget.deleteActivity(activity.id);
                  Navigator.pop(ctx);
                },
                style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                child: Text(AppLocalizations.of(context)!.delete),
              ),
            ],
          ),
    );
  }

  // Helper pour l'icône
  IconData _getActivityIcon(String activityType) {
    switch (activityType.toLowerCase()) {
      case 'course':
        return Icons.directions_run;
      case 'marche':
        return Icons.directions_walk;
      case 'musculation':
        return Icons.fitness_center;
      case 'vélo':
        return Icons.directions_bike;
      case 'yoga':
        return Icons.self_improvement;
      case 'natation':
        return Icons.pool;
      default:
        return Icons.sports;
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final dailyActivities =
        widget.activities
            .where((a) => isSameDay(a.timestamp, _selectedDate))
            .toList();
    final weeklyGoal = widget.currentGoals.weeklyEnergyExpenditureGoal ?? 2500;
    final weeklyProgress =
        weeklyGoal > 0
            ? (_caloriesBurnedThisWeek / weeklyGoal).clamp(0.0, 1.0)
            : 0.0;

    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 90),
          child: Column(
            children: [
              AnimatedEntrance(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: ModernCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: AppTheme.caloriesColor.withValues(
                                  alpha: 0.14,
                                ),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Icon(
                                Icons.local_fire_department_rounded,
                                color: AppTheme.caloriesColor,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    AppLocalizations.of(
                                      context,
                                    )!.activitiesWeeklyGoal,
                                    style: theme.textTheme.titleMedium
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    AppLocalizations.of(
                                      context,
                                    )!.mainWeeklyBurnedProgress(
                                      _caloriesBurnedThisWeek.toStringAsFixed(
                                        0,
                                      ),
                                      weeklyGoal.toStringAsFixed(0),
                                    ),
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: AppTheme.caloriesColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              '${(weeklyProgress * 100).toInt()}%',
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: AppTheme.caloriesColor,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        AnimatedProgressBar(
                          value: weeklyProgress,
                          height: 11,
                          gradient: const LinearGradient(
                            colors: [AppTheme.caloriesColor, Color(0xFFFB7185)],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16.0,
                  vertical: 6.0,
                ),
                child: ScaleTap(
                  onTap: () async {
                    final DateTime? picked = await showDatePicker(
                      context: context,
                      initialDate: _selectedDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2200),
                    );
                    if (picked != null && picked != _selectedDate) {
                      setState(() {
                        _selectedDate = picked;
                      });
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: theme.colorScheme.outline),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.calendar_today_rounded,
                          size: 18,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          DateFormat(
                            'EEEE d MMMM yyyy',
                            Localizations.maybeLocaleOf(context)?.toString(),
                          ).format(_selectedDate),
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 20,
                          color: theme.colorScheme.onSurface.withValues(
                            alpha: 0.6,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (widget.isPremiumUser)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16.0,
                    vertical: 8.0,
                  ),
                  child: Card(
                    elevation: 4,
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.auto_awesome,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  AppLocalizations.of(
                                    context,
                                  )!.activityAiPlanVipTitle,
                                  style: Theme.of(context).textTheme.titleLarge
                                      ?.copyWith(fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          if (_isWorkoutLoading)
                            SkeletonLoadingCard(
                              title:
                                  AppLocalizations.of(
                                    context,
                                  )!.activityAiPlanLoading,
                              lineCount: 4,
                            ),
                          if (!_isWorkoutLoading && _generatedWorkout.isEmpty)
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                ElevatedButton.icon(
                                  onPressed:
                                      () => _generateWorkoutPlanWithIA(
                                        isWeekly: false,
                                      ),
                                  icon: const Icon(Icons.today),
                                  label: Text(
                                    AppLocalizations.of(
                                      context,
                                    )!.activityGenerateTodayPlan,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                ElevatedButton.icon(
                                  onPressed:
                                      () => _generateWorkoutPlanWithIA(
                                        isWeekly: true,
                                      ),
                                  icon: const Icon(Icons.date_range),
                                  label: Text(
                                    AppLocalizations.of(
                                      context,
                                    )!.activitiesGenerateWeeklyPlan,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                ElevatedButton.icon(
                                  onPressed:
                                      () => _generateWorkoutPlanWithIA(
                                        isWeekly: false,
                                        isAtGym: true,
                                      ),
                                  icon: const Icon(Icons.fitness_center),
                                  label: Text(
                                    AppLocalizations.of(
                                      context,
                                    )!.activitiesGenerateAtGym,
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.purple.shade600,
                                  ),
                                ),
                              ],
                            ),
                          if (_generatedWorkout.isNotEmpty)
                            ..._generatedWorkout.map((dayData) {
                              final dayName =
                                  dayData['day_name'] ??
                                  AppLocalizations.of(
                                    context,
                                  )!.activitiesSession;
                              final focus =
                                  dayData['focus'] ??
                                  AppLocalizations.of(context)!.commonGeneral;
                              final duration = safeParseInt(
                                dayData['duration_minutes'],
                                45,
                              );
                              final calories = safeParseDouble(
                                dayData['estimated_calories'],
                                300.0,
                              );
                              final List<dynamic> exercises =
                                  dayData['exercises'] ?? [];

                              return Card(
                                margin: const EdgeInsets.symmetric(vertical: 6),
                                elevation: 3,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: ExpansionTile(
                                  initiallyExpanded: true,
                                  leading: const CircleAvatar(
                                    backgroundColor: Colors.teal,
                                    child: Icon(
                                      Icons.fitness_center,
                                      color: Colors.white,
                                      size: 20,
                                    ),
                                  ),
                                  title: Text(
                                    "$dayName - $focus",
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  subtitle: Text(
                                    "$duration min • ${calories.toInt()} kcal",
                                  ),
                                  trailing: IconButton(
                                    icon: const Icon(
                                      Icons.check_circle,
                                      color: Colors.green,
                                      size: 28,
                                    ),
                                    tooltip:
                                        AppLocalizations.of(
                                          context,
                                        )!.activitiesValidateSession,
                                    onPressed: () {
                                      widget.addActivity(
                                        ActivityEntry(
                                          description: "$focus ($dayName)",
                                          caloriesBurned: calories,
                                          duration: Duration(minutes: duration),
                                          activityType: "Musculation",
                                          timestamp: _selectedDate,
                                          isAiEstimated: true,
                                        ),
                                      );
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            'Séance "$focus ($dayName)" ajoutée !',
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                  children:
                                      exercises.map((ex) {
                                        final exName = ex['name'] ?? 'Exercice';
                                        final sets = ex['sets'] ?? 3;
                                        final reps = ex['reps'] ?? 10;
                                        final rest = ex['rest_seconds'] ?? 60;
                                        return ListTile(
                                          dense: true,
                                          leading: const Icon(
                                            Icons.play_arrow,
                                            size: 18,
                                            color: Colors.teal,
                                          ),
                                          title: Text(
                                            exName.toString(),
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          subtitle: Text(
                                            "$sets séries × $reps reps (repos: ${rest}s)",
                                          ),
                                        );
                                      }).toList(),
                                ),
                              );
                            }),
                          if (_generatedWorkout.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 12.0),
                              child: TextButton.icon(
                                onPressed:
                                    () =>
                                        setState(() => _generatedWorkout = []),
                                icon: const Icon(Icons.clear),
                                label: Text(
                                  AppLocalizations.of(
                                    context,
                                  )!.activityClearPlan,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16.0,
                  vertical: 8.0,
                ),
                child: Card(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  child: ListTile(
                    leading: Icon(
                      Icons.library_books,
                      color: Colors.green.shade800,
                      size: 40,
                    ),
                    title: Text(
                      AppLocalizations.of(context)!.exerciseLibrary,
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      AppLocalizations.of(
                        context,
                      )!.mainExploreExercisesSubtitle,
                    ),
                    trailing: const Icon(Icons.arrow_forward_ios),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder:
                              (context) => ExerciseLibraryScreen(
                                userWeight: widget.userProfile?.weight ?? 70.0,
                                onAddActivity: (desc, cal, dur, type) {
                                  widget.addActivity(
                                    ActivityEntry(
                                      description: desc,
                                      caloriesBurned: cal,
                                      duration: Duration(minutes: dur),
                                      activityType: type,
                                      timestamp: _selectedDate,
                                    ),
                                  );
                                },
                              ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16.0,
                  vertical: 8.0,
                ),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppLocalizations.of(context)!.activityDescribeForAi,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _promptController,
                          decoration: InputDecoration(
                            labelText:
                                AppLocalizations.of(
                                  context,
                                )!.activityDescribeExample,
                            hintText:
                                AppLocalizations.of(
                                  context,
                                )!.activitiesDescribeWorkout,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            suffixIcon: IconButton(
                              icon: const Icon(Icons.clear),
                              onPressed: () => _promptController.clear(),
                            ),
                          ),
                          maxLines: 2,
                        ),
                        const SizedBox(height: 16),
                        Center(
                          child: ElevatedButton.icon(
                            onPressed:
                                _isActivityAiLoading
                                    ? null
                                    : _analyzeActivityWithIA,
                            icon: const Icon(Icons.lightbulb_outline),
                            label: Text(
                              widget.isPremiumUser
                                  ? AppLocalizations.of(
                                    context,
                                  )!.activitiesEstimateCaloriesAi
                                  : 'Estimer calories (IA - 5/jour)',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (_isActivityAiLoading)
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16.0),
                  child: SkeletonLoadingCard(
                    title: AppLocalizations.of(context)!.activityAiAnalyzing,
                    lineCount: 2,
                  ),
                ),
              dailyActivities.isEmpty
                  ? Center(
                    child: Padding(
                      padding: EdgeInsets.all(20.0),
                      child: Text(
                        AppLocalizations.of(context)!.activitiesNoActivityDate,
                        style: TextStyle(fontSize: 16, color: Colors.grey),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                  : ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(8, 0, 8, 80),
                    itemCount: dailyActivities.length,
                    itemBuilder: (context, index) {
                      final activity = dailyActivities[index];
                      return Card(
                        margin: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 6,
                        ),
                        child: ListTile(
                          leading: Icon(
                            _getActivityIcon(activity.activityType),
                            color: Theme.of(context).primaryColor,
                          ),
                          title: Text(
                            activity.description,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${activity.duration.inMinutes} min • ${activity.activityType}',
                              ),
                              if (activity.isAiEstimated)
                                Text(
                                  AppLocalizations.of(
                                    context,
                                  )!.caloriesEstimatedByAi,
                                  style: TextStyle(
                                    fontStyle: FontStyle.italic,
                                    color: Colors.grey,
                                    fontSize: 12,
                                  ),
                                ),
                            ],
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '${activity.caloriesBurned.toStringAsFixed(0)} kcal',
                                style: const TextStyle(
                                  fontSize: 16,
                                  color: Colors.orange,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                Icons.edit_outlined,
                                size: 16,
                                color: Colors.grey.shade500,
                              ),
                            ],
                          ),
                          onTap: () => _showEditActivityDialog(activity),
                          onLongPress:
                              () => _showDeleteActivityDialog(activity),
                        ),
                      );
                    },
                  ),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addActivityManually,
        label: Text(AppLocalizations.of(context)!.activitiesAddTitle),
        icon: const Icon(Icons.add),
        heroTag: 'addActivityFab',
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
    );
  }

  void _showEditActivityDialog(ActivityEntry activity) {
    final descCtrl = TextEditingController(text: activity.description);
    final durCtrl = TextEditingController(
      text: activity.duration.inMinutes.toString(),
    );
    final kcalCtrl = TextEditingController(
      text: activity.caloriesBurned.toStringAsFixed(0),
    );

    showDialog(
      context: context,
      builder: (ctx) {
        final l10n = AppLocalizations.of(ctx)!;
        return AlertDialog(
          title: Text(l10n.activityEditTitle),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: descCtrl,
                  decoration: InputDecoration(
                    labelText: l10n.activityNameLabel,
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: durCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: l10n.durationMinutes,
                    suffixText: 'min',
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: kcalCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: l10n.activityCaloriesCustomLabel,
                    suffixText: 'kcal',
                    border: const OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                _showDeleteActivityDialog(activity);
              },
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              child: Text(AppLocalizations.of(context)!.delete),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(AppLocalizations.of(context)!.cancel),
            ),
            ElevatedButton(
              onPressed: () {
                final newDesc = descCtrl.text.trim();
                final newDur =
                    int.tryParse(durCtrl.text.trim()) ??
                    activity.duration.inMinutes;
                final newKcal =
                    parseLocalizedDouble(kcalCtrl.text.trim()) ??
                    activity.caloriesBurned;
                if (newDesc.isNotEmpty && newKcal >= 0 && newDur > 0) {
                  final updated = ActivityEntry(
                    id: activity.id,
                    description: newDesc,
                    caloriesBurned: newKcal,
                    duration: Duration(minutes: newDur),
                    activityType: activity.activityType,
                    timestamp: activity.timestamp,
                    isAiEstimated: false,
                  );
                  widget.updateActivity?.call(updated);
                  Navigator.pop(ctx);
                }
              },
              child: Text(l10n.save),
            ),
          ],
        );
      },
    );
  }
}

class ProgressPhoto {
  final File? localFile;
  final String? imageUrl;
  final DateTime date;

  ProgressPhoto({this.localFile, this.imageUrl, required this.date});
}

class EvolutionTab extends StatefulWidget {
  final List<WeightEntry> allWeightEntries;
  final Function(WeightEntry) addWeightEntry;
  final Function(String) deleteWeightEntry;
  final DailyGoal currentGoals;
  final bool isPremiumUser;
  final UsageTrackerService usageTrackerService;
  final UserProfile? userProfile;
  final List<FoodEntry> allFoodEntries;
  final VoidCallback? onPhotoAdded;

  const EvolutionTab({
    super.key,
    required this.allWeightEntries,
    required this.addWeightEntry,
    required this.deleteWeightEntry,
    required this.currentGoals,
    required this.isPremiumUser,
    required this.usageTrackerService,
    this.userProfile,
    this.allFoodEntries = const [],
    this.onPhotoAdded,
  });

  @override
  State<EvolutionTab> createState() => _EvolutionTabState();
}

class _EvolutionTabState extends State<EvolutionTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  DateTime? _selectedDate;
  double _currentWeightInput = 0.0;
  List<FlSpot> _projectedSpots = [];
  Map<String, dynamic> _projectionData = {};

  @override
  void initState() {
    super.initState();
    _selectedDate = DateTime.now();
    if (widget.allWeightEntries.isNotEmpty) {
      final sorted = List<WeightEntry>.from(widget.allWeightEntries)
        ..sort((a, b) => a.date.compareTo(b.date));
      _currentWeightInput = sorted.last.weight;
    } else {
      _currentWeightInput = widget.userProfile?.weight ?? 70.0;
    }
    _loadProgressPhotosFromFirestore();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _updateProjections();
    });
  }

  Future<void> _loadProgressPhotosFromFirestore() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      final snapshot =
          await FirebaseFirestore.instance
              .collection('users')
              .doc(user.uid)
              .collection('progressPhotos')
              .orderBy('date', descending: true)
              .get();

      if (!mounted) return;
      setState(() {
        _progressPhotos =
            snapshot.docs.map((doc) {
              final data = doc.data();
              final timestamp = data['date'] as Timestamp?;
              final date =
                  timestamp != null ? timestamp.toDate() : DateTime.now();
              final url = data['imageUrl'] as String?;
              return ProgressPhoto(imageUrl: url, date: date);
            }).toList();
      });
    } catch (e) {
      debugPrint("Erreur chargement photos Firestore: $e");
    }
  }

  @override
  void didUpdateWidget(covariant EvolutionTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.allWeightEntries.length != oldWidget.allWeightEntries.length ||
        widget.currentGoals != oldWidget.currentGoals ||
        widget.allFoodEntries.length != oldWidget.allFoodEntries.length) {
      // ✅ CORRECTION : On appelle la méthode, qui contient déjà son propre setState sécurisé.
      _updateProjections();
    }
  }

  // Fonction centrale pour rafraîchir les données de projection
  void _updateProjections() {
    if (!mounted || _hasCustomAiProjections) return;

    final newProjectionData = _getWeightProjections();
    // CORRECTION: Gestion sûre de la liste de projections
    final projections =
        (newProjectionData['projections'] as List?)
            ?.map((e) => e as Map<String, dynamic>)
            .toList() ??
        [];

    final sortedEntries = List<WeightEntry>.from(widget.allWeightEntries)
      ..sort((a, b) => a.date.compareTo(b.date));

    List<FlSpot> newSpots = [];
    if (sortedEntries.isNotEmpty && projections.isNotEmpty) {
      final DateTime firstDate = sortedEntries.first.date;
      final double lastX =
          sortedEntries.last.date.difference(firstDate).inHours / 24.0;
      newSpots.add(FlSpot(lastX, sortedEntries.last.weight));
      DateTime lastDate = sortedEntries.last.date;

      for (var proj in projections) {
        final daysDiff =
            (proj['date'] as DateTime).difference(lastDate).inHours / 24.0;
        final newX = lastX + daysDiff;
        newSpots.add(FlSpot(newX, proj['weight'] as double));
      }
    }

    // Mettre à jour l'état pour reconstruire le widget avec les nouvelles données
    setState(() {
      _projectedSpots = newSpots;
      _projectionData = newProjectionData;
    });
  }

  bool _isAiAnalyzing = false;
  bool _hasCustomAiProjections = false;
  String? _aiAnalysisText;
  List<ProgressPhoto> _progressPhotos = [];

  Future<void> _takeProgressPhoto() async {
    final picker = ImagePicker();
    final XFile? pickedFile = await picker.pickImage(
      source: ImageSource.camera,
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 80,
    );

    if (pickedFile != null && mounted) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => const Center(child: CircularProgressIndicator()),
      );

      try {
        final user = FirebaseAuth.instance.currentUser;
        if (user == null) throw Exception("Utilisateur non connecté");

        final fileName = '${DateTime.now().millisecondsSinceEpoch}.jpg';
        final ref = FirebaseStorage.instance.ref().child(
          'users/${user.uid}/progress_photos/$fileName',
        );

        final file = File(pickedFile.path);
        await ref.putFile(file);

        final downloadUrl = await ref.getDownloadURL();

        final now = DateTime.now();
        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .collection('progressPhotos')
            .add({
              'imageUrl': downloadUrl,
              'date': Timestamp.fromDate(now),
              'fileName': fileName,
            });

        if (mounted) {
          setState(() {
            _progressPhotos.insert(
              0,
              ProgressPhoto(localFile: file, imageUrl: downloadUrl, date: now),
            );
          });
          Navigator.pop(context);
          widget.onPhotoAdded?.call();
        }
      } catch (e) {
        if (mounted) {
          Navigator.pop(context);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text("Erreur sauvegarde photo: $e"),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  Future<void> _analyzeEvolutionWithIA() async {
    if (!widget.isPremiumUser) {
      final dailyCalls = await widget.usageTrackerService.getAiApiCallCount();
      if (dailyCalls >= widget.usageTrackerService.aiLimit) {
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                AppLocalizations.of(context)!.dashboardAiLimitToday,
              ),
              backgroundColor: Colors.red,
            ),
          );
        return;
      }
    }

    if (!mounted) return;
    setState(() => _isAiAnalyzing = true);

    final sortedEntries = List<WeightEntry>.from(widget.allWeightEntries)
      ..sort((a, b) => a.date.compareTo(b.date));
    final String weights = sortedEntries
        .map(
          (e) => "${e.date.toIso8601String().substring(0, 10)}: ${e.weight}kg",
        )
        .join(", ");
    final String goal = widget.currentGoals.weightGoalType;

    final profileInfo =
        widget.userProfile != null
            ? '''
    Profil Utilisateur:
    - Sexe: ${widget.userProfile!.gender}
    - Age: ${widget.userProfile!.age}
    - Taille: ${widget.userProfile!.height} cm
    - Poids actuel: ${widget.userProfile!.weight} kg
    - Niveau d'activite: ${widget.userProfile!.activityLevel}
    - Condition physique: ${widget.userProfile!.physicalCondition}
    - Experience du jeune: ${widget.userProfile!.fastingExperience}
    - Qualite de l'alimentation: ${widget.userProfile!.dietQuality}
    - Tendance sucree: ${widget.userProfile!.tendsToEatSugary ? 'Oui' : 'Non'}
    - Tendance salee: ${widget.userProfile!.tendsToEatSalty ? 'Oui' : 'Non'}
    - Heures de sommeil: ${widget.userProfile!.sleepHours} h/nuit
    - Niveau de stress: ${widget.userProfile!.stressLevel}
    - Motivation principale: ${widget.userProfile!.mainMotivation}
    - Strict au plan: ${widget.userProfile!.planStrictness}/5
    - Aime cuisiner: ${widget.userProfile!.likesCooking ?? 'Non precise'}
    - Frequence cuisine: ${widget.userProfile!.cookingFrequency ?? 'Non precise'}
    - Sports aimes: ${widget.userProfile!.likedSports}
    - Sports detestes: ${widget.userProfile!.dislikedSports}
    - Equipement: ${widget.userProfile!.availableEquipment.join(', ')}
    '''
            : 'Profil non disponible.';

    final prompt = '''
    Agis comme un coach de santé. Analyse l'évolution du poids de l'utilisateur.
    Objectif: $goal. 
    $profileInfo
    
    Historique de poids: $weights
    
    TÂCHE 1: Fournis une analyse ULTRA-CONCISE (2 à 3 phrases courtes maximum, 60 mots max) : constat rapide sur la tendance + 1 conseil concret actionnable. Pas de longs discours.
    TÂCHE 2: Estime précisément le poids de l'utilisateur pour les 8 PROCHAINES SEMAINES (1 valeur par semaine).
    
    Renvoie le résultat au format JSON STRICT comme ceci:
    {
      "analysis": "Ton texte d'analyse ici",
      "projections": [70.5, 70.0, 69.5, 69.0, 68.5, 68.0, 67.5, 67.0]
    }
    IMPORTANT : "projections" DOIT être un tableau (Array) contenant EXACTEMENT 8 NOMBRES DÉCIMAUX (pas de string).
    ''';
    try {
      final result = await SL.aiService.fetchJSONResponse(
        prompt: prompt,
        temperature: 0.5,
      );
      if (result != null) {
        setState(() {
          _aiAnalysisText = result['analysis'];

          List<dynamic> projVals = result['projections'] ?? [];
          if (projVals.isNotEmpty && sortedEntries.isNotEmpty) {
            final DateTime firstDate = sortedEntries.first.date;
            final double lastHistoricalX =
                sortedEntries.last.date.difference(firstDate).inHours / 24.0;

            List<FlSpot> newSpots = [];
            newSpots.add(FlSpot(lastHistoricalX, sortedEntries.last.weight));

            List<Map<String, dynamic>> aiProjectionData = [];
            final DateTime lastDate = sortedEntries.last.date;

            for (int i = 0; i < projVals.length; i++) {
              final double val = safeParseDouble(projVals[i]);
              // Chaque point projeté avance de 7 jours réels par rapport au dernier point historique
              final double newX = lastHistoricalX + ((i + 1) * 7.0);
              newSpots.add(FlSpot(newX, val));
              aiProjectionData.add({
                'date': lastDate.add(Duration(days: (i + 1) * 7)),
                'weight': val,
              });
            }

            _hasCustomAiProjections = true;
            _projectedSpots = newSpots;
            _projectionData = {
              'message':
                  "Les projections ci-dessus ont été générées par l'intelligence artificielle NutriZen.",
              'projections': aiProjectionData,
              'time_message':
                  AppLocalizations.of(context)!.evolutionAiProjections8Weeks,
            };
          }
        });
      } else {
        throw Exception('Réponse IA vide');
      }
    } catch (e) {
      debugPrint('Erreur IA: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AIService.formatErrorMessage(
                e,
                fallback:
                    AppLocalizations.of(context)!.commonServerConnectionError,
              ),
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isAiAnalyzing = false);
    }
  }

  Future<void> _addWeightDialog() async {
    final DateTime? pickedDate = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (pickedDate == null) return;
    _selectedDate = pickedDate;

    double initialWeight =
        widget.allWeightEntries
            .firstWhereOrNull((entry) => isSameDay(entry.date, _selectedDate))
            ?.weight ??
        (widget.allWeightEntries.isNotEmpty
            ? widget.allWeightEntries.last.weight
            : 70.0);
    _currentWeightInput = initialWeight;
    TextEditingController controller = TextEditingController(
      text: _currentWeightInput.toStringAsFixed(1),
    );

    await showDialog(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: Text(
              'Enregistrer le poids pour le ${DateFormat('d MMMM yyyy', Localizations.maybeLocaleOf(context)?.toString()).format(_selectedDate!)}',
            ),
            content: TextField(
              controller: controller,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: AppLocalizations.of(context)!.profileWeightKg,
                suffixText: 'kg',
              ),
              onChanged: (value) {
                final parsed = parseLocalizedDouble(value);
                if (parsed != null) _currentWeightInput = parsed;
              },
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(AppLocalizations.of(context)!.cancel),
              ),
              ElevatedButton(
                onPressed: () {
                  final typed = parseLocalizedDouble(controller.text);
                  if (typed != null) _currentWeightInput = typed;
                  if (_currentWeightInput >= 20 && _currentWeightInput <= 300) {
                    Navigator.pop(ctx);
                    final existingEntry = widget.allWeightEntries
                        .firstWhereOrNull(
                          (e) => isSameDay(e.date, _selectedDate),
                        );
                    final entryToSave = WeightEntry(
                      id: existingEntry?.id,
                      date: _selectedDate!,
                      weight: _currentWeightInput,
                    );
                    widget.addWeightEntry(entryToSave);

                    // Détection de plateau uniquement en phase de perte de poids
                    if (widget.currentGoals.weightGoalType == 'lose' &&
                        widget.userProfile != null) {
                      final sorted = List<WeightEntry>.from(
                        widget.allWeightEntries,
                      )..sort((a, b) => a.date.compareTo(b.date));
                      final recentWeights =
                          sorted.map((e) => e.weight).toList()
                            ..add(_currentWeightInput);
                      if (recentWeights.length >= 3) {
                        final lastThree = recentWeights.sublist(
                          recentWeights.length - 3,
                        );
                        final tdeeEst = (widget.userProfile!.weight * 24 * 1.4);
                        final actualDeficit =
                            widget.currentGoals.targetCalories - tdeeEst;
                        if (actualDeficit < -200) {
                          SL.expertSystem.evaluateMetabolicAdaptationDetailed(
                            recentWeights: lastThree,
                            averageCaloricDeficit: actualDeficit,
                          );
                        }
                      }
                    }
                  } else {
                    if (mounted)
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            AppLocalizations.of(
                              context,
                            )!.evolutionEnterValidWeight,
                          ),
                          backgroundColor: Colors.red,
                        ),
                      );
                  }
                },
                child: Text(AppLocalizations.of(context)!.save),
              ),
            ],
          ),
    );
  }

  // CORRECTION: Le bouton de suppression rafraîchit maintenant l'UI.
  void _showDeleteWeightDialog(WeightEntry entry) {
    showDialog(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: Text(
              AppLocalizations.of(context)!.evolutionDeleteWeightQuestion,
            ),
            content: Text(
              AppLocalizations.of(context)!.mainConfirmDeleteWeightDate(
                DateFormat(
                  'd MMMM',
                  Localizations.maybeLocaleOf(context)?.toString(),
                ).format(entry.date),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(AppLocalizations.of(context)!.cancel),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  widget.deleteWeightEntry(
                    entry.id,
                  ); // Le didUpdateWidget se chargera de rafraîchir
                },
                style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                child: Text(AppLocalizations.of(context)!.delete),
              ),
            ],
          ),
    );
  }

  // CORRECTION: Algorithme de projection entièrement revu pour plus de fiabilité.
  Map<String, dynamic> _getWeightProjections() {
    if (widget.userProfile == null) {
      return {
        'message': 'Profil utilisateur manquant.',
        'projections': [],
        'time_message': '',
      };
    }
    final sortedEntries = List<WeightEntry>.from(widget.allWeightEntries)
      ..sort((a, b) => a.date.compareTo(b.date));
    final currentWeight =
        sortedEntries.isNotEmpty
            ? sortedEntries.last.weight
            : widget.userProfile!.weight;
    final goalType = widget.currentGoals.weightGoalType;
    final targetWeight = widget.currentGoals.targetWeight;

    // CAS 1: L'objectif est de maintenir le poids
    if (goalType == 'maintain') {
      List<Map<String, dynamic>> projections = [];
      for (int i = 1; i <= 8; i++) {
        projections.add({
          'date': DateTime.now().add(Duration(days: i * 7)),
          'weight': targetWeight,
        });
      }
      return {
        'message':
            'Votre objectif est de maintenir votre poids. La projection reste stable.',
        'projections': projections,
        'time_message': 'Objectif: ${targetWeight.toStringAsFixed(1)} kg',
      };
    }

    if (sortedEntries.length < 2) {
      return {
        'message': AppLocalizations.of(context)!.evolutionAddTwoWeightsProj,
        'projections': [],
        'time_message': '',
      };
    }

    // CAS 2: Calcul pour perte ou gain de poids
    final profile = widget.userProfile!;
    final bmr =
        (profile.gender == 'male')
            ? (10 * profile.weight) +
                (6.25 * profile.height) -
                (5 * profile.age) +
                5
            : (10 * profile.weight) +
                (6.25 * profile.height) -
                (5 * profile.age) -
                161;

    double activityMultiplier;
    switch (profile.activityLevel) {
      case 'sedentary':
        activityMultiplier = 1.2;
        break;
      case 'light':
        activityMultiplier = 1.375;
        break;
      case 'moderate':
        activityMultiplier = 1.55;
        break;
      case 'active':
        activityMultiplier = 1.725;
        break;
      case 'very_active':
        activityMultiplier = 1.9;
        break;
      default:
        activityMultiplier = 1.55;
    }
    final tdee = bmr * activityMultiplier;

    double calorieBasedWeeklyChange = 0;
    final recentFoodEntries =
        widget.allFoodEntries
            .where(
              (e) => e.timestamp.isAfter(
                DateTime.now().subtract(const Duration(days: 14)),
              ),
            )
            .toList();
    if (recentFoodEntries.isNotEmpty) {
      final totalCaloriesConsumed = recentFoodEntries.fold(
        0.0,
        (sum, e) => sum + e.calories,
      );
      final uniqueDays =
          recentFoodEntries
              .map(
                (e) => DateTime(
                  e.timestamp.year,
                  e.timestamp.month,
                  e.timestamp.day,
                ),
              )
              .toSet()
              .length;
      if (uniqueDays > 0) {
        final averageDailyIntake = totalCaloriesConsumed / uniqueDays;
        final averageDailySurplus = averageDailyIntake - tdee;
        calorieBasedWeeklyChange = (averageDailySurplus * 7) / 7700;
      }
    }

    double weightBasedWeeklyChange = 0;
    final entryRef =
        sortedEntries.lastWhereOrNull(
          (e) => e.date.isBefore(
            sortedEntries.last.date.subtract(const Duration(days: 14)),
          ),
        ) ??
        sortedEntries.first;
    final weightDiff = currentWeight - entryRef.weight;
    final daysDiff = sortedEntries.last.date.difference(entryRef.date).inDays;
    if (daysDiff >= 1) {
      weightBasedWeeklyChange = ((weightDiff / daysDiff) * 7).clamp(-1.5, 1.5);
    }

    double finalProjectionRate =
        weightBasedWeeklyChange.abs() > 0.1
            ? (weightBasedWeeklyChange * 0.7 + calorieBasedWeeklyChange * 0.3)
            : calorieBasedWeeklyChange;
    finalProjectionRate = finalProjectionRate.clamp(-1.5, 1.5);

    // MODIFICATION: On retire l'influence du sommeil et on garde celle de la diète
    switch (profile.dietQuality) {
      case 'saine':
        finalProjectionRate *= 1.10;
        break;
      case 'peu_saine':
        finalProjectionRate *= 0.80;
        break;
      case 'moyenne':
      default:
        break;
    }
    if (profile.stressLevel == 'high') finalProjectionRate *= 0.90;
    // La qualité du sommeil n'influence plus la projection ici

    if (goalType == 'lose' && finalProjectionRate >= 0) {
      finalProjectionRate = -0.3;
    }
    if (goalType == 'gain' && finalProjectionRate <= 0) {
      finalProjectionRate = 0.15;
    }

    String timeMessage = '';
    String mainMessage =
        "Basé sur vos données, l'algorithme estime une variation de ${finalProjectionRate.toStringAsFixed(2)} kg/semaine.";

    if (goalType == 'lose') {
      final weightToLose = currentWeight - targetWeight;
      if (weightToLose > 0 && finalProjectionRate < 0) {
        int weeksNeeded = (weightToLose / finalProjectionRate.abs()).ceil();
        timeMessage =
            "À ce rythme, vous pourriez atteindre votre objectif en environ $weeksNeeded semaines.";
      }
    } else if (goalType == 'gain') {
      final weightToGain = targetWeight - currentWeight;
      if (weightToGain > 0 && finalProjectionRate > 0) {
        int weeksNeeded = (weightToGain / finalProjectionRate.abs()).ceil();
        timeMessage =
            "À ce rythme, vous pourriez atteindre votre objectif en environ $weeksNeeded semaines.";
      }
    }

    List<Map<String, dynamic>> projections = [];
    double projectedWeight = currentWeight;
    for (int i = 1; i <= 8; i++) {
      projectedWeight += finalProjectionRate;
      projections.add({
        'date': DateTime.now().add(Duration(days: i * 7)),
        'weight': projectedWeight.clamp(25.0, 300.0),
      });
    }

    return {
      'message': mainMessage,
      'projections': projections,
      'time_message': timeMessage,
    };
  }

  Widget _buildProgressPhotoGallery() {
    if (_progressPhotos.isEmpty) {
      return Card(
        elevation: 4,
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Galerie de Progression',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  IconButton(
                    icon: const Icon(Icons.add_a_photo, color: Colors.teal),
                    onPressed: _takeProgressPhoto,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                AppLocalizations.of(context)!.evolutionStartVisualJournal,
                style: TextStyle(color: Colors.grey),
              ),
            ],
          ),
        ),
      );
    }

    return Card(
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Galerie de Progression',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                IconButton(
                  icon: const Icon(Icons.add_a_photo, color: Colors.teal),
                  onPressed: _takeProgressPhoto,
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 180,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: _progressPhotos.length,
                itemBuilder: (context, index) {
                  final photo = _progressPhotos[index];
                  return Container(
                    margin: const EdgeInsets.only(right: 15),
                    width: 140,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.2),
                          blurRadius: 5,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: GestureDetector(
                            onTap: () => _openProgressPhotoViewer(index),
                            child:
                                photo.localFile != null
                                    ? Image.file(
                                      photo.localFile!,
                                      fit: BoxFit.cover,
                                    )
                                    : (photo.imageUrl != null &&
                                            photo.imageUrl!.isNotEmpty
                                        ? Image.network(
                                          photo.imageUrl!,
                                          fit: BoxFit.cover,
                                          loadingBuilder: (
                                            context,
                                            child,
                                            loadingProgress,
                                          ) {
                                            if (loadingProgress == null) {
                                              return child;
                                            }
                                            return const Center(
                                              child:
                                                  CircularProgressIndicator(),
                                            );
                                          },
                                          errorBuilder:
                                              (c, e, s) => const Icon(
                                                Icons.broken_image,
                                              ),
                                        )
                                        : const Icon(Icons.photo)),
                          ),
                        ),
                        Positioned(
                          top: 4,
                          right: 4,
                          child: GestureDetector(
                            onTap: () async {
                              final confirmed = await showDialog<bool>(
                                context: context,
                                builder:
                                    (ctx) => AlertDialog(
                                      title: Text(
                                        AppLocalizations.of(
                                          context,
                                        )!.evolutionDeletePhotoQuestion,
                                      ),
                                      content: Text(
                                        AppLocalizations.of(
                                          context,
                                        )!.evolutionPhotoDeleteWarning,
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed:
                                              () => Navigator.pop(ctx, false),
                                          child: Text(
                                            AppLocalizations.of(
                                              context,
                                            )!.cancel,
                                          ),
                                        ),
                                        TextButton(
                                          onPressed:
                                              () => Navigator.pop(ctx, true),
                                          child: Text(
                                            AppLocalizations.of(
                                              context,
                                            )!.delete,
                                            style: TextStyle(color: Colors.red),
                                          ),
                                        ),
                                      ],
                                    ),
                              );
                              if (confirmed == true) {
                                try {
                                  final user =
                                      FirebaseAuth.instance.currentUser;
                                  if (user != null) {
                                    final snap =
                                        await FirebaseFirestore.instance
                                            .collection('users')
                                            .doc(user.uid)
                                            .collection('progressPhotos')
                                            .where(
                                              'imageUrl',
                                              isEqualTo: photo.imageUrl,
                                            )
                                            .get();
                                    for (final doc in snap.docs) {
                                      await doc.reference.delete();
                                    }
                                    if (photo.imageUrl != null &&
                                        photo.imageUrl!.isNotEmpty) {
                                      try {
                                        await FirebaseStorage.instance
                                            .refFromURL(photo.imageUrl!)
                                            .delete();
                                      } catch (_) {}
                                    }
                                  }
                                  if (mounted) {
                                    setState(
                                      () => _progressPhotos.removeWhere(
                                        (p) =>
                                            p.imageUrl == photo.imageUrl &&
                                            p.date == photo.date,
                                      ),
                                    );
                                  }
                                } catch (e) {
                                  debugPrint('Erreur suppression photo: $e');
                                }
                              }
                            },
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: const BoxDecoration(
                                color: Colors.black54,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.delete_outline,
                                color: Colors.white,
                                size: 16,
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          bottom: 8,
                          left: 8,
                          right: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.6),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              DateFormat(
                                'dd/MM/yy',
                                Localizations.maybeLocaleOf(
                                  context,
                                )?.toString(),
                              ).format(photo.date),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                        if (index == _progressPhotos.length - 1 &&
                            _progressPhotos.length > 1)
                          Positioned(
                            right: -10,
                            top: 0,
                            bottom: 0,
                            child: Container(
                              width: 20,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.centerLeft,
                                  end: Alignment.centerRight,
                                  colors: [
                                    Colors.transparent,
                                    Colors.black.withOpacity(0.3),
                                  ],
                                ),
                                borderRadius: const BorderRadius.only(
                                  topRight: Radius.circular(12),
                                  bottomRight: Radius.circular(12),
                                ),
                              ),
                              child: const Icon(
                                Icons.arrow_forward_ios,
                                color: Colors.white,
                                size: 16,
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
            if (_progressPhotos.length > 1)
              Padding(
                padding: const EdgeInsets.only(top: 8.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.swipe_left, size: 16, color: Colors.grey),
                    const SizedBox(width: 4),
                    Text(
                      'Glissez vers la gauche pour voir les anciennes photos',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _openProgressPhotoViewer(int initialIndex) {
    if (_progressPhotos.isEmpty) return;
    final pageController = PageController(initialPage: initialIndex);
    int currentIndex = initialIndex;
    final localeStr = Localizations.maybeLocaleOf(context)?.toString();

    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.95),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final currentPhoto = _progressPhotos[currentIndex];
            return Scaffold(
              backgroundColor: Colors.transparent,
              body: SafeArea(
                child: Stack(
                  children: [
                    PageView.builder(
                      controller: pageController,
                      itemCount: _progressPhotos.length,
                      onPageChanged: (idx) {
                        setModalState(() => currentIndex = idx);
                      },
                      itemBuilder: (context, idx) {
                        final p = _progressPhotos[idx];
                        return InteractiveViewer(
                          minScale: 1.0,
                          maxScale: 4.0,
                          child: Center(
                            child:
                                p.localFile != null
                                    ? Image.file(
                                      p.localFile!,
                                      fit: BoxFit.contain,
                                    )
                                    : (p.imageUrl != null &&
                                            p.imageUrl!.isNotEmpty
                                        ? Image.network(
                                          p.imageUrl!,
                                          fit: BoxFit.contain,
                                          loadingBuilder: (c, child, progress) {
                                            if (progress == null) return child;
                                            return const Center(
                                              child: CircularProgressIndicator(
                                                color: Colors.white,
                                              ),
                                            );
                                          },
                                          errorBuilder:
                                              (c, e, s) => const Icon(
                                                Icons.broken_image,
                                                color: Colors.white,
                                                size: 64,
                                              ),
                                        )
                                        : const Icon(
                                          Icons.photo,
                                          color: Colors.white,
                                          size: 64,
                                        )),
                          ),
                        );
                      },
                    ),
                    // Barre supérieure : compteur + bouton fermer
                    Positioned(
                      top: 12,
                      left: 16,
                      right: 16,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black54,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              '${currentIndex + 1} / ${_progressPhotos.length}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(ctx),
                            style: IconButton.styleFrom(
                              backgroundColor: Colors.black54,
                            ),
                            icon: const Icon(Icons.close, color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                    // Date en bas de la photo
                    Positioned(
                      bottom: 24,
                      left: 20,
                      right: 20,
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.72),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.calendar_today,
                                color: Colors.white70,
                                size: 16,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                DateFormat(
                                  'EEEE d MMMM yyyy',
                                  localeStr,
                                ).format(currentPhoto.date),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    ).whenComplete(() => pageController.dispose());
  }

  Widget _buildWeightChart() {
    if (widget.allWeightEntries.isEmpty) {
      return Center(
        heightFactor: 5,
        child: Text(
          AppLocalizations.of(context)!.evolutionAddOneWeightChart,
          style: TextStyle(color: Colors.grey),
        ),
      );
    }

    final sortedEntries = List<WeightEntry>.from(widget.allWeightEntries)
      ..sort((a, b) => a.date.compareTo(b.date));
    final double targetWeight = widget.currentGoals.targetWeight;

    double minWeight = sortedEntries.map((e) => e.weight).reduce(min);
    double maxWeight = sortedEntries.map((e) => e.weight).reduce(max);
    if (targetWeight < minWeight) minWeight = targetWeight;
    if (targetWeight > maxWeight) maxWeight = targetWeight;
    if (_projectedSpots.isNotEmpty) {
      final projectedMin = _projectedSpots.map((e) => e.y).reduce(min);
      final projectedMax = _projectedSpots.map((e) => e.y).reduce(max);
      if (projectedMin < minWeight) minWeight = projectedMin;
      if (projectedMax > maxWeight) maxWeight = projectedMax;
    }
    minWeight = (minWeight - 2).clamp(0.0, double.infinity);
    maxWeight = maxWeight + 2;

    final DateTime? firstDate =
        sortedEntries.isNotEmpty ? sortedEntries.first.date : null;
    List<FlSpot> spots = [];
    for (int i = 0; i < sortedEntries.length; i++) {
      final double daysSinceFirst =
          firstDate != null
              ? sortedEntries[i].date.difference(firstDate).inHours / 24.0
              : i.toDouble();
      spots.add(FlSpot(daysSinceFirst, sortedEntries[i].weight));
    }

    final double lastSpotX = spots.isNotEmpty ? spots.last.x : 0.0;
    final double targetEndX =
        _projectedSpots.isNotEmpty
            ? _projectedSpots.last.x
            : (lastSpotX > 0 ? lastSpotX : 7.0);

    List<LineChartBarData> lineBarsData = [
      LineChartBarData(
        spots: spots,
        isCurved: true,
        gradient: LinearGradient(
          colors: [
            Theme.of(context).colorScheme.primary.darken(0.1),
            Theme.of(context).colorScheme.primary,
          ],
        ),
        barWidth: 3,
        isStrokeCapRound: true,
        dotData: const FlDotData(show: true),
        belowBarData: BarAreaData(
          show: true,
          gradient: LinearGradient(
            colors: [
              Theme.of(context).colorScheme.primary.withValues(alpha: 0.3),
              Theme.of(context).colorScheme.primary.withValues(alpha: 0),
            ],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
      ),
      if (_projectedSpots.length > 1)
        LineChartBarData(
          spots: _projectedSpots,
          isCurved: true,
          color: Colors.blueAccent,
          barWidth: 3,
          dotData: const FlDotData(show: true),
          dashArray: [5, 5],
        ),
      if (sortedEntries.isNotEmpty)
        LineChartBarData(
          spots: [FlSpot(0, targetWeight), FlSpot(targetEndX, targetWeight)],
          isCurved: false,
          color: Colors.red.shade400,
          barWidth: 2,
          dotData: const FlDotData(show: false),
          dashArray: [5, 5],
        ),
    ];

    return SizedBox(
      height: 250,
      child: LineChart(
        LineChartData(
          gridData: const FlGridData(show: false),
          titlesData: FlTitlesData(
            show: true,
            rightTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            topTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 30,
                getTitlesWidget: (value, meta) {
                  if (firstDate != null &&
                      value >= 0 &&
                      value <=
                          (_projectedSpots.isNotEmpty
                              ? _projectedSpots.last.x
                              : lastSpotX)) {
                    final date = firstDate.add(Duration(days: value.round()));
                    return Padding(
                      padding: const EdgeInsets.only(top: 8.0),
                      child: Text(
                        DateFormat('dd/MM').format(date),
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 10,
                        ),
                      ),
                    );
                  }
                  return const SizedBox();
                },
                interval: ((_projectedSpots.isNotEmpty
                            ? _projectedSpots.last.x
                            : lastSpotX) /
                        5)
                    .ceilToDouble()
                    .clamp(1.0, double.infinity),
              ),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 40,
                getTitlesWidget: (value, meta) {
                  return Text(
                    value.toStringAsFixed(1),
                    style: const TextStyle(color: Colors.grey, fontSize: 10),
                  );
                },
                interval: ((maxWeight - minWeight) / 4).clamp(
                  1.0,
                  double.infinity,
                ),
              ),
            ),
          ),
          borderData: FlBorderData(
            show: true,
            border: Border.all(color: const Color(0xff37434d), width: 1),
          ),
          minX: 0,
          maxX: (_projectedSpots.isNotEmpty
                  ? _projectedSpots.last.x
                  : lastSpotX)
              .toDouble()
              .clamp(0.0, double.infinity),
          minY: minWeight,
          maxY: maxWeight,
          lineBarsData: lineBarsData,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final goalType = widget.currentGoals.weightGoalType;
    String fabLabel = 'Enregistrer mon poids';
    if (goalType == 'gain') {
      fabLabel = 'Suivi prise de masse';
    } else if (goalType == 'lose')
      fabLabel = 'Suivi perte de poids';

    // Trier les entrées pour l'affichage de l'historique
    final reversedEntries = List<WeightEntry>.from(widget.allWeightEntries)
      ..sort((a, b) => b.date.compareTo(a.date));

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final secondary = theme.colorScheme.secondary;

    return Scaffold(
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16.0, 16.0, 16.0, 90.0),
              children: [
                AnimatedEntrance(
                  child: ModernCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(9),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.primary.withValues(
                                  alpha: 0.12,
                                ),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                Icons.show_chart_rounded,
                                color: theme.colorScheme.primary,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    AppLocalizations.of(
                                      context,
                                    )!.evolutionWeightTitle,
                                    style: theme.textTheme.titleLarge,
                                  ),
                                  Text(
                                    AppLocalizations.of(
                                      context,
                                    )!.evolutionHistoryProjectionGoal,
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        _buildWeightChart(),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.monitor_weight_outlined,
                                size: 16,
                                color: theme.colorScheme.primary,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Dernier poids : ${widget.allWeightEntries.isNotEmpty ? widget.allWeightEntries.last.weight.toStringAsFixed(1) : "N/A"} kg',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                AnimatedEntrance(
                  delay: const Duration(milliseconds: 80),
                  child: ModernCard(
                    color:
                        isDark
                            ? secondary.withValues(alpha: 0.12)
                            : secondary.withValues(alpha: 0.06),
                    borderColor: secondary.withValues(alpha: 0.3),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.auto_awesome_rounded,
                                    color: secondary,
                                    size: 22,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'Analyse & Projections',
                                      style: theme.textTheme.titleLarge,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            ScaleTap(
                              onTap:
                                  _isAiAnalyzing
                                      ? null
                                      : _analyzeEvolutionWithIA,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: secondary.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.psychology_rounded,
                                      color: secondary,
                                      size: 18,
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      'Bilan IA',
                                      style: TextStyle(
                                        color: secondary,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 22),
                        if ((_projectionData['time_message'] as String?)
                                ?.isNotEmpty ??
                            false)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10.0),
                            child: Text(
                              _projectionData['time_message'],
                              style: TextStyle(
                                fontSize: 15.5,
                                color: secondary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        Text(
                          _projectionData['message'] ?? 'Analyse en attente...',
                          style: theme.textTheme.bodyLarge?.copyWith(
                            height: 1.45,
                          ),
                        ),
                        if (_isAiAnalyzing)
                          Padding(
                            padding: EdgeInsets.only(top: 8.0),
                            child: Center(child: CircularProgressIndicator()),
                          ),
                        if (_aiAnalysisText != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 16.0),
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.amber.shade50,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Icon(
                                    Icons.auto_awesome,
                                    color: Colors.amber,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      _aiAnalysisText!,
                                      style: TextStyle(
                                        color: Colors.amber.shade900,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        const SizedBox(height: 24),
                        _buildProgressPhotoGallery(),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'Historique des Mesures',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 16),
                reversedEntries.isEmpty
                    ? Center(
                      child: Text(
                        AppLocalizations.of(context)!.evolutionNoWeight,
                        style: TextStyle(color: Colors.grey),
                      ),
                    )
                    : Column(
                      children:
                          reversedEntries.map((entry) {
                            return Card(
                              margin: const EdgeInsets.symmetric(vertical: 6),
                              child: ListTile(
                                leading: const Icon(
                                  Icons.scale,
                                  color: Colors.blueGrey,
                                ),
                                title: Text(
                                  DateFormat(
                                    'd MMMM yyyy',
                                    Localizations.maybeLocaleOf(
                                      context,
                                    )?.toString(),
                                  ).format(entry.date),
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      '${entry.weight.toStringAsFixed(1)} kg',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                      ),
                                    ),
                                    // CORRECTION: Le bouton de suppression appelle la fonction corrigée
                                    IconButton(
                                      icon: const Icon(
                                        Icons.delete,
                                        color: Colors.redAccent,
                                      ),
                                      onPressed:
                                          () => _showDeleteWeightDialog(entry),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                    ),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'addWeightFab',
        onPressed: _addWeightDialog,
        label: Text(fabLabel),
        icon: const Icon(Icons.add),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
    );
  }
}

// =============================================================================
// RESTE DES ONGLETS (avec intégration Premium et UsageTracker)
// =============================================================================

class UserLimits {
  static const int freePhotoAnalysisPerDay = 1;
  static const int freeScanAnalysisPerDay = 5;
  static const int freeAiApiPerDay =
      5; // Used for text analysis, meal plans, etc.
  static const int freeDeepSeekApiPerDay = freeAiApiPerDay;
}

class ProductDetailPage extends StatefulWidget {
  final String barcode;
  final Function(ScannedProduct) onProductScanned;
  final Function(FoodEntry) onAddFoodEntry;
  final bool isPremiumUser;
  final UsageTrackerService usageTrackerService;

  const ProductDetailPage({
    super.key,
    required this.barcode,
    required this.onProductScanned,
    required this.onAddFoodEntry,
    required this.isPremiumUser,
    required this.usageTrackerService,
  });

  @override
  State<ProductDetailPage> createState() => _ProductDetailPageState();
}

class _ProductDetailPageState extends State<ProductDetailPage> {
  bool _isProcessing = false;
  bool _isAiAnalyzing = false;
  String? _errorMessage;

  String? _productName;
  String? _productCategory;
  String? _specificCategoryTag;
  String? _nutriScore;
  Map<String, dynamic>? _nutriments;
  Map<String, dynamic>? _ecoscoreData;
  String? _vegetarianStatus;
  String? _imageUrl;
  List<dynamic>? _additivesTags;

  double? _overallHealthScore;
  double? _categoryHealthScore;
  List<Map<String, dynamic>> _betterAlternatives = [];
  bool _alternativesSearchDone = false;

  List<Map<String, dynamic>>? _analyzedIngredients;
  String? _aiOverallHealthVerdict;
  String? _aiSummary;

  bool _isEcoScoreEstimated = false;
  String? _ecoScoreGrade;
  double? _ecoScoreValue;
  String? _lifecycleSummary;
  List<dynamic>? _bonusPoints;
  List<dynamic>? _malusPoints;
  String? _environmentalPerspective;
  List<dynamic>? _environmentalWarnings;
  String? _co2Info;
  Map<String, double>? _lifecycleBreakdown;
  String? _globalEcoScoreGrade;

  final TextEditingController _quantityController = TextEditingController(
    text: '100',
  );
  double _consumedGrams = 100.0;
  double? _servingQuantity;
  String? _servingSizeLabel;

  @override
  void dispose() {
    _quantityController.dispose();
    super.dispose();
  }

  double _scaledValue(dynamic val100g) =>
      safeParseDouble(val100g) * (_consumedGrams / 100.0);

  double? _getKcalPer100g(Map<String, dynamic>? nutriments) {
    if (nutriments == null) return null;
    for (final key in [
      'energy-kcal_100g',
      'energy-kcal_value',
      'energy-kcal',
    ]) {
      final v = nutriments[key];
      if (v != null && v.toString().trim().isNotEmpty) {
        final parsed = parseLocalizedDouble(v.toString());
        if (parsed != null && parsed >= 0) return parsed;
      }
    }
    for (final kjKey in ['energy-kj_100g', 'energy_100g', 'energy']) {
      final v = nutriments[kjKey];
      if (v != null) {
        final parsed = safeParseDouble(v);
        if (parsed > 0) return parsed / 4.184;
      }
    }
    // Fallback depuis les macros si disponibles
    final p = safeParseDouble(nutriments['proteins_100g']);
    final c = safeParseDouble(nutriments['carbohydrates_100g']);
    final f = safeParseDouble(nutriments['fat_100g']);
    if (p > 0 || c > 0 || f > 0) {
      return (p * 4) + (c * 4) + (f * 9);
    }
    return null;
  }

  List<String> _categoryHierarchyTags = [];

  Future<void> _scanNutritionalLabelFallback() async {
    final picker = ImagePicker();
    final XFile? image = await picker.pickImage(
      source: ImageSource.camera,
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 80,
    );
    if (image == null) return;

    setState(() => _isProcessing = true);

    try {
      final ocrJsonStr = await SL.mealVision.extractNutritionLabelOCR(
        File(image.path),
      );
      if (ocrJsonStr != null) {
        final cleanJson =
            ocrJsonStr.replaceAll('```json', '').replaceAll('```', '').trim();
        final Map<String, dynamic> data = json.decode(cleanJson);

        setState(() {
          _productName = "Aliment (Scan Étiquette OCR)";
          _nutriments = {
            'energy-kcal_100g': data['calories'],
            'proteins_100g': data['proteins'],
            'carbohydrates_100g': data['carbs'],
            'fat_100g': data['fats'],
          };
          _errorMessage = null;
          _isProcessing = false;
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage =
            "Impossible de lire le tableau nutritionnel. Entrez les valeurs manuellement.";
        _isProcessing = false;
      });
    }
  }

  double? _globalEcoScoreValue;
  String? _globalEcoScoreJustification;

  @override
  void initState() {
    super.initState();
    _fetchAndAnalyzeProduct();
  }

  Future<void> _fetchAndAnalyzeProduct() async {
    _resetAllState();
    await fetchProductData(widget.barcode);
  }

  void _resetAllState() {
    setState(() {
      _isProcessing = true;
      _isAiAnalyzing = false;
      _productName = "Recherche en cours...";
      _errorMessage = null;
      _nutriScore = null;
      _nutriments = null;
      _ecoscoreData = null;
      _vegetarianStatus = null;
      _imageUrl = null;
      _overallHealthScore = null;
      _categoryHealthScore = null;
      _betterAlternatives = [];
      _alternativesSearchDone = false;
      _productCategory = null;
      _specificCategoryTag = null;
      _analyzedIngredients = null;
      _aiOverallHealthVerdict = null;
      _aiSummary = null;
      _isEcoScoreEstimated = false;
      _ecoScoreGrade = null;
      _ecoScoreValue = null;
      _lifecycleSummary = null;
      _bonusPoints = null;
      _malusPoints = null;
      _environmentalPerspective = null;
      _environmentalWarnings = null;
      _co2Info = null;
      _globalEcoScoreGrade = null;
      _globalEcoScoreValue = null;
      _globalEcoScoreJustification = null;
      _lifecycleBreakdown = null;
      _additivesTags = null;
      _consumedGrams = 100.0;
      _servingQuantity = null;
      _servingSizeLabel = null;
      _quantityController.text = '100';
    });
  }

  Future<void> fetchProductData(String barcode) async {
    final url = Uri.parse(
      'https://world.openfoodfacts.org/api/v2/product/$barcode.json?fields=product_name,nutriscore_grade,nutriments,ingredients,categories_tags,categories,categories_hierarchy,ecoscore_data,ecoscore_grade,ecoscore_score,ingredients_analysis_tags,image_front_url,additives_tags,serving_quantity,serving_size',
    );

    try {
      final response = await http.get(
        url,
        headers: const {'User-Agent': 'NutriZenApp/1.0 (contact@nutrizen.app)'},
      );
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 1 && data['product'] != null) {
          final product = data['product'];
          final productName = product['product_name'] ?? 'Nom non trouvé';
          final productCategory = product['categories'] ?? 'Catégorie inconnue';
          final double parsedServing = safeParseDouble(
            product['serving_quantity'],
          );
          final double initialGrams = parsedServing > 0 ? parsedServing : 100.0;

          if (!mounted) return;
          setState(() {
            _productName = productName;
            _nutriScore =
                product['nutriscore_grade']?.toString().toUpperCase() ?? 'N/A';
            _nutriments =
                product['nutriments'] is Map
                    ? Map<String, dynamic>.from(product['nutriments'] as Map)
                    : null;
            _productCategory = productCategory;
            _ecoscoreData =
                product['ecoscore_data'] is Map
                    ? Map<String, dynamic>.from(product['ecoscore_data'] as Map)
                    : null;
            _ecoScoreGrade =
                product['ecoscore_grade']?.toString().toUpperCase();
            _ecoScoreValue = parseLocalizedDouble(
              product['ecoscore_score']?.toString(),
            );
            _imageUrl = product['image_front_url'];
            _additivesTags = product['additives_tags'];
            _servingQuantity = parsedServing > 0 ? parsedServing : null;
            _servingSizeLabel = product['serving_size']?.toString();
            _consumedGrams = initialGrams;
            _quantityController.text =
                initialGrams % 1 == 0
                    ? initialGrams.toInt().toString()
                    : initialGrams.toStringAsFixed(1);
            _isAiAnalyzing = false;
          });

          widget.onProductScanned(
            ScannedProduct(
              name: productName,
              barcode: barcode,
              imageUrl: _imageUrl,
              nutriScore: _nutriScore,
              scannedDate: DateTime.now(),
              rawData: {
                'nutriments': product['nutriments'],
                'categories': product['categories'],
                'categories_tags': product['categories_tags'],
                'ecoscore_data': product['ecoscore_data'],
                'ecoscore_grade': product['ecoscore_grade'],
                'nutriscore_grade': product['nutriscore_grade'],
              },
            ),
          );

          List<dynamic> analysisTags =
              product['ingredients_analysis_tags'] ?? [];
          if (analysisTags.contains('en:vegan')) {
            _vegetarianStatus = 'vegan';
          } else if (analysisTags.contains('en:vegetarian')) {
            _vegetarianStatus = 'vegetarian';
          } else if (analysisTags.contains('en:non-vegetarian')) {
            _vegetarianStatus = 'non-vegetarian';
          } else {
            _vegetarianStatus = 'unknown';
          }

          final List<String> hierarchyTags = [];
          if (product['categories_hierarchy'] is List) {
            hierarchyTags.addAll(
              (product['categories_hierarchy'] as List)
                  .map((e) => e.toString())
                  .where((e) => e.isNotEmpty),
            );
          }
          if (hierarchyTags.isEmpty && product['categories_tags'] is List) {
            hierarchyTags.addAll(
              (product['categories_tags'] as List)
                  .map((e) => e.toString())
                  .where((e) => e.isNotEmpty),
            );
          }
          _categoryHierarchyTags = hierarchyTags;
          if (hierarchyTags.isNotEmpty) {
            _specificCategoryTag = hierarchyTags.last;
          }

          List<String> rawIngredientNames = [];
          if (product['ingredients'] != null &&
              (product['ingredients'] as List).isNotEmpty) {
            for (var ing in product['ingredients']) {
              String name = ing['text']?.toLowerCase() ?? '';
              if (name.isNotEmpty) rawIngredientNames.add(name);
            }
          }

          // 1. Toujours analyser les données environnementales officielles OpenFoodFacts (sans IA)
          _parseOfficialEnvironmentalData();

          // 2. Analyse IA avancée réservée au Premium (les utilisateurs Free scannent librement sans appel IA)
          if (widget.isPremiumUser) {
            await _analyzeProductMegaPromptWithAI(
              productName,
              rawIngredientNames,
              productCategory,
              _vegetarianStatus!,
            );
          }

          analyzeProduct(product);
          _calculateFinalOverallHealthScore();
          if (_categoryHierarchyTags.isNotEmpty) {
            await fetchBetterAlternatives(_categoryHierarchyTags, barcode);
          }
          if (mounted) {
            setState(() {
              _alternativesSearchDone = true;
            });
          }
        } else {
          if (mounted) {
            setState(
              () => _errorMessage = AppLocalizations.of(context)!.scanNotFound,
            );
          }
        }
      } else {
        if (mounted) {
          setState(
            () =>
                _errorMessage =
                    AppLocalizations.of(context)!.commonServerConnectionError,
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _errorMessage = 'Une erreur est survenue : $e');
      }
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
          _isAiAnalyzing = false;
          if (_errorMessage != null) _productName = null;
        });
      }
    }
  }

  void _parseOfficialEnvironmentalData() {
    final List<String> bonuses = [];
    final List<String> maluses = [];
    final List<String> warnings = [];
    String? co2Info;
    Map<String, double>? breakdown;
    String? summary;

    if (_ecoscoreData != null) {
      final adjustments = _ecoscoreData!['adjustments'];
      if (adjustments is Map) {
        final productionSystem = adjustments['production_system'];
        if (productionSystem is Map &&
            productionSystem['labels'] is List &&
            (productionSystem['labels'] as List).isNotEmpty) {
          for (var label in productionSystem['labels']) {
            bonuses.add(
              "Label: ${label.toString().replaceAll('en:', '').replaceAll('fr:', '').replaceAll('-', ' ').capitalize()}",
            );
          }
        }

        final packaging = adjustments['packaging'];
        if (packaging is Map) {
          if (packaging['non_recyclable_and_non_biodegradable_materials']
                  ?.toString() ==
              '1') {
            maluses.add("Emballage non recyclable et non biodégradable");
          }
          if (packaging['packagings'] is List) {
            for (var pack in packaging['packagings']) {
              if (pack is Map &&
                  pack['recycling'] != 'en:recyclable' &&
                  pack['recycling'] != 'en:unknown' &&
                  pack['material'] != null) {
                maluses.add(
                  "Matériau d'emballage difficile à recycler : ${pack['material'].toString().replaceAll('en:', '').replaceAll('fr:', '')}",
                );
              }
            }
          }
        }

        final threatened = adjustments['threatened_species'];
        if (threatened is Map && threatened['ingredient'] != null) {
          final ingredient =
              threatened['ingredient']
                  .toString()
                  .replaceAll('en:', '')
                  .replaceAll('fr:', '')
                  .capitalize();
          warnings.add(
            "Contient une espèce potentiellement menacée : $ingredient",
          );
        }
      }

      final agribalyseData = _ecoscoreData!['agribalyse'];
      if (agribalyseData is Map) {
        if (agribalyseData['co2_total'] != null) {
          final co2 = safeParseDouble(agribalyseData['co2_total']);
          if (co2 > 0) {
            co2Info = "${co2.toStringAsFixed(2)} kg CO₂eq / kg de produit";
          }
        }

        const Map<String, String> scoreMapping = {
          'co2_agriculture': 'Agriculture',
          'co2_consumption': 'Consommation',
          'co2_distribution': 'Distribution',
          'co2_packaging': 'Emballage',
          'co2_processing': 'Transformation',
          'co2_transportation': 'Transport',
        };

        final Map<String, double> tempBreakdown = {};
        double totalImpactPoints = 0;
        agribalyseData.forEach((key, value) {
          if (scoreMapping.containsKey(key) && value is num && value > 0) {
            totalImpactPoints += value.toDouble();
          }
        });
        if (totalImpactPoints > 0) {
          agribalyseData.forEach((key, value) {
            if (scoreMapping.containsKey(key) && value is num && value > 0) {
              final pct = (value.toDouble() / totalImpactPoints) * 100;
              if (pct > 0.5) {
                tempBreakdown[scoreMapping[key]!] = pct;
              }
            }
          });
          if (tempBreakdown.isNotEmpty) {
            breakdown = tempBreakdown;
          }
        }
      }
    }

    final validGrade =
        _ecoScoreGrade != null &&
        ['A', 'B', 'C', 'D', 'E'].contains(_ecoScoreGrade!.toUpperCase());

    if (validGrade ||
        _ecoScoreValue != null ||
        co2Info != null ||
        bonuses.isNotEmpty ||
        maluses.isNotEmpty) {
      final gradeLabel = validGrade ? ' (Note $_ecoScoreGrade)' : '';
      summary =
          "Analyse basée sur les données officielles Eco-Score OpenFoodFacts$gradeLabel. L'impact prend en compte la production, le transport, l'emballage et les labels.";
    }

    if (mounted) {
      setState(() {
        _isEcoScoreEstimated = false;
        _bonusPoints = bonuses.isNotEmpty ? bonuses : null;
        _malusPoints = maluses.isNotEmpty ? maluses : null;
        _environmentalWarnings = warnings.isNotEmpty ? warnings : null;
        _co2Info = co2Info;
        _lifecycleBreakdown = breakdown;
        _lifecycleSummary = summary;
      });
    }
  }

  Future<void> _processEnvironmentalImpact(
    String productName,
    List<String> rawIngredients,
    String category,
  ) async {
    setState(() {
      _bonusPoints = [];
      _malusPoints = [];
      _environmentalWarnings = [];
      _lifecycleSummary = null;
      _co2Info = null;
      _lifecycleBreakdown = null;
      _isEcoScoreEstimated = true;
    });

    if (_ecoscoreData != null && _ecoscoreData!['adjustments'] != null) {
      setState(() => _isEcoScoreEstimated = false);

      final adjustments = _ecoscoreData!['adjustments'];
      List<String> bonuses = [];
      List<String> maluses = [];
      List<String> warnings = [];

      if (adjustments['production_system'] != null) {
        final productionSystem = adjustments['production_system'];
        if (productionSystem['labels'] != null &&
            (productionSystem['labels'] as List).isNotEmpty) {
          for (var label in productionSystem['labels']) {
            bonuses.add(
              "Label: ${label.toString().replaceAll('en:', '').replaceAll('-', ' ').capitalize()}",
            );
          }
        }
      }

      if (adjustments['packaging'] != null) {
        final packaging = adjustments['packaging'];
        if (packaging['non_recyclable_and_non_biodegradable_materials'] ==
            '1') {
          maluses.add("Emballage non recyclable et non biodégradable");
        }
        if (packaging['packagings'] != null) {
          for (var pack in packaging['packagings']) {
            if (pack['recycling'] != 'en:recyclable' &&
                pack['recycling'] != 'en:unknown') {
              maluses.add(
                "Matériau d'emballage difficile à recycler: ${pack['material'].toString().replaceAll('en:', '')}",
              );
            }
          }
        }
      }

      if (adjustments['threatened_species'] != null) {
        final threatened = adjustments['threatened_species'];
        if (threatened['ingredient'] != null) {
          String ingredient =
              threatened['ingredient']
                  .toString()
                  .replaceAll('en:', '')
                  .capitalize();
          warnings.add(
            "Contient une espèce potentiellement menacée: $ingredient",
          );
        }
      }

      if (_ecoscoreData!['agribalyse'] != null) {
        final agribalyseData = _ecoscoreData!['agribalyse'];
        if (agribalyseData['co2_total'] != null) {
          final co2 = (agribalyseData['co2_total'] as num).toDouble();
          setState(() {
            _co2Info = "${co2.toStringAsFixed(2)} kg CO₂eq / kg de produit";
          });
        }

        final Map<String, String> scoreMapping = {
          'score_agriculture': 'Agriculture',
          'score_consumption': 'Consommation',
          'score_distribution': 'Distribution',
          'score_packaging': 'Emballage',
          'score_processing': 'Transformation',
          'score_transportation': 'Transport',
        };

        Map<String, double> breakdown = {};
        double totalImpactPoints = 0;

        agribalyseData.forEach((key, value) {
          if (scoreMapping.containsKey(key) && value is num) {
            totalImpactPoints += value;
          }
        });

        if (totalImpactPoints > 0) {
          agribalyseData.forEach((key, value) {
            if (scoreMapping.containsKey(key) && value is num) {
              final percentage = (value / totalImpactPoints) * 100;
              if (percentage > 0.1) {
                breakdown[scoreMapping[key]!] = percentage;
              }
            }
          });
          if (breakdown.isNotEmpty) {
            setState(() {
              _lifecycleBreakdown = breakdown;
            });
          }
        }
      }

      setState(() {
        _bonusPoints = bonuses;
        _malusPoints = maluses;
        _environmentalWarnings = warnings;
        _lifecycleSummary =
            "Analyse basée sur les données officielles Eco-Score. L'impact est calculé en fonction de l'origine des ingrédients, des méthodes de production, de l'emballage et des labels.";
      });
    } else {
      setState(() => _isEcoScoreEstimated = true);
      if (rawIngredients.isNotEmpty) {
        await _analyzeEnvironmentalImpactWithAI(
          productName,
          rawIngredients,
          category,
        );
      } else {
        await _deduceEnvironmentalImpactWithAI(productName, category);
      }
    }
  }

  Future<void> _runAiEnvironmentalAnalysis(
    String prompt, {
    bool isGlobalScore = false,
  }) async {
    // Increment handled by backend Cloud Function
    try {
      final result = await SL.aiService.fetchJSONResponse(
        prompt: prompt,
        temperature: 0.4,
      );

      if (result != null) {
        if (isGlobalScore) {
          setState(() {
            _globalEcoScoreGrade = result['eco_score_grade'];
            _globalEcoScoreValue =
                (result['eco_score_value'] as num?)?.toDouble();
            _globalEcoScoreJustification = result['justification'];
          });
        } else {
          setState(() {
            _ecoScoreGrade ??= result['eco_score_grade'];
            _ecoScoreValue ??= (result['eco_score_value'] as num?)?.toDouble();
            _lifecycleSummary = result['lifecycle_summary'];
            if (_co2Info == null && result['co2_emissions'] != null) {
              _co2Info = result['co2_emissions'];
            }
            _bonusPoints = result['bonus_points'];
            _malusPoints = result['malus_points'];
            _environmentalPerspective = result['perspective'];
            _environmentalWarnings = result['warnings'];
          });
        }
      } else {
        print('DeepSeek: réponse vide pour l\'analyse environnementale.');
      }
    } catch (e) {
      print('Erreur lors de l\'appel à DeepSeek (Environnement): $e');
    }
  }

  Future<void> _analyzeEnvironmentalImpactWithAI(
    String productName,
    List<String> ingredients,
    String category,
  ) async {
    final String prompt = '''
    En tant qu'expert en analyse du cycle de vie des aliments, analyse l'impact environnemental du produit "$productName" (catégorie: "$category") basé sur sa liste d'ingrédients: "${ingredients.join(', ')}".

    Fournis une réponse au format JSON strict. Le JSON doit contenir :
    - "eco_score_grade": Une lettre de A à E (A = Très faible impact, E = Très fort impact).
    - "eco_score_value": Une note chiffrée de 0 à 100 (0 = Très fort impact, 100 = Très faible impact).
    - "lifecycle_summary": Un résumé détaillé de l'analyse du cycle de vie. Justifie ton estimation en te basant sur les ingrédients fournis (ex: "La présence de boeuf augmente fortement l'empreinte carbone...", "Le transport de cacao a un impact significatif...").
    - "co2_emissions": Une estimation textuelle des émissions de CO2. Exemple: "Estimé à 1.5 kg CO₂eq / kg de produit". Si impossible, mets null.
    - "bonus_points": Une liste de 2-3 points positifs potentiels basés sur les ingrédients ou le processus. (Ex: "Agriculture biologique", "Emballage recyclable").
    - "malus_points": Une liste de 2-3 points négatifs probables basés sur les ingrédients ou le processus. (Ex: "Ingrédients importés de loin", "Emballage non recyclable").
    - "perspective": Un court paragraphe de mise en perspective comparant l'impact de ce produit à des produits similaires ou d'autres catégories. (Ex: "Bien que son score soit moyen, son impact reste bien inférieur à celui de la viande rouge...", ou "En tant que produit transformé, son impact est plus élevé que celui des légumes bruts.").
    - "warnings": Une liste de points de vigilance importants. Identifie les ingrédients ou aspects pouvant être liés à des problématiques sensibles (déforestation, surpêche, espèces menacées, utilisation excessive de pesticides). Sois prudent et factuel. (Ex: "L'huile de palme est souvent associée à la déforestation.", "Le thon peut provenir de stocks menacés.").
    ''';
    await _runAiEnvironmentalAnalysis(prompt);
  }

  Future<void> _deduceEnvironmentalImpactWithAI(
    String productName,
    String category,
  ) async {
    final String prompt = '''
    En tant qu'expert en analyse du cycle de vie des aliments, DÉDUIS l'impact environnemental probable du produit "$productName" (catégorie: "$category"), pour lequel la liste d'ingrédients est manquante. Base-toi sur les ingrédients et processus typiques de cette catégorie.

    Fournis une réponse au format JSON strict. Le JSON doit contenir :
    - "eco_score_grade": Une lettre de A à E (A = Très faible impact, E = Très fort impact).
    - "eco_score_value": Une note chiffrée de 0 à 100 (0 = Très fort impact, 100 = Très faible impact).
    - "lifecycle_summary": Un résumé détaillé de l'analyse du cycle de vie déduite. Justifie ton estimation en mentionnant les ingrédients probables (ex: "Contient probablement de l'huile de palme et du sucre dont la production peut avoir un impact...", "Le transport de ces produits transformés augmente l'empreinte.").
    - "co2_emissions": Une estimation textuelle des émissions de CO2. Exemple: "Environ 0.8 kg CO₂eq / kg de produit". Si impossible, mets null.
    - "bonus_points": Une liste de 2-3 points positifs potentiels basés sur ta déduction.
    - "malus_points": Une liste de 2-3 points négatifs probables basés sur ta déduction.
    - "perspective": Un court paragraphe de mise en perspective comparant l'impact probable de ce produit à des produits similaires ou d'autres catégories. (Ex: "L'impact d'une pâte à tartiner est généralement élevé à cause du cacao et de l'huile de palme, mais reste inférieur à celui de la plupart des produits carnés.").
    - "warnings": Une liste de points de vigilance probables (ex: "Forte probabilité de contenir de l'huile de palme, associée à la déforestation.", "Présence probable de substances controversées.").
    ''';
    await _runAiEnvironmentalAnalysis(prompt);
  }

  Future<void> _analyzeGlobalEnvironmentalImpactWithAI(
    String productName,
    List<String> rawIngredients,
    String category,
    String knownVegStatus,
  ) async {
    String ingredientsList =
        rawIngredients.isEmpty
            ? "liste des ingrédients non fournie"
            : rawIngredients.join(', ');

    final String prompt = '''
    En tant qu'expert en impact environnemental alimentaire global, évalue l'éco-score GLOBAL du produit "$productName" (catégorie: "$category", ingrédients: "$ingredientsList", statut végétarien/végétalien connu: "$knownVegStatus").

    Ta mission est de fournir une note qui reflète l'impact réel de ce produit par rapport à l'ENSEMBLE du système alimentaire, et pas seulement par rapport à sa propre catégorie. Tu dois comparer son impact à celui d'autres grandes catégories comme les légumes frais, les légumineuses, la volaille, la viande rouge (bœuf), les produits laitiers, et les aliments ultra-transformés. Par exemple, une pâte à tartiner (cacao, huile de palme) et un steak haché industriel ont tous deux des impacts négatifs, mais tu dois déterminer lequel est globalement plus dommageable pour la planète et justifier pourquoi.

    Fournis une réponse au format JSON strict. Le JSON doit contenir :
    - "eco_score_grade": Une lettre de A à E (A = Très faible impact global, E = Très fort impact global).
    - "eco_score_value": Une note chiffrée de 0 à 100 (0 = Très fort impact global, 100 = Très faible impact global).
    - "justification": Un paragraphe détaillé expliquant la note globale. Commence par situer le produit sur le spectre global de l'impact alimentaire. Ensuite, justifie en comparant explicitement le produit à d'autres catégories. Par exemple: "Ce produit carné a un impact intrinsèquement élevé comparé aux alternatives végétales, même si sa production est optimisée. L'élevage bovin est un contributeur majeur au méthane, un gaz à effet de serre bien plus puissant que le CO2, et requiert d'énormes surfaces agricoles, contribuant à la déforestation. Son impact est donc bien supérieur à celui des plats préparés végétariens, malgré leur transformation." ou "Bien que ce produit soit ultra-transformé et contienne des ingrédients comme l'huile de palme potentiellement liés à la déforestation, son impact global reste inférieur à celui de la plupart des produits d'origine animale comme le fromage ou la viande rouge, en raison des émissions de gaz à effet de serre et de l'utilisation des terres beaucoup plus faibles."
    ''';
    await _runAiEnvironmentalAnalysis(prompt, isGlobalScore: true);
  }

  void _applyAiProductAnalysisResult(Map<String, dynamic> result) {
    final health = result['health_analysis'] as Map<String, dynamic>? ?? {};
    final env = result['environmental_analysis'] as Map<String, dynamic>? ?? {};

    setState(() {
      // --- PARSING SANTÉ ---
      _analyzedIngredients = List<Map<String, dynamic>>.from(
        health['analyzed_ingredients'] ?? [],
      );
      _aiOverallHealthVerdict = health['overall_health_verdict'] as String?;
      _aiSummary = health['health_summary'] as String?;
      if (_vegetarianStatus == 'unknown') {
        _vegetarianStatus =
            (health['vegetarian_status_analysis'] as Map?)?['status']
                as String? ??
            'unknown';
      }

      // --- PARSING ENVIRONNEMENT (complète les données officielles OFF sans les écraser si déjà présentes) ---
      final hasOfficialEco =
          _ecoScoreGrade != null &&
          ['A', 'B', 'C', 'D', 'E'].contains(_ecoScoreGrade!.toUpperCase());
      if (!hasOfficialEco && env['eco_score_grade'] != null) {
        _ecoScoreGrade = env['eco_score_grade'].toString().toUpperCase();
        _isEcoScoreEstimated = true;
      }
      if (_ecoScoreValue == null && env['eco_score_value'] != null) {
        _ecoScoreValue = safeParseDouble(env['eco_score_value']);
      }
      _globalEcoScoreGrade = env['global_eco_score_grade'] as String?;
      _globalEcoScoreValue = safeParseDouble(env['global_eco_score_value']);
      _globalEcoScoreJustification = env['global_justification'] as String?;
      _lifecycleSummary ??= env['lifecycle_summary'] as String?;
      _co2Info ??= env['co2_emissions'] as String?;
      if (_bonusPoints == null || _bonusPoints!.isEmpty) {
        _bonusPoints = env['bonus_points'] as List<dynamic>?;
      }
      if (_malusPoints == null || _malusPoints!.isEmpty) {
        _malusPoints = env['malus_points'] as List<dynamic>?;
      }
      _environmentalPerspective = env['perspective'] as String?;
      if (_environmentalWarnings == null || _environmentalWarnings!.isEmpty) {
        _environmentalWarnings = env['warnings'] as List<dynamic>?;
      }
    });
  }

  Future<void> _analyzeProductMegaPromptWithAI(
    String productName,
    List<String> rawIngredients,
    String category,
    String knownVegStatus,
  ) async {
    final cacheKey = 'product_ai_cache_${widget.barcode}';
    try {
      final prefs = await SharedPreferences.getInstance();
      final cachedJson = prefs.getString(cacheKey);
      if (cachedJson != null && cachedJson.isNotEmpty) {
        final cachedMap = json.decode(cachedJson) as Map<String, dynamic>;
        if (mounted) {
          _applyAiProductAnalysisResult(cachedMap);
        }
        return;
      }
    } catch (e) {
      debugPrint('Erreur lecture cache IA produit: $e');
    }

    if (mounted) {
      if (!mounted) return;
    setState(() => _isAiAnalyzing = true);
    }

    final String ingredientsList =
        rawIngredients.isNotEmpty
            ? rawIngredients.join(', ')
            : "Non renseignée (Déduis la composition habituelle pour la catégorie '$category' et le produit '$productName')";
    final String prompt = '''
    En tant qu'expert mondial en nutrition, santé et analyse du cycle de vie (ACV) des aliments, analyse le produit "$productName" (catégorie: "$category", statut végétarien: "$knownVegStatus") avec les ingrédients: "$ingredientsList".

    Tu dois fournir une analyse COMPLÈTE en un seul rapport JSON strict respectant EXACTEMENT cette structure :
    {
      "health_analysis": {
        "analyzed_ingredients": [ {"name": "ing1", "description": "role", "category": "Sucre", "health_score": 3} ],
        "overall_health_verdict": "Bon",
        "health_summary": "Résumé santé en 2 phrases",
        "vegetarian_status_analysis": {"status": "vegetarian", "justification": "..."}
      },
      "environmental_analysis": {
        "eco_score_grade": "B",
        "eco_score_value": 75.0,
        "global_eco_score_grade": "B",
        "global_eco_score_value": 70.0,
        "global_justification": "Comparaison globale vs autres catégories (viande, légumes, etc.)",
        "lifecycle_summary": "Analyse ACV basée sur les ingrédients",
        "co2_emissions": "1.2 kg CO2eq / kg",
        "bonus_points": ["Label Bio"],
        "malus_points": ["Emballage plastique"],
        "perspective": "Mise en perspective écologique",
        "warnings": ["Huile de palme (déforestation)"]
      }
    }
    ''';

    try {
      final result = await SL.aiService.fetchJSONResponse(
        prompt: prompt,
        temperature: 0.4,
        apiType: 'scan_analysis_ia',
      );
      if (result != null && mounted) {
        _applyAiProductAnalysisResult(result);
        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(cacheKey, json.encode(result));
        } catch (e) {
          debugPrint('Erreur sauvegarde cache IA produit: $e');
        }
      }
    } catch (e) {
      debugPrint('Erreur Mega-Prompt IA: $e');
      if (mounted && e is FirebaseFunctionsException && e.code == 'resource-exhausted') {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AIService.formatErrorMessage(e)),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isAiAnalyzing = false);
      }
    }
  }

  Future<void> _analyzeProductWithAI(
    String productName,
    List<String> rawIngredients,
    String category,
    String knownVegStatus,
  ) async {
    if (rawIngredients.isEmpty) {
      setState(() {
        _aiSummary =
            "Analyse des ingrédients impossible car la liste n'est pas fournie.";
      });
      return;
    }
    final String ingredientsList = rawIngredients.join(', ');
    final String prompt = '''
    En tant qu'expert en nutrition et alimentation, analyse le produit "$productName" avec les ingrédients suivants: "$ingredientsList". Le statut connu est "$knownVegStatus".
    IMPORTANT: N'analyse PAS les additifs (codes E) dans la liste 'analyzed_ingredients', ils sont gérés séparément. Concentre-toi sur les autres ingrédients.

    Fournis une réponse au format JSON strict. Le JSON doit contenir:
    - "analyzed_ingredients": Une liste où chaque élément est un objet pour les ingrédients NON-ADDITIFS avec:
        - "name": Le nom de l'ingrédient.
        - "description": Une brève description de son rôle et son impact sur la santé.
        - "category": Une catégorie simple ("Sucre", "Céréale", "Huile Végétale", "Sel", "Fruit", "Légume", "Autre").
        - "health_score": Une note de santé de 1 à 5 (1=Très mauvais, 5=Très bon).
    - "overall_health_verdict": Un verdict global concis ("Excellent", "Bon", "Moyen", "Médiocre", "À éviter").
    - "health_summary": Un résumé de 2-3 phrases expliquant le verdict, en mettant en avant les points forts et faibles.
    - "vegetarian_status_analysis": Un objet avec "status" ('vegan', 'vegetarian', ou 'non-vegetarian') et "justification" déduisant le statut le plus probable en te basant sur les ingrédients, surtout si le statut connu est "unknown". Justifie brièvement.
    ''';
    try {
      final result = await SL.aiService.fetchJSONResponse(
        prompt: prompt,
        temperature: 0.3,
      );

      if (result != null) {
        setState(() {
          _analyzedIngredients = List<Map<String, dynamic>>.from(
            result['analyzed_ingredients'],
          );
          _aiOverallHealthVerdict = result['overall_health_verdict'];
          _aiSummary = result['health_summary'];
          if (_vegetarianStatus == 'unknown') {
            _vegetarianStatus =
                result['vegetarian_status_analysis']?['status'] ?? 'unknown';
          }
        });
      } else {
        print('IA: réponse vide pour l\'analyse des ingrédients.');
      }
    } catch (e) {
      print('Erreur lors de l\'appel à l\'IA (Ingrédients): $e');
    }
  }

  void _calculateFinalOverallHealthScore() {
    double baseScore = 0.0;
    int scoreCount = 0;

    if (_nutriScore != null) {
      baseScore += calculateOverallHealthScore(_nutriScore);
      scoreCount++;
    }
    if (_categoryHealthScore != null) {
      baseScore += _categoryHealthScore!;
      scoreCount++;
    }
    if (_aiOverallHealthVerdict != null) {
      double aiIngrScore = 5.0;
      final String verdictClean = (_aiOverallHealthVerdict ?? '').toLowerCase();
      if (verdictClean.contains('excel')) {
        aiIngrScore = 9.5;
      } else if (verdictClean.contains('bon')) {
        aiIngrScore = 7.5;
      } else if (verdictClean.contains('moyen')) {
        aiIngrScore = 5.0;
      } else if (verdictClean.contains('diocre') ||
          verdictClean.contains('viter')) {
        aiIngrScore = 1.0;
      }
      baseScore += aiIngrScore;
      scoreCount++;
    }

    if (scoreCount > 0) {
      setState(() {
        _overallHealthScore = (baseScore / scoreCount).clamp(0.0, 10.0);
      });
    } else if (_nutriScore != null) {
      setState(() {
        _overallHealthScore = calculateOverallHealthScore(_nutriScore);
      });
    } else {
      setState(() {
        _overallHealthScore = null;
      });
    }
  }

  void analyzeProduct(Map<String, dynamic> product) {
    _nutriments = product['nutriments'];
    if (_nutriments == null) return;
    String category = _specificCategoryTag?.replaceAll('en:', '') ?? 'unknown';
    _categoryHealthScore = calculateCategoryScore(_nutriments!, category);
  }

  MealType _deduceMealTypeFromTime(DateTime time) {
    if (time.hour >= 5 && time.hour < 10) return MealType.breakfast;
    if (time.hour >= 10 && time.hour < 14) return MealType.lunch;
    if (time.hour >= 14 && time.hour < 18) return MealType.snack;
    if (time.hour >= 18 && time.hour < 22) return MealType.dinner;
    return MealType.snack;
  }

  double calculateOverallHealthScore(String? nutriScore) {
    switch (nutriScore?.toLowerCase()) {
      case 'a':
        return 9.5;
      case 'b':
        return 7.5;
      case 'c':
        return 5.0;
      case 'd':
        return 2.5;
      case 'e':
        return 1.0;
      default:
        return 5.0;
    }
  }

  double calculateCategoryScore(
    Map<String, dynamic> nutriments,
    String category,
  ) {
    double sugar = safeParseDouble(nutriments['sugars_100g']);
    double saturatedFat = safeParseDouble(nutriments['saturated-fat_100g']);
    double salt = safeParseDouble(nutriments['salt_100g']);
    double score = 10.0;

    if (category.contains('candies') || category.contains('sweets')) {
      if (sugar > 60) {
        score -= 6;
      } else if (sugar > 40)
        score -= 3;
      if (saturatedFat > 5) score -= 2;
    } else if (category.contains('cereals')) {
      if (sugar > 25) {
        score -= 5;
      } else if (sugar > 15)
        score -= 3;
      if (saturatedFat > 5) score -= 2;
    } else {
      if (sugar > 22.5) {
        score -= 3;
      } else if (sugar > 10)
        score -= 1.5;
      if (saturatedFat > 10) {
        score -= 3;
      } else if (saturatedFat > 5)
        score -= 1.5;
      if (salt > 1.8) {
        score -= 3;
      } else if (salt > 1.2)
        score -= 1.5;
    }
    return score < 0 ? 0 : score;
  }

  Future<void> fetchBetterAlternatives(
    List<String> categoryHierarchy,
    String originalBarcode,
  ) async {
    // Parcourir de la catégorie la plus spécifique vers la plus générale jusqu'à trouver des alternatives
    final tagsToTry = categoryHierarchy.reversed.take(4).toList();
    for (final categoryTag in tagsToTry) {
      final searchUrl = Uri.https('world.openfoodfacts.org', '/api/v2/search', {
        'categories_tags': categoryTag,
        'page_size': '25',
        'sort_by': 'unique_scans_n',
        'fields':
            'code,product_name,nutriscore_grade,image_front_small_url,nutriments',
      });
      try {
        final response = await http
            .get(
              searchUrl,
              headers: const {
                'User-Agent': 'NutriZenApp/1.0 (contact@nutrizen.app)',
              },
            )
            .timeout(const Duration(seconds: 8));
        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          if (data['products'] == null) continue;

          final candidates = List<Map<String, dynamic>>.from(data['products']);
          final List<Map<String, dynamic>> allAlternatives = [];

          for (var cand in candidates) {
            final name = (cand['product_name'] ?? '').toString().trim();
            if (cand['code'] != originalBarcode && name.isNotEmpty) {
              final double catScore = calculateCategoryScore(
                (cand['nutriments'] as Map<String, dynamic>?) ?? {},
                categoryTag,
              );
              final double nutriBonus = calculateOverallHealthScore(
                cand['nutriscore_grade']?.toString(),
              );
              cand['category_score'] = (catScore + nutriBonus) / 2.0;
              allAlternatives.add(cand);
            }
          }
          if (allAlternatives.isNotEmpty) {
            allAlternatives.sort(
              (a, b) => (b['category_score'] as double).compareTo(
                a['category_score'] as double,
              ),
            );
            if (mounted) {
              setState(() {
                _betterAlternatives = allAlternatives.take(5).toList();
              });
            }
            return;
          }
        }
      } catch (e) {
        debugPrint(
          "Erreur lors de la recherche d'alternatives ($categoryTag) : $e",
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppLocalizations.of(context)!.scanProductDetails),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Center(child: _buildBodyContent()),
      bottomNavigationBar:
          _nutriments != null && !_isProcessing
              ? SafeArea(
                child: Container(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    border: Border(
                      top: BorderSide(color: Colors.grey.shade300),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.06),
                        blurRadius: 10,
                        offset: const Offset(0, -3),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          SizedBox(
                            width: 78,
                            child: TextField(
                              controller: _quantityController,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                              ),
                              decoration: const InputDecoration(
                                suffixText: 'g',
                                isDense: true,
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 8,
                                ),
                                border: OutlineInputBorder(),
                              ),
                              onChanged: (val) {
                                final parsed = double.tryParse(
                                  val.replaceAll(',', '.'),
                                );
                                setState(() {
                                  _consumedGrams =
                                      (parsed != null && parsed >= 0)
                                          ? parsed
                                          : 0.0;
                                });
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '${_scaledValue(_getKcalPer100g(_nutriments) ?? 0).round()} kcal',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.teal.shade700,
                                  ),
                                ),
                                Text(
                                  'P ${_scaledValue(_nutriments!['proteins_100g']).toStringAsFixed(0)}g • G ${_scaledValue(_nutriments!['carbohydrates_100g']).toStringAsFixed(0)}g • L ${_scaledValue(_nutriments!['fat_100g']).toStringAsFixed(0)}g',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.grey.shade600,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          ElevatedButton.icon(
                            onPressed: () {
                              final kcal100g = _getKcalPer100g(_nutriments);
                              if (_productName != null &&
                                  kcal100g != null &&
                                  _consumedGrams > 0) {
                                final qtyStr =
                                    _consumedGrams % 1 == 0
                                        ? _consumedGrams.toInt().toString()
                                        : _consumedGrams.toStringAsFixed(1);
                                widget.onAddFoodEntry(
                                  FoodEntry(
                                    name: '${_productName!} (${qtyStr}g)',
                                    calories: _scaledValue(kcal100g).round(),
                                    proteins: _scaledValue(
                                      _nutriments!['proteins_100g'],
                                    ),
                                    carbs: _scaledValue(
                                      _nutriments!['carbohydrates_100g'],
                                    ),
                                    fats: _scaledValue(
                                      _nutriments!['fat_100g'],
                                    ),
                                    timestamp: DateTime.now(),
                                    mealType: _deduceMealTypeFromTime(
                                      DateTime.now(),
                                    ),
                                    source: 'Scan OFF',
                                  ),
                                );
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        '"${_productName!}" (${qtyStr}g) ajouté au journal Calories !',
                                      ),
                                      backgroundColor: Colors.green,
                                    ),
                                  );
                                }
                              } else {
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Impossible d\'ajouter au journal: quantité invalide ou données nutritionnelles manquantes.',
                                      ),
                                      backgroundColor: Colors.red,
                                    ),
                                  );
                                }
                              }
                            },
                            icon: const Icon(Icons.add, size: 18),
                            label: const Text(
                              'Ajouter',
                              style: TextStyle(fontSize: 13),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.teal.shade600,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      SizedBox(
                        height: 28,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: [
                            if (_servingQuantity != null)
                              Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: ActionChip(
                                  visualDensity: VisualDensity.compact,
                                  materialTapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  padding: EdgeInsets.zero,
                                  labelPadding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                  ),
                                  label: Text(
                                    'Portion (${_servingQuantity! % 1 == 0 ? _servingQuantity!.toInt() : _servingQuantity!.toStringAsFixed(1)}g)',
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      _consumedGrams = _servingQuantity!;
                                      _quantityController.text =
                                          _servingQuantity! % 1 == 0
                                              ? _servingQuantity!
                                                  .toInt()
                                                  .toString()
                                              : _servingQuantity!
                                                  .toStringAsFixed(1);
                                    });
                                  },
                                ),
                              ),
                            for (final preset in [50, 100, 150, 200])
                              Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: ActionChip(
                                  visualDensity: VisualDensity.compact,
                                  materialTapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  padding: EdgeInsets.zero,
                                  labelPadding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                  ),
                                  label: Text(
                                    '${preset}g',
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      _consumedGrams = preset.toDouble();
                                      _quantityController.text =
                                          preset.toString();
                                    });
                                  },
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              )
              : null,
    );
  }

  Widget _buildBodyContent() {
    if (_isProcessing && !_isAiAnalyzing) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_errorMessage != null) {
      return Padding(
        padding: const EdgeInsets.all(32.0),
        child: Text(
          _errorMessage!,
          style: TextStyle(
            fontSize: 18,
            color: Theme.of(context).colorScheme.error,
          ),
          textAlign: TextAlign.center,
        ),
      );
    }
    if (_productName == null || _productName == "Recherche en cours...") {
      return const Padding(
        padding: EdgeInsets.all(32.0),
        child: Text(
          'Scannez un code-barres pour commencer l\'analyse',
          style: TextStyle(fontSize: 18, color: Colors.grey),
          textAlign: TextAlign.center,
        ),
      );
    }
    return buildResults();
  }

  Widget buildResults() {
    return DefaultTabController(
      length: 2,
      child: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) {
          return [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    if (_imageUrl != null)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12.0),
                        child: Image.network(
                          _imageUrl!,
                          height: 150,
                          width: 150,
                          fit: BoxFit.cover,
                          errorBuilder:
                              (context, error, stackTrace) => const Icon(
                                Icons.image_not_supported,
                                size: 100,
                                color: Colors.grey,
                              ),
                        ),
                      ),
                    const SizedBox(height: 16),
                    Text(
                      _productName!,
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.bold),
                      textAlign: TextAlign.center,
                    ),
                    if (_productCategory != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4.0),
                        child: Text(
                          _productCategory!,
                          style: Theme.of(
                            context,
                          ).textTheme.bodyMedium?.copyWith(
                            fontStyle: FontStyle.italic,
                            color: Colors.grey.shade600,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    const SizedBox(height: 20),
                    Builder(
                      builder: (context) {
                        final circles = <Widget>[
                          if (_overallHealthScore != null)
                            ScoreCircle(
                              score: _overallHealthScore!,
                              title:
                                  AppLocalizations.of(
                                    context,
                                  )!.dashboardHealthScore,
                            ),
                          if (_ecoScoreValue != null)
                            ScoreCircle(
                              score: _ecoScoreValue!,
                              title:
                                  _isEcoScoreEstimated
                                      ? 'Eco-Score (IA)'
                                      : 'Eco-Score OFF',
                              isEnvironmental: true,
                              letterScore: _ecoScoreGrade,
                            ),
                          if (_globalEcoScoreValue != null)
                            ScoreCircle(
                              score: _globalEcoScoreValue!,
                              title: 'Impact Global (IA)',
                              isEnvironmental: true,
                              letterScore: _globalEcoScoreGrade,
                            ),
                          if (_categoryHealthScore != null)
                            ScoreCircle(
                              score: _categoryHealthScore!,
                              title:
                                  AppLocalizations.of(
                                    context,
                                  )!.mainCategoryRating,
                            ),
                        ];
                        if (circles.isEmpty) return const SizedBox.shrink();
                        if (circles.length <= 3) {
                          return Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children:
                                circles
                                    .map(
                                      (c) => Expanded(child: Center(child: c)),
                                    )
                                    .toList(),
                          );
                        }
                        return SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 4.0),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (int i = 0; i < circles.length; i++) ...[
                                if (i > 0) const SizedBox(width: 14),
                                circles[i],
                              ],
                            ],
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    if (_isAiAnalyzing)
                      SkeletonLoadingCard(
                        title: AppLocalizations.of(context)!.scanAiAnalyzing,
                        lineCount: 2,
                      )
                    else if (_aiSummary != null ||
                        _globalEcoScoreJustification != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.teal.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: Colors.teal.withValues(alpha: 0.25),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.auto_awesome,
                              size: 16,
                              color: Colors.teal.shade700,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                "Analyse IA santé & environnement prête : consultez les onglets Santé et Environnement ci-dessous.",
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.teal.shade800,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
            SliverPersistentHeader(
              delegate: _SliverAppBarDelegate(
                TabBar(
                  tabs: [
                    Tab(
                      icon: Icon(Icons.health_and_safety),
                      text: AppLocalizations.of(context)!.commonHealth,
                    ),
                    Tab(icon: Icon(Icons.eco), text: 'Environnement'),
                  ],
                ),
              ),
              pinned: true,
            ),
          ];
        },
        body: TabBarView(children: [_buildHealthTab(), _buildEnvironmentTab()]),
      ),
    );
  }

  Widget _buildHealthTab() {
    return ListView(
      padding: const EdgeInsets.all(16.0),
      children: [
        if (_vegetarianStatus != null)
          ProductStatusCard(status: _vegetarianStatus!),
        if (_nutriScore != null && _nutriScore != 'N/A')
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Nutri-Score Officiel',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Image.network(
                    'https://static.openfoodfacts.org/images/attributes/nutriscore-${_nutriScore!.toLowerCase()}.png',
                    height: 40,
                    errorBuilder:
                        (c, e, s) => Text(
                          _nutriScore!,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                  ),
                ],
              ),
            ),
          ),
        if (_aiSummary != null)
          AnalysisCard(
            title: AppLocalizations.of(context)!.scanIngredientsAiTitle,
            content: _aiSummary!,
            verdict: _aiOverallHealthVerdict,
          ),
        if (_nutriments != null)
          NutrimentDetailsCard(
            nutriments: _nutriments!,
            specificCategoryTag: _specificCategoryTag,
          ),
        if (_additivesTags != null && _additivesTags!.isNotEmpty)
          AdditivesCard(additivesTags: _additivesTags!),
        if (_analyzedIngredients != null && _analyzedIngredients!.isNotEmpty)
          IngredientAnalysisCard(analyzedIngredients: _analyzedIngredients!),
        if (_alternativesSearchDone)
          Padding(
            padding: const EdgeInsets.only(top: 24.0, bottom: 80.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppLocalizations.of(context)!.scanBetterAlternatives,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 10),
                if (_betterAlternatives.isNotEmpty)
                  ..._betterAlternatives.map(
                    (alt) => ComparisonProductCard(alternative: alt),
                  )
                else
                  Text(
                    AppLocalizations.of(context)!.scanNoBetterAlternative,
                    style: TextStyle(color: Colors.grey),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildEnvironmentTab() {
    bool hasData =
        _lifecycleSummary != null ||
        _environmentalPerspective != null ||
        (_bonusPoints != null && _bonusPoints!.isNotEmpty) ||
        (_malusPoints != null && _malusPoints!.isNotEmpty) ||
        (_environmentalWarnings != null &&
            _environmentalWarnings!.isNotEmpty) ||
        _globalEcoScoreGrade != null ||
        _globalEcoScoreValue != null ||
        _co2Info != null;

    return ListView(
      padding: const EdgeInsets.all(16.0),
      children: [
        if (_globalEcoScoreValue != null &&
            _globalEcoScoreJustification != null)
          GlobalImpactCard(
            scoreValue: _globalEcoScoreValue!,
            scoreGrade: _globalEcoScoreGrade,
            justification: _globalEcoScoreJustification!,
          ),
        if (_lifecycleBreakdown != null)
          LifecycleBreakdownCard(breakdownData: _lifecycleBreakdown!),
        if (hasData)
          EnvironmentalImpactCard(
            isEstimated: _isEcoScoreEstimated,
            lifecycleSummary: _lifecycleSummary,
            bonusPoints: _bonusPoints,
            malusPoints: _malusPoints,
            perspective: _environmentalPerspective,
            warnings: _environmentalWarnings,
            co2Info: _co2Info,
          ),
        if (!hasData && !_isAiAnalyzing)
          Center(
            child: Padding(
              padding: const EdgeInsets.all(32.0),
              child: Text(
                AppLocalizations.of(context)!.mainNoEcoDataProduct,
                style: const TextStyle(color: Colors.grey, fontSize: 16),
              ),
            ),
          ),
      ],
    );
  }
}

extension ColorExtension on Color {
  Color darken([double amount = .1]) {
    assert(amount >= 0 && amount <= 1);
    final hsl = HSLColor.fromColor(this);
    final hslDark = hsl.withLightness((hsl.lightness - amount).clamp(0.0, 1.0));
    return hslDark.toColor();
  }
}

class CaloriesTab extends StatefulWidget {
  final List<FoodEntry> foodLog;
  final List<ScannedProduct> scannedProductsHistory;
  final Function(FoodEntry) addFoodEntry;
  final Function(FoodEntry)? updateFoodEntry;
  final Function(String) deleteFoodEntry;
  final Function(String) onScanProduct;
  final bool isPremiumUser;
  final UsageTrackerService usageTrackerService;

  const CaloriesTab({
    super.key,
    required this.foodLog,
    required this.scannedProductsHistory,
    required this.addFoodEntry,
    this.updateFoodEntry,
    required this.deleteFoodEntry,
    required this.onScanProduct,
    required this.isPremiumUser,
    required this.usageTrackerService,
  });

  @override
  _CaloriesTabState createState() => _CaloriesTabState();
}

class _CaloriesTabState extends State<CaloriesTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  DateTime _selectedDate = DateTime.now();
  MealType _selectedMealFilter = MealType.unknown;
  bool _isFoodAiLoading = false;

  List<FoodEntry> get _filteredFoodLog {
    return widget.foodLog.where((entry) {
      final bool sameDay = isSameDay(entry.timestamp, _selectedDate);
      final bool matchesMealType =
          _selectedMealFilter == MealType.unknown ||
          entry.mealType == _selectedMealFilter;
      return sameDay && matchesMealType;
    }).toList();
  }

  Future<Map<String, dynamic>?> _searchProductInOpenFoodFacts(
    String query,
  ) async {
    final searchUrl = Uri.https('world.openfoodfacts.org', '/api/v2/search', {
      'search_terms': query,
      'page_size': '1',
      'json': 'true',
      'fields': 'product_name,nutriments,code',
    });

    try {
      final response = await http.get(
        searchUrl,
        headers: const {'User-Agent': 'NutriZenApp/1.0 (contact@nutrizen.app)'},
      );
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['products'] != null && (data['products'] as List).isNotEmpty) {
          final product = data['products'][0];
          return product;
        }
      }
    } catch (e) {
      print("Erreur de recherche Open Food Facts: $e");
    }
    return null;
  }

  Future<Map<String, dynamic>> _estimateCaloriesFromApi(
    String input, {
    bool isImage = false,
  }) async {
    final String prompt;

    if (isImage) {
      prompt = '''
      Analyze the following food item(s) described as: "${input.split('/').last}".
      Provide a STRICT JSON output with:
      - "food_name": A concise name for the food (e.g., "Chicken and rice with broccoli").
      - "calories": Estimated total calories (integer).
      - "proteins": Estimated total proteins in grams (double).
      - "carbs": Estimated total carbohydrates in grams (double).
      - "fats": Estimated total fats in grams (double).
      Make a reasonable estimation for an average portion.
      ''';
    } else {
      prompt = '''
      Analyse les aliments suivants en français : "$input".
      Renvoie UNIQUEMENT un JSON strict avec :
      - "food_name": Un nom court et clair du repas en français (ex: "Poulet, riz et brocolis").
      - "calories": Calories totales estimées (entier).
      - "proteins": Protéines totales estimées en grammes (décimal).
      - "carbs": Glucides totaux estimés en grammes (décimal).
      - "fats": Lipides totaux estimés en grammes (décimal).
      Fais une estimation réaliste pour une portion normale.
      ''';
    }

    try {
      final result = await SL.aiService.fetchJSONResponse(
        prompt: prompt,
        temperature: 0.5,
      );
      if (result != null) {
        return {
          'name': result['food_name']?.toString() ?? 'Repas estimé',
          'calories': safeParseInt(result['calories']),
          'proteins': safeParseDouble(result['proteins']),
          'carbs': safeParseDouble(result['carbs']),
          'fats': safeParseDouble(result['fats']),
        };
      }
    } on FirebaseFunctionsException catch (e) {
      if (e.code == 'resource-exhausted') rethrow;
      debugPrint('Error calling AI API: $e');
    } catch (e) {
      debugPrint('Error calling AI API: $e');
    }

    return {
      'name':
          isImage
              ? 'Repas par photo (IA - échec)'
              : 'Repas par texte (IA - échec)',
      'calories': 0,
      'proteins': 0.0,
      'carbs': 0.0,
      'fats': 0.0,
    };
  }

  Future<void> _addFoodManually() async {
    String name = '';
    int calories = 0;
    double proteins = 0.0;
    double carbs = 0.0;
    double fats = 0.0;
    MealType? selectedMealType = _deduceMealTypeFromTime(DateTime.now());

    await showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Text(AppLocalizations.of(context)!.caloriesAddFoodManually),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  decoration: InputDecoration(
                    labelText: AppLocalizations.of(ctx)!.foodNameLabel,
                  ),
                  onChanged: (value) => name = value,
                ),
                TextField(
                  decoration: InputDecoration(
                    labelText:
                        AppLocalizations.of(context)!.profileCaloriesKcal,
                  ),
                  keyboardType: TextInputType.number,
                  onChanged: (value) => calories = int.tryParse(value) ?? 0,
                ),
                TextField(
                  decoration: InputDecoration(
                    labelText: AppLocalizations.of(context)!.profileProteinsG,
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged:
                      (value) => proteins = parseLocalizedDouble(value) ?? 0.0,
                ),
                TextField(
                  decoration: InputDecoration(
                    labelText: AppLocalizations.of(ctx)!.foodCarbsG,
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged:
                      (value) => carbs = parseLocalizedDouble(value) ?? 0.0,
                ),
                TextField(
                  decoration: InputDecoration(
                    labelText: AppLocalizations.of(ctx)!.foodFatsG,
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged:
                      (value) => fats = parseLocalizedDouble(value) ?? 0.0,
                ),
                DropdownButtonFormField<MealType>(
                  initialValue: selectedMealType,
                  decoration: InputDecoration(
                    labelText: AppLocalizations.of(ctx)!.menuMealTypeLabel,
                  ),
                  items:
                      MealType.values
                          .where((type) => type != MealType.unknown)
                          .map(
                            (type) => DropdownMenuItem(
                              value: type,
                              child: Text(
                                type.localizedName(AppLocalizations.of(ctx)!),
                              ),
                            ),
                          )
                          .toList(),
                  onChanged: (value) {
                    setState(() {
                      selectedMealType = value;
                    });
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(AppLocalizations.of(context)!.cancel),
            ),
            ElevatedButton(
              onPressed: () {
                if (name.isNotEmpty && calories > 0) {
                  widget.addFoodEntry(
                    FoodEntry(
                      name: name,
                      calories: calories,
                      proteins: proteins,
                      carbs: carbs,
                      fats: fats,
                      timestamp: _selectedDate,
                      mealType: selectedMealType ?? MealType.unknown,
                      source: 'Manuel',
                    ),
                  );
                  Navigator.pop(ctx);
                } else {
                  if (mounted)
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          "Veuillez remplir au moins le nom et les calories.",
                        ),
                        backgroundColor: Colors.red,
                      ),
                    );
                }
              },
              child: Text(AppLocalizations.of(context)!.commonAdd),
            ),
          ],
        );
      },
    );
  }

  Future<void> _addFoodWithIntelligentInput(
    String input, {
    bool isPhoto = false,
    MealType? overrideMealType,
    bool forceAI = false,
  }) async {
    final targetMealType =
        overrideMealType ?? _deduceMealTypeFromTime(DateTime.now());

    // 1. Check AI limits for photo analysis
    if (isPhoto && !widget.isPremiumUser) {
      final photoAnalysisCount =
          await widget.usageTrackerService.getPhotoAnalysisCount();
      if (photoAnalysisCount >= UserLimits.freePhotoAnalysisPerDay) {
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                AppLocalizations.of(context)!.caloriesPhotoLimitFree,
              ),
              backgroundColor: Colors.red,
            ),
          );
        return;
      }
    }

    // 2. Recherche dans l'historique des scans des 14 derniers jours
    final fourteenDaysAgo = DateTime.now().subtract(const Duration(days: 14));
    ScannedProduct? historicalProduct;
    if (!isPhoto && !forceAI) {
      historicalProduct = widget.scannedProductsHistory.firstWhereOrNull(
        (p) =>
            p.scannedDate.isAfter(fourteenDaysAgo) &&
            p.name.toLowerCase().contains(input.toLowerCase()),
      );
    }

    if (historicalProduct != null && historicalProduct.rawData != null) {
      final nutriments = historicalProduct.rawData!['nutriments'];
      if (nutriments != null && nutriments['energy-kcal_100g'] != null) {
        widget.addFoodEntry(
          FoodEntry(
            name: historicalProduct.name,
            calories: safeParseInt(nutriments['energy-kcal_100g']),
            proteins: safeParseDouble(nutriments['proteins_100g']),
            carbs: safeParseDouble(nutriments['carbohydrates_100g']),
            fats: safeParseDouble(nutriments['fat_100g']),
            timestamp: _selectedDate,
            mealType: targetMealType,
            source: 'Historique Scan OFF',
          ),
        );
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                '"${historicalProduct.name}" ajouté depuis l\'historique des scans !',
              ),
              backgroundColor: Colors.green,
            ),
          );
        return;
      }
    }

    // 3. Recherche sur Open Food Facts
    if (!isPhoto && !forceAI) {
      final offProduct = await _searchProductInOpenFoodFacts(input);
      if (offProduct != null &&
          offProduct['nutriments'] != null &&
          offProduct['nutriments']['energy-kcal_100g'] != null) {
        widget.addFoodEntry(
          FoodEntry(
            name: offProduct['product_name'] ?? 'Produit scanné',
            calories: safeParseInt(
              offProduct['nutriments']['energy-kcal_100g'],
            ),
            proteins: safeParseDouble(
              offProduct['nutriments']['proteins_100g'],
            ),
            carbs: safeParseDouble(
              offProduct['nutriments']['carbohydrates_100g'],
            ),
            fats: safeParseDouble(offProduct['nutriments']['fat_100g']),
            timestamp: _selectedDate,
            mealType: targetMealType,
            source: 'Open Food Facts',
          ),
        );
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                '"${offProduct['product_name']}" ajouté depuis Open Food Facts !',
              ),
              backgroundColor: Colors.green,
            ),
          );
        return;
      }
    }

    // 4. Estimation par IA (pour les aliments non trouvés ou les ingrédients sans code-barres)
    if (!mounted) return;
    setState(() => _isFoodAiLoading = true);
    try {
      final result = await _estimateCaloriesFromApi(input, isImage: isPhoto);
      if (result['calories'] > 0) {
        widget.addFoodEntry(
          FoodEntry(
            name: result['name'],
            calories: result['calories'],
            proteins: result['proteins'],
            carbs: result['carbs'],
            fats: result['fats'],
            timestamp: DateTime(
              _selectedDate.year,
              _selectedDate.month,
              _selectedDate.day,
              DateTime.now().hour,
              DateTime.now().minute,
            ),
            isAiEstimated: true,
            mealType: targetMealType,
            source: isPhoto ? 'IA Image' : 'IA Texte',
          ),
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                "Repas estimé et ajouté par l'IA : ${result['name']} !",
              ),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                "L'IA n'a pas pu estimer les calories de manière fiable.",
              ),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AIService.formatErrorMessage(
                e,
                fallback: "Erreur lors de l'estimation par IA: $e",
              ),
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isFoodAiLoading = false);
    }
  }

  Future<void> _estimateCaloriesFromImage() async {
    final ImageSource? source = await showModalBottomSheet<ImageSource>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder:
          (ctx) => SafeArea(
            child: Wrap(
              children: [
                ListTile(
                  leading: const Icon(Icons.camera_alt, color: Colors.purple),
                  title: Text(AppLocalizations.of(ctx)!.foodTakePhoto),
                  onTap: () => Navigator.pop(ctx, ImageSource.camera),
                ),
                ListTile(
                  leading: const Icon(Icons.photo_library, color: Colors.teal),
                  title: Text(AppLocalizations.of(ctx)!.foodChooseGallery),
                  onTap: () => Navigator.pop(ctx, ImageSource.gallery),
                ),
              ],
            ),
          ),
    );
    if (source == null) return;

    final ImagePicker picker = ImagePicker();
    final XFile? image = await picker.pickImage(
      source: source,
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 70,
    );
    if (image == null) return;

    // 1. Vérifier les limites Free
    if (!widget.isPremiumUser) {
      final photoCount =
          await widget.usageTrackerService.getPhotoAnalysisCount();
      if (photoCount >= UserLimits.freePhotoAnalysisPerDay) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(AppLocalizations.of(context)!.foodPhotoLimitToday),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }
    }

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)!.foodAnalyzingPhoto),
        ),
      );
    }

    try {
      // 2. Appel à Gemini Vision (et non DeepSeek)
      final jsonStr = await SL.mealVision.estimatePortionAndMacros(
        File(image.path),
        null,
      );
      if (jsonStr != null) {
        final cleanJson =
            jsonStr.replaceAll('```json', '').replaceAll('```', '').trim();
        final Map<String, dynamic> data = json.decode(cleanJson);

        widget.addFoodEntry(
          FoodEntry(
            name: data['food_name'] ?? 'Repas (Photo IA)',
            calories: safeParseInt(data['calories']),
            proteins: safeParseDouble(data['proteins']),
            carbs: safeParseDouble(data['carbs']),
            fats: safeParseDouble(data['fats']),
            timestamp: DateTime(
              _selectedDate.year,
              _selectedDate.month,
              _selectedDate.day,
              DateTime.now().hour,
              DateTime.now().minute,
            ),
            isAiEstimated: true,
            source: 'IA Image (Gemini)',
            mealType: _deduceMealTypeFromTime(DateTime.now()),
          ),
        );

        if (mounted) {
          ScaffoldMessenger.of(context).hideCurrentSnackBar();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                AppLocalizations.of(context)!.caloriesEstimatedByVisionAi,
              ),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).hideCurrentSnackBar();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                "Impossible d'analyser l'image. Veuillez réessayer.",
              ),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      debugPrint("Erreur Vision IA: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Erreur analyse image: $e"),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _estimateCaloriesFromText() async {
    String foodDescription = '';
    MealType? selectedMealType = _deduceMealTypeFromTime(DateTime.now());

    if (!widget.isPremiumUser) {
      final dailyCalls = await widget.usageTrackerService.getAiApiCallCount();
      if (dailyCalls >= widget.usageTrackerService.aiLimit) {
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(AppLocalizations.of(context)!.caloriesAiLimitFree),
              backgroundColor: Colors.red,
            ),
          );
        return;
      }
    }

    await showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Text(AppLocalizations.of(context)!.caloriesDescribeMealForAi),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                decoration: const InputDecoration(
                  labelText: 'Ex: "100g de poulet, 50g de riz, brocolis"',
                ),
                onChanged: (value) => foodDescription = value,
                maxLines: 3,
              ),
              DropdownButtonFormField<MealType>(
                initialValue: selectedMealType,
                decoration: InputDecoration(
                  labelText: AppLocalizations.of(ctx)!.menuMealTypeLabel,
                ),
                items:
                    MealType.values
                        .where((type) => type != MealType.unknown)
                        .map(
                          (type) => DropdownMenuItem(
                            value: type,
                            child: Text(
                              type.localizedName(AppLocalizations.of(ctx)!),
                            ),
                          ),
                        )
                        .toList(),
                onChanged: (value) {
                  setState(() {
                    selectedMealType = value;
                  });
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(AppLocalizations.of(context)!.cancel),
            ),
            ElevatedButton(
              onPressed: () async {
                if (foodDescription.isNotEmpty) {
                  Navigator.pop(ctx);
                  await _addFoodWithIntelligentInput(
                    foodDescription,
                    isPhoto: false,
                    overrideMealType: selectedMealType,
                    forceAI: true,
                  );
                } else {
                  if (mounted)
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          AppLocalizations.of(
                            context,
                          )!.caloriesDescribeMealPrompt,
                        ),
                        backgroundColor: Colors.red,
                      ),
                    );
                }
              },
              child: Text(AppLocalizations.of(ctx)!.foodEstimateBtn),
            ),
          ],
        );
      },
    );
  }

  void _scanProduct() {
    widget.onScanProduct('from_calories_tab');
  }

  MealType _deduceMealTypeFromTime(DateTime time) {
    if (time.hour >= 5 && time.hour < 10) return MealType.breakfast;
    if (time.hour >= 10 && time.hour < 14) return MealType.lunch;
    if (time.hour >= 14 && time.hour < 18) return MealType.snack;
    if (time.hour >= 18 && time.hour < 22) return MealType.dinner;
    return MealType.snack;
  }

  Future<void> _showAddFoodDialog() async {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder:
          (ctx) => Padding(
            padding: const EdgeInsets.all(20.0),
            child: Wrap(
              runSpacing: 10,
              children: <Widget>[
                ListTile(
                  leading: const Icon(Icons.edit, color: Colors.blue),
                  title: Text(AppLocalizations.of(context)!.foodManualAddTitle),
                  onTap: () {
                    Navigator.pop(ctx);
                    _addFoodManually();
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.camera_alt, color: Colors.purple),
                  title: Text(
                    widget.isPremiumUser
                        ? 'Estimer avec une Photo (IA)'
                        : 'Estimer avec une Photo (IA - 1/jour)',
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    _estimateCaloriesFromImage();
                  },
                ),
                ListTile(
                  leading: const Icon(
                    Icons.restaurant_menu,
                    color: Colors.teal,
                  ),
                  title: Text(
                    AppLocalizations.of(context)!.caloriesCreateCustomRecipe,
                  ),
                  onTap: () async {
                    Navigator.pop(ctx);
                    final newRecipeFood = await Navigator.push<FoodEntry>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const RecipeBuilderScreen(),
                      ),
                    );
                    if (newRecipeFood != null) {
                      widget.addFoodEntry(newRecipeFood);
                      if (mounted)
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              AppLocalizations.of(
                                context,
                              )!.mainRecipeAddedName(newRecipeFood.name),
                            ),
                            backgroundColor: Colors.green,
                          ),
                        );
                    }
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.text_fields, color: Colors.orange),
                  title: Text(
                    widget.isPremiumUser
                        ? 'Estimer depuis un Texte (IA)'
                        : 'Estimer depuis un Texte (IA - 5/jour)',
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    _estimateCaloriesFromText();
                  },
                ),
                ListTile(
                  leading: const Icon(
                    Icons.qr_code_scanner,
                    color: Colors.green,
                  ),
                  title: Text(AppLocalizations.of(context)!.scanProduct),
                  onTap: () {
                    Navigator.pop(ctx);
                    _scanProduct();
                  },
                ),
              ],
            ),
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);
    final mealFilters = [
      MealType.unknown,
      ...MealType.values.where((type) => type != MealType.unknown),
    ];

    return Scaffold(
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
            child: ScaleTap(
              onTap: () async {
                final DateTime? picked = await showDatePicker(
                  context: context,
                  initialDate: _selectedDate,
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2200),
                );
                if (picked != null && picked != _selectedDate) {
                  setState(() {
                    _selectedDate = picked;
                  });
                }
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: theme.colorScheme.outline),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.calendar_today_rounded,
                      size: 18,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      DateFormat(
                        'EEEE d MMMM yyyy',
                        Localizations.maybeLocaleOf(context)?.toString(),
                      ).format(_selectedDate),
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 20,
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(
            height: 46,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              scrollDirection: Axis.horizontal,
              itemCount: mealFilters.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final type = mealFilters[index];
                final isSelected = _selectedMealFilter == type;
                final label =
                    type == MealType.unknown
                        ? AppLocalizations.of(context)!.dashboardAllMeals
                        : type.toCapitalizedString();
                return ChoiceChip(
                  label: Text(label),
                  selected: isSelected,
                  showCheckmark: false,
                  selectedColor: theme.colorScheme.primary,
                  labelStyle: TextStyle(
                    color:
                        isSelected
                            ? theme.colorScheme.onPrimary
                            : theme.colorScheme.onSurface.withValues(
                              alpha: 0.75,
                            ),
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                  onSelected: (_) {
                    setState(() {
                      _selectedMealFilter = type;
                    });
                  },
                );
              },
            ),
          ),
          const SizedBox(height: 4),
          if (_isFoodAiLoading)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 16.0),
              child: SkeletonLoadingCard(
                title: "L'IA analyse votre plat...",
                lineCount: 2,
              ),
            ),
          Expanded(
            child:
                _filteredFoodLog.isEmpty && !_isFoodAiLoading
                    ? ModernEmptyState(
                      icon: Icons.restaurant_rounded,
                      title: AppLocalizations.of(context)!.caloriesNoFood,
                      subtitle:
                          'Ajoutez votre repas ou scannez un produit avec le bouton ci-dessous.',
                    )
                    : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 90),
                      itemCount: _filteredFoodLog.length,
                      itemBuilder: (context, index) {
                        final entry = _filteredFoodLog[index];
                        return AnimatedEntrance(
                          delay: Duration(
                            milliseconds: (index * 35).clamp(0, 240),
                          ),
                          child: ModernCard(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            onTap: () => _showEditFoodEntryDialog(entry),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(11),
                                  decoration: BoxDecoration(
                                    color: theme.colorScheme.primary.withValues(
                                      alpha: 0.12,
                                    ),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Icon(
                                    _getMealIcon(entry.mealType),
                                    color: theme.colorScheme.primary,
                                    size: 22,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        entry.name,
                                        style: theme.textTheme.titleMedium
                                            ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                            ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 6),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 4,
                                        children: [
                                          MacroPill(
                                            label:
                                                '${entry.proteins.toStringAsFixed(0)}g P',
                                            color: AppTheme.proteinColor,
                                          ),
                                          MacroPill(
                                            label:
                                                '${entry.carbs.toStringAsFixed(0)}g G',
                                            color: AppTheme.carbsColor,
                                          ),
                                          MacroPill(
                                            label:
                                                '${entry.fats.toStringAsFixed(0)}g L',
                                            color: AppTheme.fatColor,
                                          ),
                                        ],
                                      ),
                                      if (entry.isAiEstimated) ...[
                                        const SizedBox(height: 4),
                                        Text(
                                          AppLocalizations.of(
                                            context,
                                          )!.mainEstimatedByAiSource(
                                            entry.source ?? 'IA',
                                          ),
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                                fontStyle: FontStyle.italic,
                                              ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppTheme.ecoColor.withValues(
                                      alpha: 0.12,
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    '${entry.calories} kcal',
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      color: AppTheme.ecoColor,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddFoodDialog,
        label: Text(AppLocalizations.of(context)!.caloriesAddFood),
        icon: const Icon(Icons.add_rounded),
        heroTag: 'addFoodFab',
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
    );
  }

  IconData _getMealIcon(MealType type) {
    switch (type) {
      case MealType.breakfast:
        return Icons.wb_sunny;
      case MealType.lunch:
        return Icons.restaurant;
      case MealType.dinner:
        return Icons.nights_stay;
      case MealType.snack:
        return Icons.cookie;
      case MealType.unknown:
        return Icons.fastfood;
    }
  }

  void _showEditFoodEntryDialog(FoodEntry entry) {
    final nameCtrl = TextEditingController(text: entry.name);
    final calCtrl = TextEditingController(text: entry.calories.toString());
    final proCtrl = TextEditingController(
      text: entry.proteins.toStringAsFixed(1),
    );
    final carbCtrl = TextEditingController(
      text: entry.carbs.toStringAsFixed(1),
    );
    final fatCtrl = TextEditingController(text: entry.fats.toStringAsFixed(1));

    showDialog(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: Text(AppLocalizations.of(ctx)!.foodEditTitle),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: InputDecoration(
                      labelText: AppLocalizations.of(ctx)!.commonName,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: calCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: AppLocalizations.of(ctx)!.profileCaloriesKcal,
                      suffixText: 'kcal',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: proCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            labelText:
                                AppLocalizations.of(ctx)!.profileProteinsG,
                            isDense: true,
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: TextField(
                          controller: carbCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            labelText: AppLocalizations.of(ctx)!.foodCarbsG,
                            isDense: true,
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: TextField(
                          controller: fatCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            labelText: AppLocalizations.of(ctx)!.foodFatsG,
                            isDense: true,
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  _showDeleteFoodEntryDialog(entry);
                },
                style: TextButton.styleFrom(foregroundColor: Colors.red),
                child: Text(AppLocalizations.of(context)!.delete),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(AppLocalizations.of(context)!.cancel),
              ),
              ElevatedButton(
                onPressed: () {
                  final newName = nameCtrl.text.trim();
                  final newCal =
                      int.tryParse(calCtrl.text.trim()) ?? entry.calories;
                  final newPro =
                      parseLocalizedDouble(proCtrl.text.trim()) ??
                      entry.proteins;
                  final newCarb =
                      parseLocalizedDouble(carbCtrl.text.trim()) ?? entry.carbs;
                  final newFat =
                      parseLocalizedDouble(fatCtrl.text.trim()) ?? entry.fats;
                  if (newName.isNotEmpty && newCal >= 0) {
                    final updated = FoodEntry(
                      id: entry.id,
                      name: newName,
                      calories: newCal,
                      proteins: newPro,
                      carbs: newCarb,
                      fats: newFat,
                      timestamp: entry.timestamp,
                      mealType: entry.mealType,
                      isAiEstimated: false,
                      source: entry.source,
                    );
                    widget.updateFoodEntry?.call(updated);
                    Navigator.pop(ctx);
                  }
                },
                child: Text(AppLocalizations.of(context)!.save),
              ),
            ],
          ),
    );
  }

  void _showDeleteFoodEntryDialog(FoodEntry entry) {
    showDialog(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: Text(
              AppLocalizations.of(context)!.caloriesDeleteFoodQuestion,
            ),
            content: Text(
              'Voulez-vous vraiment supprimer "${entry.name}" de votre journal ?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(AppLocalizations.of(context)!.cancel),
              ),
              ElevatedButton(
                onPressed: () {
                  widget.deleteFoodEntry(entry.id);
                  Navigator.pop(ctx);
                },
                style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                child: Text(AppLocalizations.of(context)!.delete),
              ),
            ],
          ),
    );
  }
}

extension ListExtensions<T> on List<T> {
  T? firstWhereOrNull(bool Function(T) test) {
    for (var element in this) {
      if (test(element)) {
        return element;
      }
    }
    return null;
  }

  // MÉTHODE AJOUTÉE POUR CORRIGER L'ERREUR
  T? lastWhereOrNull(bool Function(T) test) {
    for (var i = length - 1; i >= 0; i--) {
      if (test(this[i])) {
        return this[i];
      }
    }
    return null;
  }
}

// =============================================================================
// NOUVELLE PAGE DE JEÛNE (REFACTORISÉE)
// =============================================================================

// --- Modèles de données pour le jeûne ---

class FastingPlan {
  final String id;
  final String name;
  final String description;
  final String level; // Débutant, Intermédiaire, Avancé
  final Duration fastingDuration;
  final Duration eatingDuration;
  final List<String> goals; // 'Perte de poids', 'Détox', etc.
  final String exampleSchedule;
  final bool isPremium;

  FastingPlan({
    required this.id,
    required this.name,
    required this.description,
    required this.level,
    required this.fastingDuration,
    required this.eatingDuration,
    required this.goals,
    required this.exampleSchedule,
    this.isPremium = false,
  });

  String localizedDescription(AppLocalizations l10n) {
    switch (id) {
      case '12-12':
        return l10n.fastingPlan1212Desc;
      case '14-10':
        return l10n.fastingPlan1410Desc;
      case '16-8':
        return l10n.fastingPlan168Desc;
      case '18-6':
        return l10n.fastingPlan186Desc;
      case '20-4':
        return l10n.fastingPlan204Desc;
      case 'omad':
        return l10n.fastingPlanOmadDesc;
      case '36h':
        return l10n.fastingPlan36hDesc;
      default:
        return description;
    }
  }

  String localizedLevel(AppLocalizations l10n) {
    if (level.contains('🟢')) return l10n.activitiesBeginner;
    if (level.contains('🟡')) return l10n.activitiesIntermediate;
    if (level.contains('🔴')) return l10n.activitiesAdvanced;
    if (level.contains('⭐')) return '⭐ ${l10n.fastingExpert}';
    return level;
  }
}

class FastingStage {
  final String title;
  final String description;
  final Duration startHour;
  final IconData icon;

  FastingStage({
    required this.title,
    required this.description,
    required this.startHour,
    required this.icon,
  });

  String localizedTitle(AppLocalizations l10n) {
    switch (startHour.inHours) {
      case 0:
        return '${l10n.anabolism} (0-4h)';
      case 4:
        return '${l10n.catabolism} (4-12h)';
      case 12:
        return '${l10n.ketosis} (12-16h)';
      case 16:
        return '${l10n.autophagy} (16h+)';
      case 24:
        return l10n.fastingStageGrowthHormoneTitle;
      case 36:
        return l10n.mainRegeneration36h;
      default:
        return title;
    }
  }

  String localizedDescription(AppLocalizations l10n) {
    switch (startHour.inHours) {
      case 0:
        return l10n.fastingStageAnabolismDesc;
      case 4:
        return l10n.fastingStageCatabolismDesc;
      case 12:
        return l10n.fastingStageKetosisDesc;
      case 16:
        return l10n.fastingStageAutophagyDesc;
      case 24:
        return l10n.fastingStageGrowthHormoneDesc;
      case 36:
        return l10n.fastingStageRegenerationDesc;
      default:
        return description;
    }
  }
}

// --- Données pour les plans et étapes ---
final List<FastingPlan> predefinedFastingPlans = [
  FastingPlan(
    id: '12-12',
    name: '12:12 Le Circadien',
    description:
        'Le point de départ idéal pour découvrir le jeûne intermittent et aligner son horloge biologique.',
    level: '🟢 Débutant',
    fastingDuration: const Duration(hours: 12),
    eatingDuration: const Duration(hours: 12),
    goals: ['Bien-être', 'maintain'],
    exampleSchedule: 'Manger de 7h à 19h.',
  ),
  FastingPlan(
    id: '14-10',
    name: '14:10 Douce Progression',
    description:
        'Une étape douce pour augmenter progressivement la durée du jeûne et ses bénéfices.',
    level: '🟢 Débutant',
    fastingDuration: const Duration(hours: 14),
    eatingDuration: const Duration(hours: 10),
    goals: ['lose', 'maintain'],
    exampleSchedule: 'Manger de 8h à 18h.',
  ),
  FastingPlan(
    id: '16-8',
    name: '16:8 Le Classique',
    description:
        'Le plan le plus populaire, équilibré pour la perte de poids et le bien-être métabolique.',
    level: '🟡 Intermédiaire',
    fastingDuration: const Duration(hours: 16),
    eatingDuration: const Duration(hours: 8),
    goals: ['lose', 'gain'],
    exampleSchedule: 'Manger de 12h à 20h.',
  ),
  FastingPlan(
    id: '18-6',
    name: '18:6 Le Concentré',
    description:
        'Approfondit les bénéfices du 16:8 avec une fenêtre d\'alimentation plus courte.',
    level: '🟡 Intermédiaire',
    fastingDuration: const Duration(hours: 18),
    eatingDuration: const Duration(hours: 6),
    goals: ['lose', 'gain'],
    exampleSchedule: 'Manger de 14h à 20h.',
  ),
  FastingPlan(
    id: '20-4',
    name: '20:4 Le Guerrier',
    description:
        'Un jeûne plus intense pour ceux qui cherchent à maximiser l\'autophagie et la perte de graisse.',
    level: '🔴 Avancé',
    fastingDuration: const Duration(hours: 20),
    eatingDuration: const Duration(hours: 4),
    goals: ['lose'],
    exampleSchedule: 'Manger sur une fenêtre de 4h.',
    isPremium: true,
  ),
  FastingPlan(
    id: 'omad',
    name: 'OMAD (23:1)',
    description:
        'Un seul repas par jour. Maximise les effets du jeûne. Recommandé aux jeûneurs expérimentés.',
    level: '🔴 Avancé',
    fastingDuration: const Duration(hours: 23),
    eatingDuration: const Duration(hours: 1),
    goals: ['lose'],
    exampleSchedule: 'Manger sur une fenêtre de 1h.',
    isPremium: true,
  ),
  FastingPlan(
    id: '36h',
    name: 'Jeûne de 36h',
    description:
        'Un jeûne prolongé (1 jour sur 2) pour un "reset" métabolique profond. A n\'effectuer qu\'occasionnellement.',
    level: '⭐ Expert',
    fastingDuration: const Duration(hours: 36),
    eatingDuration: const Duration(hours: 12),
    goals: ['lose', 'detox'],
    exampleSchedule: 'Jeûner un jour complet.',
    isPremium: true,
  ),
];

final List<FastingStage> fastingStages = [
  FastingStage(
    title: "Anabolisme (0-4h)",
    description:
        "Le corps digère et utilise l'énergie du dernier repas. Le taux d'insuline est élevé.",
    startHour: const Duration(hours: 0),
    icon: Icons.restaurant,
  ),
  FastingStage(
    title: "Catabolisme (4-12h)",
    description:
        "Le corps a fini de digérer. Les réserves de glycogène sont utilisées pour l'énergie. L'insuline baisse.",
    startHour: const Duration(hours: 4),
    icon: Icons.battery_charging_full,
  ),
  FastingStage(
    title: "Cétose (12-16h)",
    description:
        "Les réserves de glycogène s'épuisent. Le corps commence à brûler les graisses stockées (cétones).",
    startHour: const Duration(hours: 12),
    icon: Icons.local_fire_department,
  ),
  FastingStage(
    title: "Autophagie (16h+)",
    description:
        "Le processus de nettoyage cellulaire démarre, recyclant les vieilles cellules pour régénérer le corps.",
    startHour: const Duration(hours: 16),
    icon: Icons.recycling,
  ),
  FastingStage(
    title: "Hormone de Croissance (24h+)",
    description:
        "Pic de production de l'hormone de croissance, favorisant la réparation musculaire et la combustion des graisses.",
    startHour: const Duration(hours: 24),
    icon: Icons.trending_up,
  ),
  FastingStage(
    title: "Régénération (36h+)",
    description:
        "L'autophagie est à son maximum, favorisant une régénération cellulaire profonde.",
    startHour: const Duration(hours: 36),
    icon: Icons.health_and_safety,
  ),
];

// =============================================================================
// NOUVEAUX MODÈLES DE DONNÉES POUR LE PROGRAMME DE JEÛNE
// =============================================================================

/// Représente le statut d'un jeûne planifié dans le programme.
enum FastingStatus {
  scheduled, // Prévu mais pas encore fait
  completedSuccess, // Terminé avec succès (objectif atteint ou dépassé)
  completedPartial, // Terminé mais sans atteindre l'objectif de durée
  skipped, // Jour passé sans que le jeûne ait été fait
  adhoc, // Un jeûne non prévu qui a été ajouté
}

/// Représente une seule entrée de jeûne dans le programme mensuel.
class FastingProgramEntry {
  final DateTime date;
  final Duration targetDuration;
  final String planId; // e.g., '16-8', '20-4'
  FastingStatus status;
  String?
  actualSessionId; // Lien vers l'ID de la FastingSession dans l'historique

  FastingProgramEntry({
    required this.date,
    required this.targetDuration,
    required this.planId,
    this.status = FastingStatus.scheduled,
    this.actualSessionId,
  });

  Map<String, dynamic> toFirestore() => {
    'date': Timestamp.fromDate(date),
    'targetDurationSeconds': targetDuration.inSeconds,
    'planId': planId,
    'status': status.name,
    'actualSessionId': actualSessionId,
  };

  factory FastingProgramEntry.fromFirestore(Map<String, dynamic> json) =>
      FastingProgramEntry(
        date: (json['date'] as Timestamp).toDate(),
        targetDuration: Duration(seconds: json['targetDurationSeconds']),
        planId: json['planId'],
        status: FastingStatus.values.firstWhere(
          (e) => e.name == json['status'],
          orElse: () => FastingStatus.scheduled,
        ),
        actualSessionId: json['actualSessionId'],
      );
}

/// Représente le programme de jeûne complet pour un mois.
class MonthlyFastingProgram {
  final String id; // Format 'YYYY-MM'
  final List<FastingProgramEntry> entries;
  final bool generatedByAI;

  MonthlyFastingProgram({
    required this.id,
    required this.entries,
    this.generatedByAI = false,
  });

  Map<String, dynamic> toFirestore() => {
    'id': id,
    'entries': entries.map((e) => e.toFirestore()).toList(),
    'generatedByAI': generatedByAI,
  };

  factory MonthlyFastingProgram.fromFirestore(
    Map<String, dynamic> json,
    String docId,
  ) => MonthlyFastingProgram(
    id: json['id'] ?? docId,
    entries:
        (json['entries'] as List<dynamic>)
            .map((e) => FastingProgramEntry.fromFirestore(e))
            .toList(),
    generatedByAI: json['generatedByAI'] ?? false,
  );
}

// =============================================================================
// NOUVEAU SERVICE POUR LA GÉNÉRATION DU PROGRAMME DE JEÛNE
// =============================================================================

// NOUVEAU SERVICE POUR LA GÉNÉRATION DU PROGRAMME DE JEÛNE
class FastingProgramService {
  final UserProfile userProfile;
  final DailyGoal goals;
  final bool isVip;

  FastingProgramService({
    required this.userProfile,
    required this.goals,
    required this.isVip,
  });

  /// Point d'entrée principal pour générer le programme du mois.
  /// L'adherenceRate (0.0 à 1.0) permet d'ajuster la difficulté.
  MonthlyFastingProgram generateProgramForCurrentMonth({
    double adherenceRate = 1.0,
  }) {
    final now = DateTime.now();
    return generateProgramForMonth(
      targetMonth: now,
      adherenceRate: adherenceRate,
    );
  }

  /// Génère un programme pour un mois spécifique.
  /// [minStartDate] empêche de planifier des jeûnes avant la date de création du compte / aujourd'hui.
  MonthlyFastingProgram generateProgramForMonth({
    required DateTime targetMonth,
    double adherenceRate = 1.0,
    DateTime? minStartDate,
  }) {
    final monthId = DateFormat('yyyy-MM').format(targetMonth);
    final daysInMonth =
        DateTime(targetMonth.year, targetMonth.month + 1, 0).day;

    return _generateSmartProgram(
      monthId,
      targetMonth,
      daysInMonth,
      adherenceRate,
      minStartDate: minStartDate,
    );
  }

  /// Génération intelligente et structurée (sans jours ratés avant création du compte).
  MonthlyFastingProgram _generateSmartProgram(
    String monthId,
    DateTime targetMonth,
    int daysInMonth,
    double adherenceRate, {
    DateTime? minStartDate,
  }) {
    final List<FastingProgramEntry> entries = [];
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final effectiveMinDate =
        minStartDate != null
            ? DateTime(minStartDate.year, minStartDate.month, minStartDate.day)
            : today;

    // Ne jamais générer de jours dans un mois entièrement passé avant effectiveMinDate
    final lastDayOfTargetMonth = DateTime(
      targetMonth.year,
      targetMonth.month,
      daysInMonth,
    );
    if (lastDayOfTargetMonth.isBefore(effectiveMinDate)) {
      return MonthlyFastingProgram(
        id: monthId,
        entries: const [],
        generatedByAI: isVip,
      );
    }

    // 1. Définir la progression de difficulté selon l'expérience de l'utilisateur
    List<String> allowedPlans;
    switch (userProfile.fastingExperience) {
      case 'expert':
        allowedPlans = ['16-8', '18-6', '20-4'];
        break;
      case 'intermediate':
        allowedPlans = ['14-10', '16-8', '18-6'];
        break;
      case 'beginner':
      default:
        allowedPlans = ['12-12', '14-10', '16-8'];
        break;
    }

    // 2. Définir la fréquence hebdomadaire selon l'objectif principal
    int baseFastsPerWeek;
    switch (goals.weightGoalType) {
      case 'lose':
        baseFastsPerWeek = 4;
        break;
      case 'gain':
        baseFastsPerWeek = 2;
        allowedPlans.removeWhere((p) => p == '20-4' || p == 'omad');
        break;
      case 'maintain':
      default:
        baseFastsPerWeek = 3;
        break;
    }

    // 3. Ajuster selon le taux de suivi (adherenceRate)
    int adjustedFastsPerWeek = baseFastsPerWeek;
    if (adherenceRate < 0.5) {
      adjustedFastsPerWeek = (baseFastsPerWeek - 1).clamp(1, 5);
      if (allowedPlans.length > 1) allowedPlans.removeLast();
    } else if (adherenceRate > 0.85) {
      adjustedFastsPerWeek = (baseFastsPerWeek + 1).clamp(2, 5);
    }

    // 4. Jours de la semaine structurés et équilibrés (évite les enchaînements aléatoires)
    final Map<int, Set<int>> weeklyPatterns = {
      1: {DayOfWeek.wednesday},
      2: {DayOfWeek.monday, DayOfWeek.thursday},
      3: {DayOfWeek.monday, DayOfWeek.wednesday, DayOfWeek.friday},
      4: {
        DayOfWeek.monday,
        DayOfWeek.tuesday,
        DayOfWeek.thursday,
        DayOfWeek.saturday,
      },
      5: {
        DayOfWeek.monday,
        DayOfWeek.tuesday,
        DayOfWeek.wednesday,
        DayOfWeek.friday,
        DayOfWeek.saturday,
      },
    };
    final activeWeekdays =
        weeklyPatterns[adjustedFastsPerWeek.clamp(1, 5)] ?? weeklyPatterns[3]!;

    // 5. Ne commencer qu'à partir de effectiveMinDate si c'est le mois courant
    final int startDay =
        (targetMonth.year == effectiveMinDate.year &&
                targetMonth.month == effectiveMinDate.month)
            ? effectiveMinDate.day
            : 1;

    for (int day = startDay; day <= daysInMonth; day++) {
      final date = DateTime(targetMonth.year, targetMonth.month, day);
      if (activeWeekdays.contains(date.weekday)) {
        // Progression douce au fil des semaines du mois (semaine 1 plus douce, semaine 3-4 plus avancée)
        final weekIndex = ((day - 1) ~/ 7).clamp(0, allowedPlans.length - 1);
        final planId = allowedPlans[weekIndex];
        final plan = predefinedFastingPlans.firstWhere((p) => p.id == planId);
        entries.add(
          FastingProgramEntry(
            date: date,
            targetDuration: plan.fastingDuration,
            planId: plan.id,
          ),
        );
      }
    }

    entries.sort((a, b) => a.date.compareTo(b.date));
    return MonthlyFastingProgram(
      id: monthId,
      entries: entries,
      generatedByAI: isVip,
    );
  }
}

/// Enum pour les jours de la semaine (pour la lisibilité)
class DayOfWeek {
  static const int monday = 1;
  static const int tuesday = 2;
  static const int wednesday = 3;
  static const int thursday = 4;
  static const int friday = 5;
  static const int saturday = 6;
  static const int sunday = 7;
}

// =============================================================================
// CLASSE FastingTab ENTIÈREMENT RÉÉCRITE
// =============================================================================

class FastingTab extends StatefulWidget {
  final List<FastingSession> fastingHistory;
  final Function(FastingSession) addFastingSession;
  final Function(String) deleteFastingSession;
  final bool isPremiumUser;
  final DailyGoal currentGoals;
  final FirestoreService firestoreService;
  final UserProfile userProfile;

  const FastingTab({
    super.key,
    required this.fastingHistory,
    required this.addFastingSession,
    required this.deleteFastingSession,
    required this.isPremiumUser,
    required this.currentGoals,
    required this.firestoreService,
    required this.userProfile,
  });

  @override
  _FastingTabState createState() => _FastingTabState();
}

class _FastingTabState extends State<FastingTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  // --- State pour le timer de jeûne actif ---
  Timer? _timer;
  bool _isFastingActive = false;
  DateTime? _fastStartTime;
  Duration _targetDurationForActiveFast = Duration.zero;
  Duration _elapsedTime = Duration.zero;
  String? _activePlanId;

  // --- State pour le programme mensuel ---
  MonthlyFastingProgram? _currentMonthProgram;
  bool _isLoadingProgram = true;
  DateTime _focusedDay = DateTime.now();
  DateTime _selectedDay = DateTime.now();

  @override
  void initState() {
    super.initState();
    _initializeFastingState();
  }

  DateTime _getAccountCreationDay() {
    final created = FirebaseAuth.instance.currentUser?.metadata.creationTime;
    final dt = created?.toLocal() ?? DateTime.now();
    return DateTime(dt.year, dt.month, dt.day);
  }

  @override
  void didUpdateWidget(covariant FastingTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Si l'objectif ou l'expérience de jeûne évolue, on adapte intelligemment les jours futurs
    if (oldWidget.currentGoals.weightGoalType !=
            widget.currentGoals.weightGoalType ||
        oldWidget.currentGoals.targetWeight !=
            widget.currentGoals.targetWeight ||
        oldWidget.currentGoals.targetCalories !=
            widget.currentGoals.targetCalories ||
        oldWidget.userProfile.fastingExperience !=
            widget.userProfile.fastingExperience) {
      _regenerateAllPrograms();
    }
  }

  Future<void> _regenerateAllPrograms() async {
    if (!mounted) return;
    setState(() => _isLoadingProgram = true);
    // Adapter les programmes futurs (en préservant les séances déjà accomplies ce mois-ci)
    await _generateProgramsForUpcomingMonths(
      numMonths: 3,
      forceRegenerate: true,
    );
    await _loadOrGenerateProgramForCurrentMonth();
    if (mounted) setState(() => _isLoadingProgram = false);
  }

  /// Génère les programmes pour les N prochains mois (sans écraser si déjà existants,
  /// et en préservant l'historique accompli en cas de mise à jour d'objectif).
  Future<void> _generateProgramsForUpcomingMonths({
    int numMonths = 3,
    bool forceRegenerate = false,
  }) async {
    if (widget.firestoreService.userId == null) return;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final accountCreationDay = _getAccountCreationDay();
    final minStart =
        today.isAfter(accountCreationDay) ? today : accountCreationDay;
    final adherence = _calculateAdherenceRate();
    final programService = FastingProgramService(
      userProfile: widget.userProfile,
      goals: widget.currentGoals,
      isVip: widget.isPremiumUser,
    );

    for (int i = 0; i < numMonths; i++) {
      final targetMonth = DateTime(now.year, now.month + i, 1);
      final monthId = DateFormat('yyyy-MM').format(targetMonth);

      try {
        final doc =
            await FirebaseFirestore.instance
                .collection('users')
                .doc(widget.firestoreService.userId)
                .collection('fastingPrograms')
                .doc(monthId)
                .get();

        if (!doc.exists || forceRegenerate) {
          final newProgram = programService.generateProgramForMonth(
            targetMonth: targetMonth,
            adherenceRate: i == 0 ? adherence : (adherence * 0.9 + 0.1),
            minStartDate: i == 0 ? minStart : null,
          );
          List<FastingProgramEntry> finalEntries = List.from(
            newProgram.entries,
          );

          // Préserver les séances déjà enregistrées/terminées avant aujourd'hui (et après création du compte)
          if (doc.exists && forceRegenerate && i == 0) {
            final existing = MonthlyFastingProgram.fromFirestore(
              doc.data()!,
              doc.id,
            );
            final preservedPast =
                existing.entries
                    .where(
                      (e) =>
                          e.date.isBefore(today) &&
                          !e.date.isBefore(accountCreationDay) &&
                          (e.status == FastingStatus.completedSuccess ||
                              e.status == FastingStatus.completedPartial ||
                              e.status == FastingStatus.adhoc),
                    )
                    .toList();
            finalEntries = [...preservedPast, ...finalEntries]
              ..sort((a, b) => a.date.compareTo(b.date));
          }

          final mergedProgram = MonthlyFastingProgram(
            id: monthId,
            entries: finalEntries,
            generatedByAI: newProgram.generatedByAI,
          );
          await FirebaseFirestore.instance
              .collection('users')
              .doc(widget.firestoreService.userId)
              .collection('fastingPrograms')
              .doc(monthId)
              .set(mergedProgram.toFirestore());
        }
      } catch (e) {
        print("Erreur génération mois $monthId: $e");
      }
    }
  }

  Future<void> _initializeFastingState() async {
    await _loadActiveFastingStateFromPrefs();
    await _generateProgramsForUpcomingMonths(numMonths: 3);
    await _loadOrGenerateProgramForCurrentMonth();
    if (mounted) {
      setState(() => _isLoadingProgram = false);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  // =======================================================================
  // GESTION DU PROGRAMME MENSUEL (MODIFIÉ)
  // =======================================================================

  /// NOUVEAU: Calcule le taux de suivi des jours passés ce mois-ci.
  double _calculateAdherenceRate() {
    if (_currentMonthProgram == null) {
      return 1.0; // Taux par défaut pour un nouveau programme
    }

    final today = DateTime(
      DateTime.now().year,
      DateTime.now().month,
      DateTime.now().day,
    );
    final pastEntries =
        _currentMonthProgram!.entries
            .where((e) => e.date.isBefore(today))
            .toList();

    if (pastEntries.isEmpty) {
      return 1.0; // Pas encore de jour passé, on ne pénalise pas
    }

    final successfulEntries =
        pastEntries
            .where((e) => e.status == FastingStatus.completedSuccess)
            .length;

    return successfulEntries / pastEntries.length;
  }

  Future<void> _loadOrGenerateProgramForCurrentMonth() async {
    final monthId = DateFormat('yyyy-MM').format(_focusedDay);

    try {
      final doc =
          widget.firestoreService.userId != null
              ? await FirebaseFirestore.instance
                  .collection('users')
                  .doc(widget.firestoreService.userId)
                  .collection('fastingPrograms')
                  .doc(monthId)
                  .get()
              : null;

      if (doc != null && doc.exists) {
        final program = MonthlyFastingProgram.fromFirestore(
          doc.data()!,
          doc.id,
        );
        if (mounted) setState(() => _currentMonthProgram = program);
      } else {
        final adherence = _calculateAdherenceRate();
        final programService = FastingProgramService(
          userProfile: widget.userProfile,
          goals: widget.currentGoals,
          isVip: widget.isPremiumUser,
        );
        final newProgram = programService.generateProgramForMonth(
          targetMonth: _focusedDay,
          adherenceRate: adherence,
          minStartDate: _getAccountCreationDay(),
        );

        if (widget.firestoreService.userId != null) {
          await FirebaseFirestore.instance
              .collection('users')
              .doc(widget.firestoreService.userId)
              .collection('fastingPrograms')
              .doc(monthId)
              .set(newProgram.toFirestore());
        }
        if (mounted) setState(() => _currentMonthProgram = newProgram);
      }
      _updatePastProgramEntries();
    } catch (e) {
      print("Erreur lors du chargement/génération du programme de jeûne: $e");
    }
  }

  Future<void> _updatePastProgramEntries() async {
    if (_currentMonthProgram == null || !mounted) return;

    final today = DateTime(
      DateTime.now().year,
      DateTime.now().month,
      DateTime.now().day,
    );
    final accountCreationDay = _getAccountCreationDay();
    bool needsUpdate = false;

    // Nettoyer les jeûnes planifiés/ratés qui seraient antérieurs à la création du compte
    final initialCount = _currentMonthProgram!.entries.length;
    _currentMonthProgram!.entries.removeWhere(
      (entry) =>
          entry.date.isBefore(accountCreationDay) &&
          (entry.status == FastingStatus.scheduled ||
              entry.status == FastingStatus.skipped),
    );
    if (_currentMonthProgram!.entries.length != initialCount) {
      needsUpdate = true;
    }

    for (var entry in _currentMonthProgram!.entries) {
      if (entry.date.isBefore(today) &&
          !entry.date.isBefore(accountCreationDay) &&
          entry.status == FastingStatus.scheduled) {
        entry.status = FastingStatus.skipped;
        needsUpdate = true;
      }
    }

    if (needsUpdate) {
      setState(() {
        /* Met à jour l'UI avec le statut 'skipped' */
      });
      if (widget.firestoreService.userId != null) {
        final monthId = DateFormat('yyyy-MM').format(_focusedDay);
        await FirebaseFirestore.instance
            .collection('users')
            .doc(widget.firestoreService.userId)
            .collection('fastingPrograms')
            .doc(monthId)
            .set(_currentMonthProgram!.toFirestore());
      }
    }
  }

  // =======================================================================
  // GESTION DU JEÛNE ACTIF (TIMER)
  // =======================================================================

  Future<void> _loadActiveFastingStateFromPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final bool savedActive = prefs.getBool('isFastingActive') ?? false;
    final int? startTimeMillis = prefs.getInt('fastStartTime');
    final int? targetSeconds = prefs.getInt('targetDurationForActiveFast');
    final String? savedPlanId = prefs.getString('activePlanId');

    if (savedActive && (startTimeMillis == null || targetSeconds == null)) {
      _stopFast(saveSession: false, wasCancelled: true);
      return;
    }

    setState(() {
      _isFastingActive = savedActive;
      if (_isFastingActive && startTimeMillis != null && targetSeconds != null) {
        _activePlanId = savedPlanId;
        _fastStartTime = DateTime.fromMillisecondsSinceEpoch(startTimeMillis);
        _targetDurationForActiveFast = Duration(seconds: targetSeconds);
        activeFastingNotifier.value = FastingSession(
          startTime: _fastStartTime!,
          endTime: _fastStartTime!.add(_targetDurationForActiveFast),
          duration: _targetDurationForActiveFast,
          targetDuration: _targetDurationForActiveFast,
          notes: 'Plan: ${_activePlanId ?? "Ad-hoc"}',
        );
        _startTimer();
        SL.notificationService.showOngoingFastingNotification(
          startTime: _fastStartTime!,
          targetDuration: _targetDurationForActiveFast,
        );
      } else {
        activeFastingNotifier.value = null;
      }
    });
  }

  Future<void> _saveActiveFastingStateToPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isFastingActive', _isFastingActive);
    if (_isFastingActive && _fastStartTime != null) {
      await prefs.setInt(
        'fastStartTime',
        _fastStartTime!.millisecondsSinceEpoch,
      );
      await prefs.setInt(
        'targetDurationForActiveFast',
        _targetDurationForActiveFast.inSeconds,
      );
      if (_activePlanId != null) {
        await prefs.setString('activePlanId', _activePlanId!);
      } else {
        await prefs.remove('activePlanId');
      }
    } else {
      await prefs.remove('fastStartTime');
      await prefs.remove('targetDurationForActiveFast');
      await prefs.remove('activePlanId');
    }
  }

  void _startTimer() {
    _timer?.cancel();
    // Le chronomètre est désormais géré localement par StreamBuilder dans _buildActiveTracker()
    // pour éviter de reconstruire l'ensemble du Scaffold, TableCalendar et Historique chaque seconde.
  }

  void _startFast({
    required Duration targetDuration,
    required DateTime startTime,
    String? planId,
  }) {
    final DateTime targetEndTime = startTime.add(targetDuration);

    setState(() {
      _isFastingActive = true;
      _fastStartTime = startTime;
      _targetDurationForActiveFast = targetDuration;
      _activePlanId = planId;
      _elapsedTime = DateTime.now().difference(startTime);
      _startTimer();
    });

    activeFastingNotifier.value = FastingSession(
      startTime: startTime,
      endTime: targetEndTime,
      duration: targetDuration,
      targetDuration: targetDuration,
      notes: 'Plan: ${planId ?? "Ad-hoc"}',
    );
    _saveActiveFastingStateToPrefs();

    // 🔔 Programmation automatique de la fin du jeûne
    SL.notificationService.scheduleNotification(
      id: 999, // ID unique pour la fin du jeûne
      title: AppLocalizations.of(context)!.fastingGoalReachedTitle,
      body:
          "Bravo ! Vous avez complété votre session de ${_formatSessionDuration(targetDuration)}. Vous pouvez entrer dans votre fenêtre d'alimentation.",
      scheduledDate: targetEndTime,
      channelId: NotificationService.channelFastingId,
    );

    // ⏱️ Notification silencieuse persistante (compte à rebours en temps réel)
    SL.notificationService.showOngoingFastingNotification(
      startTime: startTime,
      targetDuration: targetDuration,
    );

    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(
              context,
            )!.mainFastStartedEndAt(DateFormat('HH:mm').format(targetEndTime)),
          ),
          backgroundColor: Colors.green,
        ),
      );
  }

  void _stopFast({bool saveSession = true, bool wasCancelled = false}) {
    _timer?.cancel();

    // 🔔 Annule la notification programmée si l'utilisateur arrête manuellement
    SL.notificationService.cancelNotification(999);
    SL.notificationService.cancelOngoingFastingNotification();

    if (saveSession && _isFastingActive && _fastStartTime != null) {
      final session = FastingSession(
        startTime: _fastStartTime!,
        endTime: DateTime.now(),
        duration: DateTime.now().difference(_fastStartTime!),
        targetDuration: _targetDurationForActiveFast,
        notes:
            wasCancelled
                ? AppLocalizations.of(context)!.fastingSessionCancelled
                : 'Plan: ${_activePlanId ?? "Ad-hoc"}',
      );
      widget.addFastingSession(session);
      _updateProgramOnFastCompletion(session);
    }

    activeFastingNotifier.value = null;
    if (mounted) {
      setState(() {
        _isFastingActive = false;
        _fastStartTime = null;
        _elapsedTime = Duration.zero;
        _targetDurationForActiveFast = Duration.zero;
        _activePlanId = null;
      });
    }
    _saveActiveFastingStateToPrefs();
  }

  Future<void> _updateProgramOnFastCompletion(FastingSession session) async {
    final userId = widget.firestoreService.userId;
    final sessionMonthId = DateFormat('yyyy-MM').format(session.startTime);
    final focusedMonthId = DateFormat('yyyy-MM').format(_focusedDay);

    MonthlyFastingProgram? targetProgram;
    final bool isSameFocusedMonth =
        _currentMonthProgram != null && sessionMonthId == focusedMonthId;
    if (isSameFocusedMonth) {
      targetProgram = _currentMonthProgram;
    } else if (userId != null) {
      final doc =
          await FirebaseFirestore.instance
              .collection('users')
              .doc(userId)
              .collection('fastingPrograms')
              .doc(sessionMonthId)
              .get();
      if (doc.exists && doc.data() != null) {
        targetProgram = MonthlyFastingProgram.fromFirestore(
          doc.data()!,
          doc.id,
        );
      } else {
        targetProgram = MonthlyFastingProgram(
          id: sessionMonthId,
          entries: [],
        );
      }
    }
    if (targetProgram == null) return;

    final entryIndex = targetProgram.entries.indexWhere(
      (e) => isSameDay(e.date, session.startTime),
    );

    if (entryIndex != -1) {
      final entry = targetProgram.entries[entryIndex];
      entry.actualSessionId = session.id;
      entry.status =
          session.duration >= entry.targetDuration
              ? FastingStatus.completedSuccess
              : FastingStatus.completedPartial;
    } else {
      targetProgram.entries.add(
        FastingProgramEntry(
          date: session.startTime,
          targetDuration: session.targetDuration ?? session.duration,
          planId: "Ad-hoc",
          status: FastingStatus.adhoc,
          actualSessionId: session.id,
        ),
      );
    }

    if (userId != null) {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .collection('fastingPrograms')
          .doc(sessionMonthId)
          .set(targetProgram.toFirestore());
    }
    if (mounted) setState(() {});
  }

  /// Ajoute un jeûne ad-hoc à la date donnée dans le programme.
  Future<void> _addFastingToProgram(FastingPlan plan, DateTime date) async {
    final userId = widget.firestoreService.userId;
    final targetMonthId = DateFormat('yyyy-MM').format(date);
    final focusedMonthId = DateFormat('yyyy-MM').format(_focusedDay);
    final normalizedDate = DateTime(date.year, date.month, date.day);

    final newEntry = FastingProgramEntry(
      date: normalizedDate,
      targetDuration: plan.fastingDuration,
      planId: plan.id,
      status: FastingStatus.scheduled,
    );

    if (_currentMonthProgram != null && targetMonthId == focusedMonthId) {
      setState(() {
        _currentMonthProgram!.entries.add(newEntry);
        _currentMonthProgram!.entries.sort((a, b) => a.date.compareTo(b.date));
      });
      if (userId != null) {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(userId)
            .collection('fastingPrograms')
            .doc(targetMonthId)
            .set(_currentMonthProgram!.toFirestore());
      }
    } else if (userId != null) {
      final docRef = FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .collection('fastingPrograms')
          .doc(targetMonthId);
      final doc = await docRef.get();
      final otherProgram =
          (doc.exists && doc.data() != null)
              ? MonthlyFastingProgram.fromFirestore(doc.data()!, doc.id)
              : MonthlyFastingProgram(id: targetMonthId, entries: []);
      otherProgram.entries.add(newEntry);
      otherProgram.entries.sort((a, b) => a.date.compareTo(b.date));
      await docRef.set(otherProgram.toFirestore());
    }

    if (mounted) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)!.mainFastAddedOnDate(
                plan.name,
                DateFormat(
                  'd MMM',
                  Localizations.maybeLocaleOf(context)?.toString(),
                ).format(date),
              ),
            ),
            backgroundColor: Colors.teal,
          ),
        );
    }
  }

  // =======================================================================
  // CONSTRUCTION DE L'UI (WIDGETS)
  // =======================================================================

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Scaffold(
      body:
          _isLoadingProgram
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                padding: const EdgeInsets.all(16.0),
                children: [
                  if (_isFastingActive) _buildActiveTracker(),
                  _buildCalendarView(),
                  const SizedBox(height: 24),
                  _buildDailyActionCard(),
                  const SizedBox(height: 24),
                  _buildHistoryView(),
                ],
              ),
    );
  }

  Widget _buildCalendarView() {
    return Card(
      elevation: 4.0,
      child: Padding(
        padding: const EdgeInsets.all(8.0),
        child: TableCalendar(
          locale: Localizations.maybeLocaleOf(context)?.toString(),
          firstDay: DateTime.utc(2020, 1, 1),
          lastDay: DateTime.utc(2030, 12, 31),
          focusedDay: _focusedDay,
          selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
          onDaySelected:
              (selectedDay, focusedDay) => setState(() {
                _selectedDay = selectedDay;
                _focusedDay = focusedDay;
              }),
          onPageChanged: (focusedDay) {
            final prevMonth = _focusedDay.month;
            setState(() {
              _focusedDay = focusedDay;
              _selectedDay = focusedDay;
            });
            if (focusedDay.month != prevMonth) {
              _loadOrGenerateProgramForCurrentMonth();
            }
          },
          calendarBuilders: CalendarBuilders(
            markerBuilder: (context, date, events) {
              final entry = _currentMonthProgram?.entries.firstWhereOrNull(
                (e) => isSameDay(e.date, date),
              );
              if (entry == null) return null;

              IconData icon;
              Color color;
              switch (entry.status) {
                case FastingStatus.scheduled:
                  icon = Icons.timer_outlined;
                  color = Colors.blueGrey;
                  break;
                case FastingStatus.completedSuccess:
                  icon = Icons.check_circle;
                  color = Colors.green;
                  break;
                case FastingStatus.completedPartial:
                  icon = Icons.check_circle_outline;
                  color = Colors.orange;
                  break;
                case FastingStatus.skipped:
                  icon = Icons.cancel_outlined;
                  color = Colors.red;
                  break;
                case FastingStatus.adhoc:
                  icon = Icons.add_circle;
                  color = Colors.purple;
                  break;
              }
              return Positioned(
                right: 1,
                bottom: 1,
                child: Icon(icon, size: 18, color: color),
              );
            },
          ),
          calendarStyle: CalendarStyle(
            todayDecoration: BoxDecoration(
              color: Colors.grey.shade400,
              shape: BoxShape.circle,
            ),
            selectedDecoration: BoxDecoration(
              color: Theme.of(context).primaryColor,
              shape: BoxShape.circle,
            ),
          ),
          headerStyle: const HeaderStyle(
            formatButtonVisible: false,
            titleCentered: true,
          ),
        ),
      ),
    );
  }

  Widget _buildDailyActionCard() {
    final entryForSelectedDay = _currentMonthProgram?.entries.firstWhereOrNull(
      (e) => isSameDay(e.date, _selectedDay),
    );
    final plan =
        entryForSelectedDay != null
            ? predefinedFastingPlans.firstWhereOrNull(
              (p) => p.id == entryForSelectedDay.planId,
            )
            : null;
    final now = DateTime.now();
    final todayDate = DateTime(now.year, now.month, now.day);
    final selectedDateOnly = DateTime(
      _selectedDay.year,
      _selectedDay.month,
      _selectedDay.day,
    );
    final bool isPastDay = selectedDateOnly.isBefore(todayDate);
    final bool isFutureDay = selectedDateOnly.isAfter(todayDate);

    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          children: [
            Text(
              DateFormat(
                'EEEE d MMMM',
                Localizations.maybeLocaleOf(context)?.toString(),
              ).format(_selectedDay),
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 16),
            if (entryForSelectedDay != null && plan != null) ...[
              Text(
                'Plan du jour : ${plan.name} (${_formatSessionDuration(plan.fastingDuration)})',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: _getLevelColor(plan.level),
                ),
                textAlign: TextAlign.center,
              ),
              if (plan.isPremium && !widget.isPremiumUser)
                Chip(
                  label: Text(AppLocalizations.of(context)!.subPremiumFeature),
                  avatar: const Icon(Icons.workspace_premium, size: 18),
                  backgroundColor: Colors.amber.shade100,
                ),
              const SizedBox(height: 8),
              Text(
                plan.localizedDescription(AppLocalizations.of(context)!),
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey.shade600),
              ),
            ] else
              Text(
                AppLocalizations.of(context)!.fastingNoPlannedDay,
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey.shade600),
              ),
            const SizedBox(height: 20),
            if (!_isFastingActive && !isPastDay && !isFutureDay)
              ElevatedButton.icon(
                // ================== DÉBUT DE LA MODIFICATION ==================
                onPressed: () async {
                  // Rendre la fonction async
                  // Si un jeûne est déjà planifié, on le démarre directement.
                  if (entryForSelectedDay != null && plan != null) {
                    if (plan.isPremium && !widget.isPremiumUser) {
                      if (mounted)
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              AppLocalizations.of(
                                context,
                              )!.fastingPremiumPlanOnly,
                            ),
                            backgroundColor: Colors.amber,
                          ),
                        );
                      return;
                    }
                    _showStartFastDialog(
                      targetDuration: entryForSelectedDay.targetDuration,
                      planId: entryForSelectedDay.planId,
                    );
                  }
                  // SINON (cas qui nous intéresse), on ouvre l'écran de sélection.
                  else {
                    final selectedPlan = await Navigator.push<FastingPlan>(
                      context,
                      MaterialPageRoute(
                        builder:
                            (context) => FastingPlanSelectionScreen(
                              isPremiumUser: widget.isPremiumUser,
                              recommendedGoal:
                                  widget.currentGoals.weightGoalType,
                            ),
                      ),
                    );

                    // Si l'utilisateur a choisi un plan et est revenu, on démarre le jeûne.
                    if (selectedPlan != null && mounted) {
                      _showStartFastDialog(
                        targetDuration: selectedPlan.fastingDuration,
                        planId: selectedPlan.id,
                      );
                    }
                  }
                },
                // =================== FIN DE LA MODIFICATION ===================
                icon: Icon(
                  entryForSelectedDay != null
                      ? Icons.play_arrow
                      : Icons.add_alarm,
                ),
                label: Text(
                  entryForSelectedDay != null
                      ? AppLocalizations.of(context)!.fastingStartPlanned
                      : AppLocalizations.of(context)!.fastingStartTitle,
                ),
              )
            else if (_isFastingActive)
              Text(
                AppLocalizations.of(context)!.fastingAlreadyActive,
                style: TextStyle(
                  fontStyle: FontStyle.italic,
                  color: Colors.grey,
                ),
              )
            else if (isFutureDay)
              Column(
                children: [
                  if (entryForSelectedDay != null) ...[
                    const Icon(
                      Icons.lock_clock,
                      color: Colors.blueGrey,
                      size: 36,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      AppLocalizations.of(context)!.fastingFutureWarning,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontStyle: FontStyle.italic,
                        color: Colors.blueGrey.shade600,
                      ),
                    ),
                  ] else ...[
                    const Icon(
                      Icons.calendar_month,
                      color: Colors.teal,
                      size: 36,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      AppLocalizations.of(context)!.fastingNoPlannedDay,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey.shade600),
                    ),
                    const SizedBox(height: 12),

                    ElevatedButton.icon(
                      onPressed: () async {
                        final confirmed = await showDialog<bool>(
                          context: context,
                          builder:
                              (ctx) => AlertDialog(
                                title: Text(
                                  '⚠️ ${AppLocalizations.of(context)!.fastingAddToDay}',
                                ),
                                content: Text(
                                  'Vous êtes sur le point d\'ajouter un jeûne à votre programme le ${DateFormat('d MMMM yyyy', Localizations.maybeLocaleOf(context)?.toString()).format(_selectedDay)}.\n\nAssurez-vous d\'être en bonne santé et de vous hydrater suffisamment.',
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(ctx, false),
                                    child: Text(
                                      AppLocalizations.of(context)!.cancel,
                                    ),
                                  ),
                                  ElevatedButton(
                                    onPressed: () => Navigator.pop(ctx, true),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.teal,
                                      foregroundColor: Colors.white,
                                    ),
                                    child: Text(
                                      AppLocalizations.of(
                                        context,
                                      )!.commonContinue,
                                    ),
                                  ),
                                ],
                              ),
                        );
                        if (confirmed == true && mounted) {
                          final selectedPlan =
                              await Navigator.push<FastingPlan>(
                                context,
                                MaterialPageRoute(
                                  builder:
                                      (context) => FastingPlanSelectionScreen(
                                        isPremiumUser: widget.isPremiumUser,
                                        recommendedGoal:
                                            widget.currentGoals.weightGoalType,
                                      ),
                                ),
                              );
                          if (selectedPlan != null && mounted) {
                            _addFastingToProgram(selectedPlan, _selectedDay);
                          }
                        }
                      },
                      icon: const Icon(Icons.add_alarm),
                      label: Text(
                        AppLocalizations.of(context)!.fastingAddToDay,
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.teal,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ],
                ],
              )
            else if (isPastDay)
              const Text(
                "Cette date est passée.",
                style: TextStyle(
                  fontStyle: FontStyle.italic,
                  color: Colors.grey,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildActiveTracker() {
    return StreamBuilder<int>(
      stream: Stream.periodic(const Duration(seconds: 1), (i) => i),
      builder: (context, _) {
        final Duration elapsedTime =
            _fastStartTime != null
                ? DateTime.now().difference(_fastStartTime!)
                : Duration.zero;
        final Duration totalDuration = _targetDurationForActiveFast;
        final DateTime fastEndTime = (_fastStartTime ?? DateTime.now()).add(
          totalDuration,
        );
        final double progress =
            totalDuration.inSeconds > 0
                ? (elapsedTime.inSeconds / totalDuration.inSeconds).clamp(
                  0.0,
                  1.0,
                )
                : 0.0;
        final currentStage = fastingStages.lastWhere(
          (s) => elapsedTime >= s.startHour,
          orElse: () => fastingStages.first,
        );

        return Card(
          elevation: 4,
          margin: const EdgeInsets.only(bottom: 24.0),
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              children: [
                SizedBox(
                  width: 200,
                  height: 200,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      CircularProgressIndicator(
                        value: progress,
                        strokeWidth: 16,
                        backgroundColor: Colors.grey.shade300,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          Theme.of(context).primaryColor,
                        ),
                      ),
                      Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              AppLocalizations.of(context)!.fastingElapsedTime,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _formatDuration(elapsedTime),
                              style: Theme.of(
                                context,
                              ).textTheme.displaySmall?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: Theme.of(context).primaryColor,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              AppLocalizations.of(
                                context,
                              )!.mainGoalWithDuration(
                                _formatSessionDuration(totalDuration),
                              ),
                              style: const TextStyle(
                                fontSize: 14,
                                color: Colors.grey,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (elapsedTime.inHours >= 24)
                  Container(
                    margin: const EdgeInsets.only(top: 16),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.red.shade200),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.warning_amber_rounded,
                              color: Colors.red,
                            ),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                AppLocalizations.of(
                                  context,
                                )!.fastingProlongedWarning,
                                style: TextStyle(
                                  color: Colors.red,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.red.shade600,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(double.infinity, 45),
                          ),
                          onPressed: () {
                            _stopFast(saveSession: true, wasCancelled: true);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  AppLocalizations.of(
                                    context,
                                  )!.fastingBrokenAdvice,
                                ),
                                backgroundColor: Colors.orange,
                                duration: const Duration(seconds: 6),
                              ),
                            );
                          },
                          icon: const Icon(Icons.favorite),
                          label: Text(
                            AppLocalizations.of(context)!.fastingNotFeelingWell,
                          ),
                        ),
                      ],
                    ),
                  ),
                const Divider(height: 32),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      AppLocalizations.of(context)!.mainStartAtTime(
                        _fastStartTime != null
                            ? DateFormat('HH:mm').format(_fastStartTime!)
                            : "--:--",
                      ),
                    ),
                    Text(
                      AppLocalizations.of(context)!.fastingEndAtTime(
                        DateFormat('HH:mm').format(fastEndTime),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.teal,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    icon: const Icon(Icons.check_circle_outline),
                    label: Text(
                      AppLocalizations.of(context)!.fastingEndAndSave,
                    ),
                    onPressed: _showStopFastDialog,
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  "Ce qui se passe dans votre corps",
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 16),
                ...fastingStages.map((stage) {
                  bool isActive = stage == currentStage;
                  bool isPassed = elapsedTime > stage.startHour;
                  return Opacity(
                    opacity: isActive || isPassed ? 1.0 : 0.5,
                    child: ListTile(
                      leading: Icon(
                        stage.icon,
                        color:
                            isActive
                                ? Theme.of(context).primaryColor
                                : Colors.grey,
                        size: 30,
                      ),
                      title: Text(
                        stage.localizedTitle(AppLocalizations.of(context)!),
                        style: TextStyle(
                          fontWeight:
                              isActive ? FontWeight.bold : FontWeight.normal,
                        ),
                      ),
                      subtitle: Text(
                        isActive
                            ? stage.localizedDescription(
                              AppLocalizations.of(context)!,
                            )
                            : AppLocalizations.of(
                              context,
                            )!.fastingUpcomingStage,
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHistoryView() {
    List<FastingSession> sortedHistory = List.from(widget.fastingHistory)
      ..sort((a, b) => b.endTime.compareTo(a.endTime));
    if (sortedHistory.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppLocalizations.of(context)!.fastingHistoryTitle,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount:
              sortedHistory.length > 5
                  ? 5
                  : sortedHistory.length, // Limite aux 5 derniers
          itemBuilder: (context, index) {
            final session = sortedHistory[index];
            final bool targetReached = session.isTargetReached;
            return Card(
              margin: const EdgeInsets.symmetric(vertical: 4),
              child: ListTile(
                leading: Icon(
                  targetReached ? Icons.check_circle : Icons.timer_off_outlined,
                  color: targetReached ? Colors.green : Colors.orange,
                ),
                title: Text(
                  AppLocalizations.of(context)!.mainFastOfDuration(
                    _formatSessionDuration(session.duration),
                  ),
                ),
                subtitle: Text(
                  AppLocalizations.of(context)!.mainEndedOnDate(
                    DateFormat.yMMMd(
                      Localizations.maybeLocaleOf(context)?.toString(),
                    ).add_Hm().format(session.endTime),
                  ),
                ),
                trailing: IconButton(
                  icon: const Icon(
                    Icons.delete_outline,
                    color: Colors.redAccent,
                  ),
                  onPressed: () => widget.deleteFastingSession(session.id),
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  // =======================================================================
  // DIALOGUES ET HELPERS
  // =======================================================================

  Future<void> _showStartFastDialog({
    required Duration targetDuration,
    String? planId,
  }) async {
    DateTime selectedStartTime = DateTime.now();
    DateTime calculatedEndTime = selectedStartTime.add(targetDuration);

    await showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(
                AppLocalizations.of(context)!.fastingConfigureAndStart,
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppLocalizations.of(context)!.mainGoalWithDuration(
                      _formatSessionDuration(targetDuration),
                    ),
                  ),
                  const SizedBox(height: 16),
                  ListTile(
                    title: Text(AppLocalizations.of(context)!.fastingStartTime),
                    subtitle: Text(
                      DateFormat('HH:mm').format(selectedStartTime),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    trailing: const Icon(Icons.edit_calendar),
                    onTap: () async {
                      final time = await showTimePicker(
                        context: context,
                        initialTime: TimeOfDay.fromDateTime(selectedStartTime),
                      );
                      if (time != null) {
                        setDialogState(() {
                          final now = DateTime.now();
                          DateTime candidate = DateTime(
                            now.year,
                            now.month,
                            now.day,
                            time.hour,
                            time.minute,
                          );
                          // Si l'heure choisie est supérieure à l'heure actuelle, c'est que le jeûne a débuté hier soir
                          if (candidate.isAfter(now)) {
                            candidate = candidate.subtract(
                              const Duration(days: 1),
                            );
                          }
                          selectedStartTime = candidate;
                          calculatedEndTime = selectedStartTime.add(
                            targetDuration,
                          );
                        });
                      }
                    },
                  ),
                  ListTile(
                    title: Text(
                      AppLocalizations.of(context)!.fastingEstimatedEndTime,
                    ),
                    subtitle: Text(
                      DateFormat('HH:mm').format(calculatedEndTime),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(AppLocalizations.of(context)!.cancel),
                ),
                ElevatedButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    _startFast(
                      targetDuration: targetDuration,
                      startTime: selectedStartTime,
                      planId: planId,
                    );
                  },
                  child: Text(AppLocalizations.of(context)!.commonStart),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showStopFastDialog() {
    showDialog(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: Text(AppLocalizations.of(context)!.fastingEndQuestion),
            content: Text(AppLocalizations.of(context)!.fastingEndConfirm),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(AppLocalizations.of(context)!.cancel),
              ),
              ElevatedButton(
                onPressed: () {
                  _stopFast();
                  Navigator.pop(ctx);
                },
                style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                child: Text(AppLocalizations.of(context)!.commonFinish),
              ),
            ],
          ),
    );
  }

  String _formatDuration(Duration d) {
    if (d.isNegative) return "00:00:00";
    return '${d.inHours.toString().padLeft(2, '0')}:${d.inMinutes.remainder(60).toString().padLeft(2, '0')}:${d.inSeconds.remainder(60).toString().padLeft(2, '0')}';
  }

  String _formatSessionDuration(Duration d) {
    if (d.inHours > 0) return '${d.inHours}h ${d.inMinutes.remainder(60)}min';
    return '${d.inMinutes}min';
  }

  Color _getLevelColor(String level) {
    if (level.contains('🟢')) return Colors.green.shade600;
    if (level.contains('🟡')) return Colors.amber.shade700;
    if (level.contains('🔴')) return Colors.red.shade600;
    if (level.contains('⭐')) return Colors.purple.shade600;
    return Colors.grey;
  }
}

// NEW: FastingPlanSelectionScreen (pas nécessaire de l'ajouter si vous ne l'appelez pas, mais c'est une bonne pratique)
class FastingPlanSelectionScreen extends StatefulWidget {
  final bool isPremiumUser;
  final String recommendedGoal;

  const FastingPlanSelectionScreen({
    super.key,
    required this.isPremiumUser,
    required this.recommendedGoal,
  });

  @override
  State<FastingPlanSelectionScreen> createState() =>
      _FastingPlanSelectionScreenState();
}

class _FastingPlanSelectionScreenState
    extends State<FastingPlanSelectionScreen> {
  FastingPlan? _selectedPlan;

  Color _getLevelColor(String level) {
    if (level.contains('🟢')) return Colors.green.shade600;
    if (level.contains('🟡')) return Colors.amber.shade700;
    if (level.contains('🔴')) return Colors.red.shade600;
    if (level.contains('⭐')) return Colors.purple.shade600;
    return Colors.grey;
  }

  @override
  Widget build(BuildContext context) {
    // Sépare les plans recommandés des autres pour une meilleure UX
    final recommendedPlans =
        predefinedFastingPlans
            .where((p) => p.goals.contains(widget.recommendedGoal))
            .toList();
    final otherPlans =
        predefinedFastingPlans
            .where((p) => !p.goals.contains(widget.recommendedGoal))
            .toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(AppLocalizations.of(context)!.fastingChoosePlan),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16.0),
        children: [
          if (recommendedPlans.isNotEmpty) ...[
            Text(
              AppLocalizations.of(context)!.mainRecommendedForYou,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                color: Theme.of(context).primaryColor,
              ),
            ),
            const SizedBox(height: 8),
            ...recommendedPlans.map((plan) => _buildProgramCard(plan)),
            const Divider(height: 32),
          ],
          Text(
            'Autres plans disponibles',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          ...otherPlans.map((plan) => _buildProgramCard(plan)),
          const SizedBox(height: 80), // Espace pour le bouton flottant
        ],
      ),
      floatingActionButton:
          _selectedPlan != null
              ? FloatingActionButton.extended(
                onPressed: () => Navigator.pop(context, _selectedPlan),
                label: Text(
                  AppLocalizations.of(
                    context,
                  )!.mainStartWithPlan(_selectedPlan!.name),
                ),
                icon: const Icon(Icons.play_arrow),
              )
              : null,
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }

  Widget _buildProgramCard(FastingPlan plan) {
    final bool isSelected = _selectedPlan?.id == plan.id;
    final bool isLocked = plan.isPremium && !widget.isPremiumUser;

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8.0),
      elevation: isSelected ? 4 : 2,
      color:
          isSelected ? Theme.of(context).primaryColor.withOpacity(0.1) : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side:
            isSelected
                ? BorderSide(color: Theme.of(context).primaryColor, width: 2)
                : BorderSide.none,
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
        leading: Icon(Icons.timer_outlined, color: _getLevelColor(plan.level)),
        title: Text(
          plan.name,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: isLocked ? Colors.grey : null,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              plan.localizedLevel(AppLocalizations.of(context)!),
              style: TextStyle(
                color: _getLevelColor(plan.level),
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              plan.localizedDescription(AppLocalizations.of(context)!),
              style: TextStyle(
                color: isLocked ? Colors.grey.shade600 : Colors.grey.shade700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              plan.exampleSchedule,
              style: TextStyle(
                fontStyle: FontStyle.italic,
                fontSize: 12,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
        trailing:
            isLocked
                ? const Icon(Icons.lock, color: Colors.amber)
                : (isSelected
                    ? const Icon(
                      Icons.check_circle,
                      color: Colors.green,
                      size: 28,
                    )
                    : null),
        onTap:
            isLocked
                ? () {
                  if (mounted)
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          AppLocalizations.of(context)!.fastingPremiumPlanOnly,
                        ),
                        backgroundColor: Colors.amber,
                      ),
                    );
                }
                : () {
                  setState(() => _selectedPlan = plan);
                },
      ),
    );
  }
}

class ScanHistoryTab extends StatefulWidget {
  final List<ScannedProduct> scannedProducts;
  final Function(String) deleteScannedProduct;
  final Function(String barcode) onRescanProduct;
  final Function(FoodEntry)? addFoodEntry;
  final bool isPremiumUser;
  final UsageTrackerService usageTrackerService;

  const ScanHistoryTab({
    super.key,
    required this.scannedProducts,
    required this.deleteScannedProduct,
    required this.onRescanProduct,
    this.addFoodEntry,
    required this.isPremiumUser,
    required this.usageTrackerService,
  });

  @override
  State<ScanHistoryTab> createState() => _ScanHistoryTabState();
}

class _ScanHistoryTabState extends State<ScanHistoryTab> {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body:
          widget.scannedProducts.isEmpty
              ? ModernEmptyState(
                icon: Icons.qr_code_scanner_rounded,
                title: AppLocalizations.of(context)!.scanNoProduct,
                subtitle:
                    'Scannez un code-barres depuis le tableau de bord pour retrouver vos analyses nutritionnelles ici.',
              )
              : ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                itemCount: widget.scannedProducts.length,
                itemBuilder: (context, index) {
                  final product = widget.scannedProducts[index];
                  return AnimatedEntrance(
                    delay: Duration(milliseconds: (index * 35).clamp(0, 240)),
                    child: ModernCard(
                      padding: const EdgeInsets.all(12),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder:
                                (context) => ProductDetailPage(
                                  barcode: product.barcode,
                                  onProductScanned: (p) => {},
                                  onAddFoodEntry:
                                      (e) => widget.addFoodEntry?.call(e),
                                  isPremiumUser: widget.isPremiumUser,
                                  usageTrackerService:
                                      widget.usageTrackerService,
                                ),
                          ),
                        );
                      },
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              width: 56,
                              height: 56,
                              color: theme.colorScheme.surfaceContainerHighest,
                              child:
                                  product.imageUrl != null
                                      ? Image.network(
                                        product.imageUrl!,
                                        fit: BoxFit.cover,
                                        errorBuilder:
                                            (c, e, s) => Icon(
                                              Icons.fastfood_rounded,
                                              size: 26,
                                              color: theme.colorScheme.primary,
                                            ),
                                      )
                                      : Icon(
                                        Icons.qr_code_scanner_rounded,
                                        size: 26,
                                        color: theme.colorScheme.primary,
                                      ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  product.name,
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  AppLocalizations.of(
                                    context,
                                  )!.mainScannedOnDate(
                                    DateFormat(
                                      'd/M/y HH:mm',
                                      Localizations.maybeLocaleOf(
                                        context,
                                      )?.toString(),
                                    ).format(product.scannedDate),
                                  ),
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (product.nutriScore != null) ...[
                            NutriScoreBadge(grade: product.nutriScore!),
                            const SizedBox(width: 6),
                          ],
                          PopupMenuButton<String>(
                            icon: Icon(
                              Icons.more_vert_rounded,
                              color: theme.colorScheme.onSurface.withValues(
                                alpha: 0.6,
                              ),
                            ),
                            onSelected: (val) {
                              if (val == 'rescan') {
                                widget.onRescanProduct(product.barcode);
                              } else if (val == 'delete') {
                                _confirmDeleteProduct(product);
                              }
                            },
                            itemBuilder:
                                (_) => [
                                  PopupMenuItem(
                                    value: 'rescan',
                                    child: ListTile(
                                      leading: Icon(
                                        Icons.refresh_rounded,
                                        color: Colors.blue,
                                      ),
                                      title: Text(
                                        AppLocalizations.of(
                                          context,
                                        )!.scanRescan,
                                      ),
                                      contentPadding: EdgeInsets.zero,
                                    ),
                                  ),
                                  PopupMenuItem(
                                    value: 'delete',
                                    child: ListTile(
                                      leading: Icon(
                                        Icons.delete_outline_rounded,
                                        color: Colors.red,
                                      ),
                                      title: Text(
                                        AppLocalizations.of(context)!.delete,
                                        style: TextStyle(color: Colors.red),
                                      ),
                                      contentPadding: EdgeInsets.zero,
                                    ),
                                  ),
                                ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
    );
  }

  void _confirmDeleteProduct(ScannedProduct product) {
    showDialog(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: Text(AppLocalizations.of(context)!.scanDeleteQuestion),
            content: Text(
              'Voulez-vous vraiment supprimer "${product.name}" de l\'historique des scans ?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(AppLocalizations.of(context)!.cancel),
              ),
              ElevatedButton(
                onPressed: () {
                  widget.deleteScannedProduct(product.id);
                  Navigator.pop(ctx);
                },
                style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                child: Text(AppLocalizations.of(context)!.delete),
              ),
            ],
          ),
    );
  }
}
// main.dart (Remplacez l'ancienne classe UserProfileScreen par celle-ci)

class UserProfileScreen extends StatefulWidget {
  final String userId;
  final FirestoreService firestoreService;
  final VoidCallback onProfileUpdated;
  final UserProfile initialProfile;
  final DailyGoal initialGoals;
  final List<WeightEntry> allWeightEntries;
  final bool isPremiumUser;
  final UsageTrackerService usageTrackerService;
  final VoidCallback? onReplayWalkthrough;

  const UserProfileScreen({
    super.key,
    required this.userId,
    required this.firestoreService,
    required this.onProfileUpdated,
    required this.initialProfile,
    required this.initialGoals,
    required this.allWeightEntries,
    required this.isPremiumUser,
    required this.usageTrackerService,
    this.onReplayWalkthrough,
  });

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late UserProfile _editableProfile;
  late DailyGoal _editableGoals;
  bool _isLoading = false;
  bool _isUploadingPhoto = false;
  bool _obscurePassword = true;

  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _firstNameController = TextEditingController();
  final TextEditingController _lastNameController = TextEditingController();
  final TextEditingController _ageController = TextEditingController();
  final TextEditingController _weightController = TextEditingController();
  final TextEditingController _bodyFatController = TextEditingController();
  final TextEditingController _heightController = TextEditingController();
  final TextEditingController _targetWeightController = TextEditingController();
  final TextEditingController _targetCaloriesController =
      TextEditingController();
  final TextEditingController _targetProteinsController =
      TextEditingController();
  final TextEditingController _targetCarbsController = TextEditingController();
  final TextEditingController _targetFatsController = TextEditingController();
  final TextEditingController _targetWaterController = TextEditingController();
  final TextEditingController _targetMuscleGainController =
      TextEditingController();

  @override
  void initState() {
    super.initState();
    _editableProfile = widget.initialProfile.copyWith();
    _editableGoals = widget.initialGoals.copyWith();

    _usernameController.text = _editableProfile.username ?? '';
    _firstNameController.text = _editableProfile.firstName ?? '';
    _lastNameController.text = _editableProfile.lastName ?? '';
    _ageController.text = _editableProfile.age.toString();
    _weightController.text = _editableProfile.weight.toStringAsFixed(1);
    _bodyFatController.text =
        _editableProfile.bodyFatPercentage?.toStringAsFixed(1) ?? '';
    _heightController.text = _editableProfile.height.toStringAsFixed(1);
    _targetWeightController.text = _editableGoals.targetWeight.toStringAsFixed(
      1,
    );

    // Si l'utilisateur est en sous-poids, on force l'objectif à 'maintenir' ou 'prendre du poids' pour éviter les erreurs
    if (_editableProfile.isUnderweight &&
        _editableGoals.weightGoalType == 'lose') {
      _editableGoals.weightGoalType = 'maintain';
    }

    // Synchroniser les contrôleurs sans écraser les objectifs personnalisés de l'utilisateur
    _targetCaloriesController.text = _editableGoals.targetCalories.toString();
    _targetProteinsController.text = _editableGoals.targetProteins
        .toStringAsFixed(0);
    _targetCarbsController.text = _editableGoals.targetCarbs.toStringAsFixed(0);
    _targetFatsController.text = _editableGoals.targetFats.toStringAsFixed(0);
    _targetWaterController.text = _editableGoals.targetWater.toStringAsFixed(1);
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _firstNameController.dispose();
    _lastNameController.dispose();
    _ageController.dispose();
    _weightController.dispose();
    _bodyFatController.dispose();
    _heightController.dispose();
    _targetMuscleGainController.dispose();
    _targetWeightController.dispose();
    _targetCaloriesController.dispose();
    _targetProteinsController.dispose();
    _targetCarbsController.dispose();
    _targetFatsController.dispose();
    _targetWaterController.dispose();
    super.dispose();
  }

  Future<void> _pickAndUploadProfilePhoto() async {
    final ImageSource? source = await showModalBottomSheet<ImageSource>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder:
          (ctx) => SafeArea(
            child: Wrap(
              children: [
                ListTile(
                  leading: const Icon(Icons.camera_alt, color: Colors.teal),
                  title: const Text('Prendre une photo'),
                  onTap: () => Navigator.pop(ctx, ImageSource.camera),
                ),
                ListTile(
                  leading: const Icon(Icons.photo_library, color: Colors.blue),
                  title: const Text('Choisir depuis la galerie'),
                  onTap: () => Navigator.pop(ctx, ImageSource.gallery),
                ),
              ],
            ),
          ),
    );
    if (source == null || !mounted) return;

    try {
      final picker = ImagePicker();
      final XFile? picked = await picker.pickImage(
        source: source,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 80,
      );
      if (picked == null || !mounted) return;

      setState(() => _isUploadingPhoto = true);

      final storageRef = FirebaseStorage.instance.ref().child(
        'users/${widget.userId}/avatar/profile.jpg',
      );
      await storageRef.putFile(
        File(picked.path),
        SettableMetadata(contentType: 'image/jpeg'),
      );
      final downloadUrl = await storageRef.getDownloadURL();

      _editableProfile = _editableProfile.copyWith(photoUrl: downloadUrl);
      await widget.firestoreService.updateUserProfile(_editableProfile);
      await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.userId)
          .set({'photoUrl': downloadUrl}, SetOptions(merge: true));
      await FirebaseFirestore.instance
          .collection('public_profiles')
          .doc(widget.userId)
          .set({'photoUrl': downloadUrl}, SetOptions(merge: true));

      if (mounted) {
        setState(() {});
        widget.onProfileUpdated();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Photo de profil mise à jour !'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur lors de la mise à jour de la photo : $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploadingPhoto = false);
    }
  }

  void _updateGoalsFromProfile() {
    if (!mounted) return;

    final weight =
        parseLocalizedDouble(_weightController.text) ?? _editableProfile.weight;
    final bodyFatPercentage = parseLocalizedDouble(_bodyFatController.text);
    final height =
        parseLocalizedDouble(_heightController.text) ?? _editableProfile.height;
    final age = int.tryParse(_ageController.text) ?? _editableProfile.age;

    _editableProfile = _editableProfile.copyWith(
      weight: weight,
      height: height,
      age: age,
      bodyFatPercentage:
          bodyFatPercentage ?? _editableProfile.bodyFatPercentage,
    );

    final double bmi = height > 0 ? weight / pow(height / 100, 2) : 22.0;
    final bool isUnderweight = bmi < 18.5;
    if (isUnderweight && _editableGoals.weightGoalType == 'lose') {
      _editableGoals.weightGoalType = 'maintain';
    }

    double bmr =
        (_editableProfile.gender == 'male')
            ? (10 * weight) + (6.25 * height) - (5 * age) + 5
            : (10 * weight) + (6.25 * height) - (5 * age) - 161;

    double activityMultiplier;
    switch (_editableProfile.activityLevel) {
      case 'sedentary':
        activityMultiplier = 1.2;
        break;
      case 'light':
        activityMultiplier = 1.375;
        break;
      case 'moderate':
        activityMultiplier = 1.55;
        break;
      case 'active':
        activityMultiplier = 1.725;
        break;
      case 'very_active':
        activityMultiplier = 1.9;
        break;
      default:
        activityMultiplier = 1.55;
    }
    double calculatedTdee = bmr * activityMultiplier;

    // 2. AJUSTEMENT DYNAMIQUE DU TDEE (Basé sur les données réelles des 7 derniers jours)
    if (widget.allWeightEntries.length >= 2) {
      final recentEntries =
          widget.allWeightEntries
              .where(
                (e) => e.date.isAfter(
                  DateTime.now().subtract(const Duration(days: 7)),
                ),
              )
              .toList();

      if (recentEntries.length >= 2 && calculatedTdee > 0) {
        recentEntries.sort((a, b) => a.date.compareTo(b.date));
        final actualWeightDelta =
            recentEntries.last.weight - recentEntries.first.weight;
        final daysSpan = recentEntries.last.date
            .difference(recentEntries.first.date)
            .inDays
            .clamp(1, 30);
        final expectedLoss =
            _editableGoals.weightGoalType == 'lose'
                ? 0.5
                : (_editableGoals.weightGoalType == 'gain' ? -0.3 : 0.0);
        final actualLoss = -actualWeightDelta; // perte = delta inversé
        final adaptiveFactor =
            SL.mealVision.adjustTDEE(
              calculatedTdee,
              expectedLoss,
              actualLoss,
              daysSpan,
            ) /
            calculatedTdee;
        calculatedTdee *= adaptiveFactor.clamp(0.9, 1.1);
      }
    }

    double targetCalories;
    switch (_editableGoals.weightGoalType) {
      case 'gain':
        targetCalories = calculatedTdee + 300;
        break;
      case 'lose':
        targetCalories = calculatedTdee - 500;
        break;
      default:
        targetCalories = calculatedTdee;
    }

    // ✅ CORRECTION : Plancher de sécurité physiologique (jamais en dessous de 1200 kcal)
    targetCalories = targetCalories.clamp(1200.0, 5000.0);

    final double targetProteins =
        weight * (_editableGoals.weightGoalType == 'gain' ? 2.0 : 1.8);
    final double targetFats = weight * 0.9;

    final double proteinCalories = targetProteins * 4;
    final double fatCalories = targetFats * 9;

    // ✅ CORRECTION : Les glucides comblent le reste. Si protéines/lipides > calories, on met 0.
    double remainingCalories = targetCalories - proteinCalories - fatCalories;
    if (remainingCalories < 0) remainingCalories = 0;

    final double targetCarbs = remainingCalories / 4;

    setState(() {
      _editableGoals = _editableGoals.copyWith(
        targetCalories: targetCalories.round(),
        targetProteins: targetProteins.clamp(0, double.infinity),
        targetFats: targetFats.clamp(0, double.infinity),
        targetCarbs: targetCarbs.clamp(0, double.infinity),
        weeklyEnergyExpenditureGoal:
            (_editableGoals.weeklyEnergyExpenditureGoal ?? 0) > 0
                ? _editableGoals.weeklyEnergyExpenditureGoal
                : 2500.0,
      );

      _targetCaloriesController.text = _editableGoals.targetCalories.toString();
      _targetProteinsController.text = _editableGoals.targetProteins
          .toStringAsFixed(0);
      _targetCarbsController.text = _editableGoals.targetCarbs.toStringAsFixed(
        0,
      );
      _targetFatsController.text = _editableGoals.targetFats.toStringAsFixed(0);
      _targetWaterController.text = _editableGoals.targetWater.toStringAsFixed(
        1,
      );
    });
  }

  Future<void> _saveProfileAndGoals() async {
    if (!_formKey.currentState!.validate()) return;
    _formKey.currentState!.save();
    setState(() => _isLoading = true);

    try {
      final updatedHistory = List<GoalHistoryEntry>.from(
        _editableProfile.goalHistory,
      );
      final currentInProgressGoal = updatedHistory.firstWhereOrNull(
        (g) => g.status == GoalStatus.inProgress,
      );

      final newGoalType = _editableGoals.weightGoalType;
      final newTargetWeight =
          parseLocalizedDouble(_targetWeightController.text) ??
          _editableGoals.targetWeight;

      bool goalHasChanged =
          currentInProgressGoal == null ||
          currentInProgressGoal.goalType != newGoalType ||
          currentInProgressGoal.targetWeight != newTargetWeight;

      if (goalHasChanged) {
        if (currentInProgressGoal != null) {
          final index = updatedHistory.indexWhere(
            (g) => g.id == currentInProgressGoal.id,
          );
          updatedHistory[index] = GoalHistoryEntry(
            id: currentInProgressGoal.id,
            goalType: currentInProgressGoal.goalType,
            startWeight: currentInProgressGoal.startWeight,
            targetWeight: currentInProgressGoal.targetWeight,
            startDate: currentInProgressGoal.startDate,
            endDate: DateTime.now(),
            status:
                GoalStatus
                    .failed, // L'ancien objectif est marqué comme échoué car modifié
          );
        }

        final newGoal = GoalHistoryEntry(
          goalType: newGoalType,
          startWeight: _editableProfile.weight,
          targetWeight: newTargetWeight,
          startDate: DateTime.now(),
          status: GoalStatus.inProgress,
        );
        updatedHistory.add(newGoal);
      }

      final weightVal =
          parseLocalizedDouble(_weightController.text) ??
          _editableProfile.weight;
      final heightVal =
          parseLocalizedDouble(_heightController.text) ??
          _editableProfile.height;
      final ageVal = int.tryParse(_ageController.text) ?? _editableProfile.age;
      final bodyFatVal = parseLocalizedDouble(_bodyFatController.text);

      final newUsername = _usernameController.text.trim();
      final oldUsername = (widget.initialProfile.username ?? '').trim();
      if (newUsername.isNotEmpty &&
          newUsername.toLowerCase() != oldUsername.toLowerCase()) {
        if (!RegExp(r'^[a-zA-Z0-9._-]{3,20}$').hasMatch(newUsername)) {
          throw Exception(
            'Pseudo invalide (3 à 20 caractères : lettres, chiffres, ., _, -).',
          );
        }
        final claimRes = await FirebaseFunctions.instance
            .httpsCallable('claimUsername')
            .call({'username': newUsername});
        if (claimRes.data is Map && claimRes.data['success'] != true) {
          throw Exception(
            claimRes.data['message'] ?? 'Ce pseudo est déjà utilisé.',
          );
        }
      }

      _editableProfile = _editableProfile.copyWith(
        username: newUsername.isNotEmpty ? newUsername : _editableProfile.username,
        weight: weightVal,
        height: heightVal,
        age: ageVal,
        bodyFatPercentage: bodyFatVal ?? _editableProfile.bodyFatPercentage,
        goalHistory: updatedHistory,
      );

      await widget.firestoreService.updateUserProfile(_editableProfile);
      await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.userId)
          .set({
            if (newUsername.isNotEmpty) 'username': newUsername,
            if (newUsername.isNotEmpty)
              'usernameLower': newUsername.toLowerCase(),
            'displayName': _editableProfile.publicDisplayName,
            if (_editableProfile.firstName != null)
              'firstName': _editableProfile.firstName,
          }, SetOptions(merge: true));
      _editableGoals = _editableGoals.copyWith(targetWeight: newTargetWeight);
      await widget.firestoreService.updateDailyGoals(_editableGoals);

      widget.onProfileUpdated();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)!.commonSaveError(e.toString()),
            ),
            backgroundColor: Colors.red,
          ),
        );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Logique de validation pour les objectifs de poids
    final double minNormalWeight = _editableProfile.minNormalWeight;
    final double maxNormalWeight = _editableProfile.maxNormalWeight;

    // NOUVEAU: On construit dynamiquement la liste des objectifs possibles
    List<DropdownMenuItem<String>> goalTypeItems = [
      DropdownMenuItem(
        value: 'gain',
        child: Text(AppLocalizations.of(context)!.goalGain),
      ),
      DropdownMenuItem(
        value: 'maintain',
        child: Text(AppLocalizations.of(context)!.goalMaintain),
      ),
    ];
    // On ajoute l'option "perdre du poids" uniquement si l'utilisateur n'est pas en sous-poids
    if (!_editableProfile.isUnderweight) {
      goalTypeItems.add(
        DropdownMenuItem(
          value: 'lose',
          child: Text(AppLocalizations.of(context)!.goalLose),
        ),
      );
    }

    final l10n = AppLocalizations.of(context)!;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final double bmiVal =
        _editableProfile.height > 0
            ? _editableProfile.weight / pow(_editableProfile.height / 100, 2)
            : 0.0;
    final double bmrVal =
        (_editableProfile.gender == 'male')
            ? (10 * _editableProfile.weight) +
                (6.25 * _editableProfile.height) -
                (5 * _editableProfile.age) +
                5
            : (10 * _editableProfile.weight) +
                (6.25 * _editableProfile.height) -
                (5 * _editableProfile.age) -
                161;
    final double actMult = switch (_editableProfile.activityLevel) {
      'sedentary' => 1.2,
      'light' => 1.375,
      'moderate' => 1.55,
      'active' => 1.725,
      'very_active' => 1.9,
      _ => 1.55,
    };
    final double tdeeVal = bmrVal * actMult;
    final String fullName = [
      _firstNameController.text.trim(),
      _lastNameController.text.trim(),
    ].where((s) => s.isNotEmpty).join(' ');
    final String initials =
        fullName.isNotEmpty ? fullName[0].toUpperCase() : 'N';

    return Scaffold(
      appBar: AppBar(title: Text(l10n.profileMyProfileAndGoals)),
      body:
          _isLoading
              ? const Center(child: CircularProgressIndicator())
              : Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.all(16.0),
                  children: [
                    // ── CARTE HERO PROFIL (IMC / BMR / TDEE) ──
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Theme.of(context).primaryColor,
                            Theme.of(context).colorScheme.secondary,
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Theme.of(
                              context,
                            ).primaryColor.withValues(alpha: 0.25),
                            blurRadius: 12,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              GestureDetector(
                                onTap:
                                    _isUploadingPhoto
                                        ? null
                                        : _pickAndUploadProfilePhoto,
                                child: Stack(
                                  children: [
                                    CircleAvatar(
                                      radius: 30,
                                      backgroundColor: Colors.white24,
                                      backgroundImage:
                                          (_editableProfile.photoUrl != null &&
                                                  _editableProfile
                                                      .photoUrl!
                                                      .isNotEmpty)
                                              ? NetworkImage(
                                                _editableProfile.photoUrl!,
                                              )
                                              : null,
                                      child:
                                          _isUploadingPhoto
                                              ? const SizedBox(
                                                width: 22,
                                                height: 22,
                                                child:
                                                    CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                      color: Colors.white,
                                                    ),
                                              )
                                              : ((_editableProfile.photoUrl ==
                                                          null ||
                                                      _editableProfile
                                                          .photoUrl!
                                                          .isEmpty)
                                                  ? Text(
                                                    initials,
                                                    style: const TextStyle(
                                                      fontSize: 24,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      color: Colors.white,
                                                    ),
                                                  )
                                                  : null),
                                    ),
                                    Positioned(
                                      bottom: 0,
                                      right: 0,
                                      child: Container(
                                        padding: const EdgeInsets.all(4),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          shape: BoxShape.circle,
                                          boxShadow: [
                                            BoxShadow(
                                              color: Colors.black.withValues(
                                                alpha: 0.25,
                                              ),
                                              blurRadius: 4,
                                            ),
                                          ],
                                        ),
                                        child: Icon(
                                          Icons.camera_alt_rounded,
                                          size: 13,
                                          color: Theme.of(context).primaryColor,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            fullName.isNotEmpty
                                                ? fullName
                                                : l10n.appTitle,
                                            style: const TextStyle(
                                              fontSize: 19,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.white,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        if (widget.isPremiumUser) ...[
                                          const SizedBox(width: 8),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Colors.amber,
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                            child: const Text(
                                              'VIP',
                                              style: TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w900,
                                                color: Colors.black87,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    if ((_editableProfile.username ?? '')
                                        .trim()
                                        .isNotEmpty) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        '@${_editableProfile.username!.trim()}',
                                        style: const TextStyle(
                                          color: Colors.amberAccent,
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 2),
                                    Text(
                                      '${_editableProfile.weight.toStringAsFixed(1)} kg • ${_editableProfile.height.toStringAsFixed(0)} cm • ${_editableProfile.age}',
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Expanded(
                                child: _buildHeroMetricTile(
                                  l10n.profileHeroBmiLabel,
                                  bmiVal > 0 ? bmiVal.toStringAsFixed(1) : '--',
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _buildHeroMetricTile(
                                  l10n.profileHeroBmrLabel,
                                  '${bmrVal.round()} kcal',
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _buildHeroMetricTile(
                                  l10n.profileHeroTdeeLabel,
                                  '${tdeeVal.round()} kcal',
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // ── CARTE ZOOM RAPIDE SUR LES OBJECTIFS & MACROS ──
                    Card(
                      elevation: 2,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(
                          color: Theme.of(
                            context,
                          ).primaryColor.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.track_changes_rounded,
                                  color: Theme.of(context).primaryColor,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    l10n.profileQuickGoalsTitle,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                    ),
                                  ),
                                ),
                                FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                  ),
                                  onPressed: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder:
                                            (routeCtx) => GoalsTab(
                                              currentGoals: _editableGoals,
                                              userProfile: _editableProfile,
                                              allWeightEntries:
                                                  widget.allWeightEntries,
                                              isPremiumUser:
                                                  widget.isPremiumUser,
                                              usageTrackerService:
                                                  widget.usageTrackerService,
                                              updateGoals: (newGoals) async {
                                                await widget.firestoreService
                                                    .updateDailyGoals(newGoals);
                                                if (mounted) {
                                                  setState(() {
                                                    _editableGoals =
                                                        newGoals.copyWith();
                                                    _targetWeightController
                                                        .text = newGoals
                                                        .targetWeight
                                                        .toStringAsFixed(1);
                                                    _targetCaloriesController
                                                        .text = newGoals
                                                            .targetCalories
                                                            .toString();
                                                    _targetProteinsController
                                                        .text = newGoals
                                                        .targetProteins
                                                        .toStringAsFixed(0);
                                                    _targetCarbsController
                                                        .text = newGoals
                                                        .targetCarbs
                                                        .toStringAsFixed(0);
                                                    _targetFatsController
                                                        .text = newGoals
                                                        .targetFats
                                                        .toStringAsFixed(0);
                                                    _targetWaterController
                                                        .text = newGoals
                                                        .targetWater
                                                        .toStringAsFixed(1);
                                                  });
                                                }
                                                widget.onProfileUpdated();
                                                if (routeCtx.mounted) {
                                                  Navigator.pop(routeCtx);
                                                }
                                              },
                                            ),
                                      ),
                                    );
                                  },
                                  icon: const Icon(
                                    Icons.zoom_in_rounded,
                                    size: 18,
                                  ),
                                  label: Text(l10n.profileOpenGoalsCta),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              l10n.profileQuickGoalsSubtitle(
                                _editableGoals.targetCalories,
                                _editableGoals.targetProteins.round(),
                                _editableGoals.targetCarbs.round(),
                                _editableGoals.targetFats.round(),
                                _editableGoals.targetWeight.toStringAsFixed(1),
                              ),
                              style: TextStyle(
                                fontSize: 13,
                                color:
                                    isDark
                                        ? Colors.grey.shade300
                                        : Colors.grey.shade700,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton.icon(
                                onPressed: () {
                                  _updateGoalsFromProfile();
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(l10n.goalsAutoRecalcDone),
                                      backgroundColor: Colors.teal,
                                    ),
                                  );
                                },
                                icon: const Icon(
                                  Icons.calculate_outlined,
                                  size: 16,
                                ),
                                label: Text(l10n.goalsAutoRecalcButton),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    _buildProfileInputCard(
                      title: l10n.profileMyProfileAndGoals,
                      children: [
                        _GoalTextField(
                          label: 'Pseudo (unique)',
                          controller: _usernameController,
                          onSaved:
                              (v) =>
                                  _editableProfile = _editableProfile.copyWith(
                                    username: v?.trim(),
                                  ),
                        ),
                        _GoalTextField(
                          label: l10n.onboardingFirstName,
                          controller: _firstNameController,
                          onSaved:
                              (v) =>
                                  _editableProfile = _editableProfile.copyWith(
                                    firstName: v,
                                  ),
                        ),
                        _GoalTextField(
                          label: l10n.onboardingLastName,
                          controller: _lastNameController,
                          onSaved:
                              (v) =>
                                  _editableProfile = _editableProfile.copyWith(
                                    lastName: v,
                                  ),
                        ),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<String>(
                          isExpanded: true,
                          value:
                              (_editableProfile.gender == 'male' ||
                                      _editableProfile.gender == 'female')
                                  ? _editableProfile.gender
                                  : 'male',
                          decoration: InputDecoration(
                            labelText: l10n.profileGenderLabel,
                          ),
                          items: [
                            DropdownMenuItem(
                              value: 'male',
                              child: Text(l10n.genderMale),
                            ),
                            DropdownMenuItem(
                              value: 'female',
                              child: Text(l10n.genderFemale),
                            ),
                          ],
                          onChanged: (v) {
                            if (v != null) {
                              setState(() {
                                _editableProfile = _editableProfile.copyWith(
                                  gender: v,
                                );
                              });
                            }
                          },
                        ),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<String>(
                          isExpanded: true,
                          value:
                              const [
                                    'sedentary',
                                    'light',
                                    'moderate',
                                    'active',
                                    'very_active',
                                  ].contains(_editableProfile.activityLevel)
                                  ? _editableProfile.activityLevel
                                  : 'moderate',
                          decoration: InputDecoration(
                            labelText: l10n.profileActivityLevelLabel,
                          ),
                          items: [
                            DropdownMenuItem(
                              value: 'sedentary',
                              child: Text(l10n.activitySedentary),
                            ),
                            DropdownMenuItem(
                              value: 'light',
                              child: Text(l10n.activityLight),
                            ),
                            DropdownMenuItem(
                              value: 'moderate',
                              child: Text(l10n.activityModerate),
                            ),
                            DropdownMenuItem(
                              value: 'active',
                              child: Text(l10n.activityActive),
                            ),
                            DropdownMenuItem(
                              value: 'very_active',
                              child: Text(l10n.activityVeryActive),
                            ),
                          ],
                          onChanged: (v) {
                            if (v != null) {
                              setState(() {
                                _editableProfile = _editableProfile.copyWith(
                                  activityLevel: v,
                                );
                              });
                            }
                          },
                        ),
                        const SizedBox(height: 8),
                        _GoalTextField(
                          label: l10n.age,
                          controller: _ageController,
                          keyboardType: TextInputType.number,
                          onChanged: (_) => setState(() {}),
                        ),
                        _GoalTextField(
                          label: l10n.profileWeightKg,
                          controller: _weightController,
                          keyboardType: TextInputType.number,
                          onChanged: (_) => setState(() {}),
                        ),
                        _GoalTextField(
                          label: 'Body fat (%)',
                          controller: _bodyFatController,
                          keyboardType: TextInputType.number,
                          onChanged: (v) {
                            final parsed = parseLocalizedDouble(v);
                            if (parsed != null) {
                              setState(() {
                                _editableProfile = _editableProfile.copyWith(
                                  bodyFatPercentage: parsed,
                                );
                              });
                            }
                          },
                        ),
                        if (_editableProfile.leanBodyMass != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 8.0),
                            child: Text(
                              l10n.mainEstimatedLeanMass(
                                _editableProfile.leanBodyMass!.toStringAsFixed(
                                  1,
                                ),
                              ),
                              style: const TextStyle(
                                color: Colors.teal,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        _GoalTextField(
                          label: l10n.profileHeightCmLabel,
                          controller: _heightController,
                          keyboardType: TextInputType.number,
                          onChanged: (_) => setState(() {}),
                        ),
                        const SizedBox(height: 12),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8.0),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.public,
                                color: Colors.grey,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  AppLocalizations.of(
                                    context,
                                  )!.mainCountryAtSignup(
                                    '${Countries.nameOf(_editableProfile.countryCode)} ${_editableProfile.countryCode.flagEmoji}',
                                  ),
                                  style: const TextStyle(
                                    color: Colors.grey,
                                    fontSize: 14,
                                    fontStyle: FontStyle.italic,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    // NOUVELLE CARTE POUR LES HABITUDES DE VIE
                    _buildProfileInputCard(
                      title: 'Habitudes Alimentaires',
                      children: [
                        DropdownButtonFormField<int>(
                          isExpanded: true,
                          initialValue: _editableProfile.mealsPerDay,
                          decoration: InputDecoration(
                            labelText:
                                AppLocalizations.of(
                                  context,
                                )!.profileMealsPerDayLabel,
                          ),
                          items:
                              [1, 2, 3, 4, 5, 6]
                                  .map(
                                    (n) => DropdownMenuItem(
                                      value: n,
                                      child: Text(
                                        AppLocalizations.of(
                                          context,
                                        )!.profileMealsCount('$n'),
                                      ),
                                    ),
                                  )
                                  .toList(),
                          onChanged: (v) {
                            setState(
                              () =>
                                  _editableProfile = _editableProfile.copyWith(
                                    mealsPerDay: v,
                                  ),
                            );
                            _updateGoalsFromProfile();
                          },
                        ),
                        DropdownButtonFormField<String>(
                          isExpanded: true,
                          initialValue: _editableProfile.dietQuality,
                          decoration: InputDecoration(
                            labelText:
                                AppLocalizations.of(
                                  context,
                                )!.onboardingDietQualityQuestion,
                          ),
                          items: [
                            DropdownMenuItem(
                              value: 'saine',
                              child: Text(
                                AppLocalizations.of(context)!.dietHealthy,
                              ),
                            ),
                            DropdownMenuItem(
                              value: 'moyenne',
                              child: Text(
                                AppLocalizations.of(context)!.dietMedium,
                              ),
                            ),
                            DropdownMenuItem(
                              value: 'peu_saine',
                              child: Text(
                                AppLocalizations.of(
                                  context,
                                )!.mainDietPoorDetail,
                              ),
                            ),
                          ],
                          onChanged: (v) {
                            setState(
                              () =>
                                  _editableProfile = _editableProfile.copyWith(
                                    dietQuality: v,
                                  ),
                            );
                            _updateGoalsFromProfile();
                          },
                        ),
                        SwitchListTile(
                          title: Text(
                            AppLocalizations.of(context)!.profileTrainAtGym,
                          ),
                          value: _editableProfile.gymMode,
                          onChanged:
                              (v) => setState(
                                () =>
                                    _editableProfile = _editableProfile
                                        .copyWith(gymMode: v),
                              ),
                        ),
                        if (!_editableProfile.gymMode)
                          _buildMultiSelectChip(
                            label:
                                AppLocalizations.of(
                                  context,
                                )!.profileMyHomeEquipment,
                            options: [
                              AppLocalizations.of(
                                context,
                              )!.onboardingEquipDumbbells,
                              AppLocalizations.of(
                                context,
                              )!.onboardingEquipResistanceBand,
                              'Barre de traction',
                              'Kettlebell',
                              'Tapis de sol',
                              'Banc',
                            ],
                            selected: _editableProfile.availableEquipment,
                            onSelectionChanged:
                                (selected) => setState(
                                  () =>
                                      _editableProfile = _editableProfile
                                          .copyWith(
                                            availableEquipment: selected,
                                          ),
                                ),
                          ),
                        SwitchListTile(
                          title: Text(
                            AppLocalizations.of(
                              context,
                            )!.mainEatTooSweetQuestion,
                          ),
                          value: _editableProfile.tendsToEatSugary,
                          onChanged:
                              (v) => setState(
                                () =>
                                    _editableProfile = _editableProfile
                                        .copyWith(tendsToEatSugary: v),
                              ),
                        ),
                        SwitchListTile(
                          title: Text(
                            AppLocalizations.of(
                              context,
                            )!.mainEatTooSaltyQuestion,
                          ),
                          value: _editableProfile.tendsToEatSalty,
                          onChanged:
                              (v) => setState(
                                () =>
                                    _editableProfile = _editableProfile
                                        .copyWith(tendsToEatSalty: v),
                              ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 32),
                    Text(
                      AppLocalizations.of(context)!.mainYourHealthGoals,
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 16),
                    _buildGoalCard(
                      context: context,
                      title: AppLocalizations.of(context)!.profileMainGoal,
                      icon: Icons.flag,
                      content: Column(
                        children: [
                          DropdownButtonFormField<String>(
                            isExpanded: true,
                            value:
                                goalTypeItems.any(
                                      (item) =>
                                          item.value ==
                                          _editableGoals.weightGoalType,
                                    )
                                    ? _editableGoals.weightGoalType
                                    : 'maintain',
                            decoration: InputDecoration(
                              labelText:
                                  AppLocalizations.of(
                                    context,
                                  )!.profileGoalTypeLabel,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              filled: true,
                              fillColor:
                                  Theme.of(context).brightness ==
                                          Brightness.dark
                                      ? Colors.grey.shade800
                                      : Colors.grey.shade100,
                            ),
                            // CORRECTION: Utilisation de la liste dynamique
                            items: goalTypeItems,
                            onChanged: (value) {
                              // Si la valeur est nulle (ce qui peut arriver si l'option est retirée), on ne fait rien
                              if (value == null) return;
                              setState(
                                () => _editableGoals.weightGoalType = value,
                              );
                              _updateGoalsFromProfile();
                            },
                          ),
                          const SizedBox(height: 12),
                          _GoalTextField(
                            label:
                                AppLocalizations.of(
                                  context,
                                )!.profileTargetWeightKg,
                            controller: _targetWeightController,
                            keyboardType: TextInputType.number,
                            // CORRECTION: Ajout d'un validateur intelligent
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Champ requis.';
                              }
                              final targetWeight = parseLocalizedDouble(value);
                              if (targetWeight == null) {
                                return 'Valeur invalide.';
                              }

                              // Suggestion si la cible est trop ambitieuse ou potentiellement dangereuse
                              if (_editableGoals.weightGoalType == 'lose' &&
                                  targetWeight < minNormalWeight) {
                                return 'Attention, cet objectif vous mettrait en sous-poids. Visez plutôt ${minNormalWeight.toStringAsFixed(1)} kg.';
                              }
                              if (_editableGoals.weightGoalType == 'gain' &&
                                  targetWeight > maxNormalWeight * 1.2) {
                                // 20% au dessus du poids max normal
                                return 'Cet objectif est très ambitieux. Progressez par paliers.';
                              }
                              return null;
                            },
                            onSaved: (v) {},
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 32),
                    // NOUVEAU: AFFICHAGE DE L'HISTORIQUE
                    Text(
                      AppLocalizations.of(context)!.evolutionGoalHistory,
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 16),
                    _editableProfile.goalHistory.isEmpty
                        ? Card(
                          child: ListTile(
                            title: Text(
                              AppLocalizations.of(
                                context,
                              )!.mainNoGoalDefinedYet,
                            ),
                          ),
                        )
                        : Column(
                          children:
                              _editableProfile.goalHistory.reversed.map((goal) {
                                IconData statusIcon;
                                Color statusColor;
                                String statusText;
                                switch (goal.status) {
                                  case GoalStatus.achieved:
                                    statusIcon = Icons.check_circle;
                                    statusColor = Colors.green;
                                    statusText = 'Atteint';
                                    break;
                                  case GoalStatus.failed:
                                    statusIcon = Icons.cancel;
                                    statusColor = Colors.red;
                                    statusText =
                                        AppLocalizations.of(
                                          context,
                                        )!.fastingGoalNotReached;
                                    break;
                                  case GoalStatus.inProgress:
                                    statusIcon = Icons.run_circle;
                                    statusColor = Colors.blue;
                                    statusText = 'En cours';
                                    break;
                                }
                                final duration =
                                    goal.endDate
                                        ?.difference(goal.startDate)
                                        .inDays;

                                return Card(
                                  margin: const EdgeInsets.symmetric(
                                    vertical: 6,
                                  ),
                                  child: ListTile(
                                    leading: Icon(
                                      statusIcon,
                                      color: statusColor,
                                    ),
                                    title: Text(
                                      '${goal.goalType.capitalize()} de ${goal.startWeight}kg à ${goal.targetWeight}kg',
                                    ),
                                    subtitle: Text(
                                      'Du ${DateFormat('dd/MM/yy').format(goal.startDate)} au ${goal.endDate != null ? DateFormat('dd/MM/yy').format(goal.endDate!) : '...'}',
                                    ),
                                    trailing: Text(
                                      '$statusText ${duration != null ? "en $duration j" : ""}',
                                      style: TextStyle(
                                        color: statusColor,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                        ),
                    const SizedBox(height: 24),
                    Center(
                      child: ElevatedButton.icon(
                        onPressed: _saveProfileAndGoals,
                        icon: const Icon(Icons.save),
                        label: Text(
                          AppLocalizations.of(context)!.commonSaveChanges,
                        ),
                      ),
                    ),
                    const SizedBox(height: 32),
                    // ================== APPLICATION & SUPPORT ==================
                    Card(
                      elevation: 2.0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.tune_rounded,
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    AppLocalizations.of(
                                      context,
                                    )!.settingsAppAndSupportTitle,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ],
                            ),
                            const Divider(height: 20),
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: CircleAvatar(
                                backgroundColor: AppTheme.primaryLight
                                    .withValues(alpha: 0.14),
                                child: const Icon(
                                  Icons.explore_outlined,
                                  color: AppTheme.primaryLight,
                                ),
                              ),
                              title: Text(
                                AppLocalizations.of(
                                  context,
                                )!.settingsWalkthroughTitle,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: Text(
                                AppLocalizations.of(
                                  context,
                                )!.settingsWalkthroughSubtitle,
                              ),
                              trailing: const Icon(Icons.chevron_right_rounded),
                              onTap: () {
                                if (widget.onReplayWalkthrough != null) {
                                  Navigator.of(context).pop();
                                  widget.onReplayWalkthrough!();
                                } else {
                                  showAppWalkthrough(context);
                                }
                              },
                            ),
                            const Divider(height: 1),
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: CircleAvatar(
                                backgroundColor: Colors.amber.withValues(
                                  alpha: 0.16,
                                ),
                                child: Icon(
                                  Icons.star_rounded,
                                  color: Colors.amber.shade700,
                                ),
                              ),
                              title: Text(
                                AppLocalizations.of(
                                  context,
                                )!.settingsRateAppTitle,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: Text(
                                AppLocalizations.of(
                                  context,
                                )!.settingsRateAppSubtitle,
                              ),
                              trailing: const Icon(Icons.open_in_new_rounded),
                              onTap: () async {
                                await AppRatingService.openPlayStoreListing();
                              },
                            ),
                            const Divider(height: 1),
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: CircleAvatar(
                                backgroundColor: AppTheme.ecoColor.withValues(
                                  alpha: 0.15,
                                ),
                                child: const Icon(
                                  Icons.share_rounded,
                                  color: AppTheme.ecoColor,
                                ),
                              ),
                              title: Text(
                                AppLocalizations.of(
                                  context,
                                )!.settingsShareAppTitle,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: Text(
                                AppLocalizations.of(
                                  context,
                                )!.settingsShareAppSubtitle,
                              ),
                              trailing: const Icon(Icons.chevron_right_rounded),
                              onTap: () async {
                                await AppShareService.shareApp(context);
                              },
                            ),
                            const Divider(height: 1),
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: CircleAvatar(
                                backgroundColor: AppTheme.secondaryLight
                                    .withValues(alpha: 0.14),
                                child: const Icon(
                                  Icons.feedback_outlined,
                                  color: AppTheme.secondaryLight,
                                ),
                              ),
                              title: Text(
                                AppLocalizations.of(
                                  context,
                                )!.settingsFeedbackTitle,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: Text(
                                AppLocalizations.of(
                                  context,
                                )!.settingsFeedbackSubtitle,
                              ),
                              trailing: const Icon(Icons.chevron_right_rounded),
                              onTap: () async {
                                await AppShareService.showFeedbackDialog(
                                  context,
                                  userId: widget.userId,
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    // ================== AVERTISSEMENT MÉDICAL & MENTIONS LÉGALES ==================
                    Card(
                      elevation: 2.0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.info_outline,
                                  color: Colors.amber.shade800,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    AppLocalizations.of(
                                      context,
                                    )!.profileMedicalWarning,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              l10n.medicalDisclaimerBody,
                              style: TextStyle(
                                fontSize: 12,
                                color:
                                    isDark
                                        ? Colors.grey.shade300
                                        : Colors.grey.shade700,
                              ),
                            ),
                            const Divider(height: 24),
                            Text(
                              AppLocalizations.of(context)!.profileLegalAndGdpr,
                              style: Theme.of(context).textTheme.titleSmall
                                  ?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              children: [
                                TextButton.icon(
                                  onPressed:
                                      () => _launchLegalUrl(
                                        'https://parrel.vercel.app/nutrizen/terms',
                                      ),
                                  icon: const Icon(
                                    Icons.description_outlined,
                                    size: 16,
                                  ),
                                  label: const Text(
                                    'CGU & CLUF (EULA)',
                                    style: TextStyle(fontSize: 12),
                                  ),
                                ),
                                TextButton.icon(
                                  onPressed:
                                      () => _launchLegalUrl(
                                        'https://parrel.vercel.app/nutrizen/privacy',
                                      ),
                                  icon: const Icon(
                                    Icons.privacy_tip_outlined,
                                    size: 16,
                                  ),
                                  label: Text(
                                    AppLocalizations.of(
                                      context,
                                    )!.profilePrivacyGdpr,
                                    style: TextStyle(fontSize: 12),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    // ================== SUPPRESSION DE COMPTE (OBLIGATION APPLE & GOOGLE) ==================
                    Card(
                      elevation: 2.0,
                      color:
                          isDark
                              ? Colors.red.shade900.withValues(alpha: 0.25)
                              : Colors.red.shade50,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(
                          color:
                              isDark
                                  ? Colors.red.shade700.withValues(alpha: 0.5)
                                  : Colors.red.shade200,
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.delete_forever,
                                  color: Colors.red.shade600,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    l10n.mainDeleteAccountPermanentTitle,
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                      color:
                                          isDark
                                              ? Colors.red.shade200
                                              : Colors.red.shade900,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              AppLocalizations.of(
                                context,
                              )!.mainDeleteAccountGdprNotice,
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.red.shade900,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Center(
                              child: OutlinedButton.icon(
                                onPressed: () => _confirmDeleteAccount(context),
                                icon: const Icon(
                                  Icons.delete_outline,
                                  color: Colors.red,
                                ),
                                label: Text(
                                  AppLocalizations.of(
                                    context,
                                  )!.profileDeleteAccountBtn,
                                  style: TextStyle(
                                    color: Colors.red,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                style: OutlinedButton.styleFrom(
                                  side: const BorderSide(color: Colors.red),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
    );
  }

  Future<void> _launchLegalUrl(String url) async {
    final uri = Uri.parse(url);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      debugPrint("Impossible d'ouvrir l'URL: $url");
    }
  }

  void _showReauthDialog(BuildContext parentContext) {
    final passwordController = TextEditingController();
    String reauthError = '';
    bool isReauthing = false;
    final currentUser = FirebaseAuth.instance.currentUser;
    final providerIds =
        currentUser?.providerData.map((p) => p.providerId).toList() ?? [];
    final bool isPasswordProvider = providerIds.contains('password');
    final bool isGoogleProvider = providerIds.contains('google.com');
    final bool isAppleProvider = providerIds.contains('apple.com');

    showDialog(
      context: parentContext,
      barrierDismissible: false,
      builder:
          (ctx) => StatefulBuilder(
            builder:
                (dialogCtx, setModalState) => AlertDialog(
                  title: Row(
                    children: [
                      const Icon(Icons.lock_outline, color: Colors.amber),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          AppLocalizations.of(
                            context,
                          )!.profileConfirmPasswordTitle,
                        ),
                      ),
                    ],
                  ),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppLocalizations.of(
                          context,
                        )!.profileDeleteAccountReauth,
                        style: const TextStyle(fontSize: 13),
                      ),
                      if (isPasswordProvider) ...[
                        const SizedBox(height: 16),
                        TextField(
                          controller: passwordController,
                          obscureText: true,
                          decoration: InputDecoration(
                            labelText: AppLocalizations.of(context)!.password,
                            border: const OutlineInputBorder(),
                            prefixIcon: const Icon(Icons.key),
                          ),
                        ),
                      ],
                      if (reauthError.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          reauthError,
                          style: const TextStyle(
                            color: Colors.red,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ],
                  ),
                  actions: [
                    TextButton(
                      onPressed: isReauthing ? null : () => Navigator.pop(ctx),
                      child: Text(AppLocalizations.of(context)!.cancel),
                    ),
                    ElevatedButton(
                      onPressed:
                          isReauthing
                              ? null
                              : () async {
                                if (isPasswordProvider &&
                                    passwordController.text.trim().isEmpty) {
                                  setModalState(
                                    () =>
                                        reauthError =
                                            AppLocalizations.of(
                                              context,
                                            )!.profilePasswordRequired,
                                  );
                                  return;
                                }
                                setModalState(() {
                                  isReauthing = true;
                                  reauthError = '';
                                });

                                bool reauthSucceeded = false;
                                try {
                                  final user =
                                      FirebaseAuth.instance.currentUser;
                                  if (user != null) {
                                    if (isPasswordProvider &&
                                        user.email != null) {
                                      final cred = EmailAuthProvider.credential(
                                        email: user.email!,
                                        password:
                                            passwordController.text.trim(),
                                      );
                                      await user.reauthenticateWithCredential(
                                        cred,
                                      );
                                    } else if (isGoogleProvider) {
                                      if (kIsWeb) {
                                        await user.reauthenticateWithPopup(
                                          GoogleAuthProvider(),
                                        );
                                      } else {
                                        if (!AuthService._googleInitialized) {
                                          await GoogleSignIn.instance.initialize(
                                            serverClientId:
                                                AuthService
                                                        .googleServerClientId
                                                        .isEmpty
                                                    ? null
                                                    : AuthService
                                                        .googleServerClientId,
                                          );
                                          AuthService._googleInitialized = true;
                                        }
                                        final account =
                                            await GoogleSignIn.instance
                                                .authenticate();
                                        final idToken =
                                            account.authentication.idToken;
                                        final cred =
                                            GoogleAuthProvider.credential(
                                              idToken: idToken,
                                            );
                                        await user.reauthenticateWithCredential(
                                          cred,
                                        );
                                      }
                                    } else if (isAppleProvider) {
                                      final appleProvider = AppleAuthProvider()
                                        ..addScope('email')
                                        ..addScope('name');
                                      await user.reauthenticateWithProvider(
                                        appleProvider,
                                      );
                                    }
                                    await user.reload();
                                    reauthSucceeded = true;
                                  }
                                } on FirebaseAuthException catch (e) {
                                  if (dialogCtx.mounted) {
                                    setModalState(() {
                                      isReauthing = false;
                                      reauthError =
                                          e.code == 'wrong-password' ||
                                                  e.code == 'invalid-credential'
                                              ? AppLocalizations.of(
                                                context,
                                              )!.profilePasswordIncorrect
                                              : (e.message ??
                                                  AppLocalizations.of(
                                                    context,
                                                  )!.commonAuthError);
                                    });
                                  }
                                  return;
                                } catch (e) {
                                  if (dialogCtx.mounted) {
                                    setModalState(() {
                                      isReauthing = false;
                                      reauthError = AppLocalizations.of(
                                        context,
                                      )!.commonErrorWithDetails(e.toString());
                                    });
                                  }
                                  return;
                                }

                                if (!reauthSucceeded) return;
                                if (ctx.mounted) {
                                  Navigator.pop(ctx);
                                }

                                // Poursuite de la suppression définitive hors du dialog
                                if (mounted) {
                                  setState(() => _isLoading = true);
                                }
                                try {
                                  await widget.firestoreService
                                      .deleteEntireUserAccount(
                                        skipFreshnessCheck: true,
                                      );
                                  if (parentContext.mounted) {
                                    Navigator.of(
                                      parentContext,
                                    ).pushAndRemoveUntil(
                                      MaterialPageRoute(
                                        builder: (_) => const AuthWrapper(),
                                      ),
                                      (route) => false,
                                    );
                                  }
                                } catch (e) {
                                  if (mounted) {
                                    setState(() => _isLoading = false);
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          AppLocalizations.of(
                                            context,
                                          )!.commonErrorWithDetails(
                                            e.toString(),
                                          ),
                                        ),
                                        backgroundColor: Colors.red,
                                      ),
                                    );
                                  }
                                }
                              },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red,
                        foregroundColor: Colors.white,
                      ),
                      child:
                          isReauthing
                              ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                              : Text(
                                AppLocalizations.of(context)!.deleteAccount,
                              ),
                    ),
                  ],
                ),
          ),
    ).whenComplete(passwordController.dispose);
  }

  void _confirmDeleteAccount(BuildContext context) {
    showDialog(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: Row(
              children: [
                Icon(Icons.warning_amber_rounded, color: Colors.red),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    AppLocalizations.of(context)!.profileDeleteAccountTitle,
                  ),
                ),
              ],
            ),
            content: Text(
              AppLocalizations.of(context)!.profileDeleteAccountWarning,
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(AppLocalizations.of(context)!.cancel),
              ),
              ElevatedButton(
                onPressed: () async {
                  Navigator.pop(ctx);
                  setState(() => _isLoading = true);
                  try {
                    await widget.firestoreService.deleteEntireUserAccount();
                    if (context.mounted) {
                      Navigator.of(context).pushAndRemoveUntil(
                        MaterialPageRoute(builder: (_) => const AuthWrapper()),
                        (route) => false,
                      );
                    }
                  } catch (e) {
                    if (mounted) {
                      setState(() => _isLoading = false);
                      if (e is FirebaseAuthException &&
                              e.code == 'requires-recent-login' ||
                          e.toString().contains('requires-recent-login')) {
                        _showReauthDialog(context);
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              AppLocalizations.of(
                                context,
                              )!.commonDeleteError(e.toString()),
                            ),
                            backgroundColor: Colors.red,
                          ),
                        );
                      }
                    }
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                ),
                child: Text(
                  AppLocalizations.of(context)!.profileDeleteAccountConfirmBtn,
                ),
              ),
            ],
          ),
    );
  }

  // Fonctions d'aide à la construction de l'UI (pas de changement ici)
  Widget _buildProfileInputCard({
    required String title,
    required List<Widget> children,
  }) {
    return Card(
      elevation: 2.0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleLarge),
            const Divider(height: 24),
            Column(
              children:
                  children
                      .map(
                        (child) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8.0),
                          child: child,
                        ),
                      )
                      .toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMultiSelectChip({
    required String label,
    required List<String> options,
    required List<String> selected,
    required ValueChanged<List<String>> onSelectionChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8.0),
          child: Text(label, style: Theme.of(context).textTheme.titleMedium),
        ),
        Wrap(
          spacing: 8.0,
          children:
              options.map((option) {
                final isSelected = selected.contains(option);
                return FilterChip(
                  label: Text(option),
                  selected: isSelected,
                  onSelected: (bool value) {
                    List<String> newSelected = List.from(selected);
                    if (value) {
                      newSelected.add(option);
                    } else {
                      newSelected.remove(option);
                    }
                    onSelectionChanged(newSelected);
                  },
                  backgroundColor:
                      isSelected
                          ? Theme.of(context).primaryColor.withOpacity(0.2)
                          : Colors.grey.shade200,
                  selectedColor: Theme.of(
                    context,
                  ).primaryColor.withOpacity(0.8),
                  labelStyle: TextStyle(
                    color: isSelected ? Colors.white : Colors.black,
                  ),
                  checkmarkColor: Colors.white,
                );
              }).toList(),
        ),
      ],
    );
  }

  Widget _buildGoalCard({
    required BuildContext context,
    required String title,
    required IconData icon,
    required Widget content,
  }) {
    return Card(
      elevation: 2.0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: Theme.of(context).primaryColor, size: 28),
                const SizedBox(width: 12),
                Text(title, style: Theme.of(context).textTheme.titleLarge),
              ],
            ),
            const Divider(height: 24),
            content,
          ],
        ),
      ),
    );
  }

  Widget _buildHeroMetricTile(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 10.5),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class GoalsTab extends StatefulWidget {
  final DailyGoal currentGoals;
  final Function(DailyGoal) updateGoals;
  final List<WeightEntry> allWeightEntries;
  final bool isPremiumUser;
  final UsageTrackerService usageTrackerService;
  final UserProfile? userProfile;

  const GoalsTab({
    super.key,
    required this.currentGoals,
    required this.updateGoals,
    required this.allWeightEntries,
    required this.isPremiumUser,
    required this.usageTrackerService,
    this.userProfile,
  });

  @override
  State<GoalsTab> createState() => _GoalsTabState();
}

class _GoalsTabState extends State<GoalsTab> {
  final _formKey = GlobalKey<FormState>();
  late DailyGoal _editableGoals;
  double _currentWeight = 0.0;
  double _startWeight = 0.0;
  bool _isGoalAiLoading = false;

  final TextEditingController _currentWeightController =
      TextEditingController();
  final TextEditingController _targetWeightController = TextEditingController();
  final TextEditingController _targetCaloriesController =
      TextEditingController();
  final TextEditingController _targetProteinsController =
      TextEditingController();
  final TextEditingController _targetCarbsController = TextEditingController();
  final TextEditingController _targetFatsController = TextEditingController();
  final TextEditingController _targetWaterController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _editableGoals = widget.currentGoals.copyWith();
    _currentWeight =
        widget.allWeightEntries.isNotEmpty
            ? widget.allWeightEntries.last.weight
            : (widget.userProfile?.weight ?? _editableGoals.targetWeight);
    _startWeight =
        widget.allWeightEntries.isNotEmpty
            ? widget.allWeightEntries.first.weight
            : _currentWeight;
    _currentWeightController.text = _currentWeight.toStringAsFixed(1);
    _syncControllersFromGoals();
  }

  void _syncControllersFromGoals() {
    _targetWeightController.text = _editableGoals.targetWeight.toStringAsFixed(
      1,
    );
    _targetCaloriesController.text = _editableGoals.targetCalories.toString();
    _targetProteinsController.text = _editableGoals.targetProteins
        .toStringAsFixed(0);
    _targetCarbsController.text = _editableGoals.targetCarbs.toStringAsFixed(0);
    _targetFatsController.text = _editableGoals.targetFats.toStringAsFixed(0);
    _targetWaterController.text = _editableGoals.targetWater.toStringAsFixed(1);
  }

  void _applyMacroPreset(double pRatio, double cRatio, double fRatio) {
    final kcal = _editableGoals.targetCalories.clamp(1200, 6000);
    setState(() {
      _editableGoals.targetProteins = (kcal * pRatio) / 4.0;
      _editableGoals.targetCarbs = (kcal * cRatio) / 4.0;
      _editableGoals.targetFats = (kcal * fRatio) / 9.0;
      _syncControllersFromGoals();
    });
  }

  @override
  void dispose() {
    _currentWeightController.dispose();
    _targetWeightController.dispose();
    _targetCaloriesController.dispose();
    _targetProteinsController.dispose();
    _targetCarbsController.dispose();
    _targetFatsController.dispose();
    _targetWaterController.dispose();
    super.dispose();
  }

  Future<void> _deduceWeightGoalWithIA() async {
    final l10n = AppLocalizations.of(context)!;
    if (!widget.isPremiumUser) {
      final dailyCalls = await widget.usageTrackerService.getAiApiCallCount();
      if (dailyCalls >= widget.usageTrackerService.aiLimit) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(l10n.caloriesAiLimitFree),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }
    }

    if (!mounted) return;
    setState(() => _isGoalAiLoading = true);

    final p = widget.userProfile;
    final String profileContext =
        p != null
            ? '''
    - Âge : ${p.age} ans
    - Sexe biologique : ${p.gender}
    - Taille : ${p.height.toStringAsFixed(0)} cm
    - Poids actuel : ${_currentWeight.toStringAsFixed(1)} kg
    - Niveau d'activité : ${p.activityLevel}
    ${p.bodyFatPercentage != null ? '- Masse grasse : ${p.bodyFatPercentage!.toStringAsFixed(1)}%' : ''}
    '''
            : '- Poids actuel : ${_currentWeight.toStringAsFixed(1)} kg';

    final String prompt = '''
    Tu es un expert en nutrition et sciences du sport. L'utilisateur souhaite un objectif de poids et des macronutriments quotidiens réalistes et sains.
    Profil utilisateur :
    $profileContext
    Type d'objectif actuellement sélectionné : ${_editableGoals.weightGoalType}

    Détermine le meilleur objectif nutritionnel et les macros journalières adaptées (protéines, glucides, lipides).
    Réponds UNIQUEMENT en JSON strict (et rédige "message" en français naturel) :
    - "goal": "lose", "gain" ou "maintain"
    - "target_weight": (double) poids cible réaliste et sain en kg
    - "target_calories": (int) calories quotidiennes (minimum 1200)
    - "target_proteins": (double) grammes
    - "target_carbs": (double) grammes
    - "target_fats": (double) grammes
    - "message": (string) courte explication motivante en français
    ''';

    try {
      final result = await SL.aiService.fetchJSONResponse(
        prompt: prompt,
        temperature: 0.4,
      );

      if (result != null) {
        if (!mounted) return;
        setState(() {
          final String goal = (result['goal'] ?? 'maintain').toString();
          _editableGoals.weightGoalType =
              (['lose', 'gain', 'maintain'].contains(goal)) ? goal : 'maintain';
          _editableGoals.targetWeight = safeParseDouble(
            result['target_weight'],
            _currentWeight,
          );
          _editableGoals.targetCalories = safeParseInt(
            result['target_calories'],
            2000,
          ).clamp(1200, 6000);
          _editableGoals.targetProteins = safeParseDouble(
            result['target_proteins'],
            100.0,
          );
          _editableGoals.targetCarbs = safeParseDouble(
            result['target_carbs'],
            200.0,
          );
          _editableGoals.targetFats = safeParseDouble(
            result['target_fats'],
            70.0,
          );
          _syncControllersFromGoals();
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                "Objectifs pré-remplis par l'IA : ${result['message'] ?? ''} (Pensez à enregistrer)",
              ),
              backgroundColor: Colors.blue.shade700,
              duration: const Duration(seconds: 7),
            ),
          );
        }
      } else if (mounted) {
        final errMsg = (SL.aiService.lastErrorMessage ?? '').toUpperCase();
        final errText =
            errMsg.contains('VERSION_OBSOLETE')
                ? l10n.aiErrorUpdateRequired
                : (SL.aiService.lastErrorMessage?.isNotEmpty == true
                    ? SL.aiService.lastErrorMessage!
                    : l10n.aiErrorNetworkOrMaintenance);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(errText), backgroundColor: Colors.red),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AIService.formatErrorMessage(
                e,
                fallback: l10n.commonErrorWithDetails('$e'),
              ),
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isGoalAiLoading = false);
    }
  }

  Widget _buildGoalFocusHero(BuildContext context, AppLocalizations l10n) {
    final double diffKg = (_currentWeight - _editableGoals.targetWeight).abs();
    final bool isReached = diffKg <= 0.3;
    final double totalJourney =
        (_startWeight - _editableGoals.targetWeight).abs();
    final double progress =
        isReached
            ? 1.0
            : (totalJourney > 0.1
                ? (1.0 - (diffKg / totalJourney)).clamp(0.0, 1.0)
                : 0.0);

    // Estimation de date (rythme sain ~0.5 kg/semaine en perte, ~0.25 kg/semaine en prise)
    final double weeklyRate =
        _editableGoals.weightGoalType == 'gain' ? 0.25 : 0.5;
    final int estimatedDays =
        isReached ? 0 : ((diffKg / weeklyRate) * 7).round().clamp(1, 730);
    final DateTime estDate = DateTime.now().add(Duration(days: estimatedDays));
    final String locale =
        Localizations.maybeLocaleOf(context)?.toString() ?? 'en';
    final String estDateStr = DateFormat('d MMM yyyy', locale).format(estDate);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Theme.of(context).primaryColor,
            Theme.of(context).colorScheme.secondary,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).primaryColor.withValues(alpha: 0.25),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${_currentWeight.toStringAsFixed(1)} kg  →  ${_editableGoals.targetWeight.toStringAsFixed(1)} kg',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${(progress * 100).round()}%',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 10,
              backgroundColor: Colors.white24,
              valueColor: const AlwaysStoppedAnimation(Colors.amberAccent),
            ),
          ),
          const SizedBox(height: 10),
          if (isReached)
            Text(
              l10n.goalsWeightReachedBanner,
              style: const TextStyle(
                color: Colors.amberAccent,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            )
          else
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  l10n.goalsWeightRemaining(diffKg.toStringAsFixed(1)),
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                ),
                if (_editableGoals.weightGoalType != 'maintain')
                  Flexible(
                    child: Text(
                      l10n.goalsEstimatedDate(estDateStr),
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildMacroVisualBar(BuildContext context, AppLocalizations l10n) {
    final double pKcal = _editableGoals.targetProteins * 4;
    final double cKcal = _editableGoals.targetCarbs * 4;
    final double fKcal = _editableGoals.targetFats * 9;
    final double totalKcal = (pKcal + cKcal + fKcal).clamp(
      1.0,
      double.infinity,
    );
    final int pPct = ((pKcal / totalKcal) * 100).round();
    final int cPct = ((cKcal / totalKcal) * 100).round();
    final int fPct = (100 - pPct - cPct).clamp(0, 100);
    final int macroTotalRounded = (pKcal + cKcal + fKcal).round();
    final bool isConsistent =
        (macroTotalRounded - _editableGoals.targetCalories).abs() <= 120;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.goalsMacroBalanceTitle,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            height: 12,
            child: Row(
              children: [
                if (pPct > 0)
                  Expanded(flex: pPct, child: Container(color: Colors.teal)),
                if (cPct > 0)
                  Expanded(
                    flex: cPct,
                    child: Container(color: Colors.amber.shade600),
                  ),
                if (fPct > 0)
                  Expanded(
                    flex: fPct,
                    child: Container(color: Colors.purple.shade400),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'P $pPct%',
              style: const TextStyle(
                fontSize: 12,
                color: Colors.teal,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              'G/C $cPct%',
              style: TextStyle(
                fontSize: 12,
                color: Colors.amber.shade800,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              'L/F $fPct%',
              style: TextStyle(
                fontSize: 12,
                color: Colors.purple.shade500,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          l10n.goalsMacroCaloriesCheck(
            macroTotalRounded,
            _editableGoals.targetCalories,
          ),
          style: TextStyle(
            fontSize: 11.5,
            color:
                isConsistent ? Colors.green.shade700 : Colors.orange.shade800,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            ActionChip(
              label: Text(
                l10n.goalsPresetBalanced,
                style: const TextStyle(fontSize: 12),
              ),
              onPressed: () => _applyMacroPreset(0.30, 0.40, 0.30),
            ),
            ActionChip(
              label: Text(
                l10n.goalsPresetHighProtein,
                style: const TextStyle(fontSize: 12),
              ),
              onPressed: () => _applyMacroPreset(0.35, 0.40, 0.25),
            ),
            ActionChip(
              label: Text(
                l10n.goalsPresetLowCarb,
                style: const TextStyle(fontSize: 12),
              ),
              onPressed: () => _applyMacroPreset(0.35, 0.20, 0.45),
            ),
          ],
        ),
      ],
    );
  }

  String? _positiveValidator(String? val, AppLocalizations l10n) {
    final parsed = parseLocalizedDouble(val ?? '');
    if (parsed == null || parsed <= 0) {
      return l10n.goalsInvalidPositiveNumber;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.goalsFocusHeaderTitle)),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16.0),
            children: [
              _buildGoalFocusHero(context, l10n),
              const SizedBox(height: 16),
              if (_isGoalAiLoading)
                SkeletonLoadingCard(
                  title: l10n.profileDeduceGoalAi,
                  lineCount: 3,
                ),
              _buildGoalCard(
                context: context,
                title: l10n.profileMainGoal,
                icon: Icons.monitor_weight,
                content: Column(
                  children: [
                    _GoalTextField(
                      label: l10n.profileCurrentWeightKg,
                      controller: _currentWeightController,
                      readOnly: true,
                      onChanged: (value) {},
                    ),
                    const SizedBox(height: 12),
                    _GoalTextField(
                      label: l10n.profileTargetWeightKg,
                      controller: _targetWeightController,
                      validator: (v) => _positiveValidator(v, l10n),
                      onChanged: (value) {
                        final parsed = parseLocalizedDouble(value);
                        if (parsed != null && parsed > 0) {
                          setState(() => _editableGoals.targetWeight = parsed);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: _editableGoals.weightGoalType,
                      decoration: InputDecoration(
                        labelText: l10n.profileGoalTypeLabel,
                      ),
                      items: [
                        DropdownMenuItem(
                          value: 'lose',
                          child: Text(l10n.goalLose),
                        ),
                        DropdownMenuItem(
                          value: 'gain',
                          child: Text(l10n.goalGain),
                        ),
                        DropdownMenuItem(
                          value: 'maintain',
                          child: Text(l10n.goalMaintain),
                        ),
                      ],
                      onChanged: (value) {
                        setState(() {
                          _editableGoals.weightGoalType = value!;
                        });
                      },
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed:
                            _isGoalAiLoading ? null : _deduceWeightGoalWithIA,
                        icon: const Icon(Icons.auto_awesome),
                        label: Text(l10n.profileDeduceGoalAi),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.amber.shade700,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.info_outline,
                          size: 14,
                          color: Colors.grey.shade600,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            l10n.aiDisclaimerText,
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _buildGoalCard(
                context: context,
                title: l10n.profileDailyNutritionGoals,
                icon: Icons.track_changes,
                content: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildMacroVisualBar(context, l10n),
                    const Divider(height: 24),
                    _GoalTextField(
                      label: l10n.profileCaloriesKcal,
                      controller: _targetCaloriesController,
                      validator: (v) => _positiveValidator(v, l10n),
                      onChanged: (value) {
                        final parsed = int.tryParse(value.trim());
                        if (parsed != null && parsed > 0) {
                          setState(
                            () => _editableGoals.targetCalories = parsed,
                          );
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    _GoalTextField(
                      label: l10n.profileProteinsG,
                      controller: _targetProteinsController,
                      validator: (v) => _positiveValidator(v, l10n),
                      onChanged: (value) {
                        final parsed = parseLocalizedDouble(value);
                        if (parsed != null && parsed >= 0) {
                          setState(
                            () => _editableGoals.targetProteins = parsed,
                          );
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    _GoalTextField(
                      label: '${l10n.carbs} (g)',
                      controller: _targetCarbsController,
                      validator: (v) => _positiveValidator(v, l10n),
                      onChanged: (value) {
                        final parsed = parseLocalizedDouble(value);
                        if (parsed != null && parsed >= 0) {
                          setState(() => _editableGoals.targetCarbs = parsed);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    _GoalTextField(
                      label: '${l10n.fats} (g)',
                      controller: _targetFatsController,
                      validator: (v) => _positiveValidator(v, l10n),
                      onChanged: (value) {
                        final parsed = parseLocalizedDouble(value);
                        if (parsed != null && parsed >= 0) {
                          setState(() => _editableGoals.targetFats = parsed);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    _GoalTextField(
                      label: l10n.profileWaterLiters,
                      controller: _targetWaterController,
                      validator: (v) => _positiveValidator(v, l10n),
                      onChanged: (value) {
                        final parsed = parseLocalizedDouble(value);
                        if (parsed != null && parsed > 0) {
                          setState(() => _editableGoals.targetWater = parsed);
                        }
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    if (_formKey.currentState!.validate()) {
                      widget.updateGoals(_editableGoals);
                    }
                  },
                  icon: const Icon(Icons.save),
                  label: Text(l10n.commonSaveGoals),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 30,
                      vertical: 14,
                    ),
                    textStyle: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGoalCard({
    required BuildContext context,
    required String title,
    required IconData icon,
    required Widget content,
  }) {
    return Card(
      elevation: 2.0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: Theme.of(context).primaryColor, size: 28),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
              ],
            ),
            const Divider(height: 24),
            content,
          ],
        ),
      ),
    );
  }
}

class SubscriptionPage extends StatefulWidget {
  final bool isPremiumUser;
  final SubscriptionService subscriptionService;
  final UsageTrackerService usageTrackerService;

  const SubscriptionPage({
    super.key,
    required this.isPremiumUser,
    required this.subscriptionService,
    required this.usageTrackerService,
  });

  @override
  State<SubscriptionPage> createState() => _SubscriptionPageState();
}

class _SubscriptionPageState extends State<SubscriptionPage> {
  int _apiCallsUsed = 0;
  int _photoCallsUsed = 0;
  int _scanCallsUsed = 0;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _usageSub;

  @override
  void initState() {
    super.initState();
    _loadUsages();
    _subscribeToUsages();
  }

  @override
  void didUpdateWidget(covariant SubscriptionPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    _loadUsages();
  }

  void _subscribeToUsages() {
    final uid = widget.usageTrackerService.userId;
    if (uid.isEmpty) return;
    final todayId = DateFormat('yyyy-MM-dd').format(DateTime.now());
    _usageSub = FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('usageTracking')
        .doc(todayId)
        .snapshots()
        .listen((doc) {
          if (!mounted || !doc.exists) return;
          final data = doc.data() ?? {};
          setState(() {
            _apiCallsUsed = (data['ai_api_calls'] as num?)?.toInt() ?? 0;
            _photoCallsUsed = (data['photo_analysis_ia'] as num?)?.toInt() ?? 0;
            _scanCallsUsed = (data['scan_analysis_ia'] as num?)?.toInt() ?? 0;
          });
        });
  }

  @override
  void dispose() {
    _usageSub?.cancel();
    super.dispose();
  }

  Future<void> _loadUsages() async {
    final api = await widget.usageTrackerService.getAiApiCallCount();
    final photo = await widget.usageTrackerService.getPhotoAnalysisCount();
    final scan = await widget.usageTrackerService.getScanAnalysisCount();
    if (mounted) {
      setState(() {
        _apiCallsUsed = api;
        _photoCallsUsed = photo;
        _scanCallsUsed = scan;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final limitIA = widget.usageTrackerService.aiLimit;
    final streak = widget.usageTrackerService.currentStreak;

    return Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Card(
              elevation: 4,
              color:
                  widget.isPremiumUser
                      ? Colors.amber.shade50
                      : Colors.blueGrey.shade50,
              child: Padding(
                padding: const EdgeInsets.all(20.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          widget.isPremiumUser
                              ? Icons.workspace_premium
                              : Icons.person_outline,
                          color:
                              widget.isPremiumUser
                                  ? Colors.amber.shade800
                                  : Colors.blueGrey.shade700,
                          size: 36,
                        ),
                        const SizedBox(width: 16),
                        Text(
                          widget.isPremiumUser
                              ? AppLocalizations.of(context)!.premiumActive
                              : AppLocalizations.of(context)!.freeTier,
                          style: Theme.of(
                            context,
                          ).textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                            color:
                                widget.isPremiumUser
                                    ? Colors.amber.shade800
                                    : Colors.blueGrey.shade700,
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 24),
                    Text(
                      widget.isPremiumUser
                          ? AppLocalizations.of(context)!.subVipCongrats
                          : 'Vous utilisez la version gratuite.\nBonus de série en cours : $streak jours (+${limitIA - 5} appels IA) !',
                      style: TextStyle(
                        fontSize: 16,
                        color:
                            widget.isPremiumUser
                                ? Colors.amber.shade700
                                : Colors.blueGrey.shade600,
                      ),
                    ),
                    const SizedBox(height: 20),
                    if (!widget.isPremiumUser) ...[
                      Center(
                        child: ElevatedButton.icon(
                          onPressed: () => _showRevenueCatPaywall(context),
                          icon: const Icon(Icons.star),
                          label: Text(
                            AppLocalizations.of(context)!.upgradePremium,
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.amber.shade600,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 30,
                              vertical: 12,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Center(
                        child: TextButton.icon(
                          onPressed: () => _restorePurchases(context),
                          icon: const Icon(Icons.restore, size: 18),
                          label: Text(
                            AppLocalizations.of(context)!.restorePurchases,
                          ),
                        ),
                      ),
                    ],
                    if (widget.isPremiumUser)
                      Center(
                        child: TextButton.icon(
                          onPressed: () => _showPremiumDowngradeDialog(context),
                          icon: const Icon(Icons.cancel_outlined),
                          label: Text(AppLocalizations.of(context)!.subCancel),
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.red.shade600,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 32),
            Text(
              AppLocalizations.of(context)!.subYourCreditsToday,
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            _buildFeatureCard(
              context,
              AppLocalizations.of(context)!.subFeatureUnlimitedAi,
              widget.isPremiumUser
                  ? '$_apiCallsUsed / 100 (${AppLocalizations.of(context)!.subFeatureAiTextVip})'
                  : '$_apiCallsUsed / $limitIA',
              widget.isPremiumUser,
            ),
            _buildFeatureCard(
              context,
              AppLocalizations.of(context)!.subFeatureUnlimitedPhoto,
              widget.isPremiumUser
                  ? '$_photoCallsUsed / 30 (${AppLocalizations.of(context)!.subFeatureAiPhotoVip})'
                  : '$_photoCallsUsed / ${UserLimits.freePhotoAnalysisPerDay}',
              widget.isPremiumUser,
            ),
            _buildFeatureCard(
              context,
              AppLocalizations.of(context)!.subFeatureUnlimitedScans,
              widget.isPremiumUser
                  ? '$_scanCallsUsed / 50 (${AppLocalizations.of(context)!.subFeatureScanVip})'
                  : '$_scanCallsUsed / ${UserLimits.freeScanAnalysisPerDay}',
              widget.isPremiumUser,
            ),
            const SizedBox(height: 32),
            Text(
              AppLocalizations.of(context)!.subFeaturesTitle,
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            _buildFeatureCard(
              context,
              AppLocalizations.of(context)!.subFeatureUnlimitedPhoto,
              'Free: ${UserLimits.freePhotoAnalysisPerDay}/day\nPremium: ${AppLocalizations.of(context)!.subFeatureAiPhotoVip}',
              widget.isPremiumUser,
            ),
            _buildFeatureCard(
              context,
              AppLocalizations.of(context)!.subFeatureUnlimitedScans,
              'Free: ${AppLocalizations.of(context)!.subFeatureScanFree}\nPremium: ${AppLocalizations.of(context)!.subFeatureScanVip}',
              widget.isPremiumUser,
            ),
            _buildFeatureCard(
              context,
              AppLocalizations.of(context)!.subFeatureUnlimitedAi,
              'Free: 5/day (+streak)\nPremium: ${AppLocalizations.of(context)!.subFeatureAiTextVip}',
              widget.isPremiumUser,
            ),
            _buildFeatureCard(
              context,
              AppLocalizations.of(context)!.subFeatureExtendedHistory,
              AppLocalizations.of(context)!.paywallFairUseNote,
              widget.isPremiumUser,
            ),
            _buildFeatureCard(
              context,
              AppLocalizations.of(context)!.subFeatureProactiveAi,
              AppLocalizations.of(context)!.subFeatureWeeklyMenus,
              widget.isPremiumUser,
            ),
            _buildFeatureCard(
              context,
              AppLocalizations.of(context)!.subFeatureAdvancedFasting,
              AppLocalizations.of(context)!.activityAiPlanVipTitle,
              widget.isPremiumUser,
            ),
            const SizedBox(height: 24),
            Center(
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 12,
                runSpacing: 4,
                children: [
                  TextButton(
                    onPressed:
                        () => _launchLegalUrl(
                          'https://parrel.vercel.app/nutrizen/terms',
                        ),
                    child: Text(
                      AppLocalizations.of(context)!.profileTermsCguEula,
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                  TextButton(
                    onPressed:
                        () => _launchLegalUrl(
                          'https://parrel.vercel.app/nutrizen/privacy',
                        ),
                    child: Text(
                      AppLocalizations.of(context)!.privacyPolicy,
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildFeatureCard(
    BuildContext context,
    String title,
    String description,
    bool isPremium,
  ) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8.0),
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              isPremium ? Icons.all_inclusive : Icons.av_timer,
              color: isPremium ? Colors.green.shade600 : Colors.blue.shade600,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    description,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Colors.grey.shade700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showRevenueCatPaywall(BuildContext context) {
    VipPaywallDialog.show(
      context,
      subscriptionService: widget.subscriptionService,
      onPurchaseSuccess: () {
        setState(() {
          _loadUsages();
        });
      },
    );
  }

  void _showPremiumDowngradeDialog(BuildContext context) {
    showDialog(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: Text(AppLocalizations.of(context)!.subManage),
            content: Text(
              AppLocalizations.of(context)!.mainVipStoreManageNotice,
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(AppLocalizations.of(context)!.commonClose),
              ),
              ElevatedButton(
                onPressed: () async {
                  Navigator.pop(ctx);
                  String? managementUrl;
                  try {
                    final info = await Purchases.getCustomerInfo();
                    managementUrl = info.managementURL;
                  } catch (_) {}
                  final fallbackUrl =
                      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS
                          ? 'https://apps.apple.com/account/subscriptions'
                          : 'https://play.google.com/store/account/subscriptions';
                  await _launchLegalUrl(managementUrl ?? fallbackUrl);
                },
                child: Text(AppLocalizations.of(context)!.subOpenManagement),
              ),
            ],
          ),
    );
  }

  Future<void> _restorePurchases(BuildContext context) async {
    try {
      await widget.subscriptionService.syncUser();
      final customerInfo = await Purchases.restorePurchases();
      final isPremium =
          customerInfo
              .entitlements
              .all[SubscriptionService.entitlementId]
              ?.isActive ??
          customerInfo.entitlements.active.isNotEmpty;

      if (isPremium) {
        await FirebaseAuth.instance.currentUser?.getIdToken(true);
      }

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isPremium
                  ? AppLocalizations.of(context)!.subRestoreSuccess
                  : AppLocalizations.of(context)!.subRestoreNone,
            ),
            backgroundColor: isPremium ? Colors.green : Colors.grey.shade800,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(
                context,
              )!.commonErrorWithDetails(e.toString()),
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _launchLegalUrl(String url) async {
    final uri = Uri.parse(url);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      debugPrint("Impossible d'ouvrir l'URL: $url");
    }
  }
}

class _MacroProgressIndicator extends StatelessWidget {
  final String label;
  final double currentValue;
  final double goalValue;
  final Color color;

  const _MacroProgressIndicator({
    required this.label,
    required this.currentValue,
    required this.goalValue,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final percentage =
        (goalValue > 0) ? (currentValue / goalValue).clamp(0.0, 1.0) : 0.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
            ),
            Text(
              '${currentValue.toStringAsFixed(0)} / ${goalValue.toStringAsFixed(0)} g',
              style: const TextStyle(color: Colors.grey),
            ),
          ],
        ),
        const SizedBox(height: 8),
        LinearProgressIndicator(
          value: percentage,
          minHeight: 8,
          backgroundColor: color.withOpacity(0.2),
          valueColor: AlwaysStoppedAnimation<Color>(
            percentage > 1.0 ? Colors.red.shade600 : color,
          ),
          borderRadius: BorderRadius.circular(4),
        ),
      ],
    );
  }
}

class _ImpactStat extends StatelessWidget {
  final String score;
  final String label;
  final Color color;

  const _ImpactStat({
    required this.score,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          score,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            color: color,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        Text(label, style: TextStyle(color: color.withOpacity(0.8))),
      ],
    );
  }
}

class _GoalTextField extends StatelessWidget {
  final String label;
  final String? initialValue;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final FormFieldSetter<String>? onSaved;
  final bool readOnly;
  final TextInputType? keyboardType;
  final FormFieldValidator<String>? validator;

  const _GoalTextField({
    required this.label,
    this.initialValue,
    this.controller,
    this.onChanged,
    this.onSaved,
    this.readOnly = false,
    this.keyboardType,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: TextFormField(
        initialValue: controller == null ? initialValue : null,
        controller: controller,
        decoration: InputDecoration(
          labelText: label,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          filled: true,
          fillColor: isDark ? Colors.grey.shade800 : Colors.grey.shade100,
        ),
        keyboardType: keyboardType,
        onChanged: onChanged,
        onSaved: onSaved,
        readOnly: readOnly,
        maxLines: 1,
        validator:
            validator ??
            (value) {
              if (!readOnly && (value == null || value.isEmpty)) {
                return AppLocalizations.of(context)!.commonFieldRequired;
              }
              if (keyboardType == TextInputType.number &&
                  (value != null && value.isNotEmpty) &&
                  parseLocalizedDouble(value) == null) {
                return AppLocalizations.of(context)!.profileInvalidNumber;
              }
              return null;
            },
      ),
    );
  }
}

class GlobalImpactCard extends StatelessWidget {
  final double scoreValue;
  final String? scoreGrade;
  final String justification;

  const GlobalImpactCard({
    super.key,
    required this.scoreValue,
    this.scoreGrade,
    required this.justification,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ExpansionTile(
        title: Row(
          children: [
            Expanded(
              child: Text(
                "Impact Environnemental Global (IA)",
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            Tooltip(
              message:
                  "Cette note évalue l'impact global du produit par rapport à une alimentation durable.",
              child: Icon(
                Icons.info_outline,
                size: 20,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 8.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "Eco-score Global: ${scoreGrade ?? 'N/A'}",
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color:
                      ScoreCircle(
                        score: scoreValue,
                        title: '',
                        isEnvironmental: true,
                      ).getScoreColor(),
                ),
              ),
              Text(
                "${scoreValue.toStringAsFixed(0)}/100",
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color:
                      ScoreCircle(
                        score: scoreValue,
                        title: '',
                        isEnvironmental: true,
                      ).getScoreColor(),
                ),
              ),
            ],
          ),
        ),
        children: [
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppLocalizations.of(context)!.dashboardHowScoreCalculated,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  justification,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class LifecycleBreakdownCard extends StatelessWidget {
  final Map<String, double> breakdownData;
  const LifecycleBreakdownCard({super.key, required this.breakdownData});

  @override
  Widget build(BuildContext context) {
    final sortedEntries =
        breakdownData.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value));

    return Card(
      child: ExpansionTile(
        title: Row(
          children: [
            Expanded(
              child: Text(
                "Analyse du Cycle de Vie (Officiel)",
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            const Tooltip(
              message:
                  "Répartition de l'impact environnemental selon les données Agribalyse.",
              child: Icon(Icons.info_outline, size: 20, color: Colors.blue),
            ),
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4.0),
          child: Text(AppLocalizations.of(context)!.scanClickImpactDetail),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 16.0,
              vertical: 8.0,
            ),
            child: Column(
              children:
                  sortedEntries.map((entry) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                entry.key,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              Text(
                                '${entry.value.toStringAsFixed(1)} %',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          LinearProgressIndicator(
                            value: entry.value / 100,
                            backgroundColor: Colors.grey.shade300,
                            color: Colors.teal,
                          ),
                        ],
                      ),
                    );
                  }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}

class ProductStatusCard extends StatelessWidget {
  final String status;
  const ProductStatusCard({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    IconData icon;
    Color color;
    String text;

    switch (status.toLowerCase()) {
      case 'vegan':
        icon = Icons.eco;
        color = Colors.green.shade700;
        text = AppLocalizations.of(context)!.scanVeganProduct;
        break;
      case 'vegetarian':
        icon = Icons.grass;
        color = Colors.lightGreen.shade800;
        text = AppLocalizations.of(context)!.scanVegetarianProduct;
        break;
      case 'non-vegetarian':
        icon = Icons.kebab_dining;
        color = Colors.red.shade700;
        text = "Contient des produits d'origine animale";
        break;
      default:
        icon = Icons.help_outline;
        color = Colors.grey.shade700;
        text = AppLocalizations.of(context)!.scanVegetarianUnknown;
    }

    return Card(
      color: color.withOpacity(0.1),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
        child: Row(
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AnalysisCard extends StatelessWidget {
  final String title;
  final String content;
  final String? verdict;

  const AnalysisCard({
    super.key,
    required this.title,
    required this.content,
    this.verdict,
  });

  Color _getVerdictColor(String? verdict, BuildContext context) {
    final v = verdict?.toLowerCase().trim() ?? '';
    if (v.contains('excellent') ||
        v.contains('bon') ||
        v.contains('good') ||
        v.contains('gut') ||
        v.contains('buen') ||
        v.contains('ottim') ||
        v.contains('優') ||
        v.contains('良') ||
        v.contains('좋') ||
        v.contains('훌륭')) {
      return Colors.green.shade700;
    }
    if (v.contains('moyen') ||
        v.contains('average') ||
        v.contains('moderate') ||
        v.contains('fair') ||
        v.contains('mittel') ||
        v.contains('medi') ||
        v.contains('普通') ||
        v.contains('보통')) {
      return Colors.orange.shade700;
    }
    if (v.contains('médiocre') ||
        v.contains('éviter') ||
        v.contains('poor') ||
        v.contains('avoid') ||
        v.contains('bad') ||
        v.contains('schlecht') ||
        v.contains('malo') ||
        v.contains('避') ||
        v.contains('悪') ||
        v.contains('나쁨') ||
        v.contains('피하')) {
      return Colors.red.shade700;
    }
    return Theme.of(context).colorScheme.onSurface;
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              content,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(height: 1.4),
            ),
            if (verdict != null) ...[
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  "Verdict IA: $verdict",
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: _getVerdictColor(verdict, context),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class EnvironmentalImpactCard extends StatelessWidget {
  final bool isEstimated;
  final String? lifecycleSummary;
  final List<dynamic>? bonusPoints;
  final List<dynamic>? malusPoints;
  final String? perspective;
  final List<dynamic>? warnings;
  final String? co2Info;

  const EnvironmentalImpactCard({
    super.key,
    required this.isEstimated,
    this.lifecycleSummary,
    this.bonusPoints,
    this.malusPoints,
    this.perspective,
    this.warnings,
    this.co2Info,
  });

  @override
  Widget build(BuildContext context) {
    if (lifecycleSummary == null &&
        perspective == null &&
        co2Info == null &&
        (bonusPoints == null || bonusPoints!.isEmpty) &&
        (malusPoints == null || malusPoints!.isEmpty) &&
        (warnings == null || warnings!.isEmpty)) {
      return const SizedBox.shrink();
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    isEstimated
                        ? AppLocalizations.of(context)!.scanEcoScoreAi
                        : AppLocalizations.of(context)!.scanEcoScoreOfficial,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                if (isEstimated)
                  const Tooltip(
                    message:
                        "Cette analyse est une estimation par IA car les données officielles ne sont pas disponibles.",
                    child: Icon(
                      Icons.info_outline,
                      size: 20,
                      color: Colors.orange,
                    ),
                  ),
              ],
            ),
            const Divider(height: 24),
            if (co2Info != null) ...[
              Text(
                "Empreinte Carbone",
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.cloud_queue, color: Colors.blueGrey),
                title: Text(
                  co2Info!,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                subtitle: Text(
                  isEstimated
                      ? "Estimation par l'IA"
                      : "Donnée officielle (Agribalyse)",
                ),
              ),
              const SizedBox(height: 16),
            ],
            if (lifecycleSummary != null) ...[
              Text(
                "Analyse du Cycle de Vie",
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                lifecycleSummary!,
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(height: 1.4),
              ),
              const SizedBox(height: 16),
            ],
            if (perspective != null) ...[
              Text(
                "Mise en perspective",
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                perspective!,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  height: 1.4,
                  fontStyle: FontStyle.italic,
                ),
              ),
              const SizedBox(height: 16),
            ],
            if (bonusPoints != null && bonusPoints!.isNotEmpty) ...[
              Text(
                "Bonus environnementaux",
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(color: Colors.green.shade700),
              ),
              ...bonusPoints!.map(
                (point) => _buildPointItem(
                  point.toString(),
                  Icons.check_circle_outline,
                  Colors.green.shade600,
                ),
              ),
              const SizedBox(height: 12),
            ],
            if (malusPoints != null && malusPoints!.isNotEmpty) ...[
              Text(
                "Malus environnementaux",
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(color: Colors.red.shade700),
              ),
              ...malusPoints!.map(
                (point) => _buildPointItem(
                  point.toString(),
                  Icons.remove_circle_outline,
                  Colors.red.shade600,
                ),
              ),
              const SizedBox(height: 12),
            ],
            if (warnings != null && warnings!.isNotEmpty) ...[
              Text(
                "Points de vigilance",
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(color: Colors.amber.shade800),
              ),
              ...warnings!.map(
                (point) => _buildPointItem(
                  point.toString(),
                  Icons.warning_amber_rounded,
                  Colors.amber.shade700,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPointItem(String text, IconData icon, Color color) {
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: color, size: 22),
      title: Text(
        text.replaceAll("_", " ").replaceAll("-", " ").capitalize(),
        style: const TextStyle(fontSize: 15),
      ),
    );
  }
}

class NutrimentDetailsCard extends StatelessWidget {
  final Map<String, dynamic> nutriments;
  final String? specificCategoryTag;

  const NutrimentDetailsCard({
    super.key,
    required this.nutriments,
    this.specificCategoryTag,
  });

  Widget getNutrimentLevelPill(BuildContext context, String key, double value) {
    String text;
    Color color;
    final thresholds = {
      'sugars_100g': [5.0, 22.5],
      'saturated-fat_100g': [1.5, 5.0],
      'salt_100g': [0.3, 1.5],
    };

    if (!thresholds.containsKey(key)) return const SizedBox.shrink();

    if (value <= thresholds[key]![0]) {
      text = AppLocalizations.of(context)!.intensityLow;
      color = Colors.green;
    } else if (value <= thresholds[key]![1]) {
      text = AppLocalizations.of(context)!.activityModerate;
      color = Colors.orange;
    } else {
      text = AppLocalizations.of(context)!.stressHigh;
      color = Colors.red;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
          fontSize: 12,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final relevantNutriments = nutriments.entries.where(
      (entry) =>
          [
            'energy-kcal_100g',
            'saturated-fat_100g',
            'sugars_100g',
            'salt_100g',
            'proteins_100g',
            'carbohydrates_100g',
            'fat_100g',
          ].contains(entry.key) &&
          entry.value != null &&
          (entry.value is num ||
              double.tryParse(entry.value.toString()) != null),
    );

    if (relevantNutriments.isEmpty) return const SizedBox.shrink();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppLocalizations.of(context)!.scanNutritionPer100g,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            ...relevantNutriments.map((entry) {
              final value = safeParseDouble(entry.value);
              String unit;
              if (entry.key.contains('energy')) {
                unit = 'kcal';
              } else if (entry.key.contains('proteins') ||
                  entry.key.contains('carbohydrates') ||
                  entry.key.contains('fat')) {
                unit = 'g';
              } else {
                unit = 'g'; // Default for other macros
              }
              final name = entry.key
                  .capitalize()
                  .replaceAll('_100g', '')
                  .replaceAll('-', ' ');

              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 8.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        Text(
                          '${value.toStringAsFixed(1)} $unit',
                          style: const TextStyle(
                            fontSize: 15,
                            color: Colors.blueGrey,
                          ),
                        ),
                      ],
                    ),
                    if (unit == 'g')
                      getNutrimentLevelPill(context, entry.key, value),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}

class AdditivesCard extends StatelessWidget {
  final List<dynamic> additivesTags;
  const AdditivesCard({super.key, required this.additivesTags});

  @override
  Widget build(BuildContext context) {
    if (additivesTags.isEmpty) {
      return const SizedBox.shrink();
    }

    final cleanedAdditives =
        additivesTags.map((tag) {
          String tagStr = tag.toString();
          if (tagStr.startsWith('en:')) {
            return tagStr.substring(3).toUpperCase();
          }
          return tagStr.toUpperCase();
        }).toList();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    AppLocalizations.of(context)!.scanAdditivesOfficial,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                Icon(
                  Icons.science_outlined,
                  color: Theme.of(context).primaryColor,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              "Ce produit contient ${cleanedAdditives.length} additif${cleanedAdditives.length > 1 ? 's' : ''} selon Open Food Facts.",
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const Divider(height: 24),
            Wrap(
              spacing: 8.0,
              runSpacing: 4.0,
              children:
                  cleanedAdditives.map((additiveName) {
                    return Chip(
                      label: Text(additiveName),
                      backgroundColor: Colors.grey.shade200,
                      avatar: Icon(
                        Icons.label_important_outline,
                        color: Colors.grey.shade700,
                      ),
                    );
                  }).toList(),
            ),
          ],
        ),
      ),
    );
  }
}

class IngredientAnalysisCard extends StatelessWidget {
  final List<Map<String, dynamic>> analyzedIngredients;
  const IngredientAnalysisCard({super.key, required this.analyzedIngredients});

  Widget buildIngredientChip(BuildContext context, int? healthScore) {
    Color color;
    String text;
    if (healthScore == null) {
      color = Colors.grey;
      text = 'N/A';
    } else if (healthScore >= 4) {
      color = Colors.green;
      text = 'Bon';
    } else if (healthScore >= 3) {
      color = Colors.orange;
      text = AppLocalizations.of(context)!.activityModerate;
    } else {
      color = Colors.red;
      text = 'Mauvais';
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
          fontSize: 12,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final otherIngredients =
        analyzedIngredients
            .where((ing) => ing['category'] != 'Additif')
            .toList();

    if (otherIngredients.isEmpty) return const SizedBox.shrink();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "Détail des Autres Ingrédients (par l'IA)",
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const Divider(height: 24),
            for (var ing in otherIngredients) ...[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            ing['name'] as String? ??
                                AppLocalizations.of(
                                  context,
                                )!.caloriesIngredient,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        buildIngredientChip(
                          context,
                          ing['health_score'] is num
                              ? (ing['health_score'] as num).round()
                              : int.tryParse(
                                ing['health_score']?.toString() ?? '',
                              ),
                        ),
                      ],
                    ),
                    if (ing['category'] != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4.0),
                        child: Text(
                          "Catégorie: ${ing['category']}",
                          style: TextStyle(
                            fontStyle: FontStyle.italic,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ),
                    const SizedBox(height: 4),
                    Text(
                      ing['description'] as String? ??
                          'Description non disponible.',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey.shade800,
                      ),
                    ),
                  ],
                ),
              ),
              if (ing != otherIngredients.last) const Divider(),
            ],
          ],
        ),
      ),
    );
  }
}

class ComparisonProductCard extends StatelessWidget {
  final Map<String, dynamic> alternative;
  const ComparisonProductCard({super.key, required this.alternative});

  @override
  Widget build(BuildContext context) {
    final nutriscoreGrade = alternative['nutriscore_grade'] ?? '';
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading:
            alternative['image_front_small_url'] != null
                ? Image.network(
                  alternative['image_front_small_url'],
                  width: 50,
                  height: 50,
                  fit: BoxFit.cover,
                  errorBuilder:
                      (c, e, s) => const Icon(
                        Icons.fastfood,
                        size: 50,
                        color: Colors.grey,
                      ),
                )
                : const Icon(Icons.fastfood, size: 50, color: Colors.grey),
        title: Text(alternative['product_name'] ?? 'Nom inconnu'),
        subtitle: Text(
          'Note Catégorie: ${alternative['category_score'].toStringAsFixed(1)}/10',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        trailing:
            nutriscoreGrade.isNotEmpty
                ? Image.network(
                  'https://static.openfoodfacts.org/images/attributes/nutriscore-$nutriscoreGrade.png',
                  height: 30,
                  errorBuilder:
                      (c, e, s) => Text(nutriscoreGrade.toUpperCase()),
                )
                : null,
      ),
    );
  }
}

class ScannerPage extends StatefulWidget {
  const ScannerPage({super.key});
  @override
  State<ScannerPage> createState() => _ScannerPageState();
}

class _ScannerPageState extends State<ScannerPage> {
  final MobileScannerController controller = MobileScannerController();
  final List<String> _scannedCodes = [];
  bool _isProcessingCode = false;
  bool _isMultiScanMode = false;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppLocalizations.of(context)!.scanBarcodeTitle),
        actions: [
          TextButton.icon(
            onPressed: () {
              setState(() {
                _isMultiScanMode = !_isMultiScanMode;
              });
            },
            icon: Icon(
              _isMultiScanMode ? Icons.qr_code_scanner : Icons.shopping_cart,
              color: Colors.white,
              size: 18,
            ),
            label: Text(
              _isMultiScanMode
                  ? 'Scan unique'
                  : AppLocalizations.of(context)!.scanMultiShopping,
              style: const TextStyle(color: Colors.white, fontSize: 12),
            ),
          ),
          if (_isMultiScanMode && _scannedCodes.isNotEmpty)
            TextButton(
              onPressed: () => Navigator.pop(context, _scannedCodes),
              child: Text(
                'Terminer (${_scannedCodes.length})',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: MobileScanner(
              controller: controller,
              onDetect: (capture) async {
                // ✅ Anti-rebond pour éviter les freeze et vibrations en boucle
                if (_isProcessingCode) return;

                final List<Barcode> barcodes = capture.barcodes;
                if (barcodes.isEmpty) return;
                final String? barcodeValue = barcodes.first.rawValue;
                if (barcodeValue == null) return;

                if (!_isMultiScanMode) {
                  _isProcessingCode = true;
                  HapticFeedback.mediumImpact();
                  if (mounted) {
                    Navigator.pop(context, [barcodeValue]);
                  }
                  return;
                }

                if (_scannedCodes.contains(barcodeValue)) return;

                _isProcessingCode = true;
                HapticFeedback.mediumImpact();
                setState(() {
                  _scannedCodes.add(barcodeValue);
                });

                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        AppLocalizations.of(
                          context,
                        )!.mainCodeAdded(barcodeValue),
                      ),
                      duration: const Duration(seconds: 1),
                    ),
                  );
                }

                await Future.delayed(const Duration(seconds: 1));
                if (mounted) {
                  _isProcessingCode = false;
                }
              },
            ),
          ),
          if (!_isMultiScanMode)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              color: Colors.black87,
              child: const Text(
                'Mode Scan unique : la fiche produit s\'ouvrira automatiquement.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white70, fontSize: 12.5),
              ),
            ),
          if (_isMultiScanMode && _scannedCodes.isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(12.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppLocalizations.of(context)!.scanScannedCodes,
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 90,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _scannedCodes.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        return Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade200,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Center(
                            child: Text(
                              _scannedCodes[index],
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    AppLocalizations.of(
                      context,
                    )!.mainScannedItemsPressFinish(_scannedCodes.length),
                    style: const TextStyle(color: Colors.grey),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class RecipeBuilderScreen extends StatefulWidget {
  const RecipeBuilderScreen({super.key});

  @override
  State<RecipeBuilderScreen> createState() => _RecipeBuilderScreenState();
}

class _RecipeBuilderScreenState extends State<RecipeBuilderScreen> {
  final TextEditingController _recipeNameController = TextEditingController();
  int _portions = 1;
  bool _isSaving = false;
  final List<FoodEntry> _ingredients = [];

  @override
  void dispose() {
    _recipeNameController.dispose();
    super.dispose();
  }

  int get totalKcal => _ingredients.fold(0, (sum, item) => sum + item.calories);
  double get totalPro =>
      _ingredients.fold(0.0, (sum, item) => sum + item.proteins);
  double get totalCarbs =>
      _ingredients.fold(0.0, (sum, item) => sum + item.carbs);
  double get totalFats =>
      _ingredients.fold(0.0, (sum, item) => sum + item.fats);

  Future<void> _saveRecipe() async {
    if (_isSaving) return;
    if (_recipeNameController.text.trim().isEmpty || _ingredients.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context)!.recipeMissingFields),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }

    setState(() => _isSaving = true);
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .collection('customRecipes')
            .add({
              'name': _recipeNameController.text.trim(),
              'portions': _portions,
              'calories': (totalKcal / _portions).round(),
              'proteins': totalPro / _portions,
              'carbs': totalCarbs / _portions,
              'fats': totalFats / _portions,
              'createdAt': FieldValue.serverTimestamp(),
            });
      }

      if (!mounted) return;

      final recipePerPortion = FoodEntry(
        name: '🍽️ ${_recipeNameController.text.trim()} (1 portion)',
        calories: (totalKcal / _portions).round(),
        proteins: totalPro / _portions,
        carbs: totalCarbs / _portions,
        fats: totalFats / _portions,
        timestamp: DateTime.now(),
        source: AppLocalizations.of(context)!.caloriesCustomRecipe,
      );

      Navigator.pop(context, recipePerPortion);
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur sauvegarde recette: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppLocalizations.of(context)!.caloriesCreateRecipe),
        actions: [
          IconButton(icon: const Icon(Icons.save), onPressed: _saveRecipe),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: TextField(
              controller: _recipeNameController,
              decoration: InputDecoration(
                labelText: AppLocalizations.of(context)!.recipeNameHint,
                border: const OutlineInputBorder(),
              ),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                'Nombre de portions : ',
                style: TextStyle(fontSize: 16),
              ),
              IconButton(
                icon: const Icon(Icons.remove),
                onPressed:
                    () => setState(
                      () => _portions = _portions > 1 ? _portions - 1 : 1,
                    ),
              ),
              Text(
                '$_portions',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.add),
                onPressed: () => setState(() => _portions++),
              ),
            ],
          ),
          Card(
            color: Theme.of(context).primaryColor.withOpacity(0.1),
            margin: const EdgeInsets.all(16),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _MacroStat(
                    label: 'Kcal/port.',
                    value: (totalKcal / _portions).toStringAsFixed(0),
                  ),
                  _MacroStat(
                    label: 'Pro/port.',
                    value: '${(totalPro / _portions).toStringAsFixed(1)}g',
                  ),
                  _MacroStat(
                    label: 'Glu/port.',
                    value: '${(totalCarbs / _portions).toStringAsFixed(1)}g',
                  ),
                  _MacroStat(
                    label: 'Lip/port.',
                    value: '${(totalFats / _portions).toStringAsFixed(1)}g',
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: _ingredients.length,
              itemBuilder: (context, index) {
                final ing = _ingredients[index];
                return ListTile(
                  title: Text(ing.name),
                  subtitle: Text('${ing.calories} kcal'),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete, color: Colors.red),
                    onPressed:
                        () => setState(() => _ingredients.removeAt(index)),
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: ElevatedButton.icon(
              onPressed: () async {
                String nom = '';
                int cal = 0;
                double pro = 0.0;
                double carb = 0.0;
                double fat = 0.0;
                await showDialog(
                  context: context,
                  builder:
                      (ctx) => AlertDialog(
                        title: Text(
                          AppLocalizations.of(context)!.caloriesAddIngredient,
                        ),
                        content: SingleChildScrollView(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              TextField(
                                onChanged: (v) => nom = v,
                                decoration: InputDecoration(
                                  labelText:
                                      AppLocalizations.of(
                                        context,
                                      )!.recipeIngredientName,
                                ),
                              ),
                              TextField(
                                onChanged: (v) => cal = int.tryParse(v) ?? 0,
                                keyboardType: TextInputType.number,
                                decoration: InputDecoration(
                                  labelText:
                                      '${AppLocalizations.of(context)!.calories} (kcal)',
                                ),
                              ),
                              TextField(
                                onChanged:
                                    (v) => pro = parseLocalizedDouble(v) ?? 0.0,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                decoration: const InputDecoration(
                                  labelText: 'Protéines (g) - optionnel',
                                ),
                              ),
                              TextField(
                                onChanged:
                                    (v) =>
                                        carb = parseLocalizedDouble(v) ?? 0.0,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                decoration: const InputDecoration(
                                  labelText: 'Glucides (g) - optionnel',
                                ),
                              ),
                              TextField(
                                onChanged:
                                    (v) => fat = parseLocalizedDouble(v) ?? 0.0,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                decoration: const InputDecoration(
                                  labelText: 'Lipides (g) - optionnel',
                                ),
                              ),
                            ],
                          ),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx),
                            child: Text(AppLocalizations.of(context)!.cancel),
                          ),
                          ElevatedButton(
                            onPressed: () {
                              if (nom.trim().isNotEmpty && cal > 0) {
                                setState(() {
                                  _ingredients.add(
                                    FoodEntry(
                                      name: nom.trim(),
                                      calories: cal,
                                      proteins: pro,
                                      carbs: carb,
                                      fats: fat,
                                      timestamp: DateTime.now(),
                                    ),
                                  );
                                });
                                Navigator.pop(ctx);
                              }
                            },
                            child: Text(
                              AppLocalizations.of(context)!.commonAdd,
                            ),
                          ),
                        ],
                      ),
                );
              },
              icon: const Icon(Icons.add),
              label: Text(AppLocalizations.of(context)!.caloriesAddIngredient),
            ),
          ),
        ],
      ),
    );
  }
}

class _MacroStat extends StatelessWidget {
  final String label;
  final String value;
  const _MacroStat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(
        value,
        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
      ),
      Text(label, style: const TextStyle(color: Colors.grey)),
    ],
  );
}

class ScoreCircle extends StatelessWidget {
  final double score;
  final String title;
  final bool isEnvironmental;
  final String? letterScore;

  const ScoreCircle({
    required this.score,
    required this.title,
    this.isEnvironmental = false,
    this.letterScore,
    super.key,
  });

  Color getScoreColor() {
    if (isEnvironmental) {
      if (score >= 80) return Colors.green.shade700;
      if (score >= 60) return Colors.lightGreen;
      if (score >= 40) return Colors.yellow.shade700;
      if (score >= 20) return Colors.orange.shade700;
      return Colors.red.shade700;
    } else {
      if (score >= 7.5) return Colors.green;
      if (score >= 5) return Colors.orange;
      return Colors.red;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          width: 90,
          height: 90,
          child: Stack(
            fit: StackFit.expand,
            children: [
              CircularProgressIndicator(
                value: isEnvironmental ? score / 100.0 : score / 10.0,
                strokeWidth: 8,
                backgroundColor: Colors.grey.shade300,
                valueColor: AlwaysStoppedAnimation<Color>(getScoreColor()),
              ),
              Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (isEnvironmental && letterScore != null)
                      Text(
                        letterScore!,
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: getScoreColor(),
                        ),
                      ),
                    Text(
                      isEnvironmental && letterScore != null
                          ? score.toStringAsFixed(0)
                          : score.toStringAsFixed(1),
                      style: TextStyle(
                        fontSize:
                            isEnvironmental && letterScore != null ? 18 : 28,
                        fontWeight: FontWeight.bold,
                        color: getScoreColor(),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          title,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

class _SliverAppBarDelegate extends SliverPersistentHeaderDelegate {
  _SliverAppBarDelegate(this._tabBar);
  final TabBar _tabBar;
  @override
  double get minExtent => _tabBar.preferredSize.height;
  @override
  double get maxExtent => _tabBar.preferredSize.height;
  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: _tabBar,
    );
  }

  @override
  bool shouldRebuild(_SliverAppBarDelegate oldDelegate) {
    return false;
  }
}

extension StringExtension on String {
  String capitalize() {
    if (isEmpty) return "";
    return "${this[0].toUpperCase()}${substring(1)}";
  }
}

// =============================================================================
// POPUP MODAL VIP (AVEC SÉLECTION MENSUEL / ANNUEL -20%)
// =============================================================================

class VipPaywallDialog extends StatefulWidget {
  final SubscriptionService subscriptionService;
  final VoidCallback onPurchaseSuccess;

  const VipPaywallDialog({
    super.key,
    required this.subscriptionService,
    required this.onPurchaseSuccess,
  });

  static Future<void> show(
    BuildContext context, {
    required SubscriptionService subscriptionService,
    required VoidCallback onPurchaseSuccess,
  }) async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder:
          (ctx) => VipPaywallDialog(
            subscriptionService: subscriptionService,
            onPurchaseSuccess: onPurchaseSuccess,
          ),
    );
  }

  @override
  State<VipPaywallDialog> createState() => _VipPaywallDialogState();
}

class _VipPaywallDialogState extends State<VipPaywallDialog> {
  Package? _monthlyPackage;
  Package? _annualPackage;
  String _selectedOption = 'yearly'; // 'yearly' sélectionné par défaut
  bool _isLoading = true;
  bool _isPurchasing = false;

  @override
  void initState() {
    super.initState();
    _loadOfferings();
  }

  Future<void> _loadOfferings() async {
    try {
      final offerings = await Purchases.getOfferings();
      if (offerings.current != null) {
        if (mounted) {
          setState(() {
            _monthlyPackage = offerings.current!.monthly;
            _annualPackage = offerings.current!.annual;
            _isLoading = false;
          });
        }
        return;
      }
    } catch (e) {
      debugPrint("Erreur chargement des offres RevenueCat: $e");
    }
    if (mounted) setState(() => _isLoading = false);
  }

  Future<void> _buySelected() async {
    final Package? packageToBuy =
        _selectedOption == 'yearly' ? _annualPackage : _monthlyPackage;
    if (packageToBuy == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context)!.subOfferUnavailable),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }

    setState(() => _isPurchasing = true);
    try {
      final purchaseResult = await Purchases.purchasePackage(packageToBuy);
      final CustomerInfo customerInfo = purchaseResult.customerInfo;

      final isVip =
          (customerInfo
                  .entitlements
                  .all[SubscriptionService.entitlementId]
                  ?.isActive ??
              false) ||
          customerInfo.entitlements.active.isNotEmpty;

      if (isVip) {
        await FirebaseAuth.instance.currentUser?.getIdToken(true);

        if (mounted) {
          Navigator.pop(context);
          widget.onPurchaseSuccess();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(AppLocalizations.of(context)!.subWelcomeVip),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context)!.paywallPurchasePending),
            backgroundColor: Colors.blueGrey,
          ),
        );
      }
    } on PlatformException catch (e) {
      final errorCode = PurchasesErrorHelper.getErrorCode(e);
      if (errorCode != PurchasesErrorCode.purchaseCancelledError) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                AppLocalizations.of(
                  context,
                )!.commonErrorWithDetails(e.message ?? e.code),
              ),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(
                context,
              )!.commonErrorWithDetails(e.toString()),
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isPurchasing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bool offeringsUnavailable =
        !_isLoading && _annualPackage == null && _monthlyPackage == null;

    final String monthlyPrice =
        _monthlyPackage?.storeProduct.priceString ?? "--";
    final String annualPrice = _annualPackage?.storeProduct.priceString ?? "--";
    final Package? activeSelectedPackage =
        _selectedOption == 'yearly' ? _annualPackage : _monthlyPackage;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1A1A1A) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
          // Barre de drag
          Container(
            width: 40,
            height: 4,
            margin: const EdgeInsets.only(bottom: 20),
            decoration: BoxDecoration(
              color: Colors.grey.shade400,
              borderRadius: BorderRadius.circular(2),
            ),
          ),

          // En-tête VIP
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.amber.shade100,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(
                  Icons.workspace_premium,
                  color: Colors.amber,
                  size: 32,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppLocalizations.of(context)!.subUpgradeVip,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      AppLocalizations.of(context)!.paywallSubtitle,
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Avantages clés
          _buildBenefitRow(
            Icons.auto_awesome,
            AppLocalizations.of(context)!.subFeatureUnlimitedPhoto,
          ),
          _buildBenefitRow(
            Icons.restaurant_menu,
            AppLocalizations.of(context)!.subFeatureWeeklyMenus,
          ),
          _buildBenefitRow(
            Icons.timer,
            AppLocalizations.of(context)!.subFeatureAdvancedFasting,
          ),
          _buildBenefitRow(
            Icons.fitness_center,
            AppLocalizations.of(context)!.activityAiPlanVipTitle,
          ),
          const SizedBox(height: 20),

          // CARTE OPTION 1 : ANNUEL (-20%) -> MISE EN VALEUR
          _buildPlanOption(
            id: 'yearly',
            title: AppLocalizations.of(context)!.subAnnual,
            price: _annualPackage != null ? annualPrice : "-",
            subtitle: AppLocalizations.of(context)!.subSave20AnnualSubtitle,
            badge: AppLocalizations.of(context)!.subSave20,
            badgeColor: Colors.deepOrange,
            isSelected: _selectedOption == 'yearly',
          ),
          const SizedBox(height: 10),

          // CARTE OPTION 2 : MENSUEL
          _buildPlanOption(
            id: 'monthly',
            title: AppLocalizations.of(context)!.subMonthly,
            price: _monthlyPackage != null ? monthlyPrice : "-",
            subtitle: AppLocalizations.of(context)!.subCancelAnytime,
            isSelected: _selectedOption == 'monthly',
          ),
          const SizedBox(height: 24),

          // Bouton d'action principal (ou Réessayer si offres indisponibles)
          if (offeringsUnavailable)
            SizedBox(
              width: double.infinity,
              height: 52,
              child: OutlinedButton.icon(
                onPressed: () {
                  setState(() => _isLoading = true);
                  _loadOfferings();
                },
                icon: const Icon(Icons.refresh),
                label: Text(
                  AppLocalizations.of(context)!.subOffersUnavailableRetry,
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                ),
                style: OutlinedButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            )
          else
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed:
                    (_isLoading ||
                            _isPurchasing ||
                            activeSelectedPackage == null)
                        ? null
                        : _buySelected,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.teal.shade700,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  elevation: 0,
                ),
                child:
                    (_isLoading || _isPurchasing)
                        ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                        : Text(
                          _selectedOption == 'yearly'
                              ? AppLocalizations.of(
                                context,
                              )!.subStartAnnualBtn(annualPrice)
                              : "${AppLocalizations.of(context)!.subMonthly} ($monthlyPrice)",
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
              ),
            ),
          const SizedBox(height: 10),
          // Mention légale obligatoire Google Play (renouvellement auto + annulation + usage équitable)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Text(
              '${AppLocalizations.of(context)!.paywallAutoRenewDisclosure}\n${AppLocalizations.of(context)!.paywallFairUseNote}',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 10.5,
                height: 1.35,
                color: Colors.grey.shade600,
              ),
            ),
          ),
          const SizedBox(height: 6),

          // Liens Légaux & Restaurer
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              TextButton(
                onPressed:
                    _isPurchasing
                        ? null
                        : () async {
                          final l10n = AppLocalizations.of(context)!;
                          final messenger = ScaffoldMessenger.of(context);
                          setState(() => _isPurchasing = true);
                          try {
                            final info = await Purchases.restorePurchases();
                            final restoredVip =
                                (info
                                        .entitlements
                                        .all[SubscriptionService.entitlementId]
                                        ?.isActive ??
                                    false) ||
                                info.entitlements.active.isNotEmpty;
                            if (restoredVip) {
                              await FirebaseAuth.instance.currentUser
                                  ?.getIdToken(true);
                              if (mounted) {
                                Navigator.pop(context);
                                widget.onPurchaseSuccess();
                                messenger.showSnackBar(
                                  SnackBar(
                                    content: Text(l10n.paywallRestoreSuccess),
                                    backgroundColor: Colors.green,
                                  ),
                                );
                              }
                            } else if (mounted) {
                              messenger.showSnackBar(
                                SnackBar(
                                  content: Text(l10n.paywallRestoreNone),
                                  backgroundColor: Colors.orange,
                                ),
                              );
                            }
                          } catch (e) {
                            if (mounted) {
                              messenger.showSnackBar(
                                SnackBar(
                                  content: Text(
                                    l10n.commonErrorWithDetails('$e'),
                                  ),
                                  backgroundColor: Colors.red,
                                ),
                              );
                            }
                          } finally {
                            if (mounted) setState(() => _isPurchasing = false);
                          }
                        },
                child: Text(
                  AppLocalizations.of(context)!.restorePurchases,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              const Text("•", style: TextStyle(color: Colors.grey)),
              TextButton(
                onPressed:
                    () => launchUrl(
                      Uri.parse('https://parrel.vercel.app/nutrizen/terms'),
                      mode: LaunchMode.externalApplication,
                    ),
                child: Text(
                  AppLocalizations.of(context)!.subTermsShort,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              const Text("•", style: TextStyle(color: Colors.grey)),
              TextButton(
                onPressed:
                    () => launchUrl(
                      Uri.parse('https://parrel.vercel.app/nutrizen/privacy'),
                      mode: LaunchMode.externalApplication,
                    ),
                child: Text(
                  AppLocalizations.of(context)!.paywallPrivacyLink,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
        ],
        ),
      ),
    );
  }

  Widget _buildBenefitRow(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        children: [
          Icon(icon, size: 18, color: Colors.teal),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 13))),
        ],
      ),
    );
  }

  Widget _buildPlanOption({
    required String id,
    required String title,
    required String price,
    required String subtitle,
    String? badge,
    Color? badgeColor,
    required bool isSelected,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return InkWell(
      onTap: () => setState(() => _selectedOption = id),
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color:
              isSelected
                  ? (isDark
                      ? Colors.teal.shade900.withValues(alpha: 0.3)
                      : Colors.teal.shade50)
                  : (isDark ? const Color(0xFF242424) : Colors.grey.shade100),
          border: Border.all(
            color: isSelected ? Colors.teal : Colors.transparent,
            width: 2,
          ),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Icon(
              isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
              color: isSelected ? Colors.teal : Colors.grey,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      if (badge != null) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: badgeColor ?? Colors.amber,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            badge,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
                ],
              ),
            ),
            Text(
              price,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 15,
                color: isSelected ? Colors.teal : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
