import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';

enum BadgeCategory { all, nutrition, fasting, activity, ecoScan, streak, social }

class BadgeItem {
  final String id;
  final String title;
  final String description;
  final IconData icon;
  final Color color;
  final BadgeCategory category;
  final int maxProgress;
  int currentProgress;
  bool isUnlocked;
  DateTime? unlockedAt;

  BadgeItem({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    required this.color,
    required this.category,
    this.maxProgress = 1,
    this.currentProgress = 0,
    this.isUnlocked = false,
    this.unlockedAt,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'currentProgress': currentProgress,
    'isUnlocked': isUnlocked,
    'unlockedAt': unlockedAt?.toIso8601String(),
  };

  factory BadgeItem.fromMap(BadgeItem template, Map<String, dynamic> map) {
    DateTime? parsedUnlockedAt;
    final rawUnlockedAt = map['unlockedAt'];
    if (rawUnlockedAt is Timestamp) {
      parsedUnlockedAt = rawUnlockedAt.toDate();
    } else if (rawUnlockedAt is String) {
      parsedUnlockedAt = DateTime.tryParse(rawUnlockedAt);
    } else if (rawUnlockedAt is DateTime) {
      parsedUnlockedAt = rawUnlockedAt;
    }

    return BadgeItem(
      id: template.id,
      title: template.title,
      description: template.description,
      icon: template.icon,
      color: template.color,
      category: template.category,
      maxProgress: template.maxProgress,
      currentProgress: (map['currentProgress'] as num?)?.toInt() ?? 0,
      isUnlocked: map['isUnlocked'] == true,
      unlockedAt: parsedUnlockedAt,
    );
  }

  String localizedTitle(AppLocalizations l10n) {
    switch (id) {
      case 'first_meal':
        return l10n.badgeFirstMealTitle;
      case 'macro_master':
        return l10n.badgeMacroMasterTitle;
      case 'water_master':
        return l10n.badgeWaterMasterTitle;
      case 'custom_recipe':
        return l10n.badgeCustomRecipeTitle;
      case 'first_fast':
        return l10n.badgeFirstFastTitle;
      case 'warrior_fast':
        return l10n.badgeWarriorFastTitle;
      case 'fasting_streak_5':
        return l10n.badgeFastingStreak5Title;
      case 'first_workout':
        return l10n.badgeFirstWorkoutTitle;
      case 'step_titan':
        return l10n.badgeStepTitanTitle;
      case 'calorie_burner_500':
        return l10n.badgeCalorieBurner500Title;
      case 'first_scan':
        return l10n.badgeFirstScanTitle;
      case 'eco_hero_5':
        return l10n.badgeEcoHero5Title;
      case 'streak_3':
        return l10n.badgeStreak3Title;
      case 'streak_7':
        return l10n.badgeStreak7Title;
      case 'streak_30':
        return l10n.badgeStreak30Title;
      case 'goal_achieved':
        return l10n.badgeGoalAchievedTitle;
      case 'progress_photo':
        return l10n.badgeProgressPhotoTitle;
      case 'social_first_friend':
        return l10n.badgeSocialFirstFriendTitle;
      case 'social_challenge_join':
        return l10n.badgeSocialChallengeJoinTitle;
      case 'social_podium':
        return l10n.badgeSocialPodiumTitle;
      case 'social_duel_win':
        return l10n.badgeSocialDuelWinTitle;
      case 'meal_planner_5':
        return l10n.badgeMealPlanner5Title;
      case 'fridge_chef':
        return l10n.badgeFridgeChefTitle;
      case 'fasting_master_10':
        return l10n.badgeFastingMaster10Title;
      case 'workout_streak_5':
        return l10n.badgeWorkoutStreak5Title;
      case 'scan_master_20':
        return l10n.badgeScanMaster20Title;
      case 'weight_tracker_5':
        return l10n.badgeWeightTracker5Title;
      default:
        return title;
    }
  }

  String localizedDescription(AppLocalizations l10n) {
    switch (id) {
      case 'first_meal':
        return l10n.badgeFirstMealDesc;
      case 'macro_master':
        return l10n.badgeMacroMasterDesc;
      case 'water_master':
        return l10n.badgeWaterMasterDesc;
      case 'custom_recipe':
        return l10n.badgeCustomRecipeDesc;
      case 'first_fast':
        return l10n.badgeFirstFastDesc;
      case 'warrior_fast':
        return l10n.badgeWarriorFastDesc;
      case 'fasting_streak_5':
        return l10n.badgeFastingStreak5Desc;
      case 'first_workout':
        return l10n.badgeFirstWorkoutDesc;
      case 'step_titan':
        return l10n.badgeStepTitanDesc;
      case 'calorie_burner_500':
        return l10n.badgeCalorieBurner500Desc;
      case 'first_scan':
        return l10n.badgeFirstScanDesc;
      case 'eco_hero_5':
        return l10n.badgeEcoHero5Desc;
      case 'streak_3':
        return l10n.badgeStreak3Desc;
      case 'streak_7':
        return l10n.badgeStreak7Desc;
      case 'streak_30':
        return l10n.badgeStreak30Desc;
      case 'goal_achieved':
        return l10n.badgeGoalAchievedDesc;
      case 'progress_photo':
        return l10n.badgeProgressPhotoDesc;
      case 'social_first_friend':
        return l10n.badgeSocialFirstFriendDesc;
      case 'social_challenge_join':
        return l10n.badgeSocialChallengeJoinDesc;
      case 'social_podium':
        return l10n.badgeSocialPodiumDesc;
      case 'social_duel_win':
        return l10n.badgeSocialDuelWinDesc;
      case 'meal_planner_5':
        return l10n.badgeMealPlanner5Desc;
      case 'fridge_chef':
        return l10n.badgeFridgeChefDesc;
      case 'fasting_master_10':
        return l10n.badgeFastingMaster10Desc;
      case 'workout_streak_5':
        return l10n.badgeWorkoutStreak5Desc;
      case 'scan_master_20':
        return l10n.badgeScanMaster20Desc;
      case 'weight_tracker_5':
        return l10n.badgeWeightTracker5Desc;
      default:
        return description;
    }
  }
}

/// Catalogue exhaustif de tous les badges de NutriZen
class BadgeCatalog {
  static List<BadgeItem> get allBadges => [
    // --- NUTRITION ---
    BadgeItem(
      id: 'first_meal',
      title: 'Premier Pas Gourmand',
      description: 'Enregistrer votre tout premier repas dans le journal.',
      icon: Icons.restaurant,
      color: Colors.orange,
      category: BadgeCategory.nutrition,
      maxProgress: 1,
    ),
    BadgeItem(
      id: 'macro_master',
      title: 'Maître des Macros',
      description: 'Atteindre vos objectifs en protéines, glucides et lipides sur une journée.',
      icon: Icons.pie_chart,
      color: Colors.deepOrange,
      category: BadgeCategory.nutrition,
      maxProgress: 1,
    ),
    BadgeItem(
      id: 'water_master',
      title: 'Océan de Vitalité',
      description: 'Atteindre votre objectif d’hydratation 5 jours au total.',
      icon: Icons.water_drop,
      color: Colors.blue,
      category: BadgeCategory.nutrition,
      maxProgress: 5,
    ),
    BadgeItem(
      id: 'custom_recipe',
      title: 'Chef Cordon Bleu',
      description: 'Créer et enregistrer une recette personnalisée.',
      icon: Icons.menu_book,
      color: Colors.amber,
      category: BadgeCategory.nutrition,
      maxProgress: 1,
    ),

    // --- JEÛNE (FASTING) ---
    BadgeItem(
      id: 'first_fast',
      title: 'Initiation Circadienne',
      description: 'Compléter votre première session de jeûne avec succès.',
      icon: Icons.timer,
      color: Colors.green,
      category: BadgeCategory.fasting,
      maxProgress: 1,
    ),
    BadgeItem(
      id: 'warrior_fast',
      title: 'Guerrier Métabolique',
      description: 'Compléter un jeûne prolongé de plus de 20 heures.',
      icon: Icons.local_fire_department,
      color: Colors.redAccent,
      category: BadgeCategory.fasting,
      maxProgress: 1,
    ),
    BadgeItem(
      id: 'fasting_streak_5',
      title: 'Horloge Biologique',
      description: 'Réussir 5 sessions de jeûne prévues dans votre programme.',
      icon: Icons.auto_mode,
      color: Colors.teal,
      category: BadgeCategory.fasting,
      maxProgress: 5,
    ),

    // --- ACTIVITÉ & SPORT ---
    BadgeItem(
      id: 'first_workout',
      title: 'En Mouvement',
      description: 'Enregistrer votre première séance de sport ou activité.',
      icon: Icons.fitness_center,
      color: Colors.purple,
      category: BadgeCategory.activity,
      maxProgress: 1,
    ),
    BadgeItem(
      id: 'step_titan',
      title: 'Titans des Pas',
      description: 'Atteindre 10 000 pas en une seule journée.',
      icon: Icons.directions_walk,
      color: Colors.cyan,
      category: BadgeCategory.activity,
      maxProgress: 1,
    ),
    BadgeItem(
      id: 'calorie_burner_500',
      title: 'Fournaise Métabolique',
      description: 'Brûler plus de 500 kcal en une seule séance sportive.',
      icon: Icons.flash_on,
      color: Colors.amber.shade900,
      category: BadgeCategory.activity,
      maxProgress: 1,
    ),

    // --- SCANNER & ÉCO-SCORE ---
    BadgeItem(
      id: 'first_scan',
      title: 'Inspecteur Nutrition',
      description: 'Scanner un code-barres de produit alimentaire.',
      icon: Icons.qr_code_scanner,
      color: Colors.indigo,
      category: BadgeCategory.ecoScan,
      maxProgress: 1,
    ),
    BadgeItem(
      id: 'eco_hero_5',
      title: 'Éco-Héros',
      description: 'Scanner 5 produits notés Eco-Score A ou B.',
      icon: Icons.eco,
      color: Colors.green.shade700,
      category: BadgeCategory.ecoScan,
      maxProgress: 5,
    ),

    // --- RÉGULARITÉ & ÉVOLUTION ---
    BadgeItem(
      id: 'streak_3',
      title: 'Sur les Rails',
      description: 'Se connecter 3 jours consécutifs.',
      icon: Icons.bolt,
      color: Colors.orangeAccent,
      category: BadgeCategory.streak,
      maxProgress: 3,
    ),
    BadgeItem(
      id: 'streak_7',
      title: 'Habitude d’Acier',
      description: 'Maintenir une série de 7 jours consécutifs.',
      icon: Icons.shield,
      color: Colors.deepPurpleAccent,
      category: BadgeCategory.streak,
      maxProgress: 7,
    ),
    BadgeItem(
      id: 'streak_30',
      title: 'Légende NutriZen',
      description: 'Atteindre 30 jours de série ininterrompue !',
      icon: Icons.workspace_premium,
      color: Colors.amber.shade700,
      category: BadgeCategory.streak,
      maxProgress: 30,
    ),
    BadgeItem(
      id: 'goal_achieved',
      title: 'Objectif Pulvérisé',
      description: 'Atteindre le poids cible défini dans votre profil.',
      icon: Icons.emoji_events,
      color: Colors.yellow.shade800,
      category: BadgeCategory.streak,
      maxProgress: 1,
    ),
    BadgeItem(
      id: 'progress_photo',
      title: 'Preuve en Image',
      description: 'Ajouter une photo à votre galerie de suivi corporel.',
      icon: Icons.camera_alt,
      color: Colors.pink,
      category: BadgeCategory.streak,
      maxProgress: 1,
    ),

    // --- SOCIAL & DÉFIS ---
    BadgeItem(
      id: 'social_first_friend',
      title: 'Esprit d’Équipe',
      description: 'Ajouter votre premier ami sur NutriZen.',
      icon: Icons.person_add,
      color: Colors.blueAccent,
      category: BadgeCategory.social,
      maxProgress: 1,
    ),
    BadgeItem(
      id: 'social_challenge_join',
      title: 'Compétiteur Né',
      description: 'Participer à un défi hebdomadaire de groupe.',
      icon: Icons.groups,
      color: Colors.teal.shade700,
      category: BadgeCategory.social,
      maxProgress: 1,
    ),
    BadgeItem(
      id: 'social_podium',
      title: 'Sur le Podium',
      description: 'Terminer dans le top 3 du classement hebdomadaire des amis.',
      icon: Icons.military_tech,
      color: Colors.amber,
      category: BadgeCategory.social,
      maxProgress: 1,
    ),
    BadgeItem(
      id: 'social_duel_win',
      title: 'Champion de Duel',
      description: 'Remporter un duel face à un ami.',
      icon: Icons.emoji_events_rounded,
      color: Colors.deepOrange,
      category: BadgeCategory.social,
      maxProgress: 1,
    ),

    // --- NOUVEAUX BADGES ---
    BadgeItem(
      id: 'meal_planner_5',
      title: 'Organisateur Culinaire',
      description: 'Planifier 5 repas dans votre calendrier Menus & IA.',
      icon: Icons.calendar_month,
      color: Colors.teal,
      category: BadgeCategory.nutrition,
      maxProgress: 5,
    ),
    BadgeItem(
      id: 'fridge_chef',
      title: 'Chef Anti-Gaspi',
      description: 'Créer une recette avec le mode Vide-Frigo IA.',
      icon: Icons.kitchen_rounded,
      color: Colors.deepOrangeAccent,
      category: BadgeCategory.nutrition,
      maxProgress: 1,
    ),
    BadgeItem(
      id: 'fasting_master_10',
      title: 'Maître du Jeûne',
      description: 'Compléter 10 sessions de jeûne au total.',
      icon: Icons.hourglass_full,
      color: Colors.green.shade800,
      category: BadgeCategory.fasting,
      maxProgress: 10,
    ),
    BadgeItem(
      id: 'workout_streak_5',
      title: 'Athlète Régulier',
      description: 'Enregistrer 5 séances d\'activité physique.',
      icon: Icons.directions_run,
      color: Colors.deepPurple,
      category: BadgeCategory.activity,
      maxProgress: 5,
    ),
    BadgeItem(
      id: 'scan_master_20',
      title: 'Scanner Pro',
      description: 'Scanner 20 produits alimentaires différents.',
      icon: Icons.qr_code_2,
      color: Colors.indigoAccent,
      category: BadgeCategory.ecoScan,
      maxProgress: 20,
    ),
    BadgeItem(
      id: 'weight_tracker_5',
      title: 'Suivi Rigoureux',
      description: 'Enregistrer 5 pesées dans l\'onglet Évolution.',
      icon: Icons.monitor_weight,
      color: Colors.blueGrey,
      category: BadgeCategory.streak,
      maxProgress: 5,
    ),
  ];
}
