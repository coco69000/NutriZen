import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class HabitService {
  static const String _mealsKey = 'user_meal_habits';

  static Future<void> clearAll() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_mealsKey);
  }

  Future<void> recordMealTime(String mealName, DateTime time) async {
    final prefs = await SharedPreferences.getInstance();
    final String? storedHabits = prefs.getString(_mealsKey);
    final Map<String, List<int>> habits = {};

    if (storedHabits != null) {
      final Map<String, dynamic> decoded = jsonDecode(storedHabits);
      decoded.forEach((key, value) {
        habits[key] = List<int>.from(value);
      });
    }

    habits.putIfAbsent(mealName, () => []);
    habits[mealName]!.add(time.hour);

    await prefs.setString(_mealsKey, jsonEncode(habits));
  }

  Future<String?> suggestMealBasedOnHabit(int currentHour) async {
    final prefs = await SharedPreferences.getInstance();
    final String? storedHabits = prefs.getString(_mealsKey);
    if (storedHabits == null) return null;

    final Map<String, dynamic> decoded = jsonDecode(storedHabits);
    String? bestMatch;
    int maxOccurrences = 0;

    decoded.forEach((mealName, hoursList) {
      final List<int> hours = List<int>.from(hoursList);
      final int count = hours.where((h) => (h - currentHour).abs() <= 1).length;

      if (count > maxOccurrences && count > 2) {
        maxOccurrences = count;
        bestMatch = mealName;
      }
    });

    return bestMatch;
  }
}
