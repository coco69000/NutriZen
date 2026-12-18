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
import 'app_localizations_ja.dart';
import 'app_localizations_ko.dart';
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
    Locale('ja'),
    Locale('ko'),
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

  /// No description provided for @commonAdd.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter'**
  String get commonAdd;

  /// No description provided for @commonClose.
  ///
  /// In fr, this message translates to:
  /// **'Fermer'**
  String get commonClose;

  /// No description provided for @commonContinue.
  ///
  /// In fr, this message translates to:
  /// **'Continuer'**
  String get commonContinue;

  /// No description provided for @commonSend.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer'**
  String get commonSend;

  /// No description provided for @commonValidate.
  ///
  /// In fr, this message translates to:
  /// **'Valider'**
  String get commonValidate;

  /// No description provided for @commonValidateAndContinue.
  ///
  /// In fr, this message translates to:
  /// **'Valider et continuer'**
  String get commonValidateAndContinue;

  /// No description provided for @commonLater.
  ///
  /// In fr, this message translates to:
  /// **'Plus tard'**
  String get commonLater;

  /// No description provided for @commonStart.
  ///
  /// In fr, this message translates to:
  /// **'Démarrer'**
  String get commonStart;

  /// No description provided for @commonRetry.
  ///
  /// In fr, this message translates to:
  /// **'Réessayer'**
  String get commonRetry;

  /// No description provided for @commonAll.
  ///
  /// In fr, this message translates to:
  /// **'Tous'**
  String get commonAll;

  /// No description provided for @commonNone.
  ///
  /// In fr, this message translates to:
  /// **'Aucune'**
  String get commonNone;

  /// No description provided for @commonYes.
  ///
  /// In fr, this message translates to:
  /// **'Oui'**
  String get commonYes;

  /// No description provided for @commonNo.
  ///
  /// In fr, this message translates to:
  /// **'Non'**
  String get commonNo;

  /// No description provided for @commonMe.
  ///
  /// In fr, this message translates to:
  /// **'Moi'**
  String get commonMe;

  /// No description provided for @commonSystem.
  ///
  /// In fr, this message translates to:
  /// **'Système'**
  String get commonSystem;

  /// No description provided for @commonLight.
  ///
  /// In fr, this message translates to:
  /// **'Clair'**
  String get commonLight;

  /// No description provided for @commonDark.
  ///
  /// In fr, this message translates to:
  /// **'Sombre'**
  String get commonDark;

  /// No description provided for @commonGeneral.
  ///
  /// In fr, this message translates to:
  /// **'Général'**
  String get commonGeneral;

  /// No description provided for @commonHealth.
  ///
  /// In fr, this message translates to:
  /// **'Santé'**
  String get commonHealth;

  /// No description provided for @commonWellness.
  ///
  /// In fr, this message translates to:
  /// **'Bien-être'**
  String get commonWellness;

  /// No description provided for @commonNutrition.
  ///
  /// In fr, this message translates to:
  /// **'Nutrition'**
  String get commonNutrition;

  /// No description provided for @commonSport.
  ///
  /// In fr, this message translates to:
  /// **'Sport'**
  String get commonSport;

  /// No description provided for @commonActivity.
  ///
  /// In fr, this message translates to:
  /// **'Activité'**
  String get commonActivity;

  /// No description provided for @commonScanner.
  ///
  /// In fr, this message translates to:
  /// **'Scanner'**
  String get commonScanner;

  /// No description provided for @commonUnlimited.
  ///
  /// In fr, this message translates to:
  /// **'Illimité'**
  String get commonUnlimited;

  /// No description provided for @commonErrorWithDetails.
  ///
  /// In fr, this message translates to:
  /// **'Erreur : {error}'**
  String commonErrorWithDetails(String error);

  /// No description provided for @commonFieldRequired.
  ///
  /// In fr, this message translates to:
  /// **'Ce champ ne peut pas être vide.'**
  String get commonFieldRequired;

  /// No description provided for @commonServerConnectionError.
  ///
  /// In fr, this message translates to:
  /// **'Erreur de connexion au serveur.'**
  String get commonServerConnectionError;

  /// No description provided for @commonAuthError.
  ///
  /// In fr, this message translates to:
  /// **'Erreur d\'authentification.'**
  String get commonAuthError;

  /// No description provided for @commonUserNotConnected.
  ///
  /// In fr, this message translates to:
  /// **'Utilisateur non connecté'**
  String get commonUserNotConnected;

  /// No description provided for @commonSaveError.
  ///
  /// In fr, this message translates to:
  /// **'Erreur lors de la sauvegarde : {error}'**
  String commonSaveError(String error);

  /// No description provided for @commonDeleteError.
  ///
  /// In fr, this message translates to:
  /// **'Erreur lors de la suppression : {error}'**
  String commonDeleteError(String error);

  /// No description provided for @commonReset.
  ///
  /// In fr, this message translates to:
  /// **'RÉINITIALISER'**
  String get commonReset;

  /// No description provided for @commonSearchExercisesHint.
  ///
  /// In fr, this message translates to:
  /// **'Rechercher (nom, muscle, matériel)...'**
  String get commonSearchExercisesHint;

  /// No description provided for @commonMechanicLabel.
  ///
  /// In fr, this message translates to:
  /// **'Mécanique : {mechanic}'**
  String commonMechanicLabel(String mechanic);

  /// No description provided for @mealBreakfast.
  ///
  /// In fr, this message translates to:
  /// **'Petit-déjeuner'**
  String get mealBreakfast;

  /// No description provided for @mealLunch.
  ///
  /// In fr, this message translates to:
  /// **'Déjeuner'**
  String get mealLunch;

  /// No description provided for @mealSnack.
  ///
  /// In fr, this message translates to:
  /// **'Collation'**
  String get mealSnack;

  /// No description provided for @mealDinner.
  ///
  /// In fr, this message translates to:
  /// **'Dîner'**
  String get mealDinner;

  /// No description provided for @mealStarter.
  ///
  /// In fr, this message translates to:
  /// **'Entrée'**
  String get mealStarter;

  /// No description provided for @authSignInSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Connectez-vous pour retrouver votre suivi'**
  String get authSignInSubtitle;

  /// No description provided for @authInvalidEmail.
  ///
  /// In fr, this message translates to:
  /// **'Veuillez entrer une adresse e-mail valide.'**
  String get authInvalidEmail;

  /// No description provided for @authPasswordMinLength.
  ///
  /// In fr, this message translates to:
  /// **'Le mot de passe doit contenir au moins 6 caractères.'**
  String get authPasswordMinLength;

  /// No description provided for @authForgotPassword.
  ///
  /// In fr, this message translates to:
  /// **'Mot de passe oublié ?'**
  String get authForgotPassword;

  /// No description provided for @authForgotPasswordTitle.
  ///
  /// In fr, this message translates to:
  /// **'Mot de passe oublié'**
  String get authForgotPasswordTitle;

  /// No description provided for @authYourEmail.
  ///
  /// In fr, this message translates to:
  /// **'Votre adresse e-mail'**
  String get authYourEmail;

  /// No description provided for @authResetEmailSent.
  ///
  /// In fr, this message translates to:
  /// **'E-mail de réinitialisation envoyé !'**
  String get authResetEmailSent;

  /// No description provided for @authResetEmailError.
  ///
  /// In fr, this message translates to:
  /// **'Impossible d\'envoyer l\'e-mail. Vérifiez l\'adresse saisie.'**
  String get authResetEmailError;

  /// No description provided for @authUserNotFound.
  ///
  /// In fr, this message translates to:
  /// **'Aucun compte trouvé pour cet email. Vérifiez votre adresse.'**
  String get authUserNotFound;

  /// No description provided for @authWrongPassword.
  ///
  /// In fr, this message translates to:
  /// **'Mot de passe incorrect. Vérifiez vos identifiants.'**
  String get authWrongPassword;

  /// No description provided for @authInvalidEmailCode.
  ///
  /// In fr, this message translates to:
  /// **'Adresse email invalide.'**
  String get authInvalidEmailCode;

  /// No description provided for @authUserDisabled.
  ///
  /// In fr, this message translates to:
  /// **'Ce compte a été désactivé. Contactez le support.'**
  String get authUserDisabled;

  /// No description provided for @authTooManyRequests.
  ///
  /// In fr, this message translates to:
  /// **'Trop de tentatives. Veuillez réessayer dans quelques minutes.'**
  String get authTooManyRequests;

  /// No description provided for @authGenericError.
  ///
  /// In fr, this message translates to:
  /// **'Une erreur est survenue. Vérifiez vos identifiants.'**
  String get authGenericError;

  /// No description provided for @authCreateAccountPrompt.
  ///
  /// In fr, this message translates to:
  /// **'Pas encore de compte ? Créer un compte'**
  String get authCreateAccountPrompt;

  /// No description provided for @onboardingCreatingProfile.
  ///
  /// In fr, this message translates to:
  /// **'Création de votre profil personnalisé...'**
  String get onboardingCreatingProfile;

  /// No description provided for @onboardingPreparingPlan.
  ///
  /// In fr, this message translates to:
  /// **'Nous préparons votre programme sur mesure.'**
  String get onboardingPreparingPlan;

  /// No description provided for @onboardingAlmostDone.
  ///
  /// In fr, this message translates to:
  /// **'Vous avez presque fini !'**
  String get onboardingAlmostDone;

  /// No description provided for @onboardingFinalizeTitle.
  ///
  /// In fr, this message translates to:
  /// **'Finalisez votre inscription'**
  String get onboardingFinalizeTitle;

  /// No description provided for @onboardingCreateAccountSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Créez votre compte pour sauvegarder vos objectifs'**
  String get onboardingCreateAccountSubtitle;

  /// No description provided for @onboardingFirstName.
  ///
  /// In fr, this message translates to:
  /// **'Prénom'**
  String get onboardingFirstName;

  /// No description provided for @onboardingFirstNameRequired.
  ///
  /// In fr, this message translates to:
  /// **'Veuillez entrer un prénom.'**
  String get onboardingFirstNameRequired;

  /// No description provided for @onboardingLastName.
  ///
  /// In fr, this message translates to:
  /// **'Nom'**
  String get onboardingLastName;

  /// No description provided for @onboardingLastNameRequired.
  ///
  /// In fr, this message translates to:
  /// **'Veuillez entrer un nom.'**
  String get onboardingLastNameRequired;

  /// No description provided for @onboardingAcceptTermsError.
  ///
  /// In fr, this message translates to:
  /// **'Vous devez accepter les CGU, la Politique de Confidentialité et le CLUF pour continuer.'**
  String get onboardingAcceptTermsError;

  /// No description provided for @onboardingAccessApp.
  ///
  /// In fr, this message translates to:
  /// **'Accéder à l\'application'**
  String get onboardingAccessApp;

  /// No description provided for @onboardingProfileCreationError.
  ///
  /// In fr, this message translates to:
  /// **'Erreur lors de la création du profil : {error}'**
  String onboardingProfileCreationError(String error);

  /// No description provided for @onboardingUsNavyTitle.
  ///
  /// In fr, this message translates to:
  /// **'Calcul avec la méthode US Navy'**
  String get onboardingUsNavyTitle;

  /// No description provided for @onboardingUsNavyFillError.
  ///
  /// In fr, this message translates to:
  /// **'Veuillez remplir correctement (avec votre taille à l\'étape précédente).'**
  String get onboardingUsNavyFillError;

  /// No description provided for @onboardingFillForRecommendation.
  ///
  /// In fr, this message translates to:
  /// **'Veuillez remplir vos informations pour obtenir une recommandation personnalisée.'**
  String get onboardingFillForRecommendation;

  /// No description provided for @onboardingBmiNormal.
  ///
  /// In fr, this message translates to:
  /// **'Poids normal'**
  String get onboardingBmiNormal;

  /// No description provided for @onboardingBmiObesity.
  ///
  /// In fr, this message translates to:
  /// **'Obésité'**
  String get onboardingBmiObesity;

  /// No description provided for @onboardingBmiInfo.
  ///
  /// In fr, this message translates to:
  /// **'Votre IMC est de {bmi} ({category}).'**
  String onboardingBmiInfo(String bmi, String category);

  /// No description provided for @onboardingBmiAlert.
  ///
  /// In fr, this message translates to:
  /// **'ALERTE SANTÉ : Votre IMC est de {bmi} ({category}).'**
  String onboardingBmiAlert(String bmi, String category);

  /// No description provided for @onboardingBmiLoseAdvice.
  ///
  /// In fr, this message translates to:
  /// **'Pour votre santé, une perte de poids est fortement recommandée. Cependant, vous gardez le choix final de votre objectif.'**
  String get onboardingBmiLoseAdvice;

  /// No description provided for @onboardingBmiGainAdvice.
  ///
  /// In fr, this message translates to:
  /// **'Votre poids est inférieur à la norme de santé. Nous vous recommandons fortement de viser une prise de masse saine.'**
  String get onboardingBmiGainAdvice;

  /// No description provided for @onboardingEquipDumbbells.
  ///
  /// In fr, this message translates to:
  /// **'Haltères'**
  String get onboardingEquipDumbbells;

  /// No description provided for @onboardingEquipResistanceBand.
  ///
  /// In fr, this message translates to:
  /// **'Bande de résistance'**
  String get onboardingEquipResistanceBand;

  /// No description provided for @onboardingDietVegetarian.
  ///
  /// In fr, this message translates to:
  /// **'Végétarien'**
  String get onboardingDietVegetarian;

  /// No description provided for @onboardingDietVegan.
  ///
  /// In fr, this message translates to:
  /// **'Végétalien'**
  String get onboardingDietVegan;

  /// No description provided for @onboardingHealthDiabetes.
  ///
  /// In fr, this message translates to:
  /// **'Diabète'**
  String get onboardingHealthDiabetes;

  /// No description provided for @updateAvailableTitle.
  ///
  /// In fr, this message translates to:
  /// **'Mise à jour disponible'**
  String get updateAvailableTitle;

  /// No description provided for @updateRequiredTitle.
  ///
  /// In fr, this message translates to:
  /// **'Mise à jour requise'**
  String get updateRequiredTitle;

  /// No description provided for @maintenanceTitle.
  ///
  /// In fr, this message translates to:
  /// **'Maintenance en cours'**
  String get maintenanceTitle;

  /// No description provided for @updateNowBtn.
  ///
  /// In fr, this message translates to:
  /// **'Mettre à jour maintenant'**
  String get updateNowBtn;

  /// No description provided for @updateBtn.
  ///
  /// In fr, this message translates to:
  /// **'Mettre à jour'**
  String get updateBtn;

  /// No description provided for @updateLatestVersion.
  ///
  /// In fr, this message translates to:
  /// **'Dernière version'**
  String get updateLatestVersion;

  /// No description provided for @updateMinVersionRequired.
  ///
  /// In fr, this message translates to:
  /// **'Version minimale requise : {version}'**
  String updateMinVersionRequired(String version);

  /// No description provided for @updateSoftMessage.
  ///
  /// In fr, this message translates to:
  /// **'Une nouvelle version ({version}) de NutriZen est disponible avec des nouveautés et corrections !'**
  String updateSoftMessage(String version);

  /// No description provided for @updateHardDefaultMessage.
  ///
  /// In fr, this message translates to:
  /// **'Une nouvelle version de NutriZen est disponible ! Vous devez mettre à jour l\'application pour continuer.'**
  String get updateHardDefaultMessage;

  /// No description provided for @maintenanceDefaultMessage.
  ///
  /// In fr, this message translates to:
  /// **'NutriZen est temporairement en maintenance. Veuillez réessayer dans quelques instants.'**
  String get maintenanceDefaultMessage;

  /// No description provided for @versionObsoleteMessage.
  ///
  /// In fr, this message translates to:
  /// **'Cette version de NutriZen n\'est plus supportée. Veuillez installer la dernière version pour continuer.'**
  String get versionObsoleteMessage;

  /// No description provided for @ratingTitle.
  ///
  /// In fr, this message translates to:
  /// **'Vous aimez NutriZen ?'**
  String get ratingTitle;

  /// No description provided for @ratingBody.
  ///
  /// In fr, this message translates to:
  /// **'Votre avis nous aide énormément à améliorer l\'application ! Quelle note nous donneriez-vous ?'**
  String get ratingBody;

  /// No description provided for @ratingFiveStarsHint.
  ///
  /// In fr, this message translates to:
  /// **'Merci ! Touchez ci-dessous pour noter 5★ sur le Play Store.'**
  String get ratingFiveStarsHint;

  /// No description provided for @ratingFeedbackHint.
  ///
  /// In fr, this message translates to:
  /// **'Merci pour votre retour ! Vos suggestions nous aident à progresser.'**
  String get ratingFeedbackHint;

  /// No description provided for @ratingNeverShow.
  ///
  /// In fr, this message translates to:
  /// **'Ne plus afficher'**
  String get ratingNeverShow;

  /// No description provided for @ratingRateFiveStars.
  ///
  /// In fr, this message translates to:
  /// **'Noter 5★ (Play Store)'**
  String get ratingRateFiveStars;

  /// No description provided for @ratingThankYou.
  ///
  /// In fr, this message translates to:
  /// **'Merci pour votre avis !'**
  String get ratingThankYou;

  /// No description provided for @badgesYourRewards.
  ///
  /// In fr, this message translates to:
  /// **'Vos Récompenses'**
  String get badgesYourRewards;

  /// No description provided for @badgesUnlockedProgress.
  ///
  /// In fr, this message translates to:
  /// **'{unlocked} / {total} débloqués'**
  String badgesUnlockedProgress(int unlocked, int total);

  /// No description provided for @badgesCategoryStreak.
  ///
  /// In fr, this message translates to:
  /// **'Régularité'**
  String get badgesCategoryStreak;

  /// No description provided for @badgesCategorySocial.
  ///
  /// In fr, this message translates to:
  /// **'Social'**
  String get badgesCategorySocial;

  /// No description provided for @badgesMyBadges.
  ///
  /// In fr, this message translates to:
  /// **'Mes Badges'**
  String get badgesMyBadges;

  /// No description provided for @badgesNewUnlocked.
  ///
  /// In fr, this message translates to:
  /// **'🏆 Nouveaux badges débloqués : {titles} !'**
  String badgesNewUnlocked(String titles);

  /// No description provided for @badgeFirstMealTitle.
  ///
  /// In fr, this message translates to:
  /// **'Premier Pas Gourmand'**
  String get badgeFirstMealTitle;

  /// No description provided for @badgeFirstMealDesc.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrer votre tout premier repas dans le journal.'**
  String get badgeFirstMealDesc;

  /// No description provided for @badgeMacroMasterTitle.
  ///
  /// In fr, this message translates to:
  /// **'Maître des Macros'**
  String get badgeMacroMasterTitle;

  /// No description provided for @badgeMacroMasterDesc.
  ///
  /// In fr, this message translates to:
  /// **'Atteindre vos objectifs en protéines, glucides et lipides sur une journée.'**
  String get badgeMacroMasterDesc;

  /// No description provided for @badgeWaterMasterTitle.
  ///
  /// In fr, this message translates to:
  /// **'Océan de Vitalité'**
  String get badgeWaterMasterTitle;

  /// No description provided for @badgeWaterMasterDesc.
  ///
  /// In fr, this message translates to:
  /// **'Atteindre votre objectif d\'hydratation 5 jours au total.'**
  String get badgeWaterMasterDesc;

  /// No description provided for @badgeCustomRecipeTitle.
  ///
  /// In fr, this message translates to:
  /// **'Chef Cordon Bleu'**
  String get badgeCustomRecipeTitle;

  /// No description provided for @badgeCustomRecipeDesc.
  ///
  /// In fr, this message translates to:
  /// **'Créer et enregistrer une recette personnalisée.'**
  String get badgeCustomRecipeDesc;

  /// No description provided for @badgeFirstFastTitle.
  ///
  /// In fr, this message translates to:
  /// **'Initiation Circadienne'**
  String get badgeFirstFastTitle;

  /// No description provided for @badgeFirstFastDesc.
  ///
  /// In fr, this message translates to:
  /// **'Compléter votre première session de jeûne avec succès.'**
  String get badgeFirstFastDesc;

  /// No description provided for @badgeWarriorFastTitle.
  ///
  /// In fr, this message translates to:
  /// **'Guerrier Métabolique'**
  String get badgeWarriorFastTitle;

  /// No description provided for @badgeWarriorFastDesc.
  ///
  /// In fr, this message translates to:
  /// **'Compléter un jeûne prolongé de plus de 20 heures.'**
  String get badgeWarriorFastDesc;

  /// No description provided for @badgeFastingStreak5Title.
  ///
  /// In fr, this message translates to:
  /// **'Horloge Biologique'**
  String get badgeFastingStreak5Title;

  /// No description provided for @badgeFastingStreak5Desc.
  ///
  /// In fr, this message translates to:
  /// **'Réussir 5 sessions de jeûne prévues dans votre programme.'**
  String get badgeFastingStreak5Desc;

  /// No description provided for @badgeFirstWorkoutTitle.
  ///
  /// In fr, this message translates to:
  /// **'En Mouvement'**
  String get badgeFirstWorkoutTitle;

  /// No description provided for @badgeFirstWorkoutDesc.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrer votre première séance de sport ou activité.'**
  String get badgeFirstWorkoutDesc;

  /// No description provided for @badgeStepTitanTitle.
  ///
  /// In fr, this message translates to:
  /// **'Titans des Pas'**
  String get badgeStepTitanTitle;

  /// No description provided for @badgeStepTitanDesc.
  ///
  /// In fr, this message translates to:
  /// **'Atteindre 10 000 pas en une seule journée.'**
  String get badgeStepTitanDesc;

  /// No description provided for @badgeCalorieBurner500Title.
  ///
  /// In fr, this message translates to:
  /// **'Fournaise Métabolique'**
  String get badgeCalorieBurner500Title;

  /// No description provided for @badgeCalorieBurner500Desc.
  ///
  /// In fr, this message translates to:
  /// **'Brûler plus de 500 kcal en une seule séance sportive.'**
  String get badgeCalorieBurner500Desc;

  /// No description provided for @badgeFirstScanTitle.
  ///
  /// In fr, this message translates to:
  /// **'Inspecteur Nutrition'**
  String get badgeFirstScanTitle;

  /// No description provided for @badgeFirstScanDesc.
  ///
  /// In fr, this message translates to:
  /// **'Scanner un code-barres de produit alimentaire.'**
  String get badgeFirstScanDesc;

  /// No description provided for @badgeEcoHero5Title.
  ///
  /// In fr, this message translates to:
  /// **'Éco-Héros'**
  String get badgeEcoHero5Title;

  /// No description provided for @badgeEcoHero5Desc.
  ///
  /// In fr, this message translates to:
  /// **'Scanner 5 produits notés Eco-Score A ou B.'**
  String get badgeEcoHero5Desc;

  /// No description provided for @badgeStreak3Title.
  ///
  /// In fr, this message translates to:
  /// **'Sur les Rails'**
  String get badgeStreak3Title;

  /// No description provided for @badgeStreak3Desc.
  ///
  /// In fr, this message translates to:
  /// **'Se connecter 3 jours consécutifs.'**
  String get badgeStreak3Desc;

  /// No description provided for @badgeStreak7Title.
  ///
  /// In fr, this message translates to:
  /// **'Habitude d\'Acier'**
  String get badgeStreak7Title;

  /// No description provided for @badgeStreak7Desc.
  ///
  /// In fr, this message translates to:
  /// **'Maintenir une série de 7 jours consécutifs.'**
  String get badgeStreak7Desc;

  /// No description provided for @badgeStreak30Title.
  ///
  /// In fr, this message translates to:
  /// **'Légende NutriZen'**
  String get badgeStreak30Title;

  /// No description provided for @badgeStreak30Desc.
  ///
  /// In fr, this message translates to:
  /// **'Atteindre 30 jours de série ininterrompue !'**
  String get badgeStreak30Desc;

  /// No description provided for @badgeGoalAchievedTitle.
  ///
  /// In fr, this message translates to:
  /// **'Objectif Pulvérisé'**
  String get badgeGoalAchievedTitle;

  /// No description provided for @badgeGoalAchievedDesc.
  ///
  /// In fr, this message translates to:
  /// **'Atteindre le poids cible défini dans votre profil.'**
  String get badgeGoalAchievedDesc;

  /// No description provided for @badgeProgressPhotoTitle.
  ///
  /// In fr, this message translates to:
  /// **'Preuve en Image'**
  String get badgeProgressPhotoTitle;

  /// No description provided for @badgeProgressPhotoDesc.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter une photo à votre galerie de suivi corporel.'**
  String get badgeProgressPhotoDesc;

  /// No description provided for @badgeSocialFirstFriendTitle.
  ///
  /// In fr, this message translates to:
  /// **'Esprit d\'Équipe'**
  String get badgeSocialFirstFriendTitle;

  /// No description provided for @badgeSocialFirstFriendDesc.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter votre premier ami sur NutriZen.'**
  String get badgeSocialFirstFriendDesc;

  /// No description provided for @badgeSocialChallengeJoinTitle.
  ///
  /// In fr, this message translates to:
  /// **'Compétiteur Né'**
  String get badgeSocialChallengeJoinTitle;

  /// No description provided for @badgeSocialChallengeJoinDesc.
  ///
  /// In fr, this message translates to:
  /// **'Participer à un défi hebdomadaire de groupe.'**
  String get badgeSocialChallengeJoinDesc;

  /// No description provided for @badgeSocialPodiumTitle.
  ///
  /// In fr, this message translates to:
  /// **'Sur le Podium'**
  String get badgeSocialPodiumTitle;

  /// No description provided for @badgeSocialPodiumDesc.
  ///
  /// In fr, this message translates to:
  /// **'Terminer dans le top 3 du classement hebdomadaire des amis.'**
  String get badgeSocialPodiumDesc;

  /// No description provided for @rankingFriends.
  ///
  /// In fr, this message translates to:
  /// **'Amis'**
  String get rankingFriends;

  /// No description provided for @rankingCountry.
  ///
  /// In fr, this message translates to:
  /// **'Pays'**
  String get rankingCountry;

  /// No description provided for @rankingWorld.
  ///
  /// In fr, this message translates to:
  /// **'Monde'**
  String get rankingWorld;

  /// No description provided for @rankingPublic.
  ///
  /// In fr, this message translates to:
  /// **'Public'**
  String get rankingPublic;

  /// No description provided for @rankingVisibility.
  ///
  /// In fr, this message translates to:
  /// **'Visibilité :'**
  String get rankingVisibility;

  /// No description provided for @rankingHiddenTitle.
  ///
  /// In fr, this message translates to:
  /// **'Classement Masqué'**
  String get rankingHiddenTitle;

  /// No description provided for @rankingEnableFriendsHint.
  ///
  /// In fr, this message translates to:
  /// **'Activez la visibilité Amis pour participer.'**
  String get rankingEnableFriendsHint;

  /// No description provided for @rankingEnablePublicHint.
  ///
  /// In fr, this message translates to:
  /// **'Activez la visibilité Publique pour participer.'**
  String get rankingEnablePublicHint;

  /// No description provided for @rankingMakeVisible.
  ///
  /// In fr, this message translates to:
  /// **'Rendre visible'**
  String get rankingMakeVisible;

  /// No description provided for @rankingNoFriendsYet.
  ///
  /// In fr, this message translates to:
  /// **'Aucun ami n\'a encore activé ce classement.'**
  String get rankingNoFriendsYet;

  /// No description provided for @rankingNoOneYet.
  ///
  /// In fr, this message translates to:
  /// **'Personne n\'a encore rejoint ce classement.'**
  String get rankingNoOneYet;

  /// No description provided for @rankingYourRank.
  ///
  /// In fr, this message translates to:
  /// **'Votre rang : #{rank}'**
  String rankingYourRank(int rank);

  /// No description provided for @rankingLevelShort.
  ///
  /// In fr, this message translates to:
  /// **'Niv. {level}'**
  String rankingLevelShort(int level);

  /// No description provided for @publicProfileTitle.
  ///
  /// In fr, this message translates to:
  /// **'Profil du joueur'**
  String get publicProfileTitle;

  /// No description provided for @publicProfileModeration.
  ///
  /// In fr, this message translates to:
  /// **'Modération'**
  String get publicProfileModeration;

  /// No description provided for @publicProfilePrivateTitle.
  ///
  /// In fr, this message translates to:
  /// **'Profil privé'**
  String get publicProfilePrivateTitle;

  /// No description provided for @publicProfilePrivateDesc.
  ///
  /// In fr, this message translates to:
  /// **'Cet utilisateur n\'a pas encore activé les classements.'**
  String get publicProfilePrivateDesc;

  /// No description provided for @publicProfileEvolutionsTitle.
  ///
  /// In fr, this message translates to:
  /// **'📈 Évolutions (vs semaine dernière)'**
  String get publicProfileEvolutionsTitle;

  /// No description provided for @publicProfileGlobalScore.
  ///
  /// In fr, this message translates to:
  /// **'Score global'**
  String get publicProfileGlobalScore;

  /// No description provided for @publicProfileStatsTitle.
  ///
  /// In fr, this message translates to:
  /// **'📊 Statistiques'**
  String get publicProfileStatsTitle;

  /// No description provided for @publicProfileDaysCount.
  ///
  /// In fr, this message translates to:
  /// **'{count} jours'**
  String publicProfileDaysCount(int count);

  /// No description provided for @publicProfileStepsDay.
  ///
  /// In fr, this message translates to:
  /// **'Pas (jour)'**
  String get publicProfileStepsDay;

  /// No description provided for @publicProfileAiUsed.
  ///
  /// In fr, this message translates to:
  /// **'IA utilisées'**
  String get publicProfileAiUsed;

  /// No description provided for @publicProfileGoalProgress.
  ///
  /// In fr, this message translates to:
  /// **'🎯 Progression de l\'objectif'**
  String get publicProfileGoalProgress;

  /// No description provided for @publicProfileNoWeightVariation.
  ///
  /// In fr, this message translates to:
  /// **'Pas encore de variation enregistrée.'**
  String get publicProfileNoWeightVariation;

  /// No description provided for @publicProfileWeightVariation.
  ///
  /// In fr, this message translates to:
  /// **'Variation : {delta} kg'**
  String publicProfileWeightVariation(String delta);

  /// No description provided for @publicProfileHydration.
  ///
  /// In fr, this message translates to:
  /// **'Hydratation'**
  String get publicProfileHydration;

  /// No description provided for @publicProfileOfGoal.
  ///
  /// In fr, this message translates to:
  /// **'{percent}% de l\'objectif'**
  String publicProfileOfGoal(String percent);

  /// No description provided for @publicProfileFasts.
  ///
  /// In fr, this message translates to:
  /// **'Jeûnes'**
  String get publicProfileFasts;

  /// No description provided for @publicProfileSessionsCount.
  ///
  /// In fr, this message translates to:
  /// **'{count} sessions'**
  String publicProfileSessionsCount(int count);

  /// No description provided for @publicProfileLastActivity.
  ///
  /// In fr, this message translates to:
  /// **'Dernière activité'**
  String get publicProfileLastActivity;

  /// No description provided for @moderationReportUserTitle.
  ///
  /// In fr, this message translates to:
  /// **'Signaler cet utilisateur'**
  String get moderationReportUserTitle;

  /// No description provided for @moderationReportContentTitle.
  ///
  /// In fr, this message translates to:
  /// **'Signaler ce contenu'**
  String get moderationReportContentTitle;

  /// No description provided for @moderationReportDuelTitle.
  ///
  /// In fr, this message translates to:
  /// **'Signaler ce duel / gage'**
  String get moderationReportDuelTitle;

  /// No description provided for @moderationEulaNotice.
  ///
  /// In fr, this message translates to:
  /// **'NutriZen applique une politique de tolérance zéro contre les contenus abusifs (EULA). Les signalements sont traités sous 24h.'**
  String get moderationEulaNotice;

  /// No description provided for @moderationReasonLabel.
  ///
  /// In fr, this message translates to:
  /// **'Motif du signalement :'**
  String get moderationReasonLabel;

  /// No description provided for @moderationReasonInappropriate.
  ///
  /// In fr, this message translates to:
  /// **'Contenu inapproprié ou offensant'**
  String get moderationReasonInappropriate;

  /// No description provided for @moderationReasonIndecent.
  ///
  /// In fr, this message translates to:
  /// **'Photo de progression ou profil indécente'**
  String get moderationReasonIndecent;

  /// No description provided for @moderationReasonHarassment.
  ///
  /// In fr, this message translates to:
  /// **'Harcèlement ou comportement abusif'**
  String get moderationReasonHarassment;

  /// No description provided for @moderationReasonSpam.
  ///
  /// In fr, this message translates to:
  /// **'Spam ou usurpation d\'identité'**
  String get moderationReasonSpam;

  /// No description provided for @moderationReasonVulgarWager.
  ///
  /// In fr, this message translates to:
  /// **'Gage ou texte de défi vulgaire/inapproprié'**
  String get moderationReasonVulgarWager;

  /// No description provided for @moderationReasonOther.
  ///
  /// In fr, this message translates to:
  /// **'Autre motif'**
  String get moderationReasonOther;

  /// No description provided for @moderationSendReport.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer le signalement'**
  String get moderationSendReport;

  /// No description provided for @moderationReportSent.
  ///
  /// In fr, this message translates to:
  /// **'Signalement envoyé. Modéré sous 24h selon notre politique EULA.'**
  String get moderationReportSent;

  /// No description provided for @moderationBlockUserTitle.
  ///
  /// In fr, this message translates to:
  /// **'Bloquer cet utilisateur ?'**
  String get moderationBlockUserTitle;

  /// No description provided for @moderationBlockUserDesc.
  ///
  /// In fr, this message translates to:
  /// **'Cet utilisateur ne pourra plus vous défier, voir vos activités sociales ou interagir avec vous. Vous pouvez le débloquer à tout moment.'**
  String get moderationBlockUserDesc;

  /// No description provided for @moderationBlockNamedDesc.
  ///
  /// In fr, this message translates to:
  /// **'{name} ne pourra plus vous défier, voir vos activités sociales ou interagir avec vous.'**
  String moderationBlockNamedDesc(String name);

  /// No description provided for @moderationUserBlocked.
  ///
  /// In fr, this message translates to:
  /// **'Utilisateur bloqué.'**
  String get moderationUserBlocked;

  /// No description provided for @moderationNamedBlocked.
  ///
  /// In fr, this message translates to:
  /// **'{name} a été bloqué(e).'**
  String moderationNamedBlocked(String name);

  /// No description provided for @moderationBlockUserAction.
  ///
  /// In fr, this message translates to:
  /// **'Bloquer l\'utilisateur'**
  String get moderationBlockUserAction;

  /// No description provided for @socialTabDuels.
  ///
  /// In fr, this message translates to:
  /// **'Duels'**
  String get socialTabDuels;

  /// No description provided for @socialTabRanking.
  ///
  /// In fr, this message translates to:
  /// **'Classement'**
  String get socialTabRanking;

  /// No description provided for @socialTabSuccess.
  ///
  /// In fr, this message translates to:
  /// **'Succès'**
  String get socialTabSuccess;

  /// No description provided for @socialAddFriend.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter un ami'**
  String get socialAddFriend;

  /// No description provided for @socialAddFriendDesc.
  ///
  /// In fr, this message translates to:
  /// **'Entrez l\'adresse e-mail ou l\'identifiant unique de votre ami pour lancer des duels et comparer vos progrès.'**
  String get socialAddFriendDesc;

  /// No description provided for @socialFriendAdded.
  ///
  /// In fr, this message translates to:
  /// **'Ami ajouté avec succès ! 🎉'**
  String get socialFriendAdded;

  /// No description provided for @socialNoFriendsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Aucun ami pour le moment'**
  String get socialNoFriendsTitle;

  /// No description provided for @socialNoFriendsDesc.
  ///
  /// In fr, this message translates to:
  /// **'Ajoutez vos amis pour comparer vos activités et lancer des défis hebdomadaires !'**
  String get socialNoFriendsDesc;

  /// No description provided for @socialNoRecentActivityTitle.
  ///
  /// In fr, this message translates to:
  /// **'Aucune activité récente'**
  String get socialNoRecentActivityTitle;

  /// No description provided for @socialNoRecentActivityDesc.
  ///
  /// In fr, this message translates to:
  /// **'Les accomplissements et trophées débloqués par vos amis apparaîtront ici !'**
  String get socialNoRecentActivityDesc;

  /// No description provided for @socialCompareFriends.
  ///
  /// In fr, this message translates to:
  /// **'📊 Comparatif avec mes Amis'**
  String get socialCompareFriends;

  /// No description provided for @socialActiveDuels.
  ///
  /// In fr, this message translates to:
  /// **'⚔️ Duels en Cours'**
  String get socialActiveDuels;

  /// No description provided for @socialFinishedDuels.
  ///
  /// In fr, this message translates to:
  /// **'🏁 Duels Terminés'**
  String get socialFinishedDuels;

  /// No description provided for @socialChallengeFriend.
  ///
  /// In fr, this message translates to:
  /// **'Défier cet ami'**
  String get socialChallengeFriend;

  /// No description provided for @socialSendStrength.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer de la force 💪'**
  String get socialSendStrength;

  /// No description provided for @socialStrengthSent.
  ///
  /// In fr, this message translates to:
  /// **'Encouragement envoyé à {name} ! 💪'**
  String socialStrengthSent(String name);

  /// No description provided for @socialCongratsSent.
  ///
  /// In fr, this message translates to:
  /// **'Félicitations envoyées à {name} ! 👏'**
  String socialCongratsSent(String name);

  /// No description provided for @socialLikeRemoved.
  ///
  /// In fr, this message translates to:
  /// **'Mention J\'aime retirée.'**
  String get socialLikeRemoved;

  /// No description provided for @socialFriendUnlockedBadge.
  ///
  /// In fr, this message translates to:
  /// **'{friend} a débloqué le badge {badge}'**
  String socialFriendUnlockedBadge(String friend, String badge);

  /// No description provided for @socialChallengesYou.
  ///
  /// In fr, this message translates to:
  /// **'{name} vous défie !'**
  String socialChallengesYou(String name);

  /// No description provided for @socialAcceptDuel.
  ///
  /// In fr, this message translates to:
  /// **'Accepter ⚔️'**
  String get socialAcceptDuel;

  /// No description provided for @socialWaitingFriend.
  ///
  /// In fr, this message translates to:
  /// **'En attente de la réponse de votre ami...'**
  String get socialWaitingFriend;

  /// No description provided for @socialInvitationSent.
  ///
  /// In fr, this message translates to:
  /// **'Invitation envoyée à {name}'**
  String socialInvitationSent(String name);

  /// No description provided for @socialYouLead.
  ///
  /// In fr, this message translates to:
  /// **'Vous menez 👑'**
  String get socialYouLead;

  /// No description provided for @socialDefeatAgainst.
  ///
  /// In fr, this message translates to:
  /// **'Défaite contre {name}'**
  String socialDefeatAgainst(String name);

  /// No description provided for @socialLaunchDuel.
  ///
  /// In fr, this message translates to:
  /// **'Lancer le défi'**
  String get socialLaunchDuel;

  /// No description provided for @socialDuelLaunched.
  ///
  /// In fr, this message translates to:
  /// **'Défi lancé à {name} ! 🔥'**
  String socialDuelLaunched(String name);

  /// No description provided for @socialDuelLaunchError.
  ///
  /// In fr, this message translates to:
  /// **'Erreur lors du lancement.'**
  String get socialDuelLaunchError;

  /// No description provided for @socialDuelTypeLabel.
  ///
  /// In fr, this message translates to:
  /// **'Type d\'épreuve :'**
  String get socialDuelTypeLabel;

  /// No description provided for @socialDuelDurationLabel.
  ///
  /// In fr, this message translates to:
  /// **'Durée du duel :'**
  String get socialDuelDurationLabel;

  /// No description provided for @socialDuelGoalLabel.
  ///
  /// In fr, this message translates to:
  /// **'Objectif ({unit}) :'**
  String socialDuelGoalLabel(String unit);

  /// No description provided for @socialDuelTypeHydration.
  ///
  /// In fr, this message translates to:
  /// **'Hydratation (Eau 💧)'**
  String get socialDuelTypeHydration;

  /// No description provided for @socialDuelTypeFasting.
  ///
  /// In fr, this message translates to:
  /// **'Jeûne (Heures ⏱️)'**
  String get socialDuelTypeFasting;

  /// No description provided for @socialDuelTypeSport.
  ///
  /// In fr, this message translates to:
  /// **'Sport (Calories Brûlées 🔥)'**
  String get socialDuelTypeSport;

  /// No description provided for @menuDayTitle.
  ///
  /// In fr, this message translates to:
  /// **'Menu du Jour'**
  String get menuDayTitle;

  /// No description provided for @menuWeekTitle.
  ///
  /// In fr, this message translates to:
  /// **'Semaine'**
  String get menuWeekTitle;

  /// No description provided for @menuGenerateAi.
  ///
  /// In fr, this message translates to:
  /// **'Générer un menu IA'**
  String get menuGenerateAi;

  /// No description provided for @menuMealsToInclude.
  ///
  /// In fr, this message translates to:
  /// **'Repas à inclure :'**
  String get menuMealsToInclude;

  /// No description provided for @menuRecipeDifficulty.
  ///
  /// In fr, this message translates to:
  /// **'Difficulté des recettes'**
  String get menuRecipeDifficulty;

  /// No description provided for @menuPreferencesHint.
  ///
  /// In fr, this message translates to:
  /// **'Préférences (ex: pas de viande)'**
  String get menuPreferencesHint;

  /// No description provided for @menuNoRestriction.
  ///
  /// In fr, this message translates to:
  /// **'Aucune restriction'**
  String get menuNoRestriction;

  /// No description provided for @menuNoMealPlanned.
  ///
  /// In fr, this message translates to:
  /// **'Aucun repas planifié pour ce jour.'**
  String get menuNoMealPlanned;

  /// No description provided for @menuAddToTracker.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter au suivi'**
  String get menuAddToTracker;

  /// No description provided for @menuMealAdded.
  ///
  /// In fr, this message translates to:
  /// **'{name} ajouté !'**
  String menuMealAdded(String name);

  /// No description provided for @menuIngredients.
  ///
  /// In fr, this message translates to:
  /// **'Ingrédients'**
  String get menuIngredients;

  /// No description provided for @menuPreparation.
  ///
  /// In fr, this message translates to:
  /// **'Préparation'**
  String get menuPreparation;

  /// No description provided for @menuRequiredUtensils.
  ///
  /// In fr, this message translates to:
  /// **'Ustensiles Nécessaires'**
  String get menuRequiredUtensils;

  /// No description provided for @menuRecipe.
  ///
  /// In fr, this message translates to:
  /// **'Recette'**
  String get menuRecipe;

  /// No description provided for @menuMeal.
  ///
  /// In fr, this message translates to:
  /// **'Repas'**
  String get menuMeal;

  /// No description provided for @menuNoInstructions.
  ///
  /// In fr, this message translates to:
  /// **'Aucune instruction disponible.'**
  String get menuNoInstructions;

  /// No description provided for @menuShoppingListTitle.
  ///
  /// In fr, this message translates to:
  /// **'🛒 Ma Liste de Courses'**
  String get menuShoppingListTitle;

  /// No description provided for @menuViewLastShoppingList.
  ///
  /// In fr, this message translates to:
  /// **'Voir ma dernière liste de courses (Auto)'**
  String get menuViewLastShoppingList;

  /// No description provided for @menuNoUpcomingIngredients.
  ///
  /// In fr, this message translates to:
  /// **'Aucun ingrédient pour les repas planifiés à venir.'**
  String get menuNoUpcomingIngredients;

  /// No description provided for @menuDailySuggestion.
  ///
  /// In fr, this message translates to:
  /// **'Suggestion du Jour (TheMealDB)'**
  String get menuDailySuggestion;

  /// No description provided for @menuFetchingRecipes.
  ///
  /// In fr, this message translates to:
  /// **'Récupération des recettes TheMealDB...'**
  String get menuFetchingRecipes;

  /// No description provided for @menuTheMealDbSuccess.
  ///
  /// In fr, this message translates to:
  /// **'Menu TheMealDB généré avec succès !'**
  String get menuTheMealDbSuccess;

  /// No description provided for @menuFridgeAiBtn.
  ///
  /// In fr, this message translates to:
  /// **'Générer ma recette Vide-Frigo'**
  String get menuFridgeAiBtn;

  /// No description provided for @menuFridgeAiDesc.
  ///
  /// In fr, this message translates to:
  /// **'Cochez ou saisissez vos restes : l\'IA vous crée une recette équilibrée adaptée à votre objectif ({calories} kcal/j).'**
  String menuFridgeAiDesc(int calories);

  /// No description provided for @menuFridgeSelectIngredient.
  ///
  /// In fr, this message translates to:
  /// **'Sélectionnez ou saisissez au moins un ingrédient.'**
  String get menuFridgeSelectIngredient;

  /// No description provided for @menuFridgeCreated.
  ///
  /// In fr, this message translates to:
  /// **'Recette Vide-Frigo créée : {name} !'**
  String menuFridgeCreated(String name);

  /// No description provided for @menuFridgeBalancedDefault.
  ///
  /// In fr, this message translates to:
  /// **'Recette Vide-Frigo équilibrée'**
  String get menuFridgeBalancedDefault;

  /// No description provided for @menuGenerationError.
  ///
  /// In fr, this message translates to:
  /// **'Erreur lors de la génération du menu : {error}'**
  String menuGenerationError(String error);

  /// No description provided for @menuAiLimitFree.
  ///
  /// In fr, this message translates to:
  /// **'Limite de 5 appels IA par jour atteinte (Free). Passez Premium !'**
  String get menuAiLimitFree;

  /// No description provided for @menuAiInvalidResponse.
  ///
  /// In fr, this message translates to:
  /// **'Réponse IA invalide'**
  String get menuAiInvalidResponse;

  /// No description provided for @mainNoVisibleTabs.
  ///
  /// In fr, this message translates to:
  /// **'Aucun onglet visible. Veuillez gérer vos onglets via le menu en haut à droite pour les afficher.'**
  String get mainNoVisibleTabs;

  /// No description provided for @mainFoodAdded.
  ///
  /// In fr, this message translates to:
  /// **'\"{name}\" ajouté au suivi.'**
  String mainFoodAdded(String name);

  /// No description provided for @mainFoodDeleted.
  ///
  /// In fr, this message translates to:
  /// **'Aliment supprimé.'**
  String get mainFoodDeleted;

  /// No description provided for @mainFastingSaved.
  ///
  /// In fr, this message translates to:
  /// **'Session de jeûne enregistrée !'**
  String get mainFastingSaved;

  /// No description provided for @mainFastingDeleted.
  ///
  /// In fr, this message translates to:
  /// **'Session de jeûne supprimée.'**
  String get mainFastingDeleted;

  /// No description provided for @mainScanDeleted.
  ///
  /// In fr, this message translates to:
  /// **'Produit scanné supprimé.'**
  String get mainScanDeleted;

  /// No description provided for @mainMealPlanDeleted.
  ///
  /// In fr, this message translates to:
  /// **'Repas planifié supprimé.'**
  String get mainMealPlanDeleted;

  /// No description provided for @mainActivityAdded.
  ///
  /// In fr, this message translates to:
  /// **'Activité \"{name}\" ajoutée.'**
  String mainActivityAdded(String name);

  /// No description provided for @mainActivityDeleted.
  ///
  /// In fr, this message translates to:
  /// **'Activité supprimée.'**
  String get mainActivityDeleted;

  /// No description provided for @mainWeightSaved.
  ///
  /// In fr, this message translates to:
  /// **'Poids de {weight} kg enregistré.'**
  String mainWeightSaved(String weight);

  /// No description provided for @mainWeightDeleted.
  ///
  /// In fr, this message translates to:
  /// **'Poids supprimé.'**
  String get mainWeightDeleted;

  /// No description provided for @mainWaterAdded.
  ///
  /// In fr, this message translates to:
  /// **'{liters} L d\'eau ajoutés.'**
  String mainWaterAdded(String liters);

  /// No description provided for @dashboardDaySummary.
  ///
  /// In fr, this message translates to:
  /// **'Résumé de la Journée'**
  String get dashboardDaySummary;

  /// No description provided for @dashboardHealthScore.
  ///
  /// In fr, this message translates to:
  /// **'Score Santé'**
  String get dashboardHealthScore;

  /// No description provided for @dashboardHowScoreCalculated.
  ///
  /// In fr, this message translates to:
  /// **'Comment ce score est-il calculé ?'**
  String get dashboardHowScoreCalculated;

  /// No description provided for @dashboardAddDataForScore.
  ///
  /// In fr, this message translates to:
  /// **'Ajoutez des repas, activités et autres données pour obtenir votre score de vie journalier.'**
  String get dashboardAddDataForScore;

  /// No description provided for @dashboardTouchDayHint.
  ///
  /// In fr, this message translates to:
  /// **'Touchez un jour pour afficher ses données nutritionnelles.'**
  String get dashboardTouchDayHint;

  /// No description provided for @dashboardDailyChallenge.
  ///
  /// In fr, this message translates to:
  /// **'Défi Quotidien'**
  String get dashboardDailyChallenge;

  /// No description provided for @dashboardChallengeDone.
  ///
  /// In fr, this message translates to:
  /// **'Défi Accompli !'**
  String get dashboardChallengeDone;

  /// No description provided for @dashboardChallengeDoneToast.
  ///
  /// In fr, this message translates to:
  /// **'🎉 Défi du jour accompli ! Bravo !'**
  String get dashboardChallengeDoneToast;

  /// No description provided for @dashboardClickToGenerateChallenge.
  ///
  /// In fr, this message translates to:
  /// **'Cliquez ici pour générer votre défi !'**
  String get dashboardClickToGenerateChallenge;

  /// No description provided for @dashboardEcoScoreDay.
  ///
  /// In fr, this message translates to:
  /// **'Eco-Score Jour'**
  String get dashboardEcoScoreDay;

  /// No description provided for @dashboardGoalsAndImpact.
  ///
  /// In fr, this message translates to:
  /// **'Objectifs & Impact'**
  String get dashboardGoalsAndImpact;

  /// No description provided for @dashboardAddWater.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter de l\'eau'**
  String get dashboardAddWater;

  /// No description provided for @dashboardCurrentStreak.
  ///
  /// In fr, this message translates to:
  /// **'Série Actuelle : {count} j'**
  String dashboardCurrentStreak(int count);

  /// No description provided for @dashboardKeepStreakHint.
  ///
  /// In fr, this message translates to:
  /// **'Maintenez votre série en vous connectant chaque jour pour gagner des récompenses !'**
  String get dashboardKeepStreakHint;

  /// No description provided for @dashboardAskAiReview.
  ///
  /// In fr, this message translates to:
  /// **'Demander un bilan à l\'IA'**
  String get dashboardAskAiReview;

  /// No description provided for @dashboardAddDataForAnalysis.
  ///
  /// In fr, this message translates to:
  /// **'Ajoutez des données pour obtenir une analyse.'**
  String get dashboardAddDataForAnalysis;

  /// No description provided for @dashboardAllMeals.
  ///
  /// In fr, this message translates to:
  /// **'Tous les repas'**
  String get dashboardAllMeals;

  /// No description provided for @caloriesDailyTitle.
  ///
  /// In fr, this message translates to:
  /// **'Calories Journalières'**
  String get caloriesDailyTitle;

  /// No description provided for @caloriesConsumed.
  ///
  /// In fr, this message translates to:
  /// **'Calories consommées'**
  String get caloriesConsumed;

  /// No description provided for @caloriesNoFood.
  ///
  /// In fr, this message translates to:
  /// **'Aucun aliment enregistré'**
  String get caloriesNoFood;

  /// No description provided for @caloriesAddFood.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter un aliment'**
  String get caloriesAddFood;

  /// No description provided for @caloriesAddFoodManually.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter un aliment manuellement'**
  String get caloriesAddFoodManually;

  /// No description provided for @caloriesDescribeMealForAi.
  ///
  /// In fr, this message translates to:
  /// **'Décrire votre repas pour l\'IA'**
  String get caloriesDescribeMealForAi;

  /// No description provided for @caloriesDescribeMealPrompt.
  ///
  /// In fr, this message translates to:
  /// **'Veuillez décrire votre repas.'**
  String get caloriesDescribeMealPrompt;

  /// No description provided for @caloriesCreateRecipe.
  ///
  /// In fr, this message translates to:
  /// **'Créer une Recette'**
  String get caloriesCreateRecipe;

  /// No description provided for @caloriesCreateCustomRecipe.
  ///
  /// In fr, this message translates to:
  /// **'Créer une recette personnalisée'**
  String get caloriesCreateCustomRecipe;

  /// No description provided for @caloriesCustomRecipe.
  ///
  /// In fr, this message translates to:
  /// **'Recette Perso'**
  String get caloriesCustomRecipe;

  /// No description provided for @caloriesAddIngredient.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter un ingrédient'**
  String get caloriesAddIngredient;

  /// No description provided for @caloriesIngredient.
  ///
  /// In fr, this message translates to:
  /// **'Ingrédient'**
  String get caloriesIngredient;

  /// No description provided for @caloriesGramsConsumed.
  ///
  /// In fr, this message translates to:
  /// **'Grammes consommés'**
  String get caloriesGramsConsumed;

  /// No description provided for @caloriesDeleteFoodQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer cet aliment ?'**
  String get caloriesDeleteFoodQuestion;

  /// No description provided for @caloriesEstimatedByAi.
  ///
  /// In fr, this message translates to:
  /// **'Estimé par IA'**
  String get caloriesEstimatedByAi;

  /// No description provided for @caloriesEstimatedByVisionAi.
  ///
  /// In fr, this message translates to:
  /// **'Repas estimé par Vision IA !'**
  String get caloriesEstimatedByVisionAi;

  /// No description provided for @caloriesPhotoLimitFree.
  ///
  /// In fr, this message translates to:
  /// **'Vous avez atteint la limite de 1 analyse photo IA par jour (version Free). Passez au Premium pour un usage illimité !'**
  String get caloriesPhotoLimitFree;

  /// No description provided for @caloriesAiLimitFree.
  ///
  /// In fr, this message translates to:
  /// **'Vous avez atteint la limite de 5 appels IA par jour (version Free). Passez au Premium pour un usage illimité !'**
  String get caloriesAiLimitFree;

  /// No description provided for @fastingNoActive.
  ///
  /// In fr, this message translates to:
  /// **'Aucun jeûne en cours'**
  String get fastingNoActive;

  /// No description provided for @fastingStartTitle.
  ///
  /// In fr, this message translates to:
  /// **'Démarrer un Jeûne'**
  String get fastingStartTitle;

  /// No description provided for @fastingChoosePlan.
  ///
  /// In fr, this message translates to:
  /// **'Choisir un Plan de Jeûne'**
  String get fastingChoosePlan;

  /// No description provided for @fastingConfigureAndStart.
  ///
  /// In fr, this message translates to:
  /// **'Configurer et Démarrer le Jeûne'**
  String get fastingConfigureAndStart;

  /// No description provided for @fastingStartPlanned.
  ///
  /// In fr, this message translates to:
  /// **'Démarrer le Jeûne Planifié'**
  String get fastingStartPlanned;

  /// No description provided for @fastingEndAndSave.
  ///
  /// In fr, this message translates to:
  /// **'Terminer et enregistrer le jeûne'**
  String get fastingEndAndSave;

  /// No description provided for @fastingEndQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Terminer le jeûne ?'**
  String get fastingEndQuestion;

  /// No description provided for @fastingEndConfirm.
  ///
  /// In fr, this message translates to:
  /// **'Voulez-vous terminer et enregistrer votre session de jeûne actuelle ?'**
  String get fastingEndConfirm;

  /// No description provided for @fastingNotFeelingWell.
  ///
  /// In fr, this message translates to:
  /// **'Je ne me sens pas bien (Arrêter)'**
  String get fastingNotFeelingWell;

  /// No description provided for @fastingSessionCancelled.
  ///
  /// In fr, this message translates to:
  /// **'Session annulée'**
  String get fastingSessionCancelled;

  /// No description provided for @fastingGoalReachedTitle.
  ///
  /// In fr, this message translates to:
  /// **'🎉 Objectif de Jeûne Atteint !'**
  String get fastingGoalReachedTitle;

  /// No description provided for @fastingElapsedTime.
  ///
  /// In fr, this message translates to:
  /// **'Temps écoulé'**
  String get fastingElapsedTime;

  /// No description provided for @fastingStartTime.
  ///
  /// In fr, this message translates to:
  /// **'Heure de début'**
  String get fastingStartTime;

  /// No description provided for @fastingEstimatedEndTime.
  ///
  /// In fr, this message translates to:
  /// **'Heure de fin (estimée)'**
  String get fastingEstimatedEndTime;

  /// No description provided for @fastingHistoryTitle.
  ///
  /// In fr, this message translates to:
  /// **'Historique des Jeûnes'**
  String get fastingHistoryTitle;

  /// No description provided for @fastingSummaryTitle.
  ///
  /// In fr, this message translates to:
  /// **'Résumé des Jeûnes'**
  String get fastingSummaryTitle;

  /// No description provided for @fastingNoPlannedDay.
  ///
  /// In fr, this message translates to:
  /// **'Aucun jeûne planifié pour ce jour.'**
  String get fastingNoPlannedDay;

  /// No description provided for @fastingNoRecent.
  ///
  /// In fr, this message translates to:
  /// **'Aucun jeûne récent.'**
  String get fastingNoRecent;

  /// No description provided for @fastingAddToDay.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter un jeûne à ce jour'**
  String get fastingAddToDay;

  /// No description provided for @fastingAlreadyActive.
  ///
  /// In fr, this message translates to:
  /// **'Un jeûne est déjà en cours...'**
  String get fastingAlreadyActive;

  /// No description provided for @fastingPremiumPlanOnly.
  ///
  /// In fr, this message translates to:
  /// **'Ce plan de jeûne est réservé aux membres Premium.'**
  String get fastingPremiumPlanOnly;

  /// No description provided for @fastingFutureWarning.
  ///
  /// In fr, this message translates to:
  /// **'Ce jeûne est prévu dans le futur.\nVous pourrez le démarrer le jour J.'**
  String get fastingFutureWarning;

  /// No description provided for @fastingProlongedWarning.
  ///
  /// In fr, this message translates to:
  /// **'Jeûne prolongé (>24h). Écoutez votre corps.'**
  String get fastingProlongedWarning;

  /// No description provided for @fastingSessions.
  ///
  /// In fr, this message translates to:
  /// **'Sessions'**
  String get fastingSessions;

  /// No description provided for @fastingGoalsReached.
  ///
  /// In fr, this message translates to:
  /// **'Objectifs atteints'**
  String get fastingGoalsReached;

  /// No description provided for @fastingGoalReached.
  ///
  /// In fr, this message translates to:
  /// **'Objectif atteint'**
  String get fastingGoalReached;

  /// No description provided for @fastingGoalNotReached.
  ///
  /// In fr, this message translates to:
  /// **'Non atteint'**
  String get fastingGoalNotReached;

  /// No description provided for @activitiesAddTitle.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter une activité'**
  String get activitiesAddTitle;

  /// No description provided for @activitiesAddManually.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter une activité manuellement'**
  String get activitiesAddManually;

  /// No description provided for @activitiesDescribeWorkout.
  ///
  /// In fr, this message translates to:
  /// **'Décrivez votre séance de sport'**
  String get activitiesDescribeWorkout;

  /// No description provided for @activitiesDescribeRequired.
  ///
  /// In fr, this message translates to:
  /// **'Veuillez décrire votre activité.'**
  String get activitiesDescribeRequired;

  /// No description provided for @activitiesFillRequired.
  ///
  /// In fr, this message translates to:
  /// **'Veuillez remplir les champs Description et Durée'**
  String get activitiesFillRequired;

  /// No description provided for @activitiesEstimateCaloriesAi.
  ///
  /// In fr, this message translates to:
  /// **'Estimer calories brûlées (IA)'**
  String get activitiesEstimateCaloriesAi;

  /// No description provided for @activitiesActivityType.
  ///
  /// In fr, this message translates to:
  /// **'Type d\'activité'**
  String get activitiesActivityType;

  /// No description provided for @activitiesNoActivityDate.
  ///
  /// In fr, this message translates to:
  /// **'Aucune activité enregistrée pour cette date. Ajoutez-en une !'**
  String get activitiesNoActivityDate;

  /// No description provided for @activitiesDeleteQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer l\'activité ?'**
  String get activitiesDeleteQuestion;

  /// No description provided for @activitiesWeeklyGoal.
  ///
  /// In fr, this message translates to:
  /// **'Objectif hebdomadaire'**
  String get activitiesWeeklyGoal;

  /// No description provided for @activitiesGenerateAtGym.
  ///
  /// In fr, this message translates to:
  /// **'Générer (Je suis à la salle !)'**
  String get activitiesGenerateAtGym;

  /// No description provided for @activitiesGenerateWeeklyPlan.
  ///
  /// In fr, this message translates to:
  /// **'Générer un plan pour la semaine'**
  String get activitiesGenerateWeeklyPlan;

  /// No description provided for @activitiesValidateSession.
  ///
  /// In fr, this message translates to:
  /// **'Valider cette séance'**
  String get activitiesValidateSession;

  /// No description provided for @activitiesSession.
  ///
  /// In fr, this message translates to:
  /// **'Séance'**
  String get activitiesSession;

  /// No description provided for @activitiesBeginner.
  ///
  /// In fr, this message translates to:
  /// **'🟢 Débutant'**
  String get activitiesBeginner;

  /// No description provided for @activitiesIntermediate.
  ///
  /// In fr, this message translates to:
  /// **'🟡 Intermédiaire'**
  String get activitiesIntermediate;

  /// No description provided for @activitiesAdvanced.
  ///
  /// In fr, this message translates to:
  /// **'🔴 Avancé'**
  String get activitiesAdvanced;

  /// No description provided for @evolutionWeightTitle.
  ///
  /// In fr, this message translates to:
  /// **'Évolution du poids'**
  String get evolutionWeightTitle;

  /// No description provided for @evolutionSaveWeight.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrer mon poids'**
  String get evolutionSaveWeight;

  /// No description provided for @evolutionNoWeight.
  ///
  /// In fr, this message translates to:
  /// **'Aucune mesure de poids enregistrée.'**
  String get evolutionNoWeight;

  /// No description provided for @evolutionAddOneWeightChart.
  ///
  /// In fr, this message translates to:
  /// **'Ajoutez au moins une pesée pour voir le graphique.'**
  String get evolutionAddOneWeightChart;

  /// No description provided for @evolutionAddTwoWeightsProj.
  ///
  /// In fr, this message translates to:
  /// **'Ajoutez au moins deux pesées pour activer les projections.'**
  String get evolutionAddTwoWeightsProj;

  /// No description provided for @evolutionDeleteWeightQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer la pesée ?'**
  String get evolutionDeleteWeightQuestion;

  /// No description provided for @evolutionDeletePhotoQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer la photo ?'**
  String get evolutionDeletePhotoQuestion;

  /// No description provided for @evolutionPhotoDeleteWarning.
  ///
  /// In fr, this message translates to:
  /// **'Cette photo sera définitivement supprimée.'**
  String get evolutionPhotoDeleteWarning;

  /// No description provided for @evolutionHistoryProjectionGoal.
  ///
  /// In fr, this message translates to:
  /// **'Historique • Projection • Objectif'**
  String get evolutionHistoryProjectionGoal;

  /// No description provided for @evolutionAiProjections8Weeks.
  ///
  /// In fr, this message translates to:
  /// **'Projections IA activées sur 8 semaines'**
  String get evolutionAiProjections8Weeks;

  /// No description provided for @evolutionGoalHistory.
  ///
  /// In fr, this message translates to:
  /// **'Historique des Objectifs'**
  String get evolutionGoalHistory;

  /// No description provided for @evolutionSetNewGoal.
  ///
  /// In fr, this message translates to:
  /// **'Définir un nouvel objectif'**
  String get evolutionSetNewGoal;

  /// No description provided for @evolutionNewGoalSaved.
  ///
  /// In fr, this message translates to:
  /// **'Nouvel objectif défini ! En route vers le succès !'**
  String get evolutionNewGoalSaved;

  /// No description provided for @evolutionCongratulations.
  ///
  /// In fr, this message translates to:
  /// **'🎉 Félicitations ! Objectif atteint !'**
  String get evolutionCongratulations;

  /// No description provided for @scanProductDetails.
  ///
  /// In fr, this message translates to:
  /// **'Détails du Produit'**
  String get scanProductDetails;

  /// No description provided for @scanBarcodeTitle.
  ///
  /// In fr, this message translates to:
  /// **'Scanner le code-barres'**
  String get scanBarcodeTitle;

  /// No description provided for @scanMultiShopping.
  ///
  /// In fr, this message translates to:
  /// **'Scan multiple / Courses'**
  String get scanMultiShopping;

  /// No description provided for @scanScannedCodes.
  ///
  /// In fr, this message translates to:
  /// **'Codes scannés'**
  String get scanScannedCodes;

  /// No description provided for @scanNoProduct.
  ///
  /// In fr, this message translates to:
  /// **'Aucun produit scanné'**
  String get scanNoProduct;

  /// No description provided for @scanNotFound.
  ///
  /// In fr, this message translates to:
  /// **'Produit non trouvé pour ce code-barres.'**
  String get scanNotFound;

  /// No description provided for @scanDeleteQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer ce scan ?'**
  String get scanDeleteQuestion;

  /// No description provided for @scanAddToJournal.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter au journal'**
  String get scanAddToJournal;

  /// No description provided for @scanNutritionPer100g.
  ///
  /// In fr, this message translates to:
  /// **'Repères Nutritionnels (pour 100g)'**
  String get scanNutritionPer100g;

  /// No description provided for @scanBetterAlternatives.
  ///
  /// In fr, this message translates to:
  /// **'Meilleures alternatives dans la même catégorie'**
  String get scanBetterAlternatives;

  /// No description provided for @scanNoBetterAlternative.
  ///
  /// In fr, this message translates to:
  /// **'Aucune meilleure alternative trouvée dans cette catégorie.'**
  String get scanNoBetterAlternative;

  /// No description provided for @scanEcoScoreOfficial.
  ///
  /// In fr, this message translates to:
  /// **'Eco-score Produit (Officiel)'**
  String get scanEcoScoreOfficial;

  /// No description provided for @scanEcoScoreAi.
  ///
  /// In fr, this message translates to:
  /// **'Eco-score Produit (Estimé par IA)'**
  String get scanEcoScoreAi;

  /// No description provided for @scanAdditivesOfficial.
  ///
  /// In fr, this message translates to:
  /// **'Additifs (Données Officielles)'**
  String get scanAdditivesOfficial;

  /// No description provided for @scanVeganProduct.
  ///
  /// In fr, this message translates to:
  /// **'Produit Végétalien (Vegan)'**
  String get scanVeganProduct;

  /// No description provided for @scanVegetarianProduct.
  ///
  /// In fr, this message translates to:
  /// **'Produit Végétarien'**
  String get scanVegetarianProduct;

  /// No description provided for @scanVegetarianUnknown.
  ///
  /// In fr, this message translates to:
  /// **'Statut végétarien inconnu'**
  String get scanVegetarianUnknown;

  /// No description provided for @scanLimitFree.
  ///
  /// In fr, this message translates to:
  /// **'Limite de 5 scans IA atteinte (Free). Passez Premium !'**
  String get scanLimitFree;

  /// No description provided for @subUpgradeVip.
  ///
  /// In fr, this message translates to:
  /// **'Passez à NutriZen VIP'**
  String get subUpgradeVip;

  /// No description provided for @subMonthly.
  ///
  /// In fr, this message translates to:
  /// **'Abonnement Mensuel'**
  String get subMonthly;

  /// No description provided for @subAnnual.
  ///
  /// In fr, this message translates to:
  /// **'Abonnement Annuel'**
  String get subAnnual;

  /// No description provided for @subSave20.
  ///
  /// In fr, this message translates to:
  /// **'ÉCONOMISEZ 20%'**
  String get subSave20;

  /// No description provided for @subCancelAnytime.
  ///
  /// In fr, this message translates to:
  /// **'Sans engagement, résiliable à tout moment'**
  String get subCancelAnytime;

  /// No description provided for @subManage.
  ///
  /// In fr, this message translates to:
  /// **'Gérer l\'abonnement'**
  String get subManage;

  /// No description provided for @subCancel.
  ///
  /// In fr, this message translates to:
  /// **'Annuler l\'abonnement'**
  String get subCancel;

  /// No description provided for @subFeaturesTitle.
  ///
  /// In fr, this message translates to:
  /// **'Fonctionnalités de l\'abonnement'**
  String get subFeaturesTitle;

  /// No description provided for @subWelcomeVip.
  ///
  /// In fr, this message translates to:
  /// **'🎉 Bienvenue dans NutriZen VIP ! Vos fonctionnalités sont débloquées.'**
  String get subWelcomeVip;

  /// No description provided for @subVipCongrats.
  ///
  /// In fr, this message translates to:
  /// **'Félicitations ! Vous bénéficiez de toutes les fonctionnalités illimitées.'**
  String get subVipCongrats;

  /// No description provided for @subRestoreSuccess.
  ///
  /// In fr, this message translates to:
  /// **'Achats restaurés avec succès ! Statut VIP en cours de synchronisation 🎉'**
  String get subRestoreSuccess;

  /// No description provided for @subRestoreNone.
  ///
  /// In fr, this message translates to:
  /// **'Aucun abonnement actif trouvé à restaurer.'**
  String get subRestoreNone;

  /// No description provided for @subOfferUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'Offre indisponible pour le moment. Veuillez réessayer.'**
  String get subOfferUnavailable;

  /// No description provided for @subOffersUnavailableRetry.
  ///
  /// In fr, this message translates to:
  /// **'Offres indisponibles — Réessayer'**
  String get subOffersUnavailableRetry;

  /// No description provided for @subPremiumFeature.
  ///
  /// In fr, this message translates to:
  /// **'Fonctionnalité Premium'**
  String get subPremiumFeature;

  /// No description provided for @subPremiumOnly.
  ///
  /// In fr, this message translates to:
  /// **'Cette fonctionnalité est réservée aux membres Premium.'**
  String get subPremiumOnly;

  /// No description provided for @subYourCreditsToday.
  ///
  /// In fr, this message translates to:
  /// **'Vos Crédits & Limites (Aujourd\'hui)'**
  String get subYourCreditsToday;

  /// No description provided for @subFeatureUnlimitedPhoto.
  ///
  /// In fr, this message translates to:
  /// **'Analyses photo IA illimitées'**
  String get subFeatureUnlimitedPhoto;

  /// No description provided for @subFeatureUnlimitedAi.
  ///
  /// In fr, this message translates to:
  /// **'Appels API Modèle IA illimités'**
  String get subFeatureUnlimitedAi;

  /// No description provided for @subFeatureWeeklyMenus.
  ///
  /// In fr, this message translates to:
  /// **'Génération de menus complets à la semaine'**
  String get subFeatureWeeklyMenus;

  /// No description provided for @subFeatureExtendedHistory.
  ///
  /// In fr, this message translates to:
  /// **'Historique étendu des données'**
  String get subFeatureExtendedHistory;

  /// No description provided for @subFeatureProactiveAi.
  ///
  /// In fr, this message translates to:
  /// **'Conseils IA personnalisés et proactifs'**
  String get subFeatureProactiveAi;

  /// No description provided for @subFeatureAdvancedFasting.
  ///
  /// In fr, this message translates to:
  /// **'Protocoles de jeûne avancés (20:4, OMAD, 36h)'**
  String get subFeatureAdvancedFasting;

  /// No description provided for @subFeatureUnlimitedScans.
  ///
  /// In fr, this message translates to:
  /// **'Scans IA de produits illimités et plus rapides'**
  String get subFeatureUnlimitedScans;

  /// No description provided for @profileTitle.
  ///
  /// In fr, this message translates to:
  /// **'Profil'**
  String get profileTitle;

  /// No description provided for @profileMyProfileAndGoals.
  ///
  /// In fr, this message translates to:
  /// **'Mon Profil et Objectifs'**
  String get profileMyProfileAndGoals;

  /// No description provided for @profileMainGoal.
  ///
  /// In fr, this message translates to:
  /// **'Objectif Principal'**
  String get profileMainGoal;

  /// No description provided for @profileDailyNutritionGoals.
  ///
  /// In fr, this message translates to:
  /// **'Objectifs Nutritionnels Journaliers'**
  String get profileDailyNutritionGoals;

  /// No description provided for @profileGoalsUpdated.
  ///
  /// In fr, this message translates to:
  /// **'Objectifs mis à jour !'**
  String get profileGoalsUpdated;

  /// No description provided for @profileWeightKg.
  ///
  /// In fr, this message translates to:
  /// **'Poids (kg)'**
  String get profileWeightKg;

  /// No description provided for @profileCurrentWeightKg.
  ///
  /// In fr, this message translates to:
  /// **'Poids Actuel (kg)'**
  String get profileCurrentWeightKg;

  /// No description provided for @profileTargetWeightKg.
  ///
  /// In fr, this message translates to:
  /// **'Poids Cible (kg)'**
  String get profileTargetWeightKg;

  /// No description provided for @profileCaloriesKcal.
  ///
  /// In fr, this message translates to:
  /// **'Calories (kcal)'**
  String get profileCaloriesKcal;

  /// No description provided for @profileProteinsG.
  ///
  /// In fr, this message translates to:
  /// **'Protéines (g)'**
  String get profileProteinsG;

  /// No description provided for @profileWaterLiters.
  ///
  /// In fr, this message translates to:
  /// **'Eau (Litres)'**
  String get profileWaterLiters;

  /// No description provided for @profileAppTheme.
  ///
  /// In fr, this message translates to:
  /// **'Thème de l\'application'**
  String get profileAppTheme;

  /// No description provided for @profileTheme.
  ///
  /// In fr, this message translates to:
  /// **'Thème'**
  String get profileTheme;

  /// No description provided for @profileTrainAtGym.
  ///
  /// In fr, this message translates to:
  /// **'Je m\'entraîne en salle de sport'**
  String get profileTrainAtGym;

  /// No description provided for @profileMyHomeEquipment.
  ///
  /// In fr, this message translates to:
  /// **'Mon matériel à la maison'**
  String get profileMyHomeEquipment;

  /// No description provided for @profileLegalAndGdpr.
  ///
  /// In fr, this message translates to:
  /// **'Informations Légales & RGPD'**
  String get profileLegalAndGdpr;

  /// No description provided for @profileTermsCguEula.
  ///
  /// In fr, this message translates to:
  /// **'Conditions Générales (CGU & EULA)'**
  String get profileTermsCguEula;

  /// No description provided for @profilePrivacyGdpr.
  ///
  /// In fr, this message translates to:
  /// **'Confidentialité (RGPD)'**
  String get profilePrivacyGdpr;

  /// No description provided for @profileMedicalWarning.
  ///
  /// In fr, this message translates to:
  /// **'Avertissement Médical & Santé'**
  String get profileMedicalWarning;

  /// No description provided for @profileDeleteAccountTitle.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer définitivement le compte ?'**
  String get profileDeleteAccountTitle;

  /// No description provided for @profileDeleteAccountBtn.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer mon compte et mes données'**
  String get profileDeleteAccountBtn;

  /// No description provided for @profileDeleteAccountConfirmBtn.
  ///
  /// In fr, this message translates to:
  /// **'Oui, tout supprimer'**
  String get profileDeleteAccountConfirmBtn;

  /// No description provided for @profileDeleteAccountWarning.
  ///
  /// In fr, this message translates to:
  /// **'Attention : Cette action est irréversible.\n\nToutes vos données associées (profil, journal nutritionnel, photos de progression, historiques de poids, jeûne, activités, badges, défis) seront définitivement effacées de nos serveurs conformément au RGPD.\n\nVoulez-vous vraiment continuer ?'**
  String get profileDeleteAccountWarning;

  /// No description provided for @profileDeleteAccountReauth.
  ///
  /// In fr, this message translates to:
  /// **'Par sécurité avant la suppression définitive de toutes vos données, veuillez confirmer votre mot de passe.'**
  String get profileDeleteAccountReauth;

  /// No description provided for @profileHiddenTabs.
  ///
  /// In fr, this message translates to:
  /// **'Onglets masqués'**
  String get profileHiddenTabs;

  /// No description provided for @profileDragToReorder.
  ///
  /// In fr, this message translates to:
  /// **'Glisser pour réorganiser'**
  String get profileDragToReorder;

  /// No description provided for @profileDeduceGoalAi.
  ///
  /// In fr, this message translates to:
  /// **'Déduire l\'objectif avec l\'IA'**
  String get profileDeduceGoalAi;

  /// No description provided for @mainAiCalculatedOtherwise.
  ///
  /// In fr, this message translates to:
  /// **'Calculées par IA sinon'**
  String get mainAiCalculatedOtherwise;

  /// No description provided for @mainCategoryRating.
  ///
  /// In fr, this message translates to:
  /// **'Note Catégorie'**
  String get mainCategoryRating;

  /// No description provided for @mainRegeneration36h.
  ///
  /// In fr, this message translates to:
  /// **'Régénération (36h+)'**
  String get mainRegeneration36h;

  /// No description provided for @mainGoalWithDuration.
  ///
  /// In fr, this message translates to:
  /// **'Objectif : {duration}'**
  String mainGoalWithDuration(String duration);

  /// No description provided for @mainStartWithPlan.
  ///
  /// In fr, this message translates to:
  /// **'Démarrer : {plan}'**
  String mainStartWithPlan(String plan);

  /// No description provided for @mainEatTooSweetQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Tendance à manger trop sucré ?'**
  String get mainEatTooSweetQuestion;

  /// No description provided for @mainEatTooSaltyQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Tendance à manger trop salé ?'**
  String get mainEatTooSaltyQuestion;

  /// No description provided for @mainCodeAdded.
  ///
  /// In fr, this message translates to:
  /// **'Code ajouté : {code}'**
  String mainCodeAdded(String code);

  /// No description provided for @mainNextChallengeCongrats.
  ///
  /// In fr, this message translates to:
  /// **'Félicitations pour votre progression ! Quel est votre prochain défi ?'**
  String get mainNextChallengeCongrats;

  /// No description provided for @mainGoalReachedKeepGoing.
  ///
  /// In fr, this message translates to:
  /// **'Vous avez atteint votre objectif. Continuez sur cette lancée !'**
  String get mainGoalReachedKeepGoing;

  /// No description provided for @mainProductsAddedHistory.
  ///
  /// In fr, this message translates to:
  /// **'{added} / {total} produits ajoutés à votre historique.'**
  String mainProductsAddedHistory(int added, int total);

  /// No description provided for @mainGoalWithLabel.
  ///
  /// In fr, this message translates to:
  /// **'Objectif : {goal}'**
  String mainGoalWithLabel(String goal);

  /// No description provided for @mainWeeklyBurnedProgress.
  ///
  /// In fr, this message translates to:
  /// **'{burned} / {goal} kcal brûlées'**
  String mainWeeklyBurnedProgress(String burned, String goal);

  /// No description provided for @mainWorkoutSetsRepsRest.
  ///
  /// In fr, this message translates to:
  /// **'{sets} séries × {reps} reps (repos : {rest}s)'**
  String mainWorkoutSetsRepsRest(String sets, String reps, String rest);

  /// No description provided for @mainExploreExercisesSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Explorez plus de 800 exercices avec guides visuels'**
  String get mainExploreExercisesSubtitle;

  /// No description provided for @mainSaveWeightForDate.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrer le poids pour le {date}'**
  String mainSaveWeightForDate(String date);

  /// No description provided for @mainConfirmDeleteWeightDate.
  ///
  /// In fr, this message translates to:
  /// **'Voulez-vous vraiment supprimer la pesée du {date} ?'**
  String mainConfirmDeleteWeightDate(String date);

  /// No description provided for @mainNoEcoDataProduct.
  ///
  /// In fr, this message translates to:
  /// **'Aucune donnée environnementale détaillée disponible pour ce produit.'**
  String get mainNoEcoDataProduct;

  /// No description provided for @mainRecipeAddedName.
  ///
  /// In fr, this message translates to:
  /// **'Recette ajoutée : {name}'**
  String mainRecipeAddedName(String name);

  /// No description provided for @mainEstimatedByAiSource.
  ///
  /// In fr, this message translates to:
  /// **'Estimé par IA ({source})'**
  String mainEstimatedByAiSource(String source);

  /// No description provided for @mainFastStartedEndAt.
  ///
  /// In fr, this message translates to:
  /// **'Jeûne démarré ! Fin prévue à {time}'**
  String mainFastStartedEndAt(String time);

  /// No description provided for @mainFastAddedOnDate.
  ///
  /// In fr, this message translates to:
  /// **'Jeûne {plan} ajouté le {date}'**
  String mainFastAddedOnDate(String plan, String date);

  /// No description provided for @mainDatePassed.
  ///
  /// In fr, this message translates to:
  /// **'Cette date est passée.'**
  String get mainDatePassed;

  /// No description provided for @mainStartAtTime.
  ///
  /// In fr, this message translates to:
  /// **'Début : {time}'**
  String mainStartAtTime(String time);

  /// No description provided for @mainFastOfDuration.
  ///
  /// In fr, this message translates to:
  /// **'Jeûne de {duration}'**
  String mainFastOfDuration(String duration);

  /// No description provided for @mainEndedOnDate.
  ///
  /// In fr, this message translates to:
  /// **'Terminé le {date}'**
  String mainEndedOnDate(String date);

  /// No description provided for @mainRecommendedForYou.
  ///
  /// In fr, this message translates to:
  /// **'Recommandé pour vous'**
  String get mainRecommendedForYou;

  /// No description provided for @mainScannedOnDate.
  ///
  /// In fr, this message translates to:
  /// **'Scanné le {date}'**
  String mainScannedOnDate(String date);

  /// No description provided for @mainEstimatedLeanMass.
  ///
  /// In fr, this message translates to:
  /// **'Masse maigre estimée : {mass} kg'**
  String mainEstimatedLeanMass(String mass);

  /// No description provided for @mainCountryAtSignup.
  ///
  /// In fr, this message translates to:
  /// **'Pays : {country} (Défini à l\'inscription)'**
  String mainCountryAtSignup(String country);

  /// No description provided for @mainDietPoorDetail.
  ///
  /// In fr, this message translates to:
  /// **'Souvent peu équilibrée (transformés, etc.)'**
  String get mainDietPoorDetail;

  /// No description provided for @mainYourHealthGoals.
  ///
  /// In fr, this message translates to:
  /// **'Vos objectifs de santé'**
  String get mainYourHealthGoals;

  /// No description provided for @mainNoGoalDefinedYet.
  ///
  /// In fr, this message translates to:
  /// **'Aucun objectif défini pour le moment.'**
  String get mainNoGoalDefinedYet;

  /// No description provided for @mainDeleteAccountPermanentTitle.
  ///
  /// In fr, this message translates to:
  /// **'Suppression définitive du compte'**
  String get mainDeleteAccountPermanentTitle;

  /// No description provided for @mainDeleteAccountGdprNotice.
  ///
  /// In fr, this message translates to:
  /// **'Conformément aux exigences d\'Apple (5.1.1(v)), de Google Play et du RGPD, vous pouvez supprimer définitivement votre compte et effacer l\'intégralité de vos données personnelles.'**
  String get mainDeleteAccountGdprNotice;

  /// No description provided for @mainVipStoreManageNotice.
  ///
  /// In fr, this message translates to:
  /// **'Les abonnements NutriZen VIP sont gérés directement par votre boutique d\'applications (Google Play / App Store). Vous pouvez annuler ou modifier votre renouvellement à tout moment depuis vos paramètres d\'abonnement.'**
  String get mainVipStoreManageNotice;

  /// No description provided for @mainScannedItemsPressFinish.
  ///
  /// In fr, this message translates to:
  /// **'{count} article(s) scanné(s). Appuyez sur Terminer lorsque vous avez terminé.'**
  String mainScannedItemsPressFinish(int count);

  /// No description provided for @notifCarbSpikeTitle.
  ///
  /// In fr, this message translates to:
  /// **'Astuce Énergie 🚶'**
  String get notifCarbSpikeTitle;

  /// No description provided for @notifCarbSpikeBody.
  ///
  /// In fr, this message translates to:
  /// **'Ce repas est riche en glucides. Une marche de 15 minutes peut vous aider à garder une énergie stable.'**
  String get notifCarbSpikeBody;

  /// No description provided for @notifRecoveryFastTitle.
  ///
  /// In fr, this message translates to:
  /// **'Récupération & Jeûne ⏱️'**
  String get notifRecoveryFastTitle;

  /// No description provided for @notifRecoveryFastBody.
  ///
  /// In fr, this message translates to:
  /// **'Activité intense enregistrée. Pensez à bien vous hydrater et à privilégier les protéines lors de votre prochaine fenêtre alimentaire.'**
  String get notifRecoveryFastBody;

  /// No description provided for @notifFridayPredictTitle.
  ///
  /// In fr, this message translates to:
  /// **'Anticipez le week-end ! 🍕'**
  String get notifFridayPredictTitle;

  /// No description provided for @notifFridayPredictBody.
  ///
  /// In fr, this message translates to:
  /// **'Le vendredi soir est souvent plus tentant. Jetez un œil à vos idées de recettes équilibrées pour vous faire plaisir sereinement.'**
  String get notifFridayPredictBody;

  /// No description provided for @notifPlateauTitle.
  ///
  /// In fr, this message translates to:
  /// **'Période de stagnation détectée 🛑'**
  String get notifPlateauTitle;

  /// No description provided for @notifPlateauBody.
  ///
  /// In fr, this message translates to:
  /// **'Votre poids semble stable malgré votre déficit. Une courte pause au maintien calorique (5 à 7 jours) peut aider votre organisme à souffler.'**
  String get notifPlateauBody;

  /// No description provided for @notifPlateauReturn.
  ///
  /// In fr, this message translates to:
  /// **'Stagnation détectée : prévoyez 5 à 7 jours au maintien calorique pour retrouver de l\'élan (hors avis médical).'**
  String get notifPlateauReturn;

  /// No description provided for @notifSleepCravingTitle.
  ///
  /// In fr, this message translates to:
  /// **'Sommeil & Appétit ⚡'**
  String get notifSleepCravingTitle;

  /// No description provided for @notifSleepCravingBody.
  ///
  /// In fr, this message translates to:
  /// **'Avec moins de 6h de sommeil, les envies de grignotage sont plus fréquentes. Privilégiez les protéines et les fibres aujourd\'hui !'**
  String get notifSleepCravingBody;

  /// No description provided for @notifFridayEveningTitle.
  ///
  /// In fr, this message translates to:
  /// **'Anticipez votre soirée ! 🍕'**
  String get notifFridayEveningTitle;

  /// No description provided for @notifFridayEveningBody.
  ///
  /// In fr, this message translates to:
  /// **'Le vendredi soir est propice aux excès. Découvrez nos recettes réconfortantes et équilibrées dans l\'onglet Menus & IA !'**
  String get notifFridayEveningBody;

  /// No description provided for @notifDuelCreatedTitle.
  ///
  /// In fr, this message translates to:
  /// **'Nouveau Défi Lancé ! 🔥'**
  String get notifDuelCreatedTitle;

  /// No description provided for @notifDuelCreatedBody.
  ///
  /// In fr, this message translates to:
  /// **'Vous avez défié {opponent} sur le thème {theme} !'**
  String notifDuelCreatedBody(String opponent, String theme);

  /// No description provided for @notifDuelAcceptedTitle.
  ///
  /// In fr, this message translates to:
  /// **'Duel Accepté ! ⚔️'**
  String get notifDuelAcceptedTitle;

  /// No description provided for @notifDuelAcceptedBody.
  ///
  /// In fr, this message translates to:
  /// **'Le duel est désormais actif. Que le meilleur gagne !'**
  String get notifDuelAcceptedBody;

  /// No description provided for @notifEncouragementSentTitle.
  ///
  /// In fr, this message translates to:
  /// **'Encouragement envoyé ! 💪'**
  String get notifEncouragementSentTitle;

  /// No description provided for @notifEncouragementSentBody.
  ///
  /// In fr, this message translates to:
  /// **'Vous avez envoyé de la force à {name} !'**
  String notifEncouragementSentBody(String name);

  /// No description provided for @walkthroughMenuLabel.
  ///
  /// In fr, this message translates to:
  /// **'Visite guidée'**
  String get walkthroughMenuLabel;

  /// No description provided for @walkthroughSkip.
  ///
  /// In fr, this message translates to:
  /// **'Passer'**
  String get walkthroughSkip;

  /// No description provided for @walkthroughNext.
  ///
  /// In fr, this message translates to:
  /// **'Suivant'**
  String get walkthroughNext;

  /// No description provided for @walkthroughBack.
  ///
  /// In fr, this message translates to:
  /// **'Précédent'**
  String get walkthroughBack;

  /// No description provided for @walkthroughFinish.
  ///
  /// In fr, this message translates to:
  /// **'Commencer'**
  String get walkthroughFinish;

  /// No description provided for @walkthroughStepCounter.
  ///
  /// In fr, this message translates to:
  /// **'Étape {current} sur {total}'**
  String walkthroughStepCounter(int current, int total);

  /// No description provided for @walkthroughWelcomeTitle.
  ///
  /// In fr, this message translates to:
  /// **'Bienvenue sur NutriZen !'**
  String get walkthroughWelcomeTitle;

  /// No description provided for @walkthroughWelcomeDesc.
  ///
  /// In fr, this message translates to:
  /// **'Votre tableau de bord centralise calories, macros, hydratation, activité et série quotidienne en un coup d\'œil.'**
  String get walkthroughWelcomeDesc;

  /// No description provided for @walkthroughWelcomeTip1.
  ///
  /// In fr, this message translates to:
  /// **'Suivez vos objectifs nutritionnels et votre hydratation chaque jour.'**
  String get walkthroughWelcomeTip1;

  /// No description provided for @walkthroughWelcomeTip2.
  ///
  /// In fr, this message translates to:
  /// **'Maintenez votre série quotidienne pour débloquer des récompenses.'**
  String get walkthroughWelcomeTip2;

  /// No description provided for @walkthroughMealsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Suivi des Repas & Scanner'**
  String get walkthroughMealsTitle;

  /// No description provided for @walkthroughMealsDesc.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrez vos repas rapidement, scannez vos produits alimentaires et créez vos propres recettes équilibrées.'**
  String get walkthroughMealsDesc;

  /// No description provided for @walkthroughMealsTip1.
  ///
  /// In fr, this message translates to:
  /// **'Scannez un code-barres pour voir Nutri-Score, additifs et impact écologique.'**
  String get walkthroughMealsTip1;

  /// No description provided for @walkthroughMealsTip2.
  ///
  /// In fr, this message translates to:
  /// **'Créez des recettes personnalisées avec calcul automatique des macros.'**
  String get walkthroughMealsTip2;

  /// No description provided for @walkthroughMenusTitle.
  ///
  /// In fr, this message translates to:
  /// **'Menus & Coaching IA'**
  String get walkthroughMenusTitle;

  /// No description provided for @walkthroughMenusDesc.
  ///
  /// In fr, this message translates to:
  /// **'Planifiez votre semaine alimentaire et recevez des suggestions de repas adaptées à vos objectifs et préférences.'**
  String get walkthroughMenusDesc;

  /// No description provided for @walkthroughMenusTip1.
  ///
  /// In fr, this message translates to:
  /// **'Générez des idées de menus équilibrés en un clic grâce à l\'IA.'**
  String get walkthroughMenusTip1;

  /// No description provided for @walkthroughMenusTip2.
  ///
  /// In fr, this message translates to:
  /// **'Ajoutez directement un repas planifié à votre journal du jour.'**
  String get walkthroughMenusTip2;

  /// No description provided for @walkthroughActivitiesTitle.
  ///
  /// In fr, this message translates to:
  /// **'Activités, Pas & Exercices'**
  String get walkthroughActivitiesTitle;

  /// No description provided for @walkthroughActivitiesDesc.
  ///
  /// In fr, this message translates to:
  /// **'Suivez vos pas quotidiens, vos entraînements et les calories brûlées pour équilibrer votre dépense énergétique.'**
  String get walkthroughActivitiesDesc;

  /// No description provided for @walkthroughActivitiesTip1.
  ///
  /// In fr, this message translates to:
  /// **'Explorez la bibliothèque d\'exercices pour enregistrer vos séances.'**
  String get walkthroughActivitiesTip1;

  /// No description provided for @walkthroughActivitiesTip2.
  ///
  /// In fr, this message translates to:
  /// **'Synchronisez vos données santé pour un suivi automatique.'**
  String get walkthroughActivitiesTip2;

  /// No description provided for @walkthroughFastingTitle.
  ///
  /// In fr, this message translates to:
  /// **'Jeûne Intermittent'**
  String get walkthroughFastingTitle;

  /// No description provided for @walkthroughFastingDesc.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez votre protocole (16:8, 18:6, 20:4...) et suivez votre chronomètre ainsi que vos phases métaboliques.'**
  String get walkthroughFastingDesc;

  /// No description provided for @walkthroughFastingTip1.
  ///
  /// In fr, this message translates to:
  /// **'Lancez et terminez vos sessions de jeûne en un geste.'**
  String get walkthroughFastingTip1;

  /// No description provided for @walkthroughFastingTip2.
  ///
  /// In fr, this message translates to:
  /// **'Consultez l\'historique et suivez un programme mensuel adapté.'**
  String get walkthroughFastingTip2;

  /// No description provided for @walkthroughProgressTitle.
  ///
  /// In fr, this message translates to:
  /// **'Évolution, Badges & Communauté'**
  String get walkthroughProgressTitle;

  /// No description provided for @walkthroughProgressDesc.
  ///
  /// In fr, this message translates to:
  /// **'Visualisez vos courbes de poids et calories, débloquez des badges et motivez-vous avec vos amis.'**
  String get walkthroughProgressDesc;

  /// No description provided for @walkthroughProgressTip1.
  ///
  /// In fr, this message translates to:
  /// **'Personnalisez vos onglets et votre thème à tout moment dans le menu.'**
  String get walkthroughProgressTip1;

  /// No description provided for @walkthroughProgressTip2.
  ///
  /// In fr, this message translates to:
  /// **'Vous pouvez relancer cette visite guidée quand vous le souhaitez dans les paramètres.'**
  String get walkthroughProgressTip2;

  /// No description provided for @settingsAppAndSupportTitle.
  ///
  /// In fr, this message translates to:
  /// **'Application & Support'**
  String get settingsAppAndSupportTitle;

  /// No description provided for @settingsRateAppTitle.
  ///
  /// In fr, this message translates to:
  /// **'Noter NutriZen'**
  String get settingsRateAppTitle;

  /// No description provided for @settingsRateAppSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Soutenez-nous en laissant une note sur le Play Store'**
  String get settingsRateAppSubtitle;

  /// No description provided for @settingsShareAppTitle.
  ///
  /// In fr, this message translates to:
  /// **'Partager l\'application'**
  String get settingsShareAppTitle;

  /// No description provided for @settingsShareAppSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Recommandez NutriZen à vos amis et proches'**
  String get settingsShareAppSubtitle;

  /// No description provided for @settingsWalkthroughTitle.
  ///
  /// In fr, this message translates to:
  /// **'Visite guidée'**
  String get settingsWalkthroughTitle;

  /// No description provided for @settingsWalkthroughSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Revoir le tutoriel de découverte des fonctionnalités'**
  String get settingsWalkthroughSubtitle;

  /// No description provided for @settingsFeedbackTitle.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer un avis'**
  String get settingsFeedbackTitle;

  /// No description provided for @settingsFeedbackSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Partagez vos suggestions ou signalez un problème'**
  String get settingsFeedbackSubtitle;

  /// No description provided for @settingsCustomizeTabs.
  ///
  /// In fr, this message translates to:
  /// **'Personnaliser les onglets'**
  String get settingsCustomizeTabs;

  /// No description provided for @shareAppMessage.
  ///
  /// In fr, this message translates to:
  /// **'Découvre NutriZen, l\'application complète pour suivre ta nutrition, tes repas, tes activités et ton jeûne intermittent ! Télécharge-la ici : {url}'**
  String shareAppMessage(String url);

  /// No description provided for @shareAppSubject.
  ///
  /// In fr, this message translates to:
  /// **'Découvre NutriZen !'**
  String get shareAppSubject;

  /// No description provided for @feedbackDialogTitle.
  ///
  /// In fr, this message translates to:
  /// **'Votre avis compte'**
  String get feedbackDialogTitle;

  /// No description provided for @feedbackDialogSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Aidez-nous à améliorer NutriZen en partageant vos idées ou remarques.'**
  String get feedbackDialogSubtitle;

  /// No description provided for @feedbackCategorySuggestion.
  ///
  /// In fr, this message translates to:
  /// **'Suggestion'**
  String get feedbackCategorySuggestion;

  /// No description provided for @feedbackCategoryBug.
  ///
  /// In fr, this message translates to:
  /// **'Problème'**
  String get feedbackCategoryBug;

  /// No description provided for @feedbackCategoryQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Question'**
  String get feedbackCategoryQuestion;

  /// No description provided for @feedbackCategoryOther.
  ///
  /// In fr, this message translates to:
  /// **'Autre'**
  String get feedbackCategoryOther;

  /// No description provided for @feedbackMessageHint.
  ///
  /// In fr, this message translates to:
  /// **'Décrivez votre suggestion ou remarque...'**
  String get feedbackMessageHint;

  /// No description provided for @feedbackEmptyError.
  ///
  /// In fr, this message translates to:
  /// **'Veuillez saisir un message avant d\'envoyer.'**
  String get feedbackEmptyError;

  /// No description provided for @feedbackSentSuccess.
  ///
  /// In fr, this message translates to:
  /// **'Merci ! Votre retour a bien été envoyé.'**
  String get feedbackSentSuccess;

  /// No description provided for @feedbackSentError.
  ///
  /// In fr, this message translates to:
  /// **'Impossible d\'envoyer le retour pour le moment. Réessayez plus tard.'**
  String get feedbackSentError;

  /// No description provided for @badgeSocialDuelWinTitle.
  ///
  /// In fr, this message translates to:
  /// **'Champion de Duel'**
  String get badgeSocialDuelWinTitle;

  /// No description provided for @badgeSocialDuelWinDesc.
  ///
  /// In fr, this message translates to:
  /// **'Remporter un duel face à un ami.'**
  String get badgeSocialDuelWinDesc;

  /// No description provided for @badgeMealPlanner5Title.
  ///
  /// In fr, this message translates to:
  /// **'Organisateur Culinaire'**
  String get badgeMealPlanner5Title;

  /// No description provided for @badgeMealPlanner5Desc.
  ///
  /// In fr, this message translates to:
  /// **'Planifier 5 repas dans votre calendrier Menus & IA.'**
  String get badgeMealPlanner5Desc;

  /// No description provided for @badgeFridgeChefTitle.
  ///
  /// In fr, this message translates to:
  /// **'Chef Anti-Gaspi'**
  String get badgeFridgeChefTitle;

  /// No description provided for @badgeFridgeChefDesc.
  ///
  /// In fr, this message translates to:
  /// **'Créer une recette avec le mode Vide-Frigo IA.'**
  String get badgeFridgeChefDesc;

  /// No description provided for @badgeFastingMaster10Title.
  ///
  /// In fr, this message translates to:
  /// **'Maître du Jeûne'**
  String get badgeFastingMaster10Title;

  /// No description provided for @badgeFastingMaster10Desc.
  ///
  /// In fr, this message translates to:
  /// **'Compléter 10 sessions de jeûne au total.'**
  String get badgeFastingMaster10Desc;

  /// No description provided for @badgeWorkoutStreak5Title.
  ///
  /// In fr, this message translates to:
  /// **'Athlète Régulier'**
  String get badgeWorkoutStreak5Title;

  /// No description provided for @badgeWorkoutStreak5Desc.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrer 5 séances d\'activité physique.'**
  String get badgeWorkoutStreak5Desc;

  /// No description provided for @badgeScanMaster20Title.
  ///
  /// In fr, this message translates to:
  /// **'Scanner Pro'**
  String get badgeScanMaster20Title;

  /// No description provided for @badgeScanMaster20Desc.
  ///
  /// In fr, this message translates to:
  /// **'Scanner 20 produits alimentaires différents.'**
  String get badgeScanMaster20Desc;

  /// No description provided for @badgeWeightTracker5Title.
  ///
  /// In fr, this message translates to:
  /// **'Suivi Rigoureux'**
  String get badgeWeightTracker5Title;

  /// No description provided for @badgeWeightTracker5Desc.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrer 5 pesées dans l\'onglet Évolution.'**
  String get badgeWeightTracker5Desc;

  /// No description provided for @notifChannelHealthName.
  ///
  /// In fr, this message translates to:
  /// **'Santé & Métabolisme'**
  String get notifChannelHealthName;

  /// No description provided for @notifChannelHealthDesc.
  ///
  /// In fr, this message translates to:
  /// **'Conseils nutritionnels et prévention'**
  String get notifChannelHealthDesc;

  /// No description provided for @notifChannelFastingName.
  ///
  /// In fr, this message translates to:
  /// **'Suivi du Jeûne'**
  String get notifChannelFastingName;

  /// No description provided for @notifChannelFastingDesc.
  ///
  /// In fr, this message translates to:
  /// **'Alertes de début, fin et étapes métaboliques du jeûne'**
  String get notifChannelFastingDesc;

  /// No description provided for @notifChannelFastingOngoingName.
  ///
  /// In fr, this message translates to:
  /// **'Jeûne en cours (silencieux)'**
  String get notifChannelFastingOngoingName;

  /// No description provided for @notifChannelFastingOngoingDesc.
  ///
  /// In fr, this message translates to:
  /// **'Notification persistante avec compte à rebours du jeûne'**
  String get notifChannelFastingOngoingDesc;

  /// No description provided for @notifChannelSocialName.
  ///
  /// In fr, this message translates to:
  /// **'Social & Duels'**
  String get notifChannelSocialName;

  /// No description provided for @notifChannelSocialDesc.
  ///
  /// In fr, this message translates to:
  /// **'Défis reçus, encouragements et victoires entre amis'**
  String get notifChannelSocialDesc;

  /// No description provided for @notifFastingGoalReachedTitle.
  ///
  /// In fr, this message translates to:
  /// **'Jeûne terminé 🎉'**
  String get notifFastingGoalReachedTitle;

  /// No description provided for @notifFastingOngoingTitle.
  ///
  /// In fr, this message translates to:
  /// **'Jeûne en cours ⏱️'**
  String get notifFastingOngoingTitle;

  /// No description provided for @notifFastingGoalReachedBody.
  ///
  /// In fr, this message translates to:
  /// **'Objectif atteint ({time}) • Vous pouvez rompre le jeûne'**
  String notifFastingGoalReachedBody(String time);

  /// No description provided for @notifFastingOngoingBody.
  ///
  /// In fr, this message translates to:
  /// **'Fin prévue à {time} • Progression : {percent}%'**
  String notifFastingOngoingBody(String time, String percent);

  /// No description provided for @timeAgoJustNow.
  ///
  /// In fr, this message translates to:
  /// **'À l\'instant'**
  String get timeAgoJustNow;

  /// No description provided for @timeAgoMinutes.
  ///
  /// In fr, this message translates to:
  /// **'Il y a {count} min'**
  String timeAgoMinutes(String count);

  /// No description provided for @timeAgoHours.
  ///
  /// In fr, this message translates to:
  /// **'Il y a {count}h'**
  String timeAgoHours(String count);

  /// No description provided for @timeAgoDays.
  ///
  /// In fr, this message translates to:
  /// **'Il y a {count}j'**
  String timeAgoDays(String count);

  /// No description provided for @socialUsernameLabel.
  ///
  /// In fr, this message translates to:
  /// **'Pseudo (ou e-mail)'**
  String get socialUsernameLabel;

  /// No description provided for @socialUsernameHint.
  ///
  /// In fr, this message translates to:
  /// **'Ex: AlexFit'**
  String get socialUsernameHint;

  /// No description provided for @socialUserNotFound.
  ///
  /// In fr, this message translates to:
  /// **'Aucun utilisateur trouvé avec ce pseudo.'**
  String get socialUserNotFound;

  /// No description provided for @unitHours.
  ///
  /// In fr, this message translates to:
  /// **'heures'**
  String get unitHours;

  /// No description provided for @unitSteps.
  ///
  /// In fr, this message translates to:
  /// **'pas'**
  String get unitSteps;

  /// No description provided for @onboardingAthleteGoalHint.
  ///
  /// In fr, this message translates to:
  /// **'En tant que sportif/ve, choisissez l\'objectif qui correspond à votre phase actuelle (prise de masse, maintien, sèche).'**
  String get onboardingAthleteGoalHint;

  /// No description provided for @onboardingNormalWeightGoalHint.
  ///
  /// In fr, this message translates to:
  /// **'Votre poids est dans la norme. Choisissez l\'objectif qui correspond le mieux à vos attentes.'**
  String get onboardingNormalWeightGoalHint;

  /// No description provided for @onboardingMeasurementsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Saisissez vos mensurations en cm :'**
  String get onboardingMeasurementsTitle;

  /// No description provided for @onboardingNeckLabel.
  ///
  /// In fr, this message translates to:
  /// **'Tour de cou (cm)'**
  String get onboardingNeckLabel;

  /// No description provided for @onboardingWaistLabel.
  ///
  /// In fr, this message translates to:
  /// **'Tour de taille (cm) - au nombril'**
  String get onboardingWaistLabel;

  /// No description provided for @onboardingHipsLabel.
  ///
  /// In fr, this message translates to:
  /// **'Tour de hanches (cm) - au plus large'**
  String get onboardingHipsLabel;

  /// No description provided for @commonCalculate.
  ///
  /// In fr, this message translates to:
  /// **'Calculer'**
  String get commonCalculate;

  /// No description provided for @onboardingHealthHypertension.
  ///
  /// In fr, this message translates to:
  /// **'Hypertension'**
  String get onboardingHealthHypertension;

  /// No description provided for @onboardingHealthCeliac.
  ///
  /// In fr, this message translates to:
  /// **'Maladie Cœliaque'**
  String get onboardingHealthCeliac;

  /// No description provided for @onboardingHealthAllergies.
  ///
  /// In fr, this message translates to:
  /// **'Allergies'**
  String get onboardingHealthAllergies;

  /// No description provided for @onboardingMedicalDisclaimer.
  ///
  /// In fr, this message translates to:
  /// **'NutriZen ne dispense pas d\'avis médical. Consultez un professionnel de santé avant tout changement diététique ou jeûne prolongé.'**
  String get onboardingMedicalDisclaimer;

  /// No description provided for @onboardingAcceptTermsPrefix.
  ///
  /// In fr, this message translates to:
  /// **'J\'accepte sans réserve les '**
  String get onboardingAcceptTermsPrefix;

  /// No description provided for @menuScheduleMealTitle.
  ///
  /// In fr, this message translates to:
  /// **'Planifier : {name}'**
  String menuScheduleMealTitle(String name);

  /// No description provided for @menuDateLabel.
  ///
  /// In fr, this message translates to:
  /// **'Date'**
  String get menuDateLabel;

  /// No description provided for @menuMealTypeLabel.
  ///
  /// In fr, this message translates to:
  /// **'Type de repas'**
  String get menuMealTypeLabel;

  /// No description provided for @menuCategoryMain.
  ///
  /// In fr, this message translates to:
  /// **'Plat'**
  String get menuCategoryMain;

  /// No description provided for @menuCategorySeafood.
  ///
  /// In fr, this message translates to:
  /// **'Poisson'**
  String get menuCategorySeafood;

  /// No description provided for @menuCategoryDessert.
  ///
  /// In fr, this message translates to:
  /// **'Dessert'**
  String get menuCategoryDessert;

  /// No description provided for @menuFridgeOtherLeftovers.
  ///
  /// In fr, this message translates to:
  /// **'Autres restes (optionnel)'**
  String get menuFridgeOtherLeftovers;

  /// No description provided for @menuFridgeOtherLeftoversHint.
  ///
  /// In fr, this message translates to:
  /// **'Ex: courgette, reste de saumon, mozzarella'**
  String get menuFridgeOtherLeftoversHint;

  /// No description provided for @menuFridgePlanFor.
  ///
  /// In fr, this message translates to:
  /// **'Planifier pour'**
  String get menuFridgePlanFor;

  /// No description provided for @menuFridgeBannerTitle.
  ///
  /// In fr, this message translates to:
  /// **'J\'ai ces ingrédients dans mon frigo...'**
  String get menuFridgeBannerTitle;

  /// No description provided for @menuRecipeAddedToPlan.
  ///
  /// In fr, this message translates to:
  /// **'Recette \"{name}\" ajoutée à votre Plan du {date} !'**
  String menuRecipeAddedToPlan(String name, String date);

  /// No description provided for @menuAddedToCalories.
  ///
  /// In fr, this message translates to:
  /// **'\"{name}\" ({calories} kcal) ajouté à l\'onglet Calories !'**
  String menuAddedToCalories(String name, String calories);

  /// No description provided for @menuAddedOneMoreToCalories.
  ///
  /// In fr, this message translates to:
  /// **'+1 \"{name}\" ajouté aux Calories (×{count})'**
  String menuAddedOneMoreToCalories(String name, String count);

  /// No description provided for @menuAddToCaloriesBtn.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter aux Calories'**
  String get menuAddToCaloriesBtn;

  /// No description provided for @menuViewRecipeBtn.
  ///
  /// In fr, this message translates to:
  /// **'Voir la recette'**
  String get menuViewRecipeBtn;

  /// No description provided for @menuPlanThisMealBtn.
  ///
  /// In fr, this message translates to:
  /// **'Planifier ce repas'**
  String get menuPlanThisMealBtn;

  /// No description provided for @menuRemoveFromPlanTooltip.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer du plan'**
  String get menuRemoveFromPlanTooltip;

  /// No description provided for @menuNoSuggestionsToday.
  ///
  /// In fr, this message translates to:
  /// **'Aucune suggestion aujourd\'hui, vérifiez votre connexion.'**
  String get menuNoSuggestionsToday;

  /// No description provided for @exerciseForceLabel.
  ///
  /// In fr, this message translates to:
  /// **'Force : {force}'**
  String exerciseForceLabel(String force);

  /// No description provided for @activityTypeRunning.
  ///
  /// In fr, this message translates to:
  /// **'Course'**
  String get activityTypeRunning;

  /// No description provided for @activityTypeWalking.
  ///
  /// In fr, this message translates to:
  /// **'Marche'**
  String get activityTypeWalking;

  /// No description provided for @activityTypeStrength.
  ///
  /// In fr, this message translates to:
  /// **'Musculation'**
  String get activityTypeStrength;

  /// No description provided for @activityTypeCycling.
  ///
  /// In fr, this message translates to:
  /// **'Vélo'**
  String get activityTypeCycling;

  /// No description provided for @activityTypeYoga.
  ///
  /// In fr, this message translates to:
  /// **'Yoga'**
  String get activityTypeYoga;

  /// No description provided for @activityTypeSwimming.
  ///
  /// In fr, this message translates to:
  /// **'Natation'**
  String get activityTypeSwimming;

  /// No description provided for @activityDescriptionLabel.
  ///
  /// In fr, this message translates to:
  /// **'Description'**
  String get activityDescriptionLabel;

  /// No description provided for @activitySportNameOptional.
  ///
  /// In fr, this message translates to:
  /// **'Nom du sport (optionnel)'**
  String get activitySportNameOptional;

  /// No description provided for @activityEditTitle.
  ///
  /// In fr, this message translates to:
  /// **'Modifier l\'activité'**
  String get activityEditTitle;

  /// No description provided for @activityNameLabel.
  ///
  /// In fr, this message translates to:
  /// **'Nom de l\'activité'**
  String get activityNameLabel;

  /// No description provided for @activityCaloriesCustomLabel.
  ///
  /// In fr, this message translates to:
  /// **'Calories brûlées (personnalisé)'**
  String get activityCaloriesCustomLabel;

  /// No description provided for @activityAiPlanVipTitle.
  ///
  /// In fr, this message translates to:
  /// **'Votre Plan d\'Entraînement IA (VIP)'**
  String get activityAiPlanVipTitle;

  /// No description provided for @activityAiPlanLoading.
  ///
  /// In fr, this message translates to:
  /// **'L\'IA prépare votre plan d\'entraînement...'**
  String get activityAiPlanLoading;

  /// No description provided for @activityGenerateTodayPlan.
  ///
  /// In fr, this message translates to:
  /// **'Générer un plan pour aujourd\'hui'**
  String get activityGenerateTodayPlan;

  /// No description provided for @activityClearPlan.
  ///
  /// In fr, this message translates to:
  /// **'Effacer le plan'**
  String get activityClearPlan;

  /// No description provided for @activityDescribeForAi.
  ///
  /// In fr, this message translates to:
  /// **'Décrire votre activité pour l\'IA'**
  String get activityDescribeForAi;

  /// No description provided for @activityDescribeExample.
  ///
  /// In fr, this message translates to:
  /// **'Ex: \"45min de course intense en côte\"'**
  String get activityDescribeExample;

  /// No description provided for @activityAiAnalyzing.
  ///
  /// In fr, this message translates to:
  /// **'L\'IA analyse votre séance de sport...'**
  String get activityAiAnalyzing;

  /// No description provided for @aiThinkingBackground.
  ///
  /// In fr, this message translates to:
  /// **'L\'IA réfléchit en arrière-plan...'**
  String get aiThinkingBackground;

  /// No description provided for @commonApplyChanges.
  ///
  /// In fr, this message translates to:
  /// **'Appliquer les modifications'**
  String get commonApplyChanges;

  /// No description provided for @commonSaveChanges.
  ///
  /// In fr, this message translates to:
  /// **'Sauvegarder les modifications'**
  String get commonSaveChanges;

  /// No description provided for @commonSaveGoals.
  ///
  /// In fr, this message translates to:
  /// **'Sauvegarder les objectifs'**
  String get commonSaveGoals;

  /// No description provided for @commonFinish.
  ///
  /// In fr, this message translates to:
  /// **'Terminer'**
  String get commonFinish;

  /// No description provided for @commonOptions.
  ///
  /// In fr, this message translates to:
  /// **'Options'**
  String get commonOptions;

  /// No description provided for @commonName.
  ///
  /// In fr, this message translates to:
  /// **'Nom'**
  String get commonName;

  /// No description provided for @streakKeepGoingBtn.
  ///
  /// In fr, this message translates to:
  /// **'Poursuivre mes efforts'**
  String get streakKeepGoingBtn;

  /// No description provided for @streakReachDays.
  ///
  /// In fr, this message translates to:
  /// **'Atteindre {days} jours'**
  String streakReachDays(String days);

  /// No description provided for @dashboardAdd1Liter.
  ///
  /// In fr, this message translates to:
  /// **'+ 1 Litre (Gourde)'**
  String get dashboardAdd1Liter;

  /// No description provided for @dashboardFullAiReview.
  ///
  /// In fr, this message translates to:
  /// **'Obtenir un bilan complet par l\'IA'**
  String get dashboardFullAiReview;

  /// No description provided for @dashboardAiPreparingChallenge.
  ///
  /// In fr, this message translates to:
  /// **'L\'IA prépare votre défi du jour...'**
  String get dashboardAiPreparingChallenge;

  /// No description provided for @dashboardMysteryChallenge.
  ///
  /// In fr, this message translates to:
  /// **'Défi mystère'**
  String get dashboardMysteryChallenge;

  /// No description provided for @dashboardAiLimitToday.
  ///
  /// In fr, this message translates to:
  /// **'Limite d\'appels IA atteinte pour aujourd\'hui.'**
  String get dashboardAiLimitToday;

  /// No description provided for @dashboardAiError.
  ///
  /// In fr, this message translates to:
  /// **'Oups, l\'IA a rencontré une erreur : {error}'**
  String dashboardAiError(String error);

  /// No description provided for @fastingOvertimeTitle.
  ///
  /// In fr, this message translates to:
  /// **'Jeûne en dépassement !'**
  String get fastingOvertimeTitle;

  /// No description provided for @fastingOvertimeBy.
  ///
  /// In fr, this message translates to:
  /// **'Dépassé de {duration}'**
  String fastingOvertimeBy(String duration);

  /// No description provided for @fastingStartedOn.
  ///
  /// In fr, this message translates to:
  /// **'Débuté le {date}'**
  String fastingStartedOn(String date);

  /// No description provided for @fastingEndAtTime.
  ///
  /// In fr, this message translates to:
  /// **'Fin : {time}'**
  String fastingEndAtTime(String time);

  /// No description provided for @fastingUpcomingStage.
  ///
  /// In fr, this message translates to:
  /// **'Étape à venir...'**
  String get fastingUpcomingStage;

  /// No description provided for @fastingBrokenAdvice.
  ///
  /// In fr, this message translates to:
  /// **'Jeûne rompu. Réalimentez-vous doucement (bouillon d\'os, légumes cuits).'**
  String get fastingBrokenAdvice;

  /// No description provided for @foodNameLabel.
  ///
  /// In fr, this message translates to:
  /// **'Nom de l\'aliment'**
  String get foodNameLabel;

  /// No description provided for @foodCarbsG.
  ///
  /// In fr, this message translates to:
  /// **'Glucides (g)'**
  String get foodCarbsG;

  /// No description provided for @foodFatsG.
  ///
  /// In fr, this message translates to:
  /// **'Lipides (g)'**
  String get foodFatsG;

  /// No description provided for @foodManualAddTitle.
  ///
  /// In fr, this message translates to:
  /// **'Ajout Manuel'**
  String get foodManualAddTitle;

  /// No description provided for @foodEditTitle.
  ///
  /// In fr, this message translates to:
  /// **'Modifier l\'aliment'**
  String get foodEditTitle;

  /// No description provided for @foodEstimateBtn.
  ///
  /// In fr, this message translates to:
  /// **'Estimer'**
  String get foodEstimateBtn;

  /// No description provided for @foodTakePhoto.
  ///
  /// In fr, this message translates to:
  /// **'Prendre une photo'**
  String get foodTakePhoto;

  /// No description provided for @foodChooseGallery.
  ///
  /// In fr, this message translates to:
  /// **'Choisir depuis la galerie'**
  String get foodChooseGallery;

  /// No description provided for @foodAnalyzingPhoto.
  ///
  /// In fr, this message translates to:
  /// **'Analyse de l\'assiette par IA en cours...'**
  String get foodAnalyzingPhoto;

  /// No description provided for @foodPhotoLimitToday.
  ///
  /// In fr, this message translates to:
  /// **'Limite de 1 analyse photo IA/jour atteinte.'**
  String get foodPhotoLimitToday;

  /// No description provided for @foodUpdatedToast.
  ///
  /// In fr, this message translates to:
  /// **'\"{name}\" mis à jour ({calories} kcal).'**
  String foodUpdatedToast(String name, String calories);

  /// No description provided for @scanRescan.
  ///
  /// In fr, this message translates to:
  /// **'Rescanner'**
  String get scanRescan;

  /// No description provided for @scanAiAnalyzing.
  ///
  /// In fr, this message translates to:
  /// **'Analyse santé & environnementale par l\'IA...'**
  String get scanAiAnalyzing;

  /// No description provided for @scanIngredientsAiTitle.
  ///
  /// In fr, this message translates to:
  /// **'Analyse des Ingrédients par l\'IA'**
  String get scanIngredientsAiTitle;

  /// No description provided for @scanClickImpactDetail.
  ///
  /// In fr, this message translates to:
  /// **'Cliquez pour voir le détail de l\'impact'**
  String get scanClickImpactDetail;

  /// No description provided for @profileMealsPerDayLabel.
  ///
  /// In fr, this message translates to:
  /// **'Combien de repas par jour ?'**
  String get profileMealsPerDayLabel;

  /// No description provided for @profileMealsCount.
  ///
  /// In fr, this message translates to:
  /// **'{count} repas'**
  String profileMealsCount(String count);

  /// No description provided for @profileGoalTypeLabel.
  ///
  /// In fr, this message translates to:
  /// **'Type d\'objectif'**
  String get profileGoalTypeLabel;

  /// No description provided for @profileConfirmPasswordTitle.
  ///
  /// In fr, this message translates to:
  /// **'Confirmez votre mot de passe'**
  String get profileConfirmPasswordTitle;

  /// No description provided for @recipeNameHint.
  ///
  /// In fr, this message translates to:
  /// **'Nom de la recette (ex: Lasagnes)'**
  String get recipeNameHint;

  /// No description provided for @recipeIngredientName.
  ///
  /// In fr, this message translates to:
  /// **'Nom de l\'ingrédient'**
  String get recipeIngredientName;

  /// No description provided for @recipeMissingFields.
  ///
  /// In fr, this message translates to:
  /// **'Veuillez donner un nom à la recette et ajouter au moins un ingrédient.'**
  String get recipeMissingFields;

  /// No description provided for @subOpenManagement.
  ///
  /// In fr, this message translates to:
  /// **'Ouvrir la gestion'**
  String get subOpenManagement;

  /// No description provided for @subSave20AnnualSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Économisez jusqu\'à 20% par rapport au mensuel'**
  String get subSave20AnnualSubtitle;

  /// No description provided for @subStartAnnualBtn.
  ///
  /// In fr, this message translates to:
  /// **'Démarrer avec -20% ({price}/an)'**
  String subStartAnnualBtn(String price);

  /// No description provided for @subTermsShort.
  ///
  /// In fr, this message translates to:
  /// **'CGU & CLUF'**
  String get subTermsShort;

  /// No description provided for @evolutionEnterValidWeight.
  ///
  /// In fr, this message translates to:
  /// **'Veuillez entrer un poids valide.'**
  String get evolutionEnterValidWeight;

  /// No description provided for @evolutionStartVisualJournal.
  ///
  /// In fr, this message translates to:
  /// **'Prenez une photo aujourd\'hui pour démarrer votre journal visuel !'**
  String get evolutionStartVisualJournal;

  /// No description provided for @fastingPlan1212Desc.
  ///
  /// In fr, this message translates to:
  /// **'Le point de départ idéal pour découvrir le jeûne intermittent et aligner son horloge biologique.'**
  String get fastingPlan1212Desc;

  /// No description provided for @fastingPlan1410Desc.
  ///
  /// In fr, this message translates to:
  /// **'Une étape douce pour augmenter progressivement la durée du jeûne et ses bénéfices.'**
  String get fastingPlan1410Desc;

  /// No description provided for @fastingPlan168Desc.
  ///
  /// In fr, this message translates to:
  /// **'Le plan le plus populaire, équilibré pour la perte de poids et le bien-être métabolique.'**
  String get fastingPlan168Desc;

  /// No description provided for @fastingPlan186Desc.
  ///
  /// In fr, this message translates to:
  /// **'Approfondit les bénéfices du 16:8 avec une fenêtre d\'alimentation plus courte.'**
  String get fastingPlan186Desc;

  /// No description provided for @fastingPlan204Desc.
  ///
  /// In fr, this message translates to:
  /// **'Un jeûne plus intense pour ceux qui cherchent à maximiser l\'autophagie et la perte de graisse.'**
  String get fastingPlan204Desc;

  /// No description provided for @fastingPlanOmadDesc.
  ///
  /// In fr, this message translates to:
  /// **'Un seul repas par jour. Maximise les effets du jeûne. Recommandé aux jeûneurs expérimentés.'**
  String get fastingPlanOmadDesc;

  /// No description provided for @fastingPlan36hDesc.
  ///
  /// In fr, this message translates to:
  /// **'Un jeûne prolongé (1 jour sur 2) pour un reset métabolique profond. À n\'effectuer qu\'occasionnellement.'**
  String get fastingPlan36hDesc;

  /// No description provided for @fastingStageAnabolismDesc.
  ///
  /// In fr, this message translates to:
  /// **'Le corps digère et utilise l\'énergie du dernier repas. Le taux d\'insuline est élevé.'**
  String get fastingStageAnabolismDesc;

  /// No description provided for @fastingStageCatabolismDesc.
  ///
  /// In fr, this message translates to:
  /// **'Le corps a fini de digérer. Les réserves de glycogène sont utilisées pour l\'énergie. L\'insuline baisse.'**
  String get fastingStageCatabolismDesc;

  /// No description provided for @fastingStageKetosisDesc.
  ///
  /// In fr, this message translates to:
  /// **'Les réserves de glycogène s\'épuisent. Le corps commence à brûler les graisses stockées (cétones).'**
  String get fastingStageKetosisDesc;

  /// No description provided for @fastingStageAutophagyDesc.
  ///
  /// In fr, this message translates to:
  /// **'Le processus de nettoyage cellulaire démarre, recyclant les vieilles cellules pour régénérer le corps.'**
  String get fastingStageAutophagyDesc;

  /// No description provided for @fastingStageGrowthHormoneTitle.
  ///
  /// In fr, this message translates to:
  /// **'Hormone de Croissance (24h+)'**
  String get fastingStageGrowthHormoneTitle;

  /// No description provided for @fastingStageGrowthHormoneDesc.
  ///
  /// In fr, this message translates to:
  /// **'Pic de production de l\'hormone de croissance, favorisant la réparation musculaire et la combustion des graisses.'**
  String get fastingStageGrowthHormoneDesc;

  /// No description provided for @fastingStageRegenerationDesc.
  ///
  /// In fr, this message translates to:
  /// **'L\'autophagie est à son maximum, favorisant une régénération cellulaire profonde.'**
  String get fastingStageRegenerationDesc;

  /// No description provided for @badgeHydrationHero30Title.
  ///
  /// In fr, this message translates to:
  /// **'Héros de l\'Hydratation'**
  String get badgeHydrationHero30Title;

  /// No description provided for @badgeHydrationHero30Desc.
  ///
  /// In fr, this message translates to:
  /// **'Atteignez votre objectif d\'eau pendant 30 jours.'**
  String get badgeHydrationHero30Desc;

  /// No description provided for @badgeNutritionStreak7Title.
  ///
  /// In fr, this message translates to:
  /// **'Assidu Nutrition'**
  String get badgeNutritionStreak7Title;

  /// No description provided for @badgeNutritionStreak7Desc.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrez vos repas pendant 7 jours distincts.'**
  String get badgeNutritionStreak7Desc;

  /// No description provided for @badgeAutophagyMasterTitle.
  ///
  /// In fr, this message translates to:
  /// **'Maître Autophagie'**
  String get badgeAutophagyMasterTitle;

  /// No description provided for @badgeAutophagyMasterDesc.
  ///
  /// In fr, this message translates to:
  /// **'Complétez un jeûne de 24 heures ou plus.'**
  String get badgeAutophagyMasterDesc;

  /// No description provided for @badgeFastingHours100Title.
  ///
  /// In fr, this message translates to:
  /// **'Centurion du Jeûne'**
  String get badgeFastingHours100Title;

  /// No description provided for @badgeFastingHours100Desc.
  ///
  /// In fr, this message translates to:
  /// **'Cumulez 100 heures de jeûne au total.'**
  String get badgeFastingHours100Desc;

  /// No description provided for @badgeCalorieTitan5000Title.
  ///
  /// In fr, this message translates to:
  /// **'Fournaise 5 000'**
  String get badgeCalorieTitan5000Title;

  /// No description provided for @badgeCalorieTitan5000Desc.
  ///
  /// In fr, this message translates to:
  /// **'Brûlez 5 000 kcal cumulées grâce à vos activités.'**
  String get badgeCalorieTitan5000Desc;

  /// No description provided for @badgeWorkoutPro25Title.
  ///
  /// In fr, this message translates to:
  /// **'Athlète Confirmé'**
  String get badgeWorkoutPro25Title;

  /// No description provided for @badgeWorkoutPro25Desc.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrez 25 séances d\'activité physique.'**
  String get badgeWorkoutPro25Desc;

  /// No description provided for @badgeNutriAHunterTitle.
  ///
  /// In fr, this message translates to:
  /// **'Chasseur Nutri-Score A'**
  String get badgeNutriAHunterTitle;

  /// No description provided for @badgeNutriAHunterDesc.
  ///
  /// In fr, this message translates to:
  /// **'Scannez 10 produits notés Nutri-Score A.'**
  String get badgeNutriAHunterDesc;

  /// No description provided for @badgeStreak60Title.
  ///
  /// In fr, this message translates to:
  /// **'Légende 60 Jours'**
  String get badgeStreak60Title;

  /// No description provided for @badgeStreak60Desc.
  ///
  /// In fr, this message translates to:
  /// **'Maintenez une série de 60 jours de connexion.'**
  String get badgeStreak60Desc;

  /// No description provided for @badgeSocialSquad5Title.
  ///
  /// In fr, this message translates to:
  /// **'Escouade NutriZen'**
  String get badgeSocialSquad5Title;

  /// No description provided for @badgeSocialSquad5Desc.
  ///
  /// In fr, this message translates to:
  /// **'Ajoutez 5 amis dans votre cercle social.'**
  String get badgeSocialSquad5Desc;

  /// No description provided for @badgeSocialDuelChamp3Title.
  ///
  /// In fr, this message translates to:
  /// **'Triple Champion'**
  String get badgeSocialDuelChamp3Title;

  /// No description provided for @badgeSocialDuelChamp3Desc.
  ///
  /// In fr, this message translates to:
  /// **'Remportez 3 duels contre vos amis.'**
  String get badgeSocialDuelChamp3Desc;

  /// No description provided for @badgeSocialCheerTitle.
  ///
  /// In fr, this message translates to:
  /// **'Supporter n°1'**
  String get badgeSocialCheerTitle;

  /// No description provided for @badgeSocialCheerDesc.
  ///
  /// In fr, this message translates to:
  /// **'Envoyez un encouragement à un ami.'**
  String get badgeSocialCheerDesc;

  /// No description provided for @paywallSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Atteignez vos objectifs plus rapidement avec le Coach IA'**
  String get paywallSubtitle;

  /// No description provided for @paywallAutoRenewDisclosure.
  ///
  /// In fr, this message translates to:
  /// **'L\'abonnement se renouvelle automatiquement sauf annulation au moins 24 h avant la fin de la période en cours. Gérez ou annulez à tout moment dans les paramètres Google Play.'**
  String get paywallAutoRenewDisclosure;

  /// No description provided for @paywallPrivacyLink.
  ///
  /// In fr, this message translates to:
  /// **'Confidentialité'**
  String get paywallPrivacyLink;

  /// No description provided for @paywallRestoreSuccess.
  ///
  /// In fr, this message translates to:
  /// **'Abonnement Premium restauré avec succès !'**
  String get paywallRestoreSuccess;

  /// No description provided for @paywallRestoreNone.
  ///
  /// In fr, this message translates to:
  /// **'Aucun abonnement actif trouvé sur ce compte.'**
  String get paywallRestoreNone;

  /// No description provided for @paywallPurchasePending.
  ///
  /// In fr, this message translates to:
  /// **'Achat enregistré et en attente de validation. Votre accès sera activé sous peu.'**
  String get paywallPurchasePending;

  /// No description provided for @paywallFairUseNote.
  ///
  /// In fr, this message translates to:
  /// **'Usage équitable quotidien : 100 IA texte, 30 photos IA, 50 scans IA / jour'**
  String get paywallFairUseNote;

  /// No description provided for @subFeatureScanFree.
  ///
  /// In fr, this message translates to:
  /// **'5 analyses IA / jour (gratuit)'**
  String get subFeatureScanFree;

  /// No description provided for @subFeatureScanVip.
  ///
  /// In fr, this message translates to:
  /// **'50 analyses IA / jour + détails avancés'**
  String get subFeatureScanVip;

  /// No description provided for @subFeatureAiTextVip.
  ///
  /// In fr, this message translates to:
  /// **'100 appels IA / jour (usage équitable)'**
  String get subFeatureAiTextVip;

  /// No description provided for @subFeatureAiPhotoVip.
  ///
  /// In fr, this message translates to:
  /// **'30 analyses photo / jour'**
  String get subFeatureAiPhotoVip;

  /// No description provided for @aiDisclaimerText.
  ///
  /// In fr, this message translates to:
  /// **'Les estimations et conseils de l\'IA sont purement indicatifs et ne remplacent pas un avis médical ou nutritionnel professionnel.'**
  String get aiDisclaimerText;

  /// No description provided for @medicalDisclaimerBody.
  ///
  /// In fr, this message translates to:
  /// **'NutriZen fournit des informations nutritionnelles, sportives et de suivi à titre purement informatif. Ces données ne constituent pas un avis médical, un diagnostic ou un traitement. Consultez un professionnel de santé avant de modifier votre alimentation, pratiquer le jeûne ou démarrer un programme sportif.'**
  String get medicalDisclaimerBody;

  /// No description provided for @aiErrorNetworkOrMaintenance.
  ///
  /// In fr, this message translates to:
  /// **'Le service IA est temporairement indisponible. Réessayez dans quelques instants.'**
  String get aiErrorNetworkOrMaintenance;

  /// No description provided for @aiErrorUpdateRequired.
  ///
  /// In fr, this message translates to:
  /// **'Veuillez mettre à jour l\'application pour continuer à utiliser le Coach IA.'**
  String get aiErrorUpdateRequired;

  /// No description provided for @socialTiedLabel.
  ///
  /// In fr, this message translates to:
  /// **'Égalité 🤝'**
  String get socialTiedLabel;

  /// No description provided for @socialNoActiveDuelsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Aucun duel en cours'**
  String get socialNoActiveDuelsTitle;

  /// No description provided for @socialNoActiveDuelsSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Défiez un ami pour booster votre motivation !'**
  String get socialNoActiveDuelsSubtitle;

  /// No description provided for @socialLaunchDuelCta.
  ///
  /// In fr, this message translates to:
  /// **'Lancer un duel'**
  String get socialLaunchDuelCta;

  /// No description provided for @socialCancelDuel.
  ///
  /// In fr, this message translates to:
  /// **'Annuler l\'invitation'**
  String get socialCancelDuel;

  /// No description provided for @socialDuelCancelled.
  ///
  /// In fr, this message translates to:
  /// **'Invitation de duel annulée.'**
  String get socialDuelCancelled;

  /// No description provided for @socialRemoveFriend.
  ///
  /// In fr, this message translates to:
  /// **'Retirer cet ami'**
  String get socialRemoveFriend;

  /// No description provided for @socialRemoveFriendConfirm.
  ///
  /// In fr, this message translates to:
  /// **'Voulez-vous vraiment retirer {name} de votre liste d\'amis ?'**
  String socialRemoveFriendConfirm(String name);

  /// No description provided for @socialFriendRemoved.
  ///
  /// In fr, this message translates to:
  /// **'Ami retiré de votre liste.'**
  String get socialFriendRemoved;

  /// No description provided for @socialBlockedUsersTitle.
  ///
  /// In fr, this message translates to:
  /// **'Utilisateurs bloqués'**
  String get socialBlockedUsersTitle;

  /// No description provided for @socialNoBlockedUsers.
  ///
  /// In fr, this message translates to:
  /// **'Aucun utilisateur bloqué.'**
  String get socialNoBlockedUsers;

  /// No description provided for @socialUnblockAction.
  ///
  /// In fr, this message translates to:
  /// **'Débloquer'**
  String get socialUnblockAction;

  /// No description provided for @socialUserUnblocked.
  ///
  /// In fr, this message translates to:
  /// **'Utilisateur débloqué.'**
  String get socialUserUnblocked;

  /// No description provided for @socialViewProfile.
  ///
  /// In fr, this message translates to:
  /// **'Voir le profil'**
  String get socialViewProfile;

  /// No description provided for @socialStepsUnitShort.
  ///
  /// In fr, this message translates to:
  /// **'pas'**
  String get socialStepsUnitShort;

  /// No description provided for @socialDaysShort.
  ///
  /// In fr, this message translates to:
  /// **'j'**
  String get socialDaysShort;

  /// No description provided for @socialTimeLeftDaysHours.
  ///
  /// In fr, this message translates to:
  /// **'{days}j {hours}h restantes'**
  String socialTimeLeftDaysHours(int days, int hours);

  /// No description provided for @socialTimeLeftHours.
  ///
  /// In fr, this message translates to:
  /// **'{hours}h restantes'**
  String socialTimeLeftHours(int hours);

  /// No description provided for @socialTimeEndingSoon.
  ///
  /// In fr, this message translates to:
  /// **'Se termine bientôt'**
  String get socialTimeEndingSoon;

  /// No description provided for @socialInvalidTargetError.
  ///
  /// In fr, this message translates to:
  /// **'Veuillez saisir un objectif supérieur à 0.'**
  String get socialInvalidTargetError;

  /// No description provided for @socialEncourageError.
  ///
  /// In fr, this message translates to:
  /// **'Impossible d\'envoyer l\'encouragement pour le moment.'**
  String get socialEncourageError;

  /// No description provided for @socialLikeError.
  ///
  /// In fr, this message translates to:
  /// **'Impossible de mettre à jour le j\'aime.'**
  String get socialLikeError;

  /// No description provided for @socialProactiveTitle.
  ///
  /// In fr, this message translates to:
  /// **'Soutien Proactif 🤝'**
  String get socialProactiveTitle;

  /// No description provided for @socialProactiveBody.
  ///
  /// In fr, this message translates to:
  /// **'{name} semble inactif depuis 3 jours. Envoyez-lui de la force !'**
  String socialProactiveBody(String name);

  /// No description provided for @socialDefaultFriendName.
  ///
  /// In fr, this message translates to:
  /// **'Ami NutriZen'**
  String get socialDefaultFriendName;

  /// No description provided for @socialYouLabel.
  ///
  /// In fr, this message translates to:
  /// **'Vous'**
  String get socialYouLabel;

  /// No description provided for @goalsFocusHeaderTitle.
  ///
  /// In fr, this message translates to:
  /// **'Zoom sur mes Objectifs'**
  String get goalsFocusHeaderTitle;

  /// No description provided for @goalsEstimatedDate.
  ///
  /// In fr, this message translates to:
  /// **'Objectif estimé vers le {date}'**
  String goalsEstimatedDate(String date);

  /// No description provided for @goalsWeightRemaining.
  ///
  /// In fr, this message translates to:
  /// **'{kg} kg restants'**
  String goalsWeightRemaining(String kg);

  /// No description provided for @goalsWeightReachedBanner.
  ///
  /// In fr, this message translates to:
  /// **'Objectif de poids atteint ! 🎉'**
  String get goalsWeightReachedBanner;

  /// No description provided for @goalsMacroBalanceTitle.
  ///
  /// In fr, this message translates to:
  /// **'Répartition des Macros'**
  String get goalsMacroBalanceTitle;

  /// No description provided for @goalsMacroCaloriesCheck.
  ///
  /// In fr, this message translates to:
  /// **'Total macros : {macroKcal} kcal (cible : {targetKcal} kcal)'**
  String goalsMacroCaloriesCheck(int macroKcal, int targetKcal);

  /// No description provided for @goalsPresetBalanced.
  ///
  /// In fr, this message translates to:
  /// **'Équilibré'**
  String get goalsPresetBalanced;

  /// No description provided for @goalsPresetHighProtein.
  ///
  /// In fr, this message translates to:
  /// **'Hyper-Protéiné'**
  String get goalsPresetHighProtein;

  /// No description provided for @goalsPresetLowCarb.
  ///
  /// In fr, this message translates to:
  /// **'Low-Carb'**
  String get goalsPresetLowCarb;

  /// No description provided for @goalsAutoRecalcButton.
  ///
  /// In fr, this message translates to:
  /// **'Recalculer (TDEE)'**
  String get goalsAutoRecalcButton;

  /// No description provided for @goalsAutoRecalcDone.
  ///
  /// In fr, this message translates to:
  /// **'Objectifs recalculés selon votre profil !'**
  String get goalsAutoRecalcDone;

  /// No description provided for @goalsInvalidPositiveNumber.
  ///
  /// In fr, this message translates to:
  /// **'Entrez une valeur valide (> 0)'**
  String get goalsInvalidPositiveNumber;

  /// No description provided for @goalsAiQuotaRemaining.
  ///
  /// In fr, this message translates to:
  /// **'{remaining}/{limit} appels IA restants aujourd\'hui'**
  String goalsAiQuotaRemaining(int remaining, int limit);

  /// No description provided for @profileHeroBmiLabel.
  ///
  /// In fr, this message translates to:
  /// **'IMC'**
  String get profileHeroBmiLabel;

  /// No description provided for @profileHeroBmrLabel.
  ///
  /// In fr, this message translates to:
  /// **'Métabolisme (BMR)'**
  String get profileHeroBmrLabel;

  /// No description provided for @profileHeroTdeeLabel.
  ///
  /// In fr, this message translates to:
  /// **'Dépense (TDEE)'**
  String get profileHeroTdeeLabel;

  /// No description provided for @profileGenderLabel.
  ///
  /// In fr, this message translates to:
  /// **'Sexe biologique'**
  String get profileGenderLabel;

  /// No description provided for @profileActivityLevelLabel.
  ///
  /// In fr, this message translates to:
  /// **'Niveau d\'activité'**
  String get profileActivityLevelLabel;

  /// No description provided for @profileHeightCmLabel.
  ///
  /// In fr, this message translates to:
  /// **'Taille (cm)'**
  String get profileHeightCmLabel;

  /// No description provided for @profileQuickGoalsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Mes Objectifs & Macros'**
  String get profileQuickGoalsTitle;

  /// No description provided for @profileQuickGoalsSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'{kcal} kcal • P {p}g / G {c}g / L {f}g • Cible {weight} kg'**
  String profileQuickGoalsSubtitle(
    int kcal,
    int p,
    int c,
    int f,
    String weight,
  );

  /// No description provided for @profileOpenGoalsCta.
  ///
  /// In fr, this message translates to:
  /// **'Zoomer'**
  String get profileOpenGoalsCta;

  /// No description provided for @profilePasswordRequired.
  ///
  /// In fr, this message translates to:
  /// **'Veuillez saisir votre mot de passe.'**
  String get profilePasswordRequired;

  /// No description provided for @profilePasswordIncorrect.
  ///
  /// In fr, this message translates to:
  /// **'Mot de passe incorrect.'**
  String get profilePasswordIncorrect;

  /// No description provided for @profileInvalidNumber.
  ///
  /// In fr, this message translates to:
  /// **'Veuillez entrer un nombre valide.'**
  String get profileInvalidNumber;

  /// No description provided for @profileReauthRequired.
  ///
  /// In fr, this message translates to:
  /// **'Pour votre sécurité, veuillez vous reconnecter avant de supprimer votre compte.'**
  String get profileReauthRequired;

  /// No description provided for @ratingPromptMessage.
  ///
  /// In fr, this message translates to:
  /// **'Votre avis nous aide énormément à améliorer NutriZen !'**
  String get ratingPromptMessage;

  /// No description provided for @ratingThanksHigh.
  ///
  /// In fr, this message translates to:
  /// **'Merci ! Touchez ci-dessous pour noter 5★ sur le Play Store.'**
  String get ratingThanksHigh;

  /// No description provided for @ratingThanksFeedback.
  ///
  /// In fr, this message translates to:
  /// **'Merci pour votre retour ! Nous travaillons chaque jour à améliorer l\'application.'**
  String get ratingThanksFeedback;

  /// No description provided for @menuFridgeAiLoading.
  ///
  /// In fr, this message translates to:
  /// **'L\'IA concocte votre recette Vide-Frigo...'**
  String get menuFridgeAiLoading;

  /// No description provided for @dashboardDailyHistory.
  ///
  /// In fr, this message translates to:
  /// **'Historique journalier'**
  String get dashboardDailyHistory;

  /// No description provided for @dashboardLast7Days.
  ///
  /// In fr, this message translates to:
  /// **'7 derniers jours'**
  String get dashboardLast7Days;

  /// No description provided for @dashboardLongestStreak.
  ///
  /// In fr, this message translates to:
  /// **'Plus long'**
  String get dashboardLongestStreak;

  /// No description provided for @goalsStatusModified.
  ///
  /// In fr, this message translates to:
  /// **'Modifié'**
  String get goalsStatusModified;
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
    'ja',
    'ko',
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
    case 'ja':
      return AppLocalizationsJa();
    case 'ko':
      return AppLocalizationsKo();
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
