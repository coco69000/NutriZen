import 'dart:ui';
import '../l10n/app_localizations.dart';
import 'notification_service.dart';
import 'long_term_memory_service.dart';

class ExpertSystemService {
  final NotificationService _notificationService;
  final LongTermMemoryService _memoryService;

  ExpertSystemService(this._notificationService, this._memoryService);

  AppLocalizations _l10n() {
    final deviceLocale = PlatformDispatcher.instance.locale;
    final matched = AppLocalizations.supportedLocales.firstWhere(
      (l) => l.languageCode == deviceLocale.languageCode,
      orElse: () => const Locale('en'),
    );
    return lookupAppLocalizations(matched);
  }

  // 1. Conseil bien-être après un repas riche en glucides
  Future<void> analyzeMealForSpike(double carbsGrams) async {
    if (carbsGrams > 75.0) {
      final bool adviceAlreadyGiven = await _memoryService
          .hasReceivedAdviceRecently('carb_spike_walk', thresholdHours: 12);

      if (!adviceAlreadyGiven) {
        final l10n = _l10n();
        await _notificationService.showInstantNotification(
          id: 1,
          title: l10n.notifCarbSpikeTitle,
          body: l10n.notifCarbSpikeBody,
        );
        await _memoryService.recordAdvice('carb_spike_walk');
      }
    }
  }

  // 2. Conseil récupération après activité intense (toujours soumis au cooldown 24h)
  Future<void> adjustFastingWindow(bool isIntenseWorkoutScheduled) async {
    if (isIntenseWorkoutScheduled) {
      final bool recentlySent = await _memoryService.hasReceivedAdviceRecently(
        'adjust_fasting_workout',
        thresholdHours: 24,
      );

      if (!recentlySent) {
        final l10n = _l10n();
        await _notificationService.showInstantNotification(
          id: 4,
          title: l10n.notifRecoveryFastTitle,
          body: l10n.notifRecoveryFastBody,
        );
        await _memoryService.recordAdvice('adjust_fasting_workout');
      }
    }
  }

  // 3. Prévention du vendredi après-midi
  Future<void> predictiveCravingSupport() async {
    final now = DateTime.now();
    if (now.weekday == DateTime.friday && now.hour >= 14 && now.hour <= 17) {
      final bool usuallyOvereats = await _memoryService.doesOvereatOnFridays();
      final bool alreadySent = await _memoryService.hasReceivedAdviceRecently(
          'friday_craving_predictive',
          thresholdHours: 24);

      if (usuallyOvereats && !alreadySent) {
        final l10n = _l10n();
        await _notificationService.showInstantNotification(
          id: 5,
          title: l10n.notifFridayPredictTitle,
          body: l10n.notifFridayPredictBody,
        );
        await _memoryService.recordAdvice('friday_craving_predictive');
      }
    }
  }

  /// 4. Détection de plateau pondéral
  Future<String?> evaluateMetabolicAdaptationDetailed({
    required List<double> recentWeights,
    required double averageCaloricDeficit,
  }) async {
    if (recentWeights.length < 3) return null;

    final double totalWeightLoss = recentWeights.first - recentWeights.last;

    if (averageCaloricDeficit < -350 && totalWeightLoss.abs() <= 0.2) {
      final l10n = _l10n();
      final bool alreadyAdvised = await _memoryService
          .hasReceivedAdviceRecently('diet_break_advice', thresholdHours: 72);
      if (!alreadyAdvised) {
        await _notificationService.showInstantNotification(
          id: 10,
          title: l10n.notifPlateauTitle,
          body: l10n.notifPlateauBody,
        );
        await _memoryService.recordAdvice('diet_break_advice');
      }
      return l10n.notifPlateauReturn;
    }
    return null;
  }

  /// 5. Intelligence comportementale : sommeil & vendredi soir
  Future<void> evaluateBehavioralRisk({required int sleepHours}) async {
    final now = DateTime.now();
    final l10n = _l10n();

    // Ne pas déclencher d'alerte si le sommeil n'est pas encore renseigné (0h)
    if (sleepHours > 0 && sleepHours < 6) {
      final bool notified = await _memoryService
          .hasReceivedAdviceRecently('sleep_craving_alert', thresholdHours: 24);
      if (!notified) {
        await _notificationService.showInstantNotification(
          id: 21,
          title: l10n.notifSleepCravingTitle,
          body: l10n.notifSleepCravingBody,
        );
        await _memoryService.recordAdvice('sleep_craving_alert');
      }
    }

    if (now.weekday == DateTime.friday && now.hour >= 17 && now.hour <= 19) {
      final bool alreadySent = await _memoryService
          .hasReceivedAdviceRecently('friday_craving_alert', thresholdHours: 24);
      if (!alreadySent) {
        await _notificationService.showInstantNotification(
          id: 22,
          title: l10n.notifFridayEveningTitle,
          body: l10n.notifFridayEveningBody,
        );
        await _memoryService.recordAdvice('friday_craving_alert');
      }
    }
  }
}
