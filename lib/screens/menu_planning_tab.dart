//menu_planing_screen.dart
import 'dart:convert';
import 'dart:math';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';

import '../l10n/app_localizations.dart';
import '../main.dart' hide isSameDay;
import '../services/ai_service.dart';
import '../services/service_locator.dart';
import '../ui/modern_components.dart';

class MenuPlanningTab extends StatefulWidget {
  final List<MealPlanEntry> mealPlans;
  final List<FoodEntry> allFoodEntries;
  final Function(MealPlanEntry) addMealPlanEntry;
  final Function(String) deleteMealPlanEntry;
  final Function(FoodEntry) addFoodEntryToTracker;
  final Function(String)? deleteFoodEntryFromTracker;
  final DailyGoal currentGoals;
  final bool isPremiumUser;
  final UsageTrackerService usageTrackerService;
  final UserProfile userProfile;

  const MenuPlanningTab({
    super.key,
    required this.mealPlans,
    this.allFoodEntries = const [],
    required this.addMealPlanEntry,
    required this.deleteMealPlanEntry,
    required this.addFoodEntryToTracker,
    this.deleteFoodEntryFromTracker,
    required this.currentGoals,
    required this.isPremiumUser,
    required this.usageTrackerService,
    required this.userProfile,
  });

  @override
  State<MenuPlanningTab> createState() => _MenuPlanningTabState();
}

class _MenuPlanningTabState extends State<MenuPlanningTab> {
  DateTime _focusedDay = DateTime.now();
  DateTime? _selectedDay;
  final TextEditingController _promptController = TextEditingController();
  final Set<String> _checkedIngredients = {};

  String _recipeDifficulty = 'Normal'; // Simple, Normal, Difficile
  final List<String> _selectedMealTypes = [
    'Petit-déjeuner',
    'Déjeuner',
    'Collation',
    'Dîner',
  ];

  List<dynamic> _dailySuggestions = [];
  bool _isLoadingApi = false;
  bool _isProcessing = false;
  String _processingTitle = "L'IA compose vos menus selon vos macros...";

  @override
  void initState() {
    super.initState();
    _selectedDay = _focusedDay;

    debugPrint(
      "[TheMealDB] initState appelé - Lancement de _fetchDailySuggestions...",
    );

    _fetchDailySuggestions();
  }

  @override
  void dispose() {
    _promptController.dispose();
    super.dispose();
  }

  Future<String?> _fetchImageUrl(String query) async {
    return null;
  }

  /// Traduit une liste de recettes TheMealDB dans la langue de l'utilisateur via Cloud Function cachée (sans consommer le quota IA).
  Future<List<Map<String, dynamic>>> _translateMealDbRecipesForLocale(
    List<Map<String, dynamic>> meals,
  ) async {
    if (meals.isEmpty) return meals;
    final localeCode =
        (mounted ? Localizations.maybeLocaleOf(context)?.languageCode : null)
            ?.toLowerCase() ??
        'fr';
    if (localeCode == 'en') return meals;

    try {
      final payload =
          meals.map((m) {
            final ings = <String>[];
            for (int j = 1; j <= 20; j++) {
              final ing = (m['strIngredient$j'] ?? '').toString().trim();
              final mes = (m['strMeasure$j'] ?? '').toString().trim();
              if (ing.isNotEmpty) {
                ings.add(mes.isEmpty ? ing : '$mes $ing');
              }
            }
            return {
              'idMeal': (m['idMeal'] ?? '').toString(),
              'strMeal': (m['strMeal'] ?? '').toString(),
              'strCategory': (m['strCategory'] ?? '').toString(),
              'strArea': (m['strArea'] ?? '').toString(),
              'strInstructions': (m['strInstructions'] ?? '').toString(),
              'ingredients': ings,
            };
          }).toList();

      final res = await FirebaseFunctions.instance
          .httpsCallable(
            'translateRecipesFr',
            options: HttpsCallableOptions(timeout: const Duration(seconds: 45)),
          )
          .call({'meals': payload, 'targetLang': localeCode});

      if (res.data is Map && res.data['meals'] is List) {
        final translatedList = res.data['meals'] as List;
        final Map<String, Map<String, dynamic>> byId = {};
        for (final item in translatedList) {
          if (item is Map && item['idMeal'] != null) {
            byId[item['idMeal'].toString()] = Map<String, dynamic>.from(item);
          }
        }
        return meals.map((orig) {
          final copy = Map<String, dynamic>.from(orig);
          final tr = byId[(orig['idMeal'] ?? '').toString()];
          if (tr != null) {
            if ((tr['strMeal'] ?? '').toString().trim().isNotEmpty) {
              copy['strMeal'] = tr['strMeal'].toString().trim();
            }
            if ((tr['strCategory'] ?? '').toString().trim().isNotEmpty) {
              copy['strCategory'] = tr['strCategory'].toString().trim();
            }
            if ((tr['strArea'] ?? '').toString().trim().isNotEmpty) {
              copy['strArea'] = tr['strArea'].toString().trim();
            }
            if ((tr['strInstructions'] ?? '').toString().trim().isNotEmpty) {
              copy['strInstructions'] = tr['strInstructions'].toString().trim();
            }
            if (tr['ingredients'] is List && (tr['ingredients'] as List).isNotEmpty) {
              copy['_translatedIngredients'] =
                  (tr['ingredients'] as List).map((e) => e.toString()).toList();
            }
          }
          return copy;
        }).toList();
      }
    } catch (e) {
      debugPrint('[TheMealDB] Traduction FR indisponible (fallback EN): $e');
    }
    return meals;
  }

