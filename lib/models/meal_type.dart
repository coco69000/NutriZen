import '../l10n/app_localizations.dart';

enum MealType { breakfast, lunch, dinner, snack, unknown }

extension MealTypeExtension on MealType {
  String toCapitalizedString() {
    switch (this) {
      case MealType.breakfast:
        return 'Petit-déjeuner';
      case MealType.lunch:
        return 'Déjeuner';
      case MealType.dinner:
        return 'Dîner';
      case MealType.snack:
        return 'Collation';
      case MealType.unknown:
        return 'Inconnu';
    }
  }

  String localizedName(AppLocalizations l10n) {
    switch (this) {
      case MealType.breakfast:
        return l10n.mealBreakfast;
      case MealType.lunch:
        return l10n.mealLunch;
      case MealType.dinner:
        return l10n.mealDinner;
      case MealType.snack:
        return l10n.mealSnack;
      case MealType.unknown:
        return l10n.menuMeal;
    }
  }
}
