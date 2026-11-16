import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_cs.dart';
import 'app_localizations_da.dart';
import 'app_localizations_de.dart';
import 'app_localizations_el.dart';
import 'app_localizations_en.dart';
import 'app_localizations_es.dart';
import 'app_localizations_fi.dart';
import 'app_localizations_fr.dart';
import 'app_localizations_it.dart';
import 'app_localizations_nl.dart';
import 'app_localizations_no.dart';
import 'app_localizations_pl.dart';
import 'app_localizations_pt.dart';
import 'app_localizations_ro.dart';
import 'app_localizations_sv.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('cs'),
    Locale('da'),
    Locale('de'),
    Locale('el'),
    Locale('en'),
    Locale('es'),
    Locale('fi'),
    Locale('fr'),
    Locale('it'),
    Locale('nl'),
    Locale('no'),
    Locale('pl'),
    Locale('pt'),
    Locale('ro'),
    Locale('sv'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In fr, this message translates to:
  /// **'NutriZen'**
  String get appTitle;

  /// No description provided for @signIn.
  ///
  /// In fr, this message translates to:
  /// **'Se connecter'**
  String get signIn;

  /// No description provided for @signUp.
  ///
  /// In fr, this message translates to:
  /// **'Créer un compte'**
  String get signUp;

  /// No description provided for @email.
  ///
  /// In fr, this message translates to:
  /// **'Adresse E-mail'**
  String get email;

  /// No description provided for @password.
  ///
  /// In fr, this message translates to:
  /// **'Mot de passe'**
  String get password;

  /// No description provided for @dashboard.
  ///
  /// In fr, this message translates to:
  /// **'Tableau de Bord'**
  String get dashboard;

  /// No description provided for @calories.
  ///
  /// In fr, this message translates to:
  /// **'Calories'**
  String get calories;

  /// No description provided for @fasting.
  ///
  /// In fr, this message translates to:
  /// **'Jeûne'**
  String get fasting;

  /// No description provided for @activities.
  ///
  /// In fr, this message translates to:
  /// **'Activités'**
  String get activities;

  /// No description provided for @evolution.
  ///
  /// In fr, this message translates to:
  /// **'Évolution'**
  String get evolution;

  /// No description provided for @scanHistory.
  ///
  /// In fr, this message translates to:
  /// **'Historique Scans'**
  String get scanHistory;

  /// No description provided for @menuPlanning.
  ///
  /// In fr, this message translates to:
  /// **'Menus & IA'**
  String get menuPlanning;

  /// No description provided for @subscription.
  ///
  /// In fr, this message translates to:
  /// **'Abonnement'**
  String get subscription;

  /// No description provided for @social.
  ///
  /// In fr, this message translates to:
  /// **'Social & Défis'**
  String get social;

  /// No description provided for @scanProduct.
  ///
  /// In fr, this message translates to:
  /// **'Scanner un produit'**
  String get scanProduct;

  /// No description provided for @save.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrer'**
  String get save;

  /// No description provided for @cancel.
  ///
  /// In fr, this message translates to:
  /// **'Annuler'**
  String get cancel;

  /// No description provided for @delete.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer'**
  String get delete;

  /// No description provided for @confirm.
  ///
  /// In fr, this message translates to:
  /// **'Confirmer'**
  String get confirm;

  /// No description provided for @weight.
  ///
  /// In fr, this message translates to:
  /// **'Poids'**
  String get weight;

  /// No description provided for @height.
  ///
  /// In fr, this message translates to:
  /// **'Taille'**
  String get height;

  /// No description provided for @age.
  ///
  /// In fr, this message translates to:
  /// **'Âge'**
  String get age;

  /// No description provided for @gender.
  ///
  /// In fr, this message translates to:
  /// **'Genre'**
  String get gender;

  /// No description provided for @streak.
  ///
  /// In fr, this message translates to:
  /// **'Série'**
  String get streak;

  /// No description provided for @badges.
  ///
  /// In fr, this message translates to:
  /// **'Trophées & Badges'**
  String get badges;

  /// No description provided for @premiumActive.
  ///
  /// In fr, this message translates to:
  /// **'Premium Actif'**
  String get premiumActive;

  /// No description provided for @freeTier.
  ///
  /// In fr, this message translates to:
  /// **'Version Gratuite'**
  String get freeTier;

  /// No description provided for @netCalories.
  ///
  /// In fr, this message translates to:
  /// **'Total Net'**
  String get netCalories;

  /// No description provided for @caloriesBurned.
  ///
  /// In fr, this message translates to:
  /// **'Calories brûlées'**
  String get caloriesBurned;

  /// No description provided for @waterConsumption.
  ///
  /// In fr, this message translates to:
  /// **'Consommation d\'eau'**
  String get waterConsumption;

  /// No description provided for @onboardingLetsTalk.
  ///
  /// In fr, this message translates to:
  /// **'Parlons de vous...'**
  String get onboardingLetsTalk;

  /// No description provided for @onboardingAgeQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Quel âge avez-vous ?'**
  String get onboardingAgeQuestion;

  /// No description provided for @onboardingAgeInvalid.
  ///
  /// In fr, this message translates to:
  /// **'Âge invalide'**
  String get onboardingAgeInvalid;

  /// No description provided for @onboardingAgeMinError.
  ///
  /// In fr, this message translates to:
  /// **'NutriZen est réservé aux personnes de 16 ans et plus.'**
  String get onboardingAgeMinError;

  /// No description provided for @onboardingWeightQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Votre poids actuel ?'**
  String get onboardingWeightQuestion;

  /// No description provided for @onboardingWeightInvalid.
  ///
  /// In fr, this message translates to:
  /// **'Poids invalide'**
  String get onboardingWeightInvalid;

  /// No description provided for @onboardingHeightQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Votre taille ?'**
  String get onboardingHeightQuestion;

  /// No description provided for @onboardingHeightInvalid.
  ///
  /// In fr, this message translates to:
  /// **'Taille invalide'**
  String get onboardingHeightInvalid;

  /// No description provided for @onboardingBodyFatQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Quel est votre pourcentage de masse grasse ? (Optionnel)'**
  String get onboardingBodyFatQuestion;

  /// No description provided for @onboardingBodyFatHint.
  ///
  /// In fr, this message translates to:
  /// **'Ex: 15.5'**
  String get onboardingBodyFatHint;

  /// No description provided for @onboardingBodyFatInvalid.
  ///
  /// In fr, this message translates to:
  /// **'Pourcentage invalide (1 - 70)'**
  String get onboardingBodyFatInvalid;

  /// No description provided for @onboardingBodyFatExpl.
  ///
  /// In fr, this message translates to:
  /// **'Vous pouvez l\'estimer avec la méthode de l\'US Navy ou le laisser vide.'**
  String get onboardingBodyFatExpl;

  /// No description provided for @onboardingUsNavyBtn.
  ///
  /// In fr, this message translates to:
  /// **'Estimer via méthode US Navy'**
  String get onboardingUsNavyBtn;

  /// No description provided for @onboardingActivityQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Quel est votre niveau d\'activité ?'**
  String get onboardingActivityQuestion;

  /// No description provided for @onboardingPhysicalConditionQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Quelle est votre condition physique ?'**
  String get onboardingPhysicalConditionQuestion;

  /// No description provided for @onboardingMainGoalQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Quel est votre objectif principal ?'**
  String get onboardingMainGoalQuestion;

  /// No description provided for @onboardingTargetWeightQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Quel est votre poids cible ?'**
  String get onboardingTargetWeightQuestion;

  /// No description provided for @onboardingTargetWeightGainQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Quel poids visez-vous (muscle inclus) ?'**
  String get onboardingTargetWeightGainQuestion;

  /// No description provided for @onboardingTargetWeightInvalid.
  ///
  /// In fr, this message translates to:
  /// **'Poids invalide'**
  String get onboardingTargetWeightInvalid;

  /// No description provided for @onboardingTargetWeightLoseError.
  ///
  /// In fr, this message translates to:
  /// **'Le poids cible doit être inférieur au poids actuel.'**
  String get onboardingTargetWeightLoseError;

  /// No description provided for @onboardingTargetWeightGainError.
  ///
  /// In fr, this message translates to:
  /// **'Le poids cible doit être supérieur au poids actuel.'**
  String get onboardingTargetWeightGainError;

  /// No description provided for @onboardingDietQualityQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Qualité de votre alimentation ?'**
  String get onboardingDietQualityQuestion;

  /// No description provided for @onboardingWaterIntakeQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Combien d\'eau buvez-vous par jour ?'**
  String get onboardingWaterIntakeQuestion;

  /// No description provided for @onboardingSleepHoursQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Combien d\'heures dormez-vous par nuit ?'**
  String get onboardingSleepHoursQuestion;

  /// No description provided for @onboardingStressLevelQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Votre niveau de stress général ?'**
  String get onboardingStressLevelQuestion;

  /// No description provided for @onboardingMotivationQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Votre motivation principale ?'**
  String get onboardingMotivationQuestion;

  /// No description provided for @onboardingCookingQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Aimez-vous cuisiner ?'**
  String get onboardingCookingQuestion;

  /// No description provided for @onboardingCookingFrequencyQuestion.
  ///
  /// In fr, this message translates to:
  /// **'À quelle fréquence cuisinez-vous ?'**
  String get onboardingCookingFrequencyQuestion;

  /// No description provided for @onboardingGymModeQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Lieu d\'entraînement principal ?'**
  String get onboardingGymModeQuestion;

  /// No description provided for @onboardingHomeEquipmentQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Quel matériel avez-vous à la maison ?'**
  String get onboardingHomeEquipmentQuestion;

  /// No description provided for @onboardingSportsPreferencesQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Vos préférences sportives'**
  String get onboardingSportsPreferencesQuestion;

  /// No description provided for @onboardingLikedSportsLabel.
  ///
  /// In fr, this message translates to:
  /// **'Sports que vous aimez (ex: Vélo, Musculation)'**
  String get onboardingLikedSportsLabel;

  /// No description provided for @onboardingDislikedSportsLabel.
  ///
  /// In fr, this message translates to:
  /// **'Sports que vous détestez (ex: Course à pied)'**
  String get onboardingDislikedSportsLabel;

  /// No description provided for @onboardingFastingExperienceQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Votre expérience avec le jeûne ?'**
  String get onboardingFastingExperienceQuestion;

  /// No description provided for @onboardingDietaryPreferencesQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Avez-vous des préférences alimentaires ?'**
  String get onboardingDietaryPreferencesQuestion;

  /// No description provided for @onboardingHealthConditionsQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Avez-vous des conditions de santé à noter ?'**
  String get onboardingHealthConditionsQuestion;

  /// No description provided for @onboardingNext.
  ///
  /// In fr, this message translates to:
  /// **'Suivant'**
  String get onboardingNext;

  /// No description provided for @onboardingFinishAndCreate.
  ///
  /// In fr, this message translates to:
  /// **'Terminer et créer mon compte'**
  String get onboardingFinishAndCreate;

  /// No description provided for @onboardingAlreadyHaveAccount.
  ///
  /// In fr, this message translates to:
  /// **'J\'ai déjà un compte, me connecter'**
  String get onboardingAlreadyHaveAccount;

  /// No description provided for @genderMale.
  ///
  /// In fr, this message translates to:
  /// **'Homme'**
  String get genderMale;

  /// No description provided for @genderFemale.
  ///
  /// In fr, this message translates to:
  /// **'Femme'**
  String get genderFemale;

  /// No description provided for @genderOther.
  ///
  /// In fr, this message translates to:
  /// **'Autre'**
  String get genderOther;

  /// No description provided for @activitySedentary.
  ///
  /// In fr, this message translates to:
  /// **'Sédentaire'**
  String get activitySedentary;

  /// No description provided for @activityLight.
  ///
  /// In fr, this message translates to:
  /// **'Léger'**
  String get activityLight;

  /// No description provided for @activityModerate.
  ///
  /// In fr, this message translates to:
  /// **'Modéré'**
  String get activityModerate;

  /// No description provided for @activityActive.
  ///
  /// In fr, this message translates to:
  /// **'Actif'**
  String get activityActive;

  /// No description provided for @activityVeryActive.
  ///
  /// In fr, this message translates to:
  /// **'Très actif'**
  String get activityVeryActive;

  /// No description provided for @condSlim.
  ///
  /// In fr, this message translates to:
  /// **'Mince'**
  String get condSlim;

  /// No description provided for @condSlightlyMuscular.
  ///
  /// In fr, this message translates to:
  /// **'Légèrement musclé(e)'**
  String get condSlightlyMuscular;

  /// No description provided for @condMuscular.
  ///
  /// In fr, this message translates to:
  /// **'Musclé(e)'**
  String get condMuscular;

  /// No description provided for @condOverweight.
  ///
  /// In fr, this message translates to:
  /// **'En surpoids'**
  String get condOverweight;

  /// No description provided for @condObese.
  ///
  /// In fr, this message translates to:
  /// **'Obèse'**
  String get condObese;

  /// No description provided for @goalLose.
  ///
  /// In fr, this message translates to:
  /// **'Perdre du poids'**
  String get goalLose;

  /// No description provided for @goalGain.
  ///
  /// In fr, this message translates to:
  /// **'Prendre du muscle'**
  String get goalGain;

  /// No description provided for @goalMaintain.
  ///
  /// In fr, this message translates to:
  /// **'Maintenir mon poids'**
  String get goalMaintain;

  /// No description provided for @dietHealthy.
  ///
  /// In fr, this message translates to:
  /// **'Plutôt saine'**
  String get dietHealthy;

  /// No description provided for @dietMedium.
  ///
  /// In fr, this message translates to:
  /// **'Assez variable'**
  String get dietMedium;

  /// No description provided for @dietPoor.
  ///
  /// In fr, this message translates to:
  /// **'Peu équilibrée'**
  String get dietPoor;

  /// No description provided for @waterLess1L.
  ///
  /// In fr, this message translates to:
  /// **'Moins de 1L'**
  String get waterLess1L;

  /// No description provided for @water1To2L.
  ///
  /// In fr, this message translates to:
  /// **'Entre 1L et 2L'**
  String get water1To2L;

  /// No description provided for @waterMore2L.
  ///
  /// In fr, this message translates to:
  /// **'Plus de 2L'**
  String get waterMore2L;

  /// No description provided for @sleepUnder5h.
  ///
  /// In fr, this message translates to:
  /// **'Moins de 5h'**
  String get sleepUnder5h;

  /// No description provided for @sleep5to6h.
  ///
  /// In fr, this message translates to:
  /// **'5-6 heures'**
  String get sleep5to6h;

  /// No description provided for @sleep7to8h.
  ///
  /// In fr, this message translates to:
  /// **'7-8 heures'**
  String get sleep7to8h;

  /// No description provided for @sleepOver8h.
  ///
  /// In fr, this message translates to:
  /// **'Plus de 8h'**
  String get sleepOver8h;

  /// No description provided for @stressLow.
  ///
  /// In fr, this message translates to:
  /// **'Faible'**
  String get stressLow;

  /// No description provided for @stressModerate.
  ///
  /// In fr, this message translates to:
  /// **'Modéré'**
  String get stressModerate;

  /// No description provided for @stressHigh.
  ///
  /// In fr, this message translates to:
  /// **'Élevé'**
  String get stressHigh;

  /// No description provided for @motivationHealth.
  ///
  /// In fr, this message translates to:
  /// **'Améliorer ma santé'**
  String get motivationHealth;

  /// No description provided for @motivationAesthetics.
  ///
  /// In fr, this message translates to:
  /// **'Améliorer mon apparence'**
  String get motivationAesthetics;

  /// No description provided for @motivationPerformance.
  ///
  /// In fr, this message translates to:
  /// **'Augmenter mes performances'**
  String get motivationPerformance;

  /// No description provided for @cookLove.
  ///
  /// In fr, this message translates to:
  /// **'J\'adore ça !'**
  String get cookLove;

  /// No description provided for @cookLike.
  ///
  /// In fr, this message translates to:
  /// **'Ça va, de temps en temps'**
  String get cookLike;

  /// No description provided for @cookDislike.
  ///
  /// In fr, this message translates to:
  /// **'Pas vraiment, je préfère la simplicité'**
  String get cookDislike;

  /// No description provided for @cookFreqDaily.
  ///
  /// In fr, this message translates to:
  /// **'Tous les jours'**
  String get cookFreqDaily;

  /// No description provided for @cookFreqFewTimes.
  ///
  /// In fr, this message translates to:
  /// **'Quelques fois par semaine'**
  String get cookFreqFewTimes;

  /// No description provided for @cookFreqWeekends.
  ///
  /// In fr, this message translates to:
  /// **'Le week-end uniquement'**
  String get cookFreqWeekends;

  /// No description provided for @cookFreqRarely.
  ///
  /// In fr, this message translates to:
  /// **'Très rarement'**
  String get cookFreqRarely;

  /// No description provided for @gymModeGym.
  ///
  /// In fr, this message translates to:
  /// **'À la salle de sport (Machines)'**
  String get gymModeGym;

  /// No description provided for @gymModeHome.
  ///
  /// In fr, this message translates to:
  /// **'À la maison / Dehors'**
  String get gymModeHome;

  /// No description provided for @fastingBeginner.
  ///
  /// In fr, this message translates to:
  /// **'Débutant(e)'**
  String get fastingBeginner;

  /// No description provided for @fastingIntermediate.
  ///
  /// In fr, this message translates to:
  /// **'Intermédiaire'**
  String get fastingIntermediate;

  /// No description provided for @fastingExpert.
  ///
  /// In fr, this message translates to:
  /// **'Expérimenté(e)'**
  String get fastingExpert;

  /// No description provided for @dailyRecap.
  ///
  /// In fr, this message translates to:
  /// **'Récapitulatif Quotidien'**
  String get dailyRecap;

  /// No description provided for @dailyChallenge.
  ///
  /// In fr, this message translates to:
  /// **'Défi du Jour IA'**
  String get dailyChallenge;

  /// No description provided for @weeklyExpenditure.
  ///
  /// In fr, this message translates to:
  /// **'Dépense Énergétique Hebdomadaire'**
  String get weeklyExpenditure;

  /// No description provided for @nutritionalProgress.
  ///
  /// In fr, this message translates to:
  /// **'Progression Nutritionnelle'**
  String get nutritionalProgress;

  /// No description provided for @macronutrients.
  ///
  /// In fr, this message translates to:
  /// **'Macronutriments'**
  String get macronutrients;

  /// No description provided for @proteins.
  ///
  /// In fr, this message translates to:
  /// **'Protéines'**
  String get proteins;

  /// No description provided for @carbs.
  ///
  /// In fr, this message translates to:
  /// **'Glucides'**
  String get carbs;

  /// No description provided for @fats.
  ///
  /// In fr, this message translates to:
  /// **'Lipides'**
  String get fats;

  /// No description provided for @water.
  ///
  /// In fr, this message translates to:
  /// **'Eau'**
  String get water;

  /// No description provided for @consumed.
  ///
  /// In fr, this message translates to:
  /// **'ingérés'**
  String get consumed;

  /// No description provided for @burned.
  ///
  /// In fr, this message translates to:
  /// **'brûlés'**
  String get burned;

  /// No description provided for @onTarget.
  ///
  /// In fr, this message translates to:
  /// **'sur'**
  String get onTarget;

  /// No description provided for @fastingActive.
  ///
  /// In fr, this message translates to:
  /// **'Jeûne en cours'**
  String get fastingActive;

  /// No description provided for @fastingEnded.
  ///
  /// In fr, this message translates to:
  /// **'Jeûne terminé'**
  String get fastingEnded;

  /// No description provided for @startFast.
  ///
  /// In fr, this message translates to:
  /// **'Démarrer un jeûne'**
  String get startFast;

  /// No description provided for @endFast.
  ///
  /// In fr, this message translates to:
  /// **'Terminer le jeûne'**
  String get endFast;

  /// No description provided for @fastingPlan.
  ///
  /// In fr, this message translates to:
  /// **'Programme de jeûne'**
  String get fastingPlan;

  /// No description provided for @anabolism.
  ///
  /// In fr, this message translates to:
  /// **'Anabolisme'**
  String get anabolism;

  /// No description provided for @catabolism.
  ///
  /// In fr, this message translates to:
  /// **'Catabolisme'**
  String get catabolism;

  /// No description provided for @ketosis.
  ///
  /// In fr, this message translates to:
  /// **'Cétose'**
  String get ketosis;

  /// No description provided for @autophagy.
  ///
  /// In fr, this message translates to:
  /// **'Autophagie'**
  String get autophagy;

  /// No description provided for @fastingCircadian.
  ///
  /// In fr, this message translates to:
  /// **'Le Circadien'**
  String get fastingCircadian;

  /// No description provided for @fastingProgressive.
  ///
  /// In fr, this message translates to:
  /// **'Douce Progression'**
  String get fastingProgressive;

  /// No description provided for @fastingWarrior.
  ///
  /// In fr, this message translates to:
  /// **'Le Guerrier'**
  String get fastingWarrior;

  /// No description provided for @generateMenuAI.
  ///
  /// In fr, this message translates to:
  /// **'Générer un menu avec l\'IA'**
  String get generateMenuAI;

  /// No description provided for @groceryList.
  ///
  /// In fr, this message translates to:
  /// **'Voir ma liste de courses'**
  String get groceryList;

  /// No description provided for @prepTime.
  ///
  /// In fr, this message translates to:
  /// **'Temps de préparation'**
  String get prepTime;

  /// No description provided for @utensils.
  ///
  /// In fr, this message translates to:
  /// **'Ustensiles'**
  String get utensils;

  /// No description provided for @recipeInstructions.
  ///
  /// In fr, this message translates to:
  /// **'Instructions de la recette'**
  String get recipeInstructions;

  /// No description provided for @exerciseLibrary.
  ///
  /// In fr, this message translates to:
  /// **'Bibliothèque d\'Exercices'**
  String get exerciseLibrary;

  /// No description provided for @durationMinutes.
  ///
  /// In fr, this message translates to:
  /// **'Durée (minutes)'**
  String get durationMinutes;

  /// No description provided for @intensity.
  ///
  /// In fr, this message translates to:
  /// **'Intensité'**
  String get intensity;

  /// No description provided for @intensityLow.
  ///
  /// In fr, this message translates to:
  /// **'Faible'**
  String get intensityLow;

  /// No description provided for @intensityMedium.
  ///
  /// In fr, this message translates to:
  /// **'Moyenne'**
  String get intensityMedium;

  /// No description provided for @intensityHigh.
  ///
  /// In fr, this message translates to:
  /// **'Élevée'**
  String get intensityHigh;

  /// No description provided for @caloriesBurnedOptional.
  ///
  /// In fr, this message translates to:
  /// **'Calories brûlées (optionnel)'**
  String get caloriesBurnedOptional;

  /// No description provided for @addActivity.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter l\'activité'**
  String get addActivity;

  /// No description provided for @instructions.
  ///
  /// In fr, this message translates to:
  /// **'Instructions'**
  String get instructions;

  /// No description provided for @equipment.
  ///
  /// In fr, this message translates to:
  /// **'Matériel'**
  String get equipment;

  /// No description provided for @iFinished.
  ///
  /// In fr, this message translates to:
  /// **'J\'ai terminé'**
  String get iFinished;

  /// No description provided for @newDuel.
  ///
  /// In fr, this message translates to:
  /// **'Nouveau Duel'**
  String get newDuel;

  /// No description provided for @duelOpponent.
  ///
  /// In fr, this message translates to:
  /// **'Adversaire'**
  String get duelOpponent;

  /// No description provided for @duelWager.
  ///
  /// In fr, this message translates to:
  /// **'Gage'**
  String get duelWager;

  /// No description provided for @duelLoserPaysCoffee.
  ///
  /// In fr, this message translates to:
  /// **'Le perdant paie le café !'**
  String get duelLoserPaysCoffee;

  /// No description provided for @friendsFeed.
  ///
  /// In fr, this message translates to:
  /// **'Flux d\'actualité des amis'**
  String get friendsFeed;

  /// No description provided for @rankings.
  ///
  /// In fr, this message translates to:
  /// **'Classements'**
  String get rankings;

  /// No description provided for @accept.
  ///
  /// In fr, this message translates to:
  /// **'Accepter'**
  String get accept;

  /// No description provided for @decline.
  ///
  /// In fr, this message translates to:
  /// **'Refuser'**
  String get decline;

  /// No description provided for @report.
  ///
  /// In fr, this message translates to:
  /// **'Signaler'**
  String get report;

  /// No description provided for @block.
  ///
  /// In fr, this message translates to:
  /// **'Bloquer'**
  String get block;

  /// No description provided for @rankRecruit.
  ///
  /// In fr, this message translates to:
  /// **'Recrue'**
  String get rankRecruit;

  /// No description provided for @rankBeginner.
  ///
  /// In fr, this message translates to:
  /// **'Débutant'**
  String get rankBeginner;

  /// No description provided for @rankRegular.
  ///
  /// In fr, this message translates to:
  /// **'Habitué(e)'**
  String get rankRegular;

  /// No description provided for @rankAthlete.
  ///
  /// In fr, this message translates to:
  /// **'Athlète'**
  String get rankAthlete;

  /// No description provided for @rankChampion.
  ///
  /// In fr, this message translates to:
  /// **'Champion(ne)'**
  String get rankChampion;

  /// No description provided for @rankElite.
  ///
  /// In fr, this message translates to:
  /// **'Élite'**
  String get rankElite;

  /// No description provided for @rankLegend.
  ///
  /// In fr, this message translates to:
  /// **'Légende'**
  String get rankLegend;

  /// No description provided for @upgradePremium.
  ///
  /// In fr, this message translates to:
  /// **'Passer au Premium !'**
  String get upgradePremium;

  /// No description provided for @restorePurchases.
  ///
  /// In fr, this message translates to:
  /// **'Restaurer les achats'**
  String get restorePurchases;

  /// No description provided for @termsOfService.
  ///
  /// In fr, this message translates to:
  /// **'Conditions Générales d\'Utilisation'**
  String get termsOfService;

  /// No description provided for @privacyPolicy.
  ///
  /// In fr, this message translates to:
  /// **'Politique de Confidentialité'**
  String get privacyPolicy;

  /// No description provided for @deleteAccount.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer définitivement mon compte'**
  String get deleteAccount;

  /// No description provided for @logout.
  ///
  /// In fr, this message translates to:
  /// **'Déconnexion'**
  String get logout;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>[
    'cs',
    'da',
    'de',
    'el',
    'en',
    'es',
    'fi',
    'fr',
    'it',
    'nl',
    'no',
    'pl',
    'pt',
    'ro',
    'sv',
  ].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'cs':
      return AppLocalizationsCs();
    case 'da':
      return AppLocalizationsDa();
    case 'de':
      return AppLocalizationsDe();
    case 'el':
      return AppLocalizationsEl();
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
    case 'fi':
      return AppLocalizationsFi();
    case 'fr':
      return AppLocalizationsFr();
    case 'it':
      return AppLocalizationsIt();
    case 'nl':
      return AppLocalizationsNl();
    case 'no':
      return AppLocalizationsNo();
    case 'pl':
      return AppLocalizationsPl();
    case 'pt':
      return AppLocalizationsPt();
    case 'ro':
      return AppLocalizationsRo();
    case 'sv':
      return AppLocalizationsSv();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