  // --- LISTE DE COURSES AUTOMATIQUE PAR DATE ---
  void _showShoppingListDialog() {
    // Regrouper par date
    Map<DateTime, List<String>> ingredientsByDate = {};
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    for (var plan in widget.mealPlans) {
      // Filtrer les repas passés et s'assurer que les ingrédients existent
      if (!plan.date.isBefore(today) &&
          plan.ingredients != null &&
          plan.ingredients!.isNotEmpty) {
        final dateKey = DateTime(
          plan.date.year,
          plan.date.month,
          plan.date.day,
        );
        if (!ingredientsByDate.containsKey(dateKey)) {
          ingredientsByDate[dateKey] = [];
        }
        ingredientsByDate[dateKey]!.addAll(plan.ingredients!);
      }
    }

    final sortedDates = ingredientsByDate.keys.toList()..sort();

    final l10n = AppLocalizations.of(context)!;

    showDialog(
      context: context,
      builder:
          (ctx) => StatefulBuilder(
            builder:
                (context, setStateDialog) => AlertDialog(
                  title: Text(l10n.menuShoppingListTitle),
                  content: SizedBox(
                    width: double.maxFinite,
                    child:
                        ingredientsByDate.isEmpty
                            ? Text(l10n.menuNoUpcomingIngredients)
                            : ListView.builder(
                              shrinkWrap: true,
                              itemCount: sortedDates.length,
                              itemBuilder: (context, index) {
                                final date = sortedDates[index];
                                // Filtrer les doublons quotidiens
                                final uniqueIngredients =
                                    ingredientsByDate[date]!.toSet().toList();

                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        top: 16.0,
                                        bottom: 8.0,
                                      ),
                                      child: Text(
                                        DateFormat(
                                          'EEEE d MMMM',
                                          Localizations.maybeLocaleOf(
                                            context,
                                          )?.toString(),
                                        ).format(date).toUpperCase(),
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: Theme.of(context).primaryColor,
                                        ),
                                      ),
                                    ),
                                    ...uniqueIngredients.map((ing) {
                                      final isChecked = _checkedIngredients
                                          .contains(ing);
                                      return CheckboxListTile(
                                        value: isChecked,
                                        onChanged: (bool? val) {
                                          setStateDialog(() {
                                            if (val == true) {
                                              _checkedIngredients.add(ing);
                                            } else {
                                              _checkedIngredients.remove(ing);
                                            }
                                          });
                                        },
                                        title: Text(
                                          ing,
                                          style: TextStyle(
                                            decoration:
                                                isChecked
                                                    ? TextDecoration.lineThrough
                                                    : null,
                                            color:
                                                isChecked ? Colors.grey : null,
                                          ),
                                        ),
                                        controlAffinity:
                                            ListTileControlAffinity.leading,
                                        dense: true,
                                        contentPadding: EdgeInsets.zero,
                                        visualDensity: VisualDensity.compact,
                                      );
                                    }),
                                    const Divider(),
                                  ],
                                );
                              },
                            ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () {
                        setStateDialog(() {
                          _checkedIngredients.clear();
                        });
                      },
                      child: Text(l10n.commonReset),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: Text(l10n.commonClose.toUpperCase()),
                    ),
                  ],
                ),
          ),
    );
  }

  // --- SUGGESTIONS THEMEALDB (PARALLÉLISÉES VIA FUTURE.WAIT) ---
  Future<void> _fetchDailySuggestions() async {
    if (!mounted) return;

    setState(() => _isLoadingApi = true);

    try {
      final now = DateTime.now();
      final daySeed = now.year * 10000 + now.month * 100 + now.day;
      final l10n = AppLocalizations.of(context);
      final List<Map<String, String>> categories = [
        {'api': 'Starter', 'label': l10n?.mealStarter ?? 'Starter'},
        {'api': 'Chicken', 'label': l10n?.menuCategoryMain ?? 'Main'},
        {'api': 'Seafood', 'label': l10n?.menuCategorySeafood ?? 'Seafood'},
        {'api': 'Dessert', 'label': l10n?.menuCategoryDessert ?? 'Dessert'},
      ];

      final results = await Future.wait(
        categories.asMap().entries.map((entry) async {
          final idx = entry.key;
          final category = entry.value['api']!;
          final label = entry.value['label']!;
          try {
            final Uri url = Uri.https(
              'www.themealdb.com',
              '/api/json/v1/1/filter.php',
              {'c': category},
            );

            final response = await http
                .get(url)
                .timeout(const Duration(seconds: 8));

            if (response.statusCode != 200) return null;

            final data = json.decode(response.body);
            final List<dynamic>? meals = data['meals'] as List<dynamic>?;
            if (meals == null || meals.isEmpty) return null;

            final randomMeal =
                meals[Random(daySeed + idx).nextInt(meals.length)];
            final String mealId = randomMeal['idMeal'].toString();

            final Uri detailUrl = Uri.https(
              'www.themealdb.com',
              '/api/json/v1/1/lookup.php',
              {'i': mealId},
            );

            final detailResp = await http
                .get(detailUrl)
                .timeout(const Duration(seconds: 8));

            if (detailResp.statusCode == 200) {
              final detailData = json.decode(detailResp.body);
              if (detailData['meals'] != null &&
                  (detailData['meals'] as List).isNotEmpty) {
                final mealMap = Map<String, dynamic>.from(
                  detailData['meals'][0],
                );
                mealMap['_categoryLabel'] = label;
                return mealMap;
              }
            }
          } catch (e) {
            debugPrint("[TheMealDB] Erreur catégorie $category: $e");
          }
          return null;
        }),
      );

      final List<Map<String, dynamic>> validSuggestions =
          results.whereType<Map<String, dynamic>>().toList();

      final translatedSuggestions = await _translateMealDbRecipesForLocale(
        validSuggestions,
      );

      if (mounted) {
        setState(() {
          _dailySuggestions = translatedSuggestions;
          _isLoadingApi = false;
        });
      }
    } catch (e) {
      debugPrint("[TheMealDB] Exception: $e");
      if (mounted) setState(() => _isLoadingApi = false);
    }
  }

  Future<void> _addApiMealToCalendar(dynamic mealApiData) async {
    final l10n = AppLocalizations.of(context)!;
    DateTime selectedDate = _selectedDay ?? DateTime.now();
    MealType selectedType = MealType.dinner;

    await showDialog(
      context: context,
      builder: (ctx) {
        final l10n = AppLocalizations.of(ctx)!;
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(l10n.menuScheduleMealTitle(mealApiData['strMeal'] ?? '')),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    title: Text(l10n.menuDateLabel),
                    subtitle: Text(
                      DateFormat('dd/MM/yyyy').format(selectedDate),
                    ),
                    trailing: const Icon(Icons.calendar_today),
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: selectedDate,
                        firstDate: DateTime.now(),
                        lastDate: DateTime.now().add(const Duration(days: 365)),
                      );
                      if (picked != null) {
                        setDialogState(() => selectedDate = picked);
                      }
                    },
                  ),
                  DropdownButtonFormField<MealType>(
                    initialValue: selectedType,
                    decoration: InputDecoration(
                      labelText: l10n.menuMealTypeLabel,
                    ),
                    items:
                        [
                              MealType.lunch,
                              MealType.dinner,
                              MealType.breakfast,
                              MealType.snack,
                            ]
                            .map(
                              (t) => DropdownMenuItem(
                                value: t,
                                child: Text(t.localizedName(l10n)),
                              ),
                            )
                            .toList(),
                    onChanged: (v) => setDialogState(() => selectedType = v!),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(l10n.cancel),
                ),
                ElevatedButton(
                  onPressed: () {
                    String desc =
                        "${mealApiData['strCategory'] ?? ''} - ${mealApiData['strArea'] ?? ''}"
                            .trim();
                    final List<String> ingredients =
                        mealApiData['_translatedIngredients'] is List
                            ? List<String>.from(
                              mealApiData['_translatedIngredients'] as List,
                            )
                            : <String>[];
                    if (ingredients.isEmpty) {
                      for (int j = 1; j <= 20; j++) {
                        final ing = mealApiData['strIngredient$j'];
                        final mes = mealApiData['strMeasure$j'];
                        if (ing != null && ing.toString().trim().isNotEmpty) {
                          ingredients.add(
                            "${(mes ?? '').toString().trim()} ${ing.toString().trim()}"
                                .trim(),
                          );
                        }
                      }
                    }
                    final mealName =
                        (mealApiData['strMeal'] ?? l10n.menuMeal).toString();
                    widget.addMealPlanEntry(
                      MealPlanEntry(
                        date: DateTime(
                          selectedDate.year,
                          selectedDate.month,
                          selectedDate.day,
                        ),
                        mealType: selectedType,
                        mealName: mealName,
                        description: desc,
                        imageUrl: mealApiData['strMealThumb'],
                        recipeInstructions: mealApiData['strInstructions'],
                        ingredients: ingredients,
                        estimatedCalories: 450,
                        estimatedProteins: 25,
                        estimatedCarbs: 45,
                        estimatedFats: 15,
                        source: 'TheMealDB',
                      ),
                    );
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(l10n.menuMealAdded(mealName)),
                        backgroundColor: Colors.green,
                      ),
                    );
                  },
                  child: Text(l10n.commonAdd),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _generateFreeMealDBMenu() async {
    if (_isProcessing) return;
    final l10n = AppLocalizations.of(context)!;
    setState(() {
      _isProcessing = true;
      _processingTitle = l10n.menuFetchingRecipes;
    });

    try {
      final prefsLower = widget.userProfile.dietaryPreferences
          .map((e) => e.toLowerCase())
          .join(' ');
      final bool isVegan =
          prefsLower.contains('vegan') || prefsLower.contains('végétalien');
      final bool isVegetarian =
          isVegan ||
          prefsLower.contains('végétar') ||
          prefsLower.contains('vegetarian');
      final List<String> categories =
          isVegan
              ? ['Vegan', 'Vegetarian', 'Dessert']
              : isVegetarian
              ? ['Vegetarian', 'Pasta', 'Dessert']
              : ['Starter', 'Chicken', 'Dessert'];

      final fetchedMeals = await Future.wait(
        categories.map((category) async {
          try {
            final Uri filterUrl = Uri.https(
              'www.themealdb.com',
              '/api/json/v1/1/filter.php',
              {'c': category},
            );
            final r1 = await http
                .get(filterUrl)
                .timeout(const Duration(seconds: 10));
            if (r1.statusCode != 200) return null;
            final d1 = json.decode(r1.body);
            if (d1['meals'] == null || (d1['meals'] as List).isEmpty)
              return null;
            final mList = d1['meals'] as List;
            final randomMeal = mList[Random().nextInt(mList.length)];
            final Uri lookupUrl = Uri.https(
              'www.themealdb.com',
              '/api/json/v1/1/lookup.php',
              {'i': randomMeal['idMeal']},
            );
            final r2 = await http
                .get(lookupUrl)
                .timeout(const Duration(seconds: 10));
            if (r2.statusCode == 200) {
              final d2 = json.decode(r2.body);
              if (d2['meals'] != null && (d2['meals'] as List).isNotEmpty) {
                return d2['meals'][0] as Map<String, dynamic>;
              }
            }
          } catch (e) {
            debugPrint("[TheMealDB] Erreur $category: $e");
          }
          return null;
        }),
      );

      final List<Map<String, dynamic>> rawMeals =
          fetchedMeals.whereType<Map<String, dynamic>>().toList();

      final translatedMeals = await _translateMealDbRecipesForLocale(rawMeals);

      for (int i = 0; i < translatedMeals.length; i++) {
        final meal = translatedMeals[i];

        final List<String> ingredientsList =
            meal['_translatedIngredients'] is List
                ? List<String>.from(meal['_translatedIngredients'] as List)
                : <String>[];
        final List<Map<String, String>> ingredientsToFetch = [];

        for (int j = 1; j <= 20; j++) {
          final String? measure = meal['strMeasure$j'];
          final String? ingredient = meal['strIngredient$j'];

          if (ingredient != null && ingredient.trim().isNotEmpty) {
            final cleanMeasure = (measure ?? '').trim();
            final cleanIngredient = ingredient.trim();
            if (meal['_translatedIngredients'] == null) {
              ingredientsList.add(
                cleanMeasure.isEmpty
                    ? cleanIngredient
                    : '$cleanMeasure $cleanIngredient',
              );
            }
            ingredientsToFetch.add({
              'name': cleanIngredient,
              'measure': cleanMeasure,
            });
          }
        }

        double totalCalories = 0;
        double totalProteins = 0;
        double totalCarbs = 0;
        double totalFats = 0;

        if (SL.usdaNlp.hasValidApiKey && ingredientsToFetch.isNotEmpty) {
          final macroResults = await Future.wait(
            ingredientsToFetch.map(
              (e) => SL.usdaNlp.getMacrosFromUSDA(e['name']!, e['measure']!),
            ),
          );
          for (final macros in macroResults) {
            if (macros != null) {
              totalCalories += macros['calories'] ?? 0.0;
              totalProteins += macros['proteins'] ?? 0.0;
              totalCarbs += macros['carbs'] ?? 0.0;
              totalFats += macros['fats'] ?? 0.0;
            }
          }
        }

        final MealType mealType = switch (i) {
          0 => MealType.lunch,
          1 => MealType.dinner,
          _ => MealType.snack,
        };

        final targetDate = _selectedDay ?? DateTime.now();
        widget.addMealPlanEntry(
          MealPlanEntry(
            date: DateTime(targetDate.year, targetDate.month, targetDate.day),
            mealType: mealType,
            mealName: meal['strMeal'] ?? "Repas TheMealDB",
            description: meal['strCategory'] ?? "TheMealDB",
            recipeInstructions: meal['strInstructions'],
            prepTime: 25,
            utensils: const ["Ustensiles standards"],
            ingredients: ingredientsList,
            imageUrl: meal['strMealThumb'],
            estimatedCalories: totalCalories.toInt(),
            estimatedProteins: totalProteins,
            estimatedCarbs: totalCarbs,
            estimatedFats: totalFats,
            source: 'TheMealDB',
          ),
        );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.menuTheMealDbSuccess),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e, stackTrace) {
      debugPrint("[GenerateMenu] ERREUR : $e");
      debugPrint(stackTrace.toString());

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.menuGenerationError(e.toString())),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  MealType _parseMealType(dynamic val) {
    if (val == null) return MealType.lunch;
    final str = val.toString().trim().toLowerCase();
    if (str.contains('break') || str.contains('petit'))
      return MealType.breakfast;
    if (str.contains('lunch') || str.contains('déj') || str.contains('dej'))
      return MealType.lunch;
    if (str.contains('din') || str.contains('souper')) return MealType.dinner;
    if (str.contains('snack') ||
        str.contains('collat') ||
        str.contains('goût') ||
        str.contains('gout'))
      return MealType.snack;
    return MealType.lunch;
  }

  Future<void> _generateMenuWithIA({bool isWeekly = false}) async {
    if (_isProcessing) return;
    final l10n = AppLocalizations.of(context)!;

    if (!widget.isPremiumUser) {
      await _generateFreeMealDBMenu();
      return;
    }

    setState(() {
      _isProcessing = true;
      _processingTitle =
          "L'IA adapte les repas selon vos macronutriments restants...";
    });

    try {
      // 1. CALCUL DU RESTE MACRONUTRITIONNEL DE LA JOURNÉE (à partir du journal réel)
      final realFoodToday = widget.allFoodEntries.where(
        (f) => isSameDay(f.timestamp, _selectedDay ?? DateTime.now()),
      );

      double consumedCarbs = realFoodToday.fold(0.0, (s, f) => s + f.carbs);
      double consumedPro = realFoodToday.fold(0.0, (s, f) => s + f.proteins);

      String contextualConstraint = "";
      if (consumedCarbs > (widget.currentGoals.targetCarbs * 0.75)) {
        contextualConstraint =
            "L'utilisateur a déjà consommé l'essentiel de ses glucides (${consumedCarbs.toInt()}g). Propose impérativement des repas pauvres en glucides (Low-Carb), riches en protéines et légumes verts.";
      } else if (consumedPro < (widget.currentGoals.targetProteins * 0.4)) {
        contextualConstraint =
            "L'utilisateur manque de protéines aujourd'hui. Privilégie une source de protéine dense (poulet, poisson, tofu, œufs).";
      }

      final suggestedHabit = await SL.habitService.suggestMealBasedOnHabit(
        DateTime.now().hour,
      );
      if (suggestedHabit != null && suggestedHabit.isNotEmpty) {
        contextualConstraint =
            "$contextualConstraint Habitude alimentaire détectée à cette heure : l'utilisateur apprécie souvent '$suggestedHabit'."
                .trim();
      }

      final String dietaryInfo =
          widget.userProfile.dietaryPreferences.isNotEmpty
              ? widget.userProfile.dietaryPreferences.join(', ')
              : 'Aucune restriction';
      final String healthInfo =
          widget.userProfile.healthConditions.isNotEmpty
              ? widget.userProfile.healthConditions.join(', ')
              : 'Aucune';
      final String userPrefs = _promptController.text.trim();
      final String mealTypesStr =
          _selectedMealTypes.isNotEmpty
              ? _selectedMealTypes.join(', ')
              : 'Petit-déjeuner, Déjeuner, Collation, Dîner';

      final String prompt = '''
      Génère un plan de repas pour ${isWeekly ? "7 JOURS (du Lundi au Dimanche)" : "1 JOUR"}.
      PROFIL: Objectif ${widget.currentGoals.weightGoalType}, Cible ${widget.currentGoals.targetCalories} kcal/j.
      RÉGIMES / ALLERGIES / PRÉFÉRENCES : $dietaryInfo.
      CONDITIONS DE SANTÉ : $healthInfo.
      DIFFICULTÉ SOUHAITÉE : $_recipeDifficulty.
      REPAS À INCLURE : $mealTypesStr.
      ${userPrefs.isNotEmpty ? "CONSIGNE UTILISATEUR PRIORITAIRE : $userPrefs." : ""}
      CONTRAINTE CONTEXTUELLE DE LA JOURNÉE : $contextualConstraint
      INSTRUCTIONS VITALES:
      - Remplis le champ "recipe_instructions" avec des instructions détaillées, claires et étape par étape pour que l'utilisateur puisse cuisiner la recette.
      - Tu DOIS calculer toi-même et fournir obligatoirement estimatedCalories, estimatedProteins, estimatedCarbs et estimatedFats sous forme de nombres entiers/décimaux pour chaque plat.
      - Respecte impérativement les régimes, allergies et consignes utilisateur ci-dessus.
      - Le JSON doit valider avec certitude absolue la structure suivante. Mets toujours la clé "meals".
      
      Format JSON strict :
      {
        "meals": [
          {
            "day_offset": 0, 
            "mealType": "dinner",
            "mealName": "Titre plat",
            "description": "Courte",
            "prepTime": 15,
            "utensils": ["Poêle", "Casserole"],
            "ingredients": [
              {"name": "poulet", "measure": "100g"},
              {"name": "riz", "measure": "50g"}
            ],
            "estimatedCalories": 450,
            "estimatedProteins": 35.0,
            "estimatedCarbs": 40.0,
            "estimatedFats": 12.0,
            "recipe_instructions": "1. Coupez... 2. Faites chauffer..."
          }
        ]
      }
      ''';

      final result = await SL.aiService.fetchJSONResponse(
        prompt: prompt,
        temperature: 0.6,
      );

      if (result != null) {
        final List<dynamic> mealsRaw = result['meals'] ?? [];

        DateTime baseDate = _selectedDay!;
        if (isWeekly) {
          baseDate = baseDate.subtract(Duration(days: baseDate.weekday - 1));
        }

        for (var m in mealsRaw) {
          int dayOffset = safeParseInt(m['day_offset']);
          DateTime mealDate =
              isWeekly ? baseDate.add(Duration(days: dayOffset)) : baseDate;

          List<dynamic> rawIngs = m['ingredients'] ?? [];
          List<String> combinedIngredients = [];

          final rawCal = m['estimatedCalories'] ?? m['calories'] ?? m['kcal'];
          final rawPro =
              m['estimatedProteins'] ?? m['proteins'] ?? m['proteines'];
          final rawCarb = m['estimatedCarbs'] ?? m['carbs'] ?? m['glucides'];
          final rawFat = m['estimatedFats'] ?? m['fats'] ?? m['lipides'];

          final parsedCalories =
              rawCal != null ? safeParseDouble(rawCal) : null;
          final parsedProteins =
              rawPro != null ? safeParseDouble(rawPro) : null;
          final parsedCarbs = rawCarb != null ? safeParseDouble(rawCarb) : null;
          final parsedFats = rawFat != null ? safeParseDouble(rawFat) : null;

          double totalCal =
              (parsedCalories != null && parsedCalories > 0)
                  ? parsedCalories
                  : 0;
          double totalPro =
              (parsedProteins != null && parsedProteins > 0)
                  ? parsedProteins
                  : 0;
          double totalCarb =
              (parsedCarbs != null && parsedCarbs > 0) ? parsedCarbs : 0;
          double totalFat =
              (parsedFats != null && parsedFats > 0) ? parsedFats : 0;

          final List<Map<String, String>> ingredientsToFetch = [];

          for (var ing in rawIngs) {
            String name = '';
            String measure = '';

            // ✅ Gestion robuste des types (Map ou String)
            if (ing is Map) {
              name = ing['name']?.toString() ?? '';
              measure = ing['measure']?.toString() ?? '';
            } else if (ing is String) {
              name = ing;
              measure = '1 portion';
            }

            combinedIngredients.add("${measure.trim()} ${name.trim()}".trim());
            if (totalCal <= 0) {
              ingredientsToFetch.add({'name': name, 'measure': measure});
            }
          }

          // Si l'IA n'a pas fourni les macros globales, calcul USDA en parallèle pour éviter les blocages
          if (totalCal <= 0 && ingredientsToFetch.isNotEmpty) {
            final results = await Future.wait(
              ingredientsToFetch.map(
                (e) => SL.usdaNlp.getMacrosFromUSDA(e['name']!, e['measure']!),
              ),
            );
            for (var macros in results) {
              if (macros != null) {
                totalCal += macros['calories'] ?? 0.0;
                totalPro += macros['proteins'] ?? 0.0;
                totalCarb += macros['carbs'] ?? 0.0;
                totalFat += macros['fats'] ?? 0.0;
              }
            }
          }

          // Fallback intelligent si l'IA et USDA ont renvoyé 0 (évite 0 kcal / 0g P / 0g G / 0g L)
          final parsedMealType = _parseMealType(m['mealType']);
          if (totalCal <= 0) {
            final ratio =
                parsedMealType == MealType.snack
                    ? 0.12
                    : (parsedMealType == MealType.breakfast ? 0.22 : 0.33);
            totalCal =
                (widget.currentGoals.targetCalories * ratio)
                    .clamp(180, 950)
                    .toDouble();
          }
          if (totalPro <= 0 && totalCarb <= 0 && totalFat <= 0) {
            totalPro = (totalCal * 0.25) / 4.0;
            totalCarb = (totalCal * 0.45) / 4.0;
            totalFat = (totalCal * 0.30) / 9.0;
          }

          final String safeMealName =
              (m['mealName']?.toString().trim().isNotEmpty ?? false)
                  ? m['mealName'].toString().trim()
                  : 'Repas';
          final String safeDescription = m['description']?.toString() ?? '';
          final rawInstructions = m['recipe_instructions'];
          final String? safeInstructions =
              rawInstructions is List
                  ? rawInstructions.map((e) => e.toString()).join('\n')
                  : rawInstructions?.toString();

          String? scrapedImageUrl = await _fetchImageUrl(safeMealName);

          widget.addMealPlanEntry(
            MealPlanEntry(
              date: mealDate,
              mealType: parsedMealType,
              mealName: safeMealName,
              description: safeDescription,
              recipeInstructions: safeInstructions,
              prepTime:
                  m['prepTime'] != null ? safeParseInt(m['prepTime']) : null,
              utensils:
                  (m['utensils'] as List?)?.map((e) => e.toString()).toList(),
              ingredients: combinedIngredients,
              imageUrl: scrapedImageUrl,
              estimatedCalories: totalCal.round(),
              estimatedProteins: double.parse(totalPro.toStringAsFixed(1)),
              estimatedCarbs: double.parse(totalCarb.toStringAsFixed(1)),
              estimatedFats: double.parse(totalFat.toStringAsFixed(1)),
            ),
          );
        }
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              SL.aiService.lastErrorMessage?.isNotEmpty == true
                  ? SL.aiService.lastErrorMessage!
                  : l10n.aiErrorNetworkOrMaintenance,
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AIService.formatErrorMessage(
                e,
                fallback: l10n.menuGenerationError(e.toString()),
              ),
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  // --- MODE VIDE-FRIGO (IA) ---
  void _showFridgeRecipeModal() {
    final l10n = AppLocalizations.of(context)!;
    final List<String> commonLeftovers = [
      '2 œufs',
      'Riz cuit',
      'Boîte de thon',
      'Tomate',
      'Blanc de poulet',
      'Pâtes',
      'Fromage râpé',
      'Épinards',
      'Avocat',
      'Pommes de terre',
      'Yaourt nature',
      'Flocons d\'avoine',
    ];
    final Set<String> selectedLeftovers = {};
    final TextEditingController customController = TextEditingController();
    MealType selectedMealType = MealType.dinner;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                20,
                20,
                MediaQuery.of(context).viewInsets.bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.kitchen_rounded,
                          color: Colors.deepOrange.shade600,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Mode Vide-Frigo (IA)',
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      l10n.menuFridgeAiDesc(widget.currentGoals.targetCalories),
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children:
                          commonLeftovers.map((item) {
                            final isSelected = selectedLeftovers.contains(item);
                            return FilterChip(
                              label: Text(item),
                              selected: isSelected,
                              selectedColor: Colors.deepOrange.shade100,
                              onSelected: (val) {
                                setModalState(() {
                                  if (val) {
                                    selectedLeftovers.add(item);
                                  } else {
                                    selectedLeftovers.remove(item);
                                  }
                                });
                              },
                            );
                          }).toList(),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: customController,
                      decoration: InputDecoration(
                        labelText: l10n.menuFridgeOtherLeftovers,
                        hintText: l10n.menuFridgeOtherLeftoversHint,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<MealType>(
                      initialValue: selectedMealType,
                      decoration: InputDecoration(
                        labelText: l10n.menuFridgePlanFor,
                        border: const OutlineInputBorder(),
                      ),
                      items:
                          [
                                MealType.breakfast,
                                MealType.lunch,
                                MealType.snack,
                                MealType.dinner,
                              ]
                              .map(
                                (t) => DropdownMenuItem(
                                  value: t,
                                  child: Text(t.localizedName(l10n)),
                                ),
                              )
                              .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setModalState(() => selectedMealType = val);
                        }
                      },
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: () {
                        final customItems = customController.text
                            .split(',')
                            .map((e) => e.trim())
                            .where((e) => e.isNotEmpty);
                        final allIngredients = <String>[
                          ...selectedLeftovers,
                          ...customItems,
                        ];
                        if (allIngredients.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(l10n.menuFridgeSelectIngredient),
                              backgroundColor: Colors.orange,
                            ),
                          );
                          return;
                        }
                        Navigator.pop(ctx);
                        _generateFridgeRecipeWithIA(
                          allIngredients,
                          selectedMealType,
                        );
                      },
                      icon: const Icon(Icons.auto_awesome),
                      label: Text(l10n.menuFridgeAiBtn),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.deepOrange.shade600,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _generateFridgeRecipeWithIA(
    List<String> fridgeIngredients,
    MealType mealType,
  ) async {
    if (_isProcessing) return;
    final l10n = AppLocalizations.of(context)!;

    if (!widget.isPremiumUser) {
      final dailyCalls = await widget.usageTrackerService.getAiApiCallCount();
      if (dailyCalls >= widget.usageTrackerService.aiLimit) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(l10n.menuAiLimitFree),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }
    }

    setState(() {
      _isProcessing = true;
      _processingTitle =
          "${AppLocalizations.of(context)?.menuFridgeAiLoading ?? "AI is crafting your Fridge-Clear recipe..."} (${fridgeIngredients.take(3).join(', ')})";
    });

    try {
      final int targetMealCalories = (widget.currentGoals.targetCalories * 0.32)
          .round()
          .clamp(250, 950);
      final String dietaryInfo =
          widget.userProfile.dietaryPreferences.isNotEmpty
              ? widget.userProfile.dietaryPreferences.join(', ')
              : 'Aucune restriction';

      final String prompt = '''
      Tu es un chef cuisinier nutritionniste expert anti-gaspi.
      L'utilisateur a ces restes dans son frigo : ${fridgeIngredients.join(', ')}.
      Type de repas : ${mealType.toCapitalizedString()}.
      Objectif calorique cible pour ce repas : environ $targetMealCalories kcal (objectif journalier: ${widget.currentGoals.targetCalories} kcal/j).
      Régimes/Préférences : $dietaryInfo.

      Crée UNE recette savoureuse, rapide et équilibrée en utilisant principalement ces ingrédients (tu peux ajouter des basiques de placard : sel, poivre, épices, un filet d'huile d'olive).
      Réponds UNIQUEMENT en JSON strict avec cette structure :
      {
        "mealName": "Nom appétissant du plat",
        "description": "Courte description nutritionnelle",
        "prepTime": 15,
        "utensils": ["Poêle", "Bol"],
        "ingredients": [
          {"name": "œufs", "measure": "2"},
          {"name": "riz cuit", "measure": "150g"}
        ],
        "recipe_instructions": "1. Étape 1...\\n2. Étape 2...",
        "estimatedCalories": $targetMealCalories,
        "estimatedProteins": 28.0,
        "estimatedCarbs": 45.0,
        "estimatedFats": 14.0
      }
      ''';

      final result = await SL.aiService.fetchJSONResponse(
        prompt: prompt,
        temperature: 0.6,
      );

      if (result != null && result['mealName'] != null) {
        final List<dynamic> rawIngs = result['ingredients'] ?? [];
        final List<String> combinedIngredients =
            rawIngs.map((ing) {
              if (ing is Map) {
                return "${ing['measure'] ?? ''} ${ing['name'] ?? ''}".trim();
              }
              return ing.toString();
            }).toList();

        int estCal = safeParseInt(
          result['estimatedCalories'] ?? result['calories'] ?? result['kcal'],
        );
        double estPro = safeParseDouble(
          result['estimatedProteins'] ??
              result['proteins'] ??
              result['proteines'],
        );
        double estCarb = safeParseDouble(
          result['estimatedCarbs'] ?? result['carbs'] ?? result['glucides'],
        );
        double estFat = safeParseDouble(
          result['estimatedFats'] ?? result['fats'] ?? result['lipides'],
        );
        if (estCal <= 0) estCal = targetMealCalories;
        if (estPro <= 0 && estCarb <= 0 && estFat <= 0) {
          estPro = double.parse(((estCal * 0.25) / 4.0).toStringAsFixed(1));
          estCarb = double.parse(((estCal * 0.45) / 4.0).toStringAsFixed(1));
          estFat = double.parse(((estCal * 0.30) / 9.0).toStringAsFixed(1));
        }

        final targetDate = _selectedDay ?? DateTime.now();
        final entry = MealPlanEntry(
          date: DateTime(targetDate.year, targetDate.month, targetDate.day),
          mealType: mealType,
          mealName: result['mealName'].toString(),
          description:
              result['description']?.toString() ??
              l10n.menuFridgeBalancedDefault,
          recipeInstructions: result['recipe_instructions']?.toString(),
          prepTime: safeParseInt(result['prepTime']),
          utensils:
              (result['utensils'] as List?)?.map((e) => e.toString()).toList(),
          ingredients: combinedIngredients,
          estimatedCalories: estCal,
          estimatedProteins: estPro,
          estimatedCarbs: estCarb,
          estimatedFats: estFat,
          source: 'Vide-Frigo IA',
        );

        widget.addMealPlanEntry(entry);

        if (mounted) {
          final dateLabel = DateFormat(
            'd MMM',
            Localizations.maybeLocaleOf(context)?.toString(),
          ).format(entry.date);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                l10n.menuRecipeAddedToPlan(entry.mealName, dateLabel),
              ),
              backgroundColor: Colors.green,
            ),
          );
          // Ouvrir directement la recette générée pour que l'utilisateur la voie tout de suite
          _showRecipeDialog(entry);
        }
      } else {
        throw Exception(
          SL.aiService.lastErrorMessage?.isNotEmpty == true
              ? SL.aiService.lastErrorMessage!
              : l10n.menuAiInvalidResponse,
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AIService.formatErrorMessage(
                e,
                fallback: l10n.commonErrorWithDetails(e.toString()),
              ),
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  List<FoodEntry> _getTrackedEntriesForMeal(MealPlanEntry meal) {
    return widget.allFoodEntries
        .where(
          (f) =>
              isSameDay(f.timestamp, meal.date) &&
              f.name.trim().toLowerCase() == meal.mealName.trim().toLowerCase(),
        )
        .toList();
  }

  void _showRecipeDialog(MealPlanEntry meal) {
    // Retirer le focus de tout champ texte pour éviter que le clavier ne s'ouvre à la fermeture du popup
    FocusManager.instance.primaryFocus?.unfocus();
    final loc = AppLocalizations.of(context);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder:
          (ctx) => DraggableScrollableSheet(
            initialChildSize: 0.8,
            minChildSize: 0.5,
            maxChildSize: 0.95,
            expand: false,
            builder:
                (_, controller) => ListView(
                  controller: controller,
                  padding: const EdgeInsets.all(20),
                  children: [
                    if (meal.imageUrl != null)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: Image.network(
                          meal.imageUrl!,
                          height: 250,
                          fit: BoxFit.cover,
                          errorBuilder: (c, e, s) => const SizedBox(),
                        ),
                      ),
                    const SizedBox(height: 16),
                    Text(
                      meal.mealName,
                      style: Theme.of(context).textTheme.headlineMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildMacroBadge(
                          "${meal.estimatedCalories} kcal",
                          Colors.orange,
                        ),
                        _buildMacroBadge(
                          "${meal.estimatedProteins.toStringAsFixed(0)}g Pro",
                          Colors.blue,
                        ),
                        _buildMacroBadge(
                          "${meal.estimatedCarbs.toStringAsFixed(0)}g Glu",
                          Colors.green,
                        ),
                        _buildMacroBadge(
                          "${meal.estimatedFats.toStringAsFixed(0)}g Lip",
                          Colors.purple,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Icon(Icons.timer, color: Colors.grey.shade700),
                        const SizedBox(width: 8),
                        Text(
                          "${loc?.prepTime ?? 'Temps de préparation'} : ${meal.prepTime ?? '?'} minutes",
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    const Divider(height: 32, thickness: 1),

                    // --- USTENSILES ---
                    if (meal.utensils != null && meal.utensils!.isNotEmpty) ...[
                      Text(
                        loc?.menuRequiredUtensils ?? "Ustensiles Nécessaires",
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).primaryColor,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8.0,
                        runSpacing: 4.0,
                        children:
                            meal.utensils!
                                .map(
                                  (u) => Chip(
                                    label: Text(u),
                                    avatar: const Icon(Icons.kitchen, size: 18),
                                    backgroundColor:
                                        Theme.of(
                                          context,
                                        ).colorScheme.surfaceContainerHighest,
                                  ),
                                )
                                .toList(),
                      ),
                      const Divider(height: 32, thickness: 1),
                    ],

                    // --- INGRÉDIENTS ---
                    if (meal.ingredients != null &&
                        meal.ingredients!.isNotEmpty) ...[
                      Text(
                        loc?.menuIngredients ?? "Ingrédients",
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).primaryColor,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ...meal.ingredients!.map(
                        (ing) => ListTile(
                          leading: const Icon(
                            Icons.circle,
                            size: 8,
                            color: Colors.teal,
                          ),
                          title: Text(ing),
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                      const Divider(height: 32, thickness: 1),
                    ],

                    // --- PRÉPARATION ---
                    Text(
                      loc?.menuPreparation ?? "Préparation",
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      meal.recipeInstructions ??
                          (loc?.menuNoInstructions ??
                              "Aucune instruction disponible."),
                      style: const TextStyle(fontSize: 16, height: 1.5),
                    ),
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              widget.addFoodEntryToTracker(meal.toFoodEntry());
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    loc?.menuAddedToCalories(meal.mealName, '${meal.estimatedCalories}') ??
                                        '"${meal.mealName}" (${meal.estimatedCalories} kcal)',
                                  ),
                                  backgroundColor: Colors.green,
                                ),
                              );
                            },
                            icon: const Icon(Icons.local_fire_department),
                            label: Text(loc?.menuAddToCaloriesBtn ?? 'Add to Calories'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        ElevatedButton.icon(
                          onPressed: () => Navigator.pop(ctx),
                          icon: const Icon(Icons.check),
                          label: Text(loc?.commonClose ?? "Fermer"),
                        ),
                      ],
                    ),
                  ],
                ),
          ),
    ).whenComplete(() {
      FocusManager.instance.primaryFocus?.unfocus();
    });
  }

  Widget _buildMacroBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.bold,
          fontSize: 13,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final mealsForSelectedDay =
        _selectedDay != null
            ? widget.mealPlans
                .where((plan) => isSameDay(plan.date, _selectedDay))
                .toList()
            : [];

    final Map<MealType, List<MealPlanEntry>> groupedMeals = {
      MealType.breakfast: [],
      MealType.lunch: [],
      MealType.snack: [],
      MealType.dinner: [],
    };
    for (var m in mealsForSelectedDay) {
      if (groupedMeals.containsKey(m.mealType)) {
        groupedMeals[m.mealType]!.add(m);
      }
    }

    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.all(16.0),
        children: [
          // Bouton Liste de courses automatique au dessus
          Padding(
            padding: const EdgeInsets.only(bottom: 16.0),
            child: ElevatedButton.icon(
              onPressed: _showShoppingListDialog,
              icon: const Icon(Icons.shopping_basket),
              label: Text(l10n.menuViewLastShoppingList),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.teal.shade100,
                foregroundColor: Colors.teal.shade900,
              ),
            ),
          ),

          Text(
            l10n.menuDailySuggestion,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 190,
            child:
                _isLoadingApi
                    ? const Center(child: CircularProgressIndicator())
                    : _dailySuggestions.isEmpty
                    ? Center(
                      child: Text(
                        AppLocalizations.of(context)!.menuNoSuggestionsToday,
                        style: const TextStyle(color: Colors.grey),
                      ),
                    )
                    : ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: _dailySuggestions.length,
                      itemBuilder: (context, index) {
                        final meal = _dailySuggestions[index];
                        return Container(
                          width: 160,
                          margin: const EdgeInsets.only(right: 12),
                          child: Card(
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder:
                                        (ctx) => RecipeDetailPage(
                                          mealData: meal,
                                          onAdd:
                                              () => _addApiMealToCalendar(meal),
                                        ),
                                  ),
                                );
                              },
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Image.network(
                                      (meal['strMealThumb'] ?? '').toString(),
                                      width: double.infinity,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) => Container(
                                        color: Colors.grey.shade200,
                                        alignment: Alignment.center,
                                        child: const Icon(Icons.restaurant, color: Colors.grey),
                                      ),
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.all(8.0),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          (meal['strMeal'] ?? '').toString(),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        Text(
                                          meal['_categoryLabel']?.toString() ??
                                              meal['strCategory']?.toString() ??
                                              "Suggestion",
                                          style: const TextStyle(
                                            color: Colors.grey,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
          ),
          const Divider(height: 32),

          Card(
            elevation: 2,
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.menuGenerateAi,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: _recipeDifficulty,
                    decoration: InputDecoration(
                      labelText: l10n.menuRecipeDifficulty,
                    ),
                    items:
                        ["Simple", "Normal", "Difficile"]
                            .map(
                              (e) => DropdownMenuItem(value: e, child: Text(e)),
                            )
                            .toList(),
                    onChanged: (v) => setState(() => _recipeDifficulty = v!),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _promptController,
                    decoration: InputDecoration(
                      labelText: l10n.menuPreferencesHint,
                    ),
                  ),
                  // Suppression de la Checkbox "Créer une liste de courses"
                  const SizedBox(height: 12),
                  Text(
                    l10n.menuMealsToInclude,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  Wrap(
                    spacing: 8,
                    children:
                        [
                          MealType.breakfast,
                          MealType.lunch,
                          MealType.snack,
                          MealType.dinner,
                        ].map((mealType) {
                          final key = mealType.toCapitalizedString();
                          return FilterChip(
                            label: Text(mealType.localizedName(l10n)),
                            selected: _selectedMealTypes.contains(key),
                            onSelected: (selected) {
                              setState(() {
                                if (selected) {
                                  _selectedMealTypes.add(key);
                                } else {
                                  _selectedMealTypes.remove(key);
                                }
                              });
                            },
                          );
                        }).toList(),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed:
                              _isProcessing
                                  ? null
                                  : () => _generateMenuWithIA(isWeekly: false),
                          icon:
                              _isProcessing
                                  ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                  : const Icon(Icons.restaurant),
                          label: Text(
                            widget.isPremiumUser
                                ? l10n.menuDayTitle
                                : "Menu TheMealDB",
                          ),
                        ),
                      ),
                      if (widget.isPremiumUser) ...[
                        const SizedBox(width: 8),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed:
                                _isProcessing
                                    ? null
                                    : () => _generateMenuWithIA(isWeekly: true),
                            icon:
                                _isProcessing
                                    ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                    : const Icon(Icons.date_range),
                            label: Text(l10n.menuWeekTitle),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.teal.shade600,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _isProcessing ? null : _showFridgeRecipeModal,
                      icon: Icon(
                        Icons.kitchen_rounded,
                        color: Colors.deepOrange.shade600,
                      ),
                      label: Text(
                        AppLocalizations.of(context)!.menuFridgeBannerTitle,
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.deepOrange.shade700,
                        side: BorderSide(color: Colors.deepOrange.shade300),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_isProcessing) ...[
            const SizedBox(height: 12),
            SkeletonLoadingCard(title: _processingTitle, lineCount: 4),
          ],
          const SizedBox(height: 24),
          _buildCalendar(),
          const SizedBox(height: 24),

          Text(
            'Plan : ${DateFormat('d MMMM yyyy', Localizations.localeOf(context).toString()).format(_selectedDay!)}',
            style: Theme.of(
              context,
            ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),

          if (mealsForSelectedDay.isEmpty)
            Center(
              child: Text(
                l10n.menuNoMealPlanned,
                style: const TextStyle(color: Colors.grey),
              ),
            )
          else ...[
            _buildMealSection(
              MealType.breakfast.localizedName(l10n),
              groupedMeals[MealType.breakfast]!,
            ),
            _buildMealSection(
              MealType.lunch.localizedName(l10n),
              groupedMeals[MealType.lunch]!,
            ),
            _buildMealSection(
              MealType.snack.localizedName(l10n),
              groupedMeals[MealType.snack]!,
            ),
            _buildMealSection(
              MealType.dinner.localizedName(l10n),
              groupedMeals[MealType.dinner]!,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMealSection(String title, List<MealPlanEntry> meals) {
    if (meals.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8.0),
          child: Text(
            title,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Theme.of(context).primaryColor,
            ),
          ),
        ),
        ...meals.map((meal) => _buildMealPlanEntryCard(meal)),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildCalendar() {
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
          onDaySelected: (selectedDay, focusedDay) {
            final localSelected = DateTime(
              selectedDay.year,
              selectedDay.month,
              selectedDay.day,
            );
            final localFocused = DateTime(
              focusedDay.year,
              focusedDay.month,
              focusedDay.day,
            );
            setState(() {
              _selectedDay = localSelected;
              _focusedDay = localFocused;
            });
          },
          headerStyle: const HeaderStyle(
            formatButtonVisible: false,
            titleCentered: true,
          ),
        ),
      ),
    );
  }

  Widget _buildMealPlanEntryCard(MealPlanEntry meal) {
    final l10n = AppLocalizations.of(context)!;
    return Card(
      elevation: 2,
      child: ExpansionTile(
        leading:
            meal.imageUrl != null
                ? ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.network(
                    meal.imageUrl!,
                    width: 50,
                    height: 50,
                    fit: BoxFit.cover,
                    errorBuilder: (c, e, s) => const Icon(Icons.fastfood),
                  ),
                )
                : const Icon(Icons.restaurant),
        title: Row(
          children: [
            Expanded(
              child: Text(
                meal.mealName,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color:
                    meal.source == 'IA'
                        ? Colors.purple.withValues(alpha: 0.2)
                        : Colors.green.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                meal.source,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: meal.source == 'IA' ? Colors.purple : Colors.green,
                ),
              ),
            ),
          ],
        ),
        subtitle: Text('${meal.estimatedCalories} kcal'),
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  meal.description,
                  style: const TextStyle(color: Colors.grey),
                ),
                const SizedBox(height: 10),
                Text(
                  'Macros: ${meal.estimatedProteins.toStringAsFixed(0)}P / ${meal.estimatedCarbs.toStringAsFixed(0)}G / ${meal.estimatedFats.toStringAsFixed(0)}L',
                  style: const TextStyle(
                    color: Colors.blueGrey,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 16),
                Builder(
                  builder: (context) {
                    final trackedList = _getTrackedEntriesForMeal(meal);
                    final trackedCount = trackedList.length;
                    return Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (meal.recipeInstructions != null &&
                            meal.recipeInstructions!.isNotEmpty)
                          ElevatedButton.icon(
                            icon: const Icon(Icons.menu_book, size: 18),
                            label: Text(l10n.menuViewRecipeBtn),
                            onPressed: () => _showRecipeDialog(meal),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.orange.shade100,
                              foregroundColor: Colors.orange.shade900,
                            ),
                          ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (trackedCount == 0)
                              OutlinedButton.icon(
                                icon: const Icon(
                                  Icons.add_circle_outline,
                                  size: 18,
                                  color: Colors.green,
                                ),
                                label: Text(
                                  l10n.menuAddToCaloriesBtn,
                                  style: const TextStyle(fontSize: 12.5),
                                ),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.green.shade700,
                                  side: BorderSide(
                                    color: Colors.green.shade400,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8,
                                  ),
                                ),
                                onPressed: () {
                                  widget.addFoodEntryToTracker(
                                    meal.toFoodEntry(),
                                  );
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        l10n.menuAddedToCalories(meal.mealName, '${meal.estimatedCalories}'),
                                      ),
                                      backgroundColor: Colors.green,
                                    ),
                                  );
                                },
                              )
                            else ...[
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.green.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: Colors.green.withValues(alpha: 0.4),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.check_circle,
                                      size: 16,
                                      color: Colors.green,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      '${l10n.calories} (×$trackedCount)',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.green.shade800,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    InkWell(
                                      onTap: () {
                                        widget.addFoodEntryToTracker(
                                          meal.toFoodEntry(),
                                        );
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              l10n.menuAddedOneMoreToCalories(meal.mealName, '${trackedCount + 1}'),
                                            ),
                                            backgroundColor: Colors.green,
                                          ),
                                        );
                                      },
                                      child: const Padding(
                                        padding: EdgeInsets.all(2),
                                        child: Icon(
                                          Icons.add_circle,
                                          size: 18,
                                          color: Colors.green,
                                        ),
                                      ),
                                    ),
                                    if (widget.deleteFoodEntryFromTracker !=
                                        null)
                                      InkWell(
                                        onTap: () {
                                          widget.deleteFoodEntryFromTracker!(
                                            trackedList.last.id,
                                          );
                                        },
                                        child: const Padding(
                                          padding: EdgeInsets.all(2),
                                          child: Icon(
                                            Icons.remove_circle_outline,
                                            size: 18,
                                            color: Colors.redAccent,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                            IconButton(
                              icon: const Icon(
                                Icons.delete_outline,
                                color: Colors.redAccent,
                              ),
                              tooltip: l10n.menuRemoveFromPlanTooltip,
                              onPressed:
                                  () => widget.deleteMealPlanEntry(meal.id),
                            ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class RecipeDetailPage extends StatelessWidget {
  final Map<String, dynamic> mealData;
  final VoidCallback onAdd;

  const RecipeDetailPage({
    super.key,
    required this.mealData,
    required this.onAdd,
  });

  List<String> _getIngredients() {
    List<String> ingredients = [];
    for (int i = 1; i <= 20; i++) {
      final ingredient = mealData['strIngredient$i'];
      final measure = mealData['strMeasure$i'];

      if (ingredient != null && ingredient.toString().trim().isNotEmpty) {
        String entry = ingredient;
        if (measure != null && measure.toString().trim().isNotEmpty) {
          entry = '$entry ($measure)';
        }
        ingredients.add(entry);
      }
    }
    return ingredients;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final ingredients = _getIngredients();

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 300.0,
            pinned: true,
            flexibleSpace: FlexibleSpaceBar(
              title: Text(
                mealData['strMeal'] ?? l10n.menuRecipe,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  shadows: [Shadow(color: Colors.black, blurRadius: 10)],
                ),
                overflow: TextOverflow.ellipsis,
              ),
              background:
                  mealData['strMealThumb'] != null
                      ? Image.network(
                        mealData['strMealThumb'],
                        fit: BoxFit.cover,
                        errorBuilder:
                            (c, e, s) => Container(color: Colors.grey),
                      )
                      : Container(color: Colors.teal),
            ),
          ),
          SliverList(
            delegate: SliverChildListDelegate([
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (mealData['strCategory'] != null)
                          Chip(
                            avatar: const Icon(Icons.category, size: 18),
                            label: Text(mealData['strCategory']),
                            backgroundColor: Colors.orange.withValues(
                              alpha: 0.18,
                            ),
                          ),
                        const SizedBox(width: 10),
                        if (mealData['strArea'] != null)
                          Chip(
                            avatar: const Icon(Icons.public, size: 18),
                            label: Text(mealData['strArea']),
                            backgroundColor: Colors.blue.withValues(
                              alpha: 0.18,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Text(
                      l10n.menuIngredients,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      decoration: BoxDecoration(
                        color: Theme.of(context)
                            .colorScheme
                            .surfaceContainerHighest
                            .withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Theme.of(
                            context,
                          ).colorScheme.outline.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Column(
                        children:
                            ingredients.map((ing) {
                              return ListTile(
                                leading: const Icon(
                                  Icons.circle,
                                  size: 8,
                                  color: Colors.teal,
                                ),
                                title: Text(
                                  ing,
                                  style: TextStyle(
                                    color:
                                        Theme.of(context).colorScheme.onSurface,
                                  ),
                                ),
                                dense: true,
                              );
                            }).toList(),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      l10n.instructions,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      mealData['strInstructions'] ?? l10n.menuNoInstructions,
                      style: const TextStyle(fontSize: 16, height: 1.6),
                      textAlign: TextAlign.justify,
                    ),
                    const SizedBox(height: 80),
                  ],
                ),
              ),
            ]),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          onAdd();
        },
        label: Text(AppLocalizations.of(context)!.menuPlanThisMealBtn),
        icon: const Icon(Icons.calendar_month),
        backgroundColor: Colors.teal,
        foregroundColor: Colors.white,
      ),
    );
  }
}
