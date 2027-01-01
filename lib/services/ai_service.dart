import 'dart:convert';
import 'dart:io';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'app_version_guard.dart';

class AIService {
  final FirebaseFunctions _functions;
  String? lastErrorCode;
  String? lastErrorMessage;

  AIService({FirebaseFunctions? functions})
      : _functions = functions ?? FirebaseFunctions.instance;

  /// Formate une erreur IA en message lisible (quota épuisé, mise à jour, réseau, etc.)
  static String formatErrorMessage(Object? error, {String? fallback}) {
    if (error is FirebaseFunctionsException) {
      final msg = (error.message ?? '').trim();
      if (error.code == 'resource-exhausted') {
        return msg.isNotEmpty
            ? msg
            : "Vous n'avez plus d'appels IA gratuits aujourd'hui. Passez Premium ou réessayez demain !";
      }
      if (error.code == 'unauthenticated') {
        return "Veuillez vous reconnecter pour utiliser l'IA.";
      }
      if (error.code == 'unavailable' || msg.toUpperCase().contains('MAINTENANCE')) {
        return "Le service IA est temporairement en maintenance. Réessayez dans quelques instants.";
      }
      if (msg.toUpperCase().contains('VERSION_OBSOLETE')) {
        return "Veuillez mettre à jour l'application pour continuer à utiliser le Coach IA.";
      }
      if (msg.isNotEmpty) return msg;
    }
    final errStr = error?.toString() ?? '';
    if (errStr.contains('resource-exhausted')) {
      return "Vous n'avez plus d'appels IA gratuits aujourd'hui. Passez Premium ou réessayez demain !";
    }
    return fallback ?? "Le service IA est temporairement indisponible. Réessayez dans quelques instants.";
  }

  /// Appel Texte uniquement via Cloud Function sécurisée (Qwen)
  Future<Map<String, dynamic>?> fetchJSONResponse({
    required String prompt,
    String model = 'Qwen/Qwen2.5-7B-Instruct',
    double temperature = 0.5,
    String apiType = 'ai_api_calls',
  }) async {
    return _callFunction(
      prompt: prompt,
      model: model,
      imageBase64: null,
      temperature: temperature,
      apiType: apiType,
    );
  }

  /// Appel Image + Texte via Cloud Function sécurisée (Qwen-VL)
  Future<String?> fetchImageJSONResponse({
    required String prompt,
    required File imageFile,
    String model = 'Qwen/Qwen3-VL-8B-Instruct',
    double temperature = 0.5,
    String apiType = 'photo_analysis_ia',
  }) async {
    lastErrorCode = null;
    lastErrorMessage = null;
    try {
      final bytes = await imageFile.readAsBytes();
      final base64Image = base64Encode(bytes);
      final result = await _callFunction(
        prompt: prompt,
        model: model,
        imageBase64: base64Image,
        temperature: temperature,
        apiType: apiType,
      );
      return result != null ? jsonEncode(result) : null;
    } on FirebaseFunctionsException {
      rethrow;
    } catch (e) {
      debugPrint('AIService Image Exception: $e');
      return null;
    }
  }

