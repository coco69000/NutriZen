import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class UsdaNlpService {
  final String _usdaApiKey;

  bool get hasValidApiKey => _usdaApiKey.isNotEmpty && _usdaApiKey != 'DEMO_KEY';

  UsdaNlpService({String? apiKey})
      : _usdaApiKey = (apiKey != null && apiKey.isNotEmpty)
            ? apiKey
            : (const bool.hasEnvironment('USDA_API_KEY')
                ? const String.fromEnvironment('USDA_API_KEY')
                : '');

  double parseMeasureToGrams(String measureText) {
    final String m = measureText.toLowerCase().trim();
    if (m.isEmpty ||
        m == '1' ||
        m == '1.0' ||
        m == 'un' ||
        m == 'une' ||
        m == 'portion') {
      return 100.0;
    }

    double amount = 1.0;
    // Support des fractions mixtes (ex: "1 1/2"), fractions simples ("1/2") et décimaux
    final RegExp mixedRegex = RegExp(r'^(\d+)\s+(\d+)\s*\/\s*(\d+)');
    final RegExp numRegex = RegExp(r'(\d+\s*\/\s*\d+|\d+[\.,]?\d*)');

    final mixedMatch = mixedRegex.firstMatch(m);
    if (mixedMatch != null) {
      final whole = double.tryParse(mixedMatch.group(1)!) ?? 0.0;
      final numPart = double.tryParse(mixedMatch.group(2)!) ?? 0.0;
      final denPart = double.tryParse(mixedMatch.group(3)!) ?? 1.0;
      amount = whole + (denPart != 0 ? numPart / denPart : 0.0);
    } else {
      final match = numRegex.firstMatch(m);
      if (match != null) {
        final String numStr = match.group(0)!.replaceAll(' ', '');
        if (numStr.contains('/')) {
          final parts = numStr.split('/');
          final den = double.tryParse(parts[1]);
          if (parts.length == 2 && den != null && den != 0) {
            amount = (double.tryParse(parts[0]) ?? 1.0) / den;
          }
        } else {
          amount = double.tryParse(numStr.replaceAll(',', '.')) ?? 1.0;
        }
      }
    }

    if (RegExp(r'\b(cup|cups|tasse|tasses)\b').hasMatch(m)) return amount * 240.0;
    if (RegExp(r'\b(tbsp|tablespoon|tablespoons|tbs|cas)\b').hasMatch(m)) return amount * 15.0;
    if (RegExp(r'\b(tsp|teaspoon|teaspoons|cac)\b').hasMatch(m)) return amount * 5.0;
    if (RegExp(r'\b(oz|ounce|ounces)\b').hasMatch(m)) return amount * 28.35;
    if (RegExp(r'\b(lb|lbs|pound|pounds)\b').hasMatch(m)) return amount * 453.59;
    if (RegExp(r'\b(ml|milliliter|milliliters)\b').hasMatch(m)) return amount;
    if (RegExp(r'\b(kg|kilogram|kilograms)\b').hasMatch(m)) return amount * 1000.0;
    if (RegExp(r'\b(g|gram|grams|gramme|grammes)\b').hasMatch(m)) return amount;
    if (RegExp(r'\b(pinch|dash|pincee)\b').hasMatch(m)) return amount * 1.0;
    if (RegExp(r'\b(clove|cloves|gousse)\b').hasMatch(m)) return amount * 5.0;

    return amount * 100.0;
  }

  Future<Map<String, double>?> getMacrosFromUSDA(
    String ingredientName,
    String measureText,
  ) async {
    if (!hasValidApiKey) {
      debugPrint('⚠️ Clé API USDA manquante : macros non estimées.');
      return null;
    }
    final double weightInGrams = parseMeasureToGrams(measureText);
    final String cleanName = ingredientName.replaceAll(RegExp(r'[0-9]'), '').trim();

    try {
      final url = Uri.parse(
        'https://api.nal.usda.gov/fdc/v1/foods/search?api_key=$_usdaApiKey&query=${Uri.encodeComponent(cleanName)}&pageSize=1',
      );
      final response = await http.get(url).timeout(const Duration(seconds: 8));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['foods'] != null && (data['foods'] as List).isNotEmpty) {
          final food = data['foods'][0];
          final nutrients = food['foodNutrients'] as List;

          double kcal = 0, pro = 0, fat = 0, carbs = 0;

          for (var n in nutrients) {
            if (n['nutrientId'] == 1008) kcal = (n['value'] as num).toDouble();
            if (n['nutrientId'] == 1003) pro = (n['value'] as num).toDouble();
            if (n['nutrientId'] == 1004) fat = (n['value'] as num).toDouble();
            if (n['nutrientId'] == 1005) carbs = (n['value'] as num).toDouble();
          }

          return {
            'calories': (kcal / 100) * weightInGrams,
            'proteins': (pro / 100) * weightInGrams,
            'carbs': (carbs / 100) * weightInGrams,
            'fats': (fat / 100) * weightInGrams,
          };
        }
      }
    } catch (e) {
      debugPrint('Erreur USDA API: $e');
    }

    return null;
  }
}
