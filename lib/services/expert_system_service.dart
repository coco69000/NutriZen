import 'notification_service.dart';
import 'long_term_memory_service.dart';

class ExpertSystemService {
  final NotificationService _notificationService;
  final LongTermMemoryService _memoryService;

  ExpertSystemService(this._notificationService, this._memoryService);

  // 1. Conseil bien-être après un repas riche en glucides
  Future<void> analyzeMealForSpike(double carbsGrams) async {
    if (carbsGrams > 70.0) {
      final bool adviceAlreadyGiven =
          await _memoryService.hasReceivedAdviceRecently('carb_spike_walk');

      if (!adviceAlreadyGiven) {
        await _notificationService.showInstantNotification(
          id: 1,
          title: "Astuce Énergie 🚶",
          body:
              "Ce repas est riche en glucides. Une marche de 15 minutes peut vous aider à garder une énergie stable.",
        );
        await _memoryService.recordAdvice('carb_spike_walk');
      }
    }
  }

  // 2. Conseil récupération après activité intense
  Future<void> adjustFastingWindow(bool isIntenseWorkoutScheduled) async {
    if (isIntenseWorkoutScheduled) {
      final bool accepted =
          await _memoryService.hasUserAcceptedAdvice('adjust_fasting_workout');

      if (accepted ||
          !(await _memoryService.hasReceivedAdviceRecently('adjust_fasting_workout'))) {
        await _notificationService.showInstantNotification(
          id: 4,
          title: "Récupération & Jeûne ⏱️",
          body:
              "Activité intense enregistrée. Pensez à bien vous hydrater et à privilégier les protéines lors de votre prochaine fenêtre alimentaire.",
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
        await _notificationService.showInstantNotification(
          id: 5,
          title: "Anticipez le week-end ! 🍕",
          body:
              "Le vendredi soir est souvent plus tentant. Jetez un œil à vos idées de recettes équilibrées pour vous faire plaisir sereinement.",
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
      final bool alreadyAdvised = await _memoryService
          .hasReceivedAdviceRecently('diet_break_advice', thresholdHours: 72);
      if (!alreadyAdvised) {
        await _notificationService.showInstantNotification(
          id: 10,
          title: "Période de stagnation détectée 🛑",
          body:
              "Votre poids semble stable malgré votre déficit. Une courte pause au maintien calorique (5 à 7 jours) peut aider votre organisme à souffler.",
        );
        await _memoryService.recordAdvice('diet_break_advice');
      }
      return "Stagnation détectée : prévoyez 5 à 7 jours au maintien calorique pour retrouver de l'élan (hors avis médical).";
    }
    return null;
  }

  /// 5. Intelligence comportementale : sommeil & vendredi soir
  Future<void> evaluateBehavioralRisk({required int sleepHours}) async {
    final now = DateTime.now();

    if (sleepHours < 6) {
      final bool notified = await _memoryService
          .hasReceivedAdviceRecently('sleep_craving_alert', thresholdHours: 12);
      if (!notified) {
        await _notificationService.showInstantNotification(
          id: 21,
          title: "Sommeil & Appétit ⚡",
          body:
              "Avec moins de 6h de sommeil, les envies de grignotage sont plus fréquentes. Privilégiez les protéines et les fibres aujourd'hui !",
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
          title: "Anticipez votre soirée ! 🍕",
          body:
              "Le vendredi soir est propice aux excès. Découvrez nos recettes réconfortantes et équilibrées dans l'onglet Menus & IA !",
        );
        await _memoryService.recordAdvice('friday_craving_alert');
      }
    }
  }
}
