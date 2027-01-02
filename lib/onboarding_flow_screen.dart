import 'dart:io' show Platform;
import 'dart:ui';
// onboarding_flow_screen.dart

import 'dart:math' as math;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'l10n/app_localizations.dart';
import 'main.dart'; // Assurez-vous que les imports vers les services et modèles sont corrects
import 'ui/modern_components.dart';

// ... (La classe ProfileCreationLoadingScreen reste inchangée)
class ProfileCreationLoadingScreen extends StatefulWidget {
  final String userId;
  const ProfileCreationLoadingScreen({super.key, required this.userId});

  @override
  State<ProfileCreationLoadingScreen> createState() =>
      _ProfileCreationLoadingScreenState();
}

class _ProfileCreationLoadingScreenState
    extends State<ProfileCreationLoadingScreen> {
  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (context) => MyAppTabsWrapper(userId: widget.userId),
          ),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    return Scaffold(
      body: Center(
        child: AnimatedEntrance(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 88,
                  height: 88,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [primary, theme.colorScheme.secondary],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: [
                      BoxShadow(
                        color: primary.withValues(alpha: 0.35),
                        blurRadius: 24,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.auto_awesome_rounded,
                    color: Colors.white,
                    size: 42,
                  ),
                ),
                const SizedBox(height: 28),
                SizedBox(
                  width: 36,
                  height: 36,
                  child: CircularProgressIndicator(
                    strokeWidth: 3.5,
                    color: primary,
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  loc?.onboardingCreatingProfile ??
                      AppLocalizations.of(context)!.onboardingCreatingProfile,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  loc?.onboardingPreparingPlan ??
                      AppLocalizations.of(context)!.onboardingPreparingPlan,
                  style: theme.textTheme.bodyMedium,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Récupère le code pays depuis la locale native du smartphone (0 appel réseau, 100% conforme RGPD)
String getDeviceCountryCode() {
  try {
    final code = PlatformDispatcher.instance.locale.countryCode;
    if (code != null && code.isNotEmpty) {
      return code.toUpperCase();
    }
  } catch (e) {
    debugPrint('Erreur lecture pays natif: $e');
  }
  return 'FR'; // Fallback sécurisé
}

class OnboardingFlowScreen extends StatefulWidget {
  const OnboardingFlowScreen({super.key});

  @override
  _OnboardingFlowScreenState createState() => _OnboardingFlowScreenState();
}

class _OnboardingFlowScreenState extends State<OnboardingFlowScreen> {
  final PageController _pageController = PageController();
  final GlobalKey<FormState> _ageFormKey = GlobalKey<FormState>();
  final GlobalKey<FormState> _weightFormKey = GlobalKey<FormState>();
  final GlobalKey<FormState> _heightFormKey = GlobalKey<FormState>();
  final GlobalKey<FormState> _targetWeightFormKey = GlobalKey<FormState>();
  final GlobalKey<FormState> _bodyFatFormKey = GlobalKey<FormState>();
  final GlobalKey<FormState> _sportsFormKey = GlobalKey<FormState>();

  int _currentPage = 0;

  final TextEditingController _ageController = TextEditingController();
  final TextEditingController _weightController = TextEditingController();
  final TextEditingController _heightController = TextEditingController();
  final TextEditingController _targetWeightController = TextEditingController();
  final TextEditingController _bodyFatController = TextEditingController();

  final Map<String, dynamic> _onboardingData = {
    'weightGoalType': 'maintain',
    'activityLevel': 'moderate',
    'gender': 'male',
    'physicalCondition': 'mince',
    'fastingExperience': 'beginner',
    'dietaryPreferences': <String>[],
    'healthConditions': <String>[],
    'age': 0,
    'weight': 0.0,
    'height': 0.0,
    'sleepHours': 7,
    'stressLevel': 'moderate',
    'mainMotivation': 'health',
    'dietQuality': 'moyenne',
    'waterIntake': 'moyen',
    // NOUVEAU: Ajout des clés avec valeurs par défaut
    'availableEquipment': <String>[],
    'gymMode': false,
    'likesCooking': 'likes',
    'cookingFrequency': 'few_times_week',
    'likedSports': '',
    'dislikedSports': '',
    'bodyFatPercentage': null,
    'countryCode': 'FR',
  };

  @override
  void initState() {
    super.initState();
    _initializeCountryCode();
  }

  void _initializeCountryCode() {
    final countryCode = getDeviceCountryCode();
    _onboardingData['countryCode'] = countryCode;
  }

  double? _calculateBmi() {
    final height = safeParseDouble(_onboardingData['height']);
    final weight = safeParseDouble(_onboardingData['weight']);
    if (height > 0 && weight > 0) {
      return weight / ((height / 100) * (height / 100));
    }
    return null;
  }

  // MODIFIÉ: Logique de recommandation d'objectif revue pour intégrer l'alerte
  Map<String, dynamic> _getGoalRecommendation(
    double? bmi,
    String physicalCondition,
    String activityLevel,
    AppLocalizations? loc,
  ) {
    if (bmi == null) {
      return {
        'recommendedGoal': null,
        'bmiMessage': RichText(
          text: const TextSpan(
            text: "Calculez votre IMC pour une recommandation.",
            style: TextStyle(color: Colors.black, fontSize: 16),
          ),
        ),
        'recommendationMessage':
            loc?.onboardingFillForRecommendation ??
            AppLocalizations.of(context)!.onboardingFillForRecommendation,
        'recommendationColor': Colors.grey.shade200,
        'maintainLabel': loc?.goalMaintain ?? AppLocalizations.of(context)!.goalMaintain,
      };
    }

    final String bmiStr = bmi.toStringAsFixed(1);
    final String bmiCategory = _getBmiCategory(bmi, loc);
    final bool isAthletic =
        (physicalCondition == 'muscle' ||
            physicalCondition == 'legerement_muscle') &&
        (activityLevel == 'active' || activityLevel == 'very_active');

    // Cas 1 : Surpoids ou Obésité
    if (bmi >= 25) {
      if (isAthletic) {
        return {
          'recommendedGoal': null, // Aucune recommandation forte
          'bmiMessage': RichText(
            textAlign: TextAlign.center,
            text: TextSpan(
              style: TextStyle(fontSize: 16, color: Colors.blue.shade800),
              children: [
                TextSpan(
                  text:
                      "${loc?.onboardingBmiInfo(bmiStr, bmiCategory) ?? "Votre IMC est de $bmiStr ($bmiCategory)."} ",
                ),
                const TextSpan(
                  text:
                      "Cependant, votre profil sportif indique que ce n'est probablement pas un indicateur fiable.",
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
          'recommendationMessage':
              loc?.onboardingAthleteGoalHint ??
              AppLocalizations.of(context)!.onboardingAthleteGoalHint,
          'recommendationColor': Colors.green.shade100,
          'maintainLabel': loc?.goalMaintain ?? AppLocalizations.of(context)!.goalMaintain,
        };
      } else {
        // ✅ CORRECTION : On recommande fortement, mais on NE FORCE PAS la variable.
        // L'utilisateur garde le choix via l'UI, mais le message d'alerte reste visible.
        return {
          'recommendedGoal': 'lose',
          'bmiMessage': RichText(
            textAlign: TextAlign.center,
            text: TextSpan(
              style: TextStyle(
                fontSize: 16,
                color: Colors.red.shade900,
                fontWeight: FontWeight.bold,
              ),
              children: [
                const WidgetSpan(
                  child: Icon(Icons.warning, color: Colors.red, size: 20),
                ),
                TextSpan(
                  text:
                      " ${loc?.onboardingBmiAlert(bmiStr, bmiCategory) ?? "ALERTE SANTÉ : Votre IMC est de $bmiStr ($bmiCategory)."}",
                ),
              ],
            ),
          ),
          'recommendationMessage':
              loc?.onboardingBmiLoseAdvice ??
              AppLocalizations.of(context)!.onboardingBmiLoseAdvice,
          'recommendationColor': Colors.red.shade100,
          'maintainLabel': loc?.goalMaintain ?? AppLocalizations.of(context)!.goalMaintain,
        };
      }
    }
    // Cas 2 : Poids normal
    else if (bmi >= 18.5) {
      return {
        'recommendedGoal': null,
        'bmiMessage': RichText(
          text: TextSpan(
            style: TextStyle(fontSize: 16, color: Colors.green.shade800),
            text:
                loc?.onboardingBmiInfo(bmiStr, bmiCategory) ??
                "Votre IMC est de $bmiStr ($bmiCategory).",
          ),
        ),
        'recommendationMessage':
            loc?.onboardingNormalWeightGoalHint ??
            AppLocalizations.of(context)!.onboardingNormalWeightGoalHint,
        'recommendationColor': Colors.green.shade100,
        'maintainLabel':
            loc?.goalMaintain ?? AppLocalizations.of(context)!.goalMaintain,
      };
    }
    // Cas 3 : Maigreur -> On recommande la prise de poids/muscle
    else {
      return {
        'recommendedGoal': 'gain',
        'bmiMessage': RichText(
          textAlign: TextAlign.center,
          text: TextSpan(
            style: TextStyle(
              fontSize: 16,
              color: Colors.red.shade900,
              fontWeight: FontWeight.bold,
            ),
            children: [
              const WidgetSpan(
                child: Icon(Icons.warning, color: Colors.red, size: 20),
              ),
              TextSpan(
                text:
                    " ${loc?.onboardingBmiAlert(bmiStr, bmiCategory) ?? "ALERTE SANTÉ : Votre IMC est de $bmiStr ($bmiCategory)."}",
              ),
            ],
          ),
        ),
        'recommendationMessage':
            loc?.onboardingBmiGainAdvice ??
            AppLocalizations.of(context)!.onboardingBmiGainAdvice,
        'recommendationColor': Colors.red.shade100,
        'maintainLabel': loc?.goalMaintain ?? AppLocalizations.of(context)!.goalMaintain,
      };
    }
  }

  String _getBmiCategory(double bmi, AppLocalizations? loc) {
    if (bmi < 18.5) return "Maigreur";
    if (bmi < 25) return loc?.onboardingBmiNormal ?? AppLocalizations.of(context)!.onboardingBmiNormal;
    if (bmi < 30) return "Surpoids";
    return loc?.onboardingBmiObesity ?? AppLocalizations.of(context)!.onboardingBmiObesity;
  }

  void _showUSNavyCalculator() {
    final loc = AppLocalizations.of(context);
    final TextEditingController waistController = TextEditingController();
    final TextEditingController neckController = TextEditingController();
    final TextEditingController hipController = TextEditingController();
    final isFemale = _onboardingData['gender'] == 'female';

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Text(
            loc?.onboardingUsNavyTitle ?? AppLocalizations.of(context)!.onboardingUsNavyTitle,
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(loc?.onboardingMeasurementsTitle ?? AppLocalizations.of(context)!.onboardingMeasurementsTitle),
                const SizedBox(height: 16),
                TextField(
                  controller: neckController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: loc?.onboardingNeckLabel ?? AppLocalizations.of(context)!.onboardingNeckLabel,
                  ),
                ),
                TextField(
                  controller: waistController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: loc?.onboardingWaistLabel ?? AppLocalizations.of(context)!.onboardingWaistLabel,
                  ),
                ),
                if (isFemale)
                  TextField(
                    controller: hipController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: loc?.onboardingHipsLabel ?? AppLocalizations.of(context)!.onboardingHipsLabel,
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(loc?.cancel ?? AppLocalizations.of(context)!.cancel),
            ),
            ElevatedButton(
              onPressed: () {
                final waist = parseLocalizedDouble(waistController.text);
                final neck = parseLocalizedDouble(neckController.text);
                final hip =
                    isFemale ? parseLocalizedDouble(hipController.text) : 0.0;
                final height = safeParseDouble(_onboardingData['height']);

                final bool validDiff =
                    isFemale
                        ? (waist != null && hip != null && neck != null && (waist + hip - neck) > 0)
                        : (waist != null && neck != null && (waist - neck) > 0);

                if (validDiff && height > 0) {
                  double bf = 0.0;
                  double log10(double x) => math.log(x) / math.ln10;

                  if (isFemale) {
                    bf =
                        495 /
                            (1.29579 -
                                0.35004 * log10(waist + hip! - neck) +
                                0.22100 * log10(height)) -
                        450;
                  } else {
                    bf =
                        495 /
                            (1.0324 -
                                0.19077 * log10(waist - neck) +
                                0.15456 * log10(height)) -
                        450;
                  }

                  if (bf.isFinite && bf > 0 && bf < 70) {
                    setState(() {
                      _bodyFatController.text = bf.toStringAsFixed(1);
                    });
                    Navigator.pop(ctx);
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          loc?.onboardingUsNavyFillError ??
                              AppLocalizations.of(context)!.onboardingUsNavyFillError,
                        ),
                      ),
                    );
                  }
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        loc?.onboardingUsNavyFillError ??
                            AppLocalizations.of(context)!.onboardingUsNavyFillError,
                      ),
                    ),
                  );
                }
              },
              child: Text(loc?.commonCalculate ?? AppLocalizations.of(context)!.commonCalculate),
            ),
          ],
        );
      },
    );
  }

  List<Widget> _buildPages(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final double? bmi = _calculateBmi();
    final recommendation = _getGoalRecommendation(
      bmi,
      _onboardingData['physicalCondition'],
      _onboardingData['activityLevel'],
      loc,
    );

    final String? recommendedGoal = recommendation['recommendedGoal'];
    final RichText bmiMessage = recommendation['bmiMessage'];
    final String recommendationMessage =
        recommendation['recommendationMessage'];
    final Color recommendationColor = recommendation['recommendationColor'];
    final String maintainLabel =
        recommendation['maintainLabel'] ??
        (loc?.goalMaintain ?? AppLocalizations.of(context)!.goalMaintain);

    final List<Widget> pages = [
      _buildQuestionPage(
        context: context,
        title: loc?.onboardingLetsTalk ?? AppLocalizations.of(context)!.onboardingLetsTalk,
        child: _buildChoiceSelector(
          key: 'gender',
          options: {
            loc?.genderMale ?? 'Homme': 'male',
            loc?.genderFemale ?? 'Femme': 'female',
            loc?.genderOther ?? 'Autre': 'other',
          },
        ),
      ),
      _buildTextFieldPage(
        formKey: _ageFormKey,
        title: loc?.onboardingAgeQuestion ?? AppLocalizations.of(context)!.onboardingAgeQuestion,
        child: TextFormField(
          controller: _ageController,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: loc?.age ?? AppLocalizations.of(context)!.age,
            border: const OutlineInputBorder(),
          ),
          validator: (v) {
            if (v == null || v.isEmpty || int.tryParse(v) == null) {
              return loc?.onboardingAgeInvalid ?? AppLocalizations.of(context)!.onboardingAgeInvalid;
            }
            final age = int.parse(v);
            if (age < 16) {
              return loc?.onboardingAgeMinError ??
                  AppLocalizations.of(context)!.onboardingAgeMinError;
            }
            if (age > 120) {
              return loc?.onboardingAgeInvalid ?? AppLocalizations.of(context)!.onboardingAgeInvalid;
            }
            return null;
          },
          onSaved: (v) => _onboardingData['age'] = safeParseInt(v, 25),
        ),
      ),
      _buildTextFieldPage(
        formKey: _weightFormKey,
        title: loc?.onboardingWeightQuestion ?? AppLocalizations.of(context)!.onboardingWeightQuestion,
        child: TextFormField(
          controller: _weightController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: '${loc?.weight ?? AppLocalizations.of(context)!.weight} (kg)',
            border: const OutlineInputBorder(),
          ),
          validator: (v) {
            final parsed = parseLocalizedDouble(v);
            if (v == null || v.trim().isEmpty || parsed == null || parsed < 30 || parsed > 300) {
              return loc?.onboardingWeightInvalid ?? AppLocalizations.of(context)!.onboardingTargetWeightInvalid;
            }
            return null;
          },
          onSaved: (v) => _onboardingData['weight'] = safeParseDouble(v, 70.0),
        ),
      ),
      _buildTextFieldPage(
        formKey: _heightFormKey,
        title: loc?.onboardingHeightQuestion ?? AppLocalizations.of(context)!.onboardingHeightQuestion,
        child: TextFormField(
          controller: _heightController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: '${loc?.height ?? AppLocalizations.of(context)!.height} (cm)',
            border: const OutlineInputBorder(),
          ),
          validator: (v) {
            final parsed = parseLocalizedDouble(v);
            if (v == null || v.trim().isEmpty || parsed == null || parsed < 100 || parsed > 250) {
              return loc?.onboardingHeightInvalid ?? AppLocalizations.of(context)!.onboardingHeightInvalid;
            }
            return null;
          },
          onSaved: (v) => _onboardingData['height'] = safeParseDouble(v, 170.0),
        ),
      ),
      _buildTextFieldPage(
        formKey: _bodyFatFormKey,
        title:
            loc?.onboardingBodyFatQuestion ??
            AppLocalizations.of(context)!.onboardingBodyFatQuestion,
        child: Column(
          children: [
            TextFormField(
              controller: _bodyFatController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: '${loc?.evolution ?? "Masse grasse"} (%)',
                border: const OutlineInputBorder(),
                hintText: loc?.onboardingBodyFatHint ?? AppLocalizations.of(context)!.onboardingBodyFatHint,
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return null; // Optionnel
                final val = parseLocalizedDouble(v);
                if (val == null || val < 1 || val > 70) {
                  return loc?.onboardingBodyFatInvalid ??
                      AppLocalizations.of(context)!.onboardingBodyFatInvalid;
                }
                return null;
              },
              onSaved: (v) {
                if (v != null && v.trim().isNotEmpty) {
                  _onboardingData['bodyFatPercentage'] = parseLocalizedDouble(v);
                } else {
                  _onboardingData['bodyFatPercentage'] = null;
                }
              },
            ),
            const SizedBox(height: 16),
            Text(
              loc?.onboardingBodyFatExpl ??
                  "Vous pouvez l'estimer avec la méthode de l'US Navy (tour de taille, cou, hanches) ou le laisser vide si vous ne le connaissez pas.",
              style: const TextStyle(color: Colors.grey, fontSize: 12),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: _showUSNavyCalculator,
              icon: const Icon(Icons.calculate),
              label: Text(
                loc?.onboardingUsNavyBtn ?? AppLocalizations.of(context)!.onboardingUsNavyBtn,
              ),
            ),
          ],
        ),
      ),
      _buildQuestionPage(
        context: context,
        title:
            loc?.onboardingActivityQuestion ??
            "Quel est votre niveau d'activité ?",
        child: _buildChoiceSelector(
          key: 'activityLevel',
          options: {
            loc?.activitySedentary ?? 'Sédentaire': 'sedentary',
            loc?.activityLight ?? 'Léger': 'light',
            loc?.activityModerate ?? 'Modéré': 'moderate',
            loc?.activityActive ?? 'Actif': 'active',
            loc?.activityVeryActive ?? 'Très actif': 'very_active',
          },
        ),
      ),
      _buildQuestionPage(
        context: context,
        title:
            loc?.onboardingPhysicalConditionQuestion ??
            AppLocalizations.of(context)!.onboardingPhysicalConditionQuestion,
        child: _buildChoiceSelector(
          key: 'physicalCondition',
          options: {
            loc?.condSlim ?? 'Mince': 'mince',
            loc?.condSlightlyMuscular ?? 'Légèrement musclé(e)':
                'legerement_muscle',
            loc?.condMuscular ?? 'Musclé(e)': 'muscle',
            loc?.condOverweight ?? 'En surpoids': 'en_surpoids',
            loc?.condObese ?? 'Obèse': 'obese',
          },
        ),
      ),

      _buildQuestionPage(
        context: context,
        title:
            loc?.onboardingMainGoalQuestion ??
            AppLocalizations.of(context)!.onboardingMainGoalQuestion,
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: Theme.of(
                  context,
                ).colorScheme.primaryContainer.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Theme.of(
                    context,
                  ).colorScheme.primary.withValues(alpha: 0.25),
                ),
              ),
              child: bmiMessage,
            ),
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 24),
              decoration: BoxDecoration(
                color: recommendationColor,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                recommendationMessage,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            _buildChoiceSelector(
              key: 'weightGoalType',
              options: {
                loc?.goalLose ?? 'Perdre du poids': 'lose',
                loc?.goalGain ?? 'Prendre du muscle': 'gain',
                maintainLabel: 'maintain',
              },
              disabledOptions: const {},
              onChanged: (value) => setState(() {}),
            ),
          ],
        ),
      ),

      if (_onboardingData['weightGoalType'] == 'lose' ||
          _onboardingData['weightGoalType'] == 'gain')
        _buildTextFieldPage(
          formKey: _targetWeightFormKey,
          title:
              _onboardingData['weightGoalType'] == 'lose'
                  ? (loc?.onboardingTargetWeightQuestion ??
                      AppLocalizations.of(context)!.onboardingTargetWeightQuestion)
                  : (loc?.onboardingTargetWeightGainQuestion ??
                      AppLocalizations.of(context)!.onboardingTargetWeightGainQuestion),
          child: TextFormField(
            controller: _targetWeightController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: loc?.profileTargetWeightKg ?? AppLocalizations.of(context)!.profileTargetWeightKg,
              border: const OutlineInputBorder(),
            ),
            validator: (v) {
              final targetWeight = parseLocalizedDouble(v);
              if (targetWeight == null) {
                return loc?.onboardingTargetWeightInvalid ?? AppLocalizations.of(context)!.onboardingTargetWeightInvalid;
              }
              final currentWeight = safeParseDouble(_onboardingData['weight']);
              if (_onboardingData['weightGoalType'] == 'lose' &&
                  targetWeight >= currentWeight) {
                return loc?.onboardingTargetWeightLoseError ??
                    AppLocalizations.of(context)!.onboardingTargetWeightLoseError;
              }
              if (_onboardingData['weightGoalType'] == 'gain' &&
                  targetWeight <= currentWeight) {
                return loc?.onboardingTargetWeightGainError ??
                    AppLocalizations.of(context)!.onboardingTargetWeightGainError;
              }
              return null;
            },
            onSaved:
                (v) => _onboardingData['targetWeight'] = safeParseDouble(v),
          ),
        ),

      // ================== QUESTIONS LOCALISÉES ==================
      _buildQuestionPage(
        context: context,
        title:
            loc?.onboardingDietQualityQuestion ??
            AppLocalizations.of(context)!.onboardingDietQualityQuestion,
        child: _buildChoiceSelector(
          key: 'dietQuality',
          options: {
            loc?.dietHealthy ?? 'Plutôt saine': 'saine',
            loc?.dietMedium ?? 'Assez variable': 'moyenne',
            loc?.dietPoor ?? 'Peu équilibrée': 'peu_saine',
          },
        ),
      ),
      _buildQuestionPage(
        context: context,
        title:
            loc?.onboardingWaterIntakeQuestion ??
            "Combien d'eau buvez-vous par jour ?",
        child: _buildChoiceSelector(
          key: 'waterIntake',
          options: {
            loc?.waterLess1L ?? 'Moins de 1L': 'peu',
            loc?.water1To2L ?? 'Entre 1L et 2L': 'moyen',
            loc?.waterMore2L ?? 'Plus de 2L': 'beaucoup',
          },
        ),
      ),
      _buildQuestionPage(
        context: context,
        title:
            loc?.onboardingSleepHoursQuestion ??
            "Combien d'heures dormez-vous par nuit ?",
        child: _buildChoiceSelector(
          key: 'sleepHours',
          options: {
            loc?.sleepUnder5h ?? 'Moins de 5h': 4,
            loc?.sleep5to6h ?? '5-6 heures': 5,
            loc?.sleep7to8h ?? '7-8 heures': 7,
            loc?.sleepOver8h ?? 'Plus de 8h': 9,
          },
        ),
      ),
      _buildQuestionPage(
        context: context,
        title:
            loc?.onboardingStressLevelQuestion ??
            AppLocalizations.of(context)!.onboardingStressLevelQuestion,
        child: _buildChoiceSelector(
          key: 'stressLevel',
          options: {
            loc?.stressLow ?? 'Faible': 'low',
            loc?.stressModerate ?? 'Modéré': 'moderate',
            loc?.stressHigh ?? 'Élevé': 'high',
          },
        ),
      ),
      _buildQuestionPage(
        context: context,
        title:
            loc?.onboardingMotivationQuestion ??
            AppLocalizations.of(context)!.onboardingMotivationQuestion,
        child: _buildChoiceSelector(
          key: 'mainMotivation',
          options: {
            loc?.motivationHealth ?? 'Améliorer ma santé': 'health',
            loc?.motivationAesthetics ?? 'Améliorer mon apparence':
                'aesthetics',
            loc?.motivationPerformance ?? 'Augmenter mes performances':
                'performance',
          },
        ),
      ),
      _buildQuestionPage(
        context: context,
        title: loc?.onboardingCookingQuestion ?? AppLocalizations.of(context)!.onboardingCookingQuestion,
        child: _buildChoiceSelector(
          key: 'likesCooking',
          options: {
            loc?.cookLove ?? "J'adore ça !": 'loves',
            loc?.cookLike ?? "Ça va, de temps en temps": 'likes',
            loc?.cookDislike ?? "Pas vraiment, je préfère la simplicité":
                'dislikes',
          },
        ),
      ),
      _buildQuestionPage(
        context: context,
        title:
            loc?.onboardingCookingFrequencyQuestion ??
            AppLocalizations.of(context)!.onboardingCookingFrequencyQuestion,
        child: _buildChoiceSelector(
          key: 'cookingFrequency',
          options: {
            loc?.cookFreqDaily ?? "Tous les jours": 'daily',
            loc?.cookFreqFewTimes ?? "Quelques fois par semaine":
                'few_times_week',
            loc?.cookFreqWeekends ?? "Le week-end uniquement": 'weekends_only',
            loc?.cookFreqRarely ?? "Très rarement": 'rarely',
          },
        ),
      ),
      _buildQuestionPage(
        context: context,
        title:
            loc?.onboardingGymModeQuestion ?? "Lieu d'entraînement principal ?",
        child: _buildChoiceSelector(
          key: 'gymMode',
          options: {
            loc?.gymModeGym ?? 'À la salle de sport (Machines)': true,
            loc?.gymModeHome ?? 'À la maison / Dehors': false,
          },
        ),
      ),
      if (_onboardingData['gymMode'] == false)
        _buildMultiSelectChipPage(
          context: context,
          title:
              loc?.onboardingHomeEquipmentQuestion ??
              AppLocalizations.of(context)!.onboardingHomeEquipmentQuestion,
          options: [
            loc?.onboardingEquipDumbbells ?? AppLocalizations.of(context)!.onboardingEquipDumbbells,
            loc?.onboardingEquipResistanceBand ?? AppLocalizations.of(context)!.onboardingEquipResistanceBand,
            'Barre de traction',
            'Kettlebell',
            'Tapis de sol',
            'Banc',
          ],
          selected: List<String>.from(
            _onboardingData['availableEquipment'] ?? <String>[],
          ),
          onSelectionChanged:
              (selected) => setState(
                () => _onboardingData['availableEquipment'] = selected,
              ),
        ),
      _buildTextFieldPage(
        formKey: _sportsFormKey,
        title:
            loc?.onboardingSportsPreferencesQuestion ??
            AppLocalizations.of(context)!.onboardingSportsPreferencesQuestion,
        child: Column(
          children: [
            TextFormField(
              decoration: InputDecoration(
                labelText:
                    loc?.onboardingLikedSportsLabel ??
                    AppLocalizations.of(context)!.onboardingLikedSportsLabel,
                border: const OutlineInputBorder(),
              ),
              onSaved: (v) => _onboardingData['likedSports'] = v?.trim() ?? '',
            ),
            const SizedBox(height: 16),
            TextFormField(
              decoration: InputDecoration(
                labelText:
                    loc?.onboardingDislikedSportsLabel ??
                    AppLocalizations.of(context)!.onboardingDislikedSportsLabel,
                border: const OutlineInputBorder(),
              ),
              onSaved:
                  (v) => _onboardingData['dislikedSports'] = v?.trim() ?? '',
            ),
          ],
        ),
      ),
      _buildQuestionPage(
        context: context,
        title:
            loc?.onboardingFastingExperienceQuestion ??
            AppLocalizations.of(context)!.onboardingFastingExperienceQuestion,
        child: _buildChoiceSelector(
          key: 'fastingExperience',
          options: {
            loc?.fastingBeginner ?? 'Débutant(e)': 'beginner',
            loc?.fastingIntermediate ?? 'Intermédiaire': 'intermediate',
            loc?.fastingExpert ?? 'Expérimenté(e)': 'expert',
          },
        ),
      ),
      _buildMultiSelectChipPage(
        context: context,
        title:
            loc?.onboardingDietaryPreferencesQuestion ??
            AppLocalizations.of(context)!.onboardingDietaryPreferencesQuestion,
        options: [
          loc?.onboardingDietVegetarian ?? AppLocalizations.of(context)!.onboardingDietVegetarian,
          loc?.onboardingDietVegan ?? AppLocalizations.of(context)!.onboardingDietVegan,
          'Sans Gluten',
          'Sans Lactose',
          'Halal',
          'Casher',
        ],
        selected: _onboardingData['dietaryPreferences'],
        onSelectionChanged:
            (selected) => setState(
              () => _onboardingData['dietaryPreferences'] = selected,
            ),
      ),
      _buildMultiSelectChipPage(
        context: context,
        title:
            loc?.onboardingHealthConditionsQuestion ??
            AppLocalizations.of(context)!.onboardingHealthConditionsQuestion,
        encouragement: loc?.onboardingAlmostDone ?? AppLocalizations.of(context)!.onboardingAlmostDone,
        options: [
          loc?.onboardingHealthDiabetes ?? AppLocalizations.of(context)!.onboardingHealthDiabetes,
          loc?.onboardingHealthHypertension ?? AppLocalizations.of(context)!.onboardingHealthHypertension,
          loc?.onboardingHealthCeliac ?? AppLocalizations.of(context)!.onboardingHealthCeliac,
          loc?.onboardingHealthAllergies ?? AppLocalizations.of(context)!.onboardingHealthAllergies,
        ],
        selected: _onboardingData['healthConditions'],
        onSelectionChanged:
            (selected) =>
                setState(() => _onboardingData['healthConditions'] = selected),
      ),
    ];
    return pages;
  }

  @override
  void dispose() {
    _pageController.dispose();
    _ageController.dispose();
    _weightController.dispose();
    _heightController.dispose();
    _targetWeightController.dispose();
    _bodyFatController.dispose();
    super.dispose();
  }

  void _nextPage(List<Widget> pages) {
    FocusScope.of(context).unfocus();

    final currentPageWidget = pages[_currentPage];
    if (currentPageWidget is _TextFieldPage) {
      final formKey = currentPageWidget.formKey;
      if (formKey.currentState != null && !formKey.currentState!.validate()) {
        return;
      }
      formKey.currentState?.save();
      if (formKey == _weightFormKey || formKey == _heightFormKey) {
        final double? bmi = _calculateBmi();
        if (bmi != null && bmi < 18.5) {
          _onboardingData['weightGoalType'] = 'gain';
        }
      }
    }

    setState(() {});

    if (_currentPage < pages.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeIn,
      );
    } else {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder:
              (context) =>
                  OnboardingAuthScreen(onboardingData: _onboardingData),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final List<Widget> pages = _buildPages(context);
    final double progress = (_currentPage + 1) / pages.length;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 16, 8),
              child: Row(
                children: [
                  if (_currentPage > 0)
                    IconButton(
                      icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
                      onPressed: () {
                        _pageController.previousPage(
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeOutCubic,
                        );
                      },
                    )
                  else
                    const SizedBox(width: 48),
                  Expanded(
                    child: AnimatedProgressBar(
                      value: progress,
                      height: 9,
                      gradient: LinearGradient(
                        colors: [
                          theme.colorScheme.primary,
                          theme.colorScheme.secondary,
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${_currentPage + 1}/${pages.length}',
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView(
                controller: _pageController,
                physics: const NeverScrollableScrollPhysics(),
                onPageChanged: (page) => setState(() => _currentPage = page),
                children: pages,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
              child: Column(
                children: [
                  ScaleTap(
                    child: ElevatedButton(
                      onPressed: () => _nextPage(pages),
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(double.infinity, 54),
                      ),
                      child: Text(
                        _currentPage < pages.length - 1
                            ? (loc?.onboardingNext ?? AppLocalizations.of(context)!.onboardingNext)
                            : (loc?.onboardingFinishAndCreate ??
                                AppLocalizations.of(context)!.onboardingFinishAndCreate),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextButton(
                    onPressed:
                        () => Navigator.of(context).pushReplacement(
                          MaterialPageRoute(
                            builder: (context) => const AuthWrapper(),
                          ),
                        ),
                    child: Text(
                      loc?.onboardingAlreadyHaveAccount ??
                          "J'ai déjà un compte, me connecter",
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

  Widget _buildQuestionPage({
    required BuildContext context,
    required String title,
    required Widget child,
  }) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: MediaQuery.of(context).size.height * 0.1),
          Text(
            title,
            style: Theme.of(
              context,
            ).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 40),
          child,
        ],
      ),
    );
  }

  Widget _buildMultiSelectChipPage({
    required BuildContext context,
    required String title,
    required List<String> options,
    required List<String> selected,
    required ValueChanged<List<String>> onSelectionChanged,
    String? encouragement,
  }) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: MediaQuery.of(context).size.height * 0.1),
          Text(
            title,
            style: Theme.of(
              context,
            ).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 40),
          Wrap(
            spacing: 10.0,
            runSpacing: 10.0,
            alignment: WrapAlignment.center,
            children:
                options.map((option) {
                  final theme = Theme.of(context);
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
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    backgroundColor: theme.colorScheme.surfaceContainerHighest,
                    selectedColor: theme.colorScheme.primary,
                    side: BorderSide(
                      color:
                          isSelected
                              ? theme.colorScheme.primary
                              : theme.colorScheme.outline,
                    ),
                    labelStyle: TextStyle(
                      color:
                          isSelected
                              ? theme.colorScheme.onPrimary
                              : theme.colorScheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                    checkmarkColor: theme.colorScheme.onPrimary,
                  );
                }).toList(),
          ),
          if (encouragement != null)
            Padding(
              padding: const EdgeInsets.only(top: 40.0),
              child: Text(
                encouragement,
                style: TextStyle(
                  fontSize: 16,
                  color: Colors.grey[600],
                  fontStyle: FontStyle.italic,
                ),
                textAlign: TextAlign.center,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildChoiceSelector({
    required String key,
    required Map<String, dynamic>
    options, // Accepte dynamic pour les heures de sommeil
    Set<String> disabledOptions = const {},
    ValueChanged<dynamic>? onChanged,
  }) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;

    return Column(
      children:
          options.entries.map((entry) {
            final bool isSelected = _onboardingData[key] == entry.value;
            final bool isDisabled = disabledOptions.contains(
              entry.value.toString(),
            );

            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 6.0),
              child: ScaleTap(
                onTap:
                    isDisabled
                        ? null
                        : () {
                          FocusScope.of(context).unfocus();
                          setState(() => _onboardingData[key] = entry.value);
                          onChanged?.call(entry.value);
                          if (onChanged == null) {
                            Future.delayed(
                              const Duration(milliseconds: 280),
                              () {
                                if (!mounted) return;
                                _nextPage(_buildPages(context));
                              },
                            );
                          }
                        },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    vertical: 18,
                    horizontal: 18,
                  ),
                  decoration: BoxDecoration(
                    color:
                        isSelected
                            ? primary.withValues(alpha: 0.14)
                            : (isDisabled
                                ? theme.colorScheme.surfaceContainerHighest
                                    .withValues(alpha: 0.5)
                                : theme.colorScheme.surface),
                    border: Border.all(
                      color:
                          isSelected
                              ? primary
                              : theme.colorScheme.outline,
                      width: isSelected ? 2.0 : 1.2,
                    ),
                    borderRadius: BorderRadius.circular(18),
                    boxShadow:
                        isSelected
                            ? [
                              BoxShadow(
                                color: primary.withValues(alpha: 0.18),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ]
                            : null,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Text(
                          entry.key,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight:
                                isSelected ? FontWeight.w700 : FontWeight.w600,
                            color:
                                isSelected
                                    ? primary
                                    : (isDisabled
                                        ? theme.colorScheme.onSurface
                                            .withValues(alpha: 0.4)
                                        : theme.colorScheme.onSurface),
                          ),
                        ),
                      ),
                      if (isSelected) ...[
                        const SizedBox(width: 8),
                        Icon(
                          Icons.check_circle_rounded,
                          color: primary,
                          size: 20,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
    );
  }
}

class _TextFieldPage extends StatelessWidget {
  final GlobalKey<FormState> formKey;
  final String title;
  final Widget child;
  final String? encouragement;

  const _TextFieldPage({
    required this.formKey,
    required this.title,
    required this.child,
    this.encouragement,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: MediaQuery.of(context).size.height * 0.6,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0),
          child: Form(
            key: formKey,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 40),
                child,
                if (encouragement != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 40.0),
                    child: Text(
                      encouragement!,
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.grey[600],
                        fontStyle: FontStyle.italic,
                      ),
                      textAlign: TextAlign.center,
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

Widget _buildTextFieldPage({
  required GlobalKey<FormState> formKey,
  required String title,
  required Widget child,
  String? encouragement,
}) {
  return _TextFieldPage(
    formKey: formKey,
    title: title,
    child: child,
    encouragement: encouragement,
  );
}

class OnboardingAuthScreen extends StatefulWidget {
  final Map<String, dynamic> onboardingData;
  const OnboardingAuthScreen({super.key, required this.onboardingData});

  @override
  _OnboardingAuthScreenState createState() => _OnboardingAuthScreenState();
}

class _OnboardingAuthScreenState extends State<OnboardingAuthScreen> {
  final AuthService _auth = AuthService();
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _usernameController = TextEditingController();
  String _email = '';
  String _password = '';
  String _firstName = '';
  String _lastName = '';
  String _username = '';
  String _errorMessage = '';
  bool _isLoading = false;

  @override
  void dispose() {
    _usernameController.dispose();
    super.dispose();
  }

  static final RegExp _usernameRegex = RegExp(r'^[a-zA-Z0-9._-]{3,20}$');

  String? _validateUsername(String? v) {
    final val = (v ?? '').trim();
    if (val.isEmpty) {
      return 'Veuillez choisir un pseudo.';
    }
    if (!_usernameRegex.hasMatch(val)) {
      return '3 à 20 caractères (lettres, chiffres, ., _, -).';
    }
    return null;
  }

  Future<bool> _checkUsernameAvailableInCloud(String username) async {
    final callable = FirebaseFunctions.instance.httpsCallable(
      'checkUsernameAvailability',
    );
    final res = await callable.call({'username': username.trim()});
    return res.data is Map && res.data['available'] == true;
  }

  // Consentement légal obligatoire (RGPD, Apple & Google)
  bool _acceptedTerms = false;

  // URLs officielles des mentions légales
  final String _privacyUrl = 'https://parrel.vercel.app/nutrizen/privacy';
  final String _termsUrl = 'https://parrel.vercel.app/nutrizen/terms';
  final String _eulaUrl = 'https://parrel.vercel.app/nutrizen/terms';

  Future<void> _launchUrl(String url) async {
    final uri = Uri.parse(url);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      debugPrint("Impossible d'ouvrir l'URL: $url");
    }
  }

  // ================== NOUVELLE FONCTION ==================
  /// Calcule le niveau de rigueur initial du plan sur une échelle de 1 à 5.
  int _calculateInitialPlanStrictness(Map<String, dynamic> data) {
    int score = 3; // Base: modéré

    // Influence de la qualité de l'alimentation
    if (data['dietQuality'] == 'saine') score++;
    if (data['dietQuality'] == 'peu_saine') score--;

    // Influence de la condition physique
    final condition = data['physicalCondition'];
    if (condition == 'obese' || condition == 'en_surpoids') {
      score--; // Démarrage plus doux pour les personnes en surpoids
    }
    if (condition == 'muscle' || condition == 'legerement_muscle') {
      score++; // Peut supporter un plan plus strict
    }

    // Influence du sommeil
    if (data['sleepHours'] < 6)
      score--; // Moins de sommeil = plan plus doux pour compenser

    return score.clamp(1, 5); // Assure que le score reste entre 1 et 5
  }
  // =========================================================

  void _submitAuthForm({bool google = false, bool apple = false}) async {
    final loc = AppLocalizations.of(context);
    if (!google && !apple && !_formKey.currentState!.validate()) return;

    final String chosenUsername = _usernameController.text.trim();
    // Pour email/inscription classique, le pseudo est obligatoire avant l'auth.
    // Pour Google/Apple, on autorise un compte existant à se connecter sans re-saisir de pseudo.
    if (!google && !apple) {
      final usernameErr = _validateUsername(chosenUsername);
      if (usernameErr != null) {
        setState(() => _errorMessage = usernameErr);
        return;
      }
    }

    if (!_acceptedTerms) {
      setState(() {
        _errorMessage =
            loc?.onboardingAcceptTermsError ??
            AppLocalizations.of(context)!.onboardingAcceptTermsError;
      });
      return;
    }

    if (!google && !apple) _formKey.currentState!.save();
    _username = chosenUsername;
    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    try {
      // Vérification d'unicité du pseudo côté Cloud AVANT création du compte email
      if (!google && !apple) {
        final isAvailable = await _checkUsernameAvailableInCloud(_username);
        if (!isAvailable) {
          setState(() {
            _errorMessage =
                'Ce pseudo est déjà pris. Veuillez en choisir un autre.';
          });
          return;
        }
      }

      final UserCredential? userCredential;
      if (apple) {
        final appleProvider = AppleAuthProvider()
          ..addScope('email')
          ..addScope('name');
        userCredential =
            await FirebaseAuth.instance.signInWithProvider(appleProvider);
      } else if (google) {
        userCredential = await _auth.signInWithGoogle();
      } else {
        userCredential =
            await _auth.registerWithEmailAndPassword(_email, _password);
      }

      if ((google || apple) && userCredential != null) {
        _email = userCredential.user?.email ?? '';
        final parts = (userCredential.user?.displayName ?? '').trim().split(' ');
        if (_firstName.isEmpty) _firstName = parts.first;
        if (_lastName.isEmpty) {
          _lastName = parts.length > 1 ? parts.sublist(1).join(' ') : '';
        }
        if (userCredential.additionalUserInfo?.isNewUser != true) {
          // Compte existant : pas de recréation de profil.
          final prefs = await SharedPreferences.getInstance();
          await prefs.setBool('onboardingCompleted', true);
          if (mounted) {
            Navigator.of(context).popUntil((r) => r.isFirst);
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(builder: (_) => const AuthWrapper()),
            );
          }
          return;
        }
      }

      if (userCredential != null) {
        final userId = userCredential.user!.uid;
        // Si nouveau compte Google/Apple sans pseudo valide saisi, générer un pseudo unique de secours
        if (_validateUsername(_username) != null) {
          final base = (_firstName.isNotEmpty ? _firstName : 'user')
              .replaceAll(RegExp(r'[^a-zA-Z0-9_]'), '');
          final suffix = userId.substring(0, userId.length >= 4 ? 4 : userId.length);
          _username = '${base.isEmpty ? 'user' : base}_$suffix';
        }
        final firestoreService = FirestoreService(userId: userId);

        final int initialStrictness = _calculateInitialPlanStrictness(
          widget.onboardingData,
        );

        final double currentWeight = safeParseDouble(
          widget.onboardingData['weight'],
          70.0,
        );
        final double currentHeight = safeParseDouble(
          widget.onboardingData['height'],
          170.0,
        );
        final int currentAge = safeParseInt(widget.onboardingData['age'], 25);
        final double targetWeightVal =
            widget.onboardingData['targetWeight'] != null
                ? safeParseDouble(
                  widget.onboardingData['targetWeight'],
                  currentWeight,
                )
                : currentWeight;

        // 1. Crée la première entrée d'historique d'objectif
        final initialGoalEntry = GoalHistoryEntry(
          goalType: widget.onboardingData['weightGoalType'] ?? 'maintain',
          startWeight: currentWeight,
          targetWeight: targetWeightVal,
          startDate: DateTime.now(),
          status: GoalStatus.inProgress,
        );

        // MODIFIÉ: Ajout des nouvelles données au constructeur de UserProfile
        final UserProfile finalProfile = UserProfile(
          firstName: _firstName,
          lastName: _lastName,
          username: _username,
          photoUrl: userCredential.user?.photoURL,
          email: _email,
          age: currentAge,
          weight: currentWeight,
          height: currentHeight,
          gender: widget.onboardingData['gender'] ?? 'male',
          activityLevel: widget.onboardingData['activityLevel'] ?? 'moderate',
          physicalCondition:
              widget.onboardingData['physicalCondition'] ?? 'mince',
          fastingExperience:
              widget.onboardingData['fastingExperience'] ?? 'beginner',
          dietaryPreferences: List<String>.from(
            widget.onboardingData['dietaryPreferences'] ?? [],
          ),
          healthConditions: List<String>.from(
            widget.onboardingData['healthConditions'] ?? [],
          ),
          sleepHours: safeParseInt(widget.onboardingData['sleepHours'], 7),
          stressLevel: widget.onboardingData['stressLevel'] ?? 'moderate',
          mainMotivation: widget.onboardingData['mainMotivation'] ?? 'health',
          dietQuality: widget.onboardingData['dietQuality'] ?? 'moyenne',
          planStrictness: initialStrictness,
          likesCooking: widget.onboardingData['likesCooking'] ?? 'likes',
          cookingFrequency:
              widget.onboardingData['cookingFrequency'] ?? 'few_times_week',
          likedSports: widget.onboardingData['likedSports'] ?? '',
          dislikedSports: widget.onboardingData['dislikedSports'] ?? '',
          bodyFatPercentage:
              widget.onboardingData['bodyFatPercentage'] != null
                  ? safeParseDouble(widget.onboardingData['bodyFatPercentage'])
                  : null,
          countryCode: widget.onboardingData['countryCode'] ?? 'FR',
          gymMode: widget.onboardingData['gymMode'] == true,
          availableEquipment: List<String>.from(
            widget.onboardingData['availableEquipment'] ?? [],
          ),
          goalHistory: [initialGoalEntry],
        );

        double bmr =
            (finalProfile.gender == 'male')
                ? (10 * finalProfile.weight) +
                    (6.25 * finalProfile.height) -
                    (5 * finalProfile.age) +
                    5
                : (10 * finalProfile.weight) +
                    (6.25 * finalProfile.height) -
                    (5 * finalProfile.age) -
                    161;

        double activityMultiplier;
        switch (finalProfile.activityLevel) {
          case 'sedentary':
            activityMultiplier = 1.2;
            break;
          case 'light':
            activityMultiplier = 1.375;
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

        double targetCalories;
        switch (widget.onboardingData['weightGoalType']) {
          case 'gain':
            targetCalories = tdee + 300;
            break;
          case 'lose':
            targetCalories = tdee - 500;
            break;
          default:
            targetCalories = tdee;
        }
        final double minCalFloor =
            finalProfile.gender == 'male' ? 1500.0 : 1200.0;
        targetCalories = targetCalories.clamp(minCalFloor, 5000.0);

        double? targetMuscleGain;
        if (widget.onboardingData['weightGoalType'] == 'gain' &&
            widget.onboardingData['targetWeight'] != null) {
          targetMuscleGain =
              safeParseDouble(widget.onboardingData['targetWeight']) -
              finalProfile.weight;
        }

        // Objectif d'eau basé sur le poids corporel (~33 ml/kg, borné entre 1.8L et 3.5L)
        final double targetWater = double.parse(
          (finalProfile.weight * 0.033).clamp(1.8, 3.5).toStringAsFixed(1),
        );

        final double referenceWeight =
            finalProfile.isOverweight
                ? finalProfile.maxNormalWeight
                : finalProfile.weight;

        final double targetProteins =
            referenceWeight *
            (widget.onboardingData['weightGoalType'] == 'gain' ? 2.0 : 1.8);
        final double targetFats = referenceWeight * 0.9;
        final double targetCarbs =
            ((targetCalories - (targetProteins * 4) - (targetFats * 9)) / 4)
                .clamp(20.0, 1000.0);

        final DailyGoal finalGoals = DailyGoal(
          weightGoalType: widget.onboardingData['weightGoalType'] ?? 'maintain',
          targetWeight: targetWeightVal,
          targetCalories: targetCalories.round(),
          targetProteins: targetProteins,
          targetFats: targetFats,
          targetCarbs: targetCarbs,
          targetMuscleGain: targetMuscleGain,
          targetWater: targetWater,
        );
        // =================================================================

        await firestoreService.updateUserProfile(finalProfile);
        await firestoreService.updateDailyGoals(finalGoals);
        await firestoreService.setOnboardingComplete();

        // Réserver le pseudo côté Cloud (garantit l'unicité dans usernames/{lower} et met à jour users/{uid})
        bool usernameClaimed = false;
        try {
          await FirebaseFunctions.instance
              .httpsCallable('claimUsername')
              .call({'username': _username});
          usernameClaimed = true;
        } catch (e) {
          debugPrint('Erreur réservation pseudo: $e');
          // Fallback avec suffixe unique si le pseudo a été pris entre-temps
          final suffix = userId.substring(0, userId.length >= 4 ? 4 : userId.length);
          final fallbackUsername = '${_username}_$suffix';
          try {
            await FirebaseFunctions.instance
                .httpsCallable('claimUsername')
                .call({'username': fallbackUsername});
            _username = fallbackUsername;
            usernameClaimed = true;
            await firestoreService.updateUserProfile(
              finalProfile.copyWith(username: fallbackUsername),
            );
          } catch (e2) {
            debugPrint('Erreur réservation pseudo fallback: $e2');
          }
        }

        // Enregistrement de la date d'acceptation des termes légaux et du CLUF
        // (username/usernameLower sont écrits uniquement par claimUsername côté serveur)
        await FirebaseFirestore.instance.collection('users').doc(userId).set({
          'legalAcceptedAt': FieldValue.serverTimestamp(),
          'eulaAccepted': true,
          if (usernameClaimed) 'displayName': _username,
          'firstName': _firstName,
        }, SetOptions(merge: true));

        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('onboardingCompleted', true);

        if (mounted) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder:
                  (context) => ProfileCreationLoadingScreen(userId: userId),
            ),
          );
        }
      }
    } on FirebaseAuthException catch (e) {
      setState(
        () =>
            _errorMessage =
                e.message ?? (loc?.authGenericError ?? 'Une erreur est survenue.'),
      );
    } catch (e) {
      setState(
        () =>
            _errorMessage =
                loc?.onboardingProfileCreationError(e.toString()) ??
                'Erreur lors de la création du profil : $e',
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          loc?.onboardingFinalizeTitle ?? AppLocalizations.of(context)!.onboardingFinalizeTitle,
        ),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: AnimatedEntrance(
            child: ModernCard(
              padding: const EdgeInsets.all(24.0),
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      loc?.onboardingCreateAccountSubtitle ??
                          AppLocalizations.of(context)!.onboardingCreateAccountSubtitle,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 20),
                    TextFormField(
                      controller: _usernameController,
                      decoration: const InputDecoration(
                        labelText: 'Pseudo (unique)',
                        hintText: 'ex: alex_fit92',
                        prefixIcon: Icon(Icons.alternate_email),
                      ),
                      validator: _validateUsername,
                      onSaved: (v) => _username = (v ?? '').trim(),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      decoration: InputDecoration(
                        labelText: loc?.onboardingFirstName ?? AppLocalizations.of(context)!.onboardingFirstName,
                      ),
                      validator:
                          (v) =>
                              v!.isEmpty
                                  ? (loc?.onboardingFirstNameRequired ??
                                      AppLocalizations.of(context)!.onboardingFirstNameRequired)
                                  : null,
                      onSaved: (v) => _firstName = v!,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      decoration: InputDecoration(
                        labelText: loc?.onboardingLastName ?? AppLocalizations.of(context)!.onboardingLastName,
                      ),
                      validator:
                          (v) =>
                              v!.isEmpty
                                  ? (loc?.onboardingLastNameRequired ??
                                      AppLocalizations.of(context)!.onboardingLastNameRequired)
                                  : null,
                      onSaved: (v) => _lastName = v!,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      keyboardType: TextInputType.emailAddress,
                      decoration: InputDecoration(
                        labelText: loc?.email ?? AppLocalizations.of(context)!.email,
                      ),
                      validator:
                          (v) =>
                              v!.isEmpty || !v.contains('@')
                                  ? (loc?.authInvalidEmail ?? 'Email invalide.')
                                  : null,
                      onSaved: (v) => _email = v!,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      obscureText: true,
                      decoration: InputDecoration(
                        labelText: loc?.password ?? AppLocalizations.of(context)!.password,
                      ),
                      validator:
                          (v) =>
                              v!.length < 6
                                  ? (loc?.authPasswordMinLength ??
                                      'Le mot de passe doit faire au moins 6 caractères.')
                                  : null,
                      onSaved: (v) => _password = v!,
                    ),
                    const SizedBox(height: 16),

                    // AVERTISSEMENT MÉDICAL EXPLICITE (Apple 1.4.1 & Google Play Health Policy)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.amber.shade50,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.amber.shade300),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.info_outline,
                            color: Colors.amber.shade900,
                            size: 22,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              loc?.onboardingMedicalDisclaimer ??
                                  AppLocalizations.of(context)!.onboardingMedicalDisclaimer,
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.amber.shade900,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // CHECKBOX LÉGALE : CGU, Confidentialité et CLUF / EULA
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Checkbox(
                          value: _acceptedTerms,
                          onChanged: (bool? val) {
                            setState(() {
                              _acceptedTerms = val ?? false;
                              if (_acceptedTerms) _errorMessage = '';
                            });
                          },
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 10.0),
                            child: RichText(
                              text: TextSpan(
                                style: TextStyle(
                                  fontSize: 12,
                                  color:
                                      Theme.of(context).brightness ==
                                              Brightness.dark
                                          ? Colors.white70
                                          : Colors.black87,
                                ),
                                children: [
                                  TextSpan(
                                    text: loc?.onboardingAcceptTermsPrefix ??
                                        AppLocalizations.of(context)!.onboardingAcceptTermsPrefix,
                                  ),
                                  TextSpan(
                                    text:
                                        loc?.termsOfService ??
                                        "Conditions Générales d'Utilisation (CGU)",
                                    style: const TextStyle(
                                      color: Colors.teal,
                                      fontWeight: FontWeight.bold,
                                      decoration: TextDecoration.underline,
                                    ),
                                    recognizer:
                                        TapGestureRecognizer()
                                          ..onTap = () => _launchUrl(_termsUrl),
                                  ),
                                  const TextSpan(text: ", la "),
                                  TextSpan(
                                    text:
                                        loc?.privacyPolicy ??
                                        AppLocalizations.of(context)!.privacyPolicy,
                                    style: const TextStyle(
                                      color: Colors.teal,
                                      fontWeight: FontWeight.bold,
                                      decoration: TextDecoration.underline,
                                    ),
                                    recognizer:
                                        TapGestureRecognizer()
                                          ..onTap =
                                              () => _launchUrl(_privacyUrl),
                                  ),
                                  const TextSpan(text: " et le "),
                                  TextSpan(
                                    text:
                                        "Contrat de Licence Utilisateur Final (CLUF / EULA)",
                                    style: const TextStyle(
                                      color: Colors.teal,
                                      fontWeight: FontWeight.bold,
                                      decoration: TextDecoration.underline,
                                    ),
                                    recognizer:
                                        TapGestureRecognizer()
                                          ..onTap = () => _launchUrl(_eulaUrl),
                                  ),
                                  const TextSpan(text: "."),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),

                    if (_errorMessage.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(
                        _errorMessage,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                          fontSize: 13,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                    const SizedBox(height: 20),
                    _isLoading
                        ? const CircularProgressIndicator()
                        : ElevatedButton(
                          onPressed: _submitAuthForm,
                          style: ElevatedButton.styleFrom(
                            minimumSize: const Size(double.infinity, 50),
                          ),
                          child: Text(
                            loc?.onboardingAccessApp ??
                                AppLocalizations.of(context)!.onboardingAccessApp,
                          ),
                        ),
                    if (!_isLoading) ...[
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: () => _submitAuthForm(google: true),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(double.infinity, 50),
                        ),
                        icon: const Text(
                          'G',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF4285F4),
                          ),
                        ),
                        label: const Text("S'inscrire avec Google"),
                      ),
                      if (!kIsWeb && Platform.isIOS) ...[
                        const SizedBox(height: 10),
                        ElevatedButton.icon(
                          onPressed: () => _submitAuthForm(apple: true),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.black,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(double.infinity, 50),
                          ),
                          icon: const Icon(Icons.apple, size: 22),
                          label: const Text("S'inscrire avec Apple"),
                        ),
                      ],
                    ],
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