  Future<Map<String, dynamic>?> _callFunction({
    required String prompt,
    required String model,
    String? imageBase64,
    double temperature = 0.5,
    String apiType = 'ai_api_calls',
  }) async {
    lastErrorCode = null;
    lastErrorMessage = null;
    try {
      final currentLocale = PlatformDispatcher.instance.locale.languageCode.toLowerCase();
      String localizedPrompt = prompt;
      const localeNames = {
        'fr': 'French (Français)',
        'en': 'English',
        'es': 'Spanish (Español)',
        'de': 'German (Deutsch)',
        'it': 'Italian (Italiano)',
        'pt': 'Portuguese (Português)',
        'nl': 'Dutch (Nederlands)',
        'pl': 'Polish (Polski)',
        'ro': 'Romanian (Română)',
        'cs': 'Czech (Čeština)',
        'da': 'Danish (Dansk)',
        'el': 'Greek (Ελληνικά)',
        'fi': 'Finnish (Suomi)',
        'no': 'Norwegian (Norsk)',
        'sv': 'Swedish (Svenska)',
        'ja': 'Japanese (日本語)',
        'ko': 'Korean (한국어)',
      };
      final langLabel = localeNames[currentLocale] ?? 'French (Français)';
      localizedPrompt =
          "$prompt\n\n[SYSTEM LOCALIZATION DIRECTIVE: The user's device language is $langLabel (code: '$currentLocale'). You MUST write all titles, meal names, descriptions, coaching advice, and human-readable text strictly in $langLabel. Retain all strict JSON keys as originally specified.]";

      final HttpsCallable callable = _functions.httpsCallable(
        'callAI',
        options: HttpsCallableOptions(timeout: const Duration(seconds: 120)),
      );
      final HttpsCallableResult result = await callable.call({
        'prompt': localizedPrompt,
        'model': model,
        'temperature': temperature,
        'apiType': apiType,
        'clientDate': DateFormat('yyyy-MM-dd').format(DateTime.now()),
        'tzOffsetMinutes': DateTime.now().timeZoneOffset.inMinutes,
        'clientBuildNumber': CURRENT_APP_BUILD_NUMBER,
        if (imageBase64 != null) 'imageBase64': imageBase64,
      });

      final resData = result.data;
      if (resData is Map && resData['success'] == true) {
        final jsonResult = resData['data'];
        String? content = jsonResult?['choices']?[0]?['message']?['content'];
        if (content != null) {
          content = content.trim();

          // Extraction robuste du bloc JSON même si le LLM a écrit du texte avant ou après
          final jsonBlockMatch = RegExp(r'```(?:json)?\s*([\s\S]*?)\s*```').firstMatch(content);
          if (jsonBlockMatch != null) {
            content = jsonBlockMatch.group(1)!.trim();
          } else {
            // Tentative d'extraction directe entre la première accolade/crochet et la dernière
            final firstBrace = content.indexOf('{');
            final firstBracket = content.indexOf('[');
            int start = -1;
            if (firstBrace != -1 && firstBracket != -1) {
              start = firstBrace < firstBracket ? firstBrace : firstBracket;
            } else if (firstBrace != -1) {
              start = firstBrace;
            } else if (firstBracket != -1) {
              start = firstBracket;
            }

            final lastBrace = content.lastIndexOf('}');
            final lastBracket = content.lastIndexOf(']');
            final end = lastBrace > lastBracket ? lastBrace : lastBracket;

            if (start != -1 && end != -1 && end > start) {
              content = content.substring(start, end + 1).trim();
            }
          }

          final decoded = json.decode(content);
          final sanitized = _sanitizeData(decoded);
          if (sanitized is List) {
            if (sanitized.isNotEmpty && sanitized.first is Map && sanitized.first.containsKey('mealName')) {
              return {'meals': sanitized};
            }
            if (sanitized.isNotEmpty && sanitized.first is Map && sanitized.first.containsKey('day_index')) {
              return {'workout_plan': sanitized};
            }
            return {'data': sanitized};
          }
          return sanitized as Map<String, dynamic>?;
        }
      }
      return null;
    } on FirebaseFunctionsException catch (e) {
      GlobalSecurityHandler.handleFunctionsError(e);
      debugPrint('Cloud Function Error [${e.code}]: ${e.message}');
      lastErrorCode = e.code;
      lastErrorMessage = e.message;
      if (e.code == 'resource-exhausted' || e.code == 'permission-denied') {
        rethrow;
      }
      return null;
    } catch (e) {
      debugPrint('AIService Exception: $e');
      lastErrorCode = 'unknown';
      lastErrorMessage = e.toString();
      return null;
    }
  }

  dynamic _sanitizeData(dynamic input) {
    if (input is String) {
      return input
          .replaceAll(RegExp(r'<script\b[^<]*(?:(?!<\/script>)<[^<]*)*<\/script>', caseSensitive: false), '')
          .replaceAll(RegExp(r'<\/?(div|span|p|a|b|i|strong|em|br|ul|li|h[1-6]|html|body|table|tr|td)\b[^>]*>', caseSensitive: false), '')
          .trim();
    } else if (input is Map) {
      final Map<String, dynamic> cleanMap = {};
      input.forEach((key, value) {
        cleanMap[key.toString()] = _sanitizeData(value);
      });
      return cleanMap;
    } else if (input is List) {
      return input.map((item) => _sanitizeData(item)).toList();
    }
    return input;
  }

  Future<String?> estimatePortionAndMacros(File imageFile, String? userDescription) async {
    final contextNote = (userDescription != null && userDescription.trim().isNotEmpty)
        ? "Contexte utilisateur : ${userDescription.trim()}\n"
        : "";
    final prompt = """
${contextNote}Analyse ce repas sur la photo. Estime la portion en grammes et les macronutriments totaux.
Renvoie UNIQUEMENT un JSON strict avec exactement ces clés :
{
  "food_name": "Nom du plat",
  "estimated_weight_g": 250,
  "calories": 450,
  "proteins": 30.0,
  "carbs": 45.0,
  "fats": 12.0
}
""";
    return fetchImageJSONResponse(prompt: prompt, imageFile: imageFile, apiType: 'photo_analysis_ia');
  }

  Future<String?> extractNutritionLabelOCR(File imageFile) async {
    const prompt = "Fais une reconnaissance de texte (OCR) sur cette étiquette nutritionnelle. Extrais UNIQUEMENT les valeurs pour 100g. Renvoie strictement un JSON : {\"calories\": 0, \"proteins\": 0.0, \"carbs\": 0.0, \"fats\": 0.0}.";
    return fetchImageJSONResponse(prompt: prompt, imageFile: imageFile, apiType: 'scan_analysis_ia');
  }

  double adjustTDEE(double initialTDEE, double expectedWeightLoss, double actualWeightLoss, int days) {
    if (days < 7) return initialTDEE;
    final double difference = expectedWeightLoss - actualWeightLoss;
    if (difference > 0.5) return initialTDEE * 0.95;
    if (difference < -0.5) return initialTDEE * 1.05;
    return initialTDEE;
  }
}
