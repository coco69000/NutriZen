import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class LongTermMemoryService {
  static const String _adviceLogKey = 'user_advice_log';
  static const String _userPatternsKey = 'user_patterns';

  static Future<void> clearAll() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_adviceLogKey);
    await prefs.remove(_userPatternsKey);
  }

  Future<void> recordAdvice(String adviceId) async {
    final prefs = await SharedPreferences.getInstance();
    final Map<String, dynamic> logs = _getDecodedMap(prefs.getString(_adviceLogKey));
    logs[adviceId] = DateTime.now().toIso8601String();
    await prefs.setString(_adviceLogKey, jsonEncode(logs));
  }

  Future<bool> hasReceivedAdviceRecently(String adviceId, {int thresholdHours = 24}) async {
    final prefs = await SharedPreferences.getInstance();
    final Map<String, dynamic> logs = _getDecodedMap(prefs.getString(_adviceLogKey));

    if (logs.containsKey(adviceId)) {
      final DateTime? lastGiven = DateTime.tryParse(logs[adviceId].toString());
      if (lastGiven != null && DateTime.now().difference(lastGiven).inHours < thresholdHours) {
        return true;
      }
    }
    return false;
  }

  Future<void> logAdviceReaction(String adviceId, bool wasHelpful) async {
    final prefs = await SharedPreferences.getInstance();
    final Map<String, dynamic> patterns = _getDecodedMap(prefs.getString(_userPatternsKey));
    patterns['reaction_$adviceId'] = wasHelpful;
    await prefs.setString(_userPatternsKey, jsonEncode(patterns));
  }

  Future<bool> hasUserAcceptedAdvice(String adviceId) async {
    final prefs = await SharedPreferences.getInstance();
    final Map<String, dynamic> patterns = _getDecodedMap(prefs.getString(_userPatternsKey));
    return patterns['reaction_$adviceId'] == true;
  }

  Future<void> recordFridayCaloricSurplus() async {
    final prefs = await SharedPreferences.getInstance();
    final Map<String, dynamic> patterns = _getDecodedMap(prefs.getString(_userPatternsKey));
    final int surplusCount = patterns['friday_surplus'] ?? 0;
    patterns['friday_surplus'] = surplusCount + 1;
    await prefs.setString(_userPatternsKey, jsonEncode(patterns));
  }

  Future<bool> doesOvereatOnFridays() async {
    final prefs = await SharedPreferences.getInstance();
    final Map<String, dynamic> patterns = _getDecodedMap(prefs.getString(_userPatternsKey));
    return (patterns['friday_surplus'] ?? 0) >= 2;
  }

  Map<String, dynamic> _getDecodedMap(String? data) {
    if (data == null) return {};
    try {
      return jsonDecode(data) as Map<String, dynamic>;
    } catch (_) {
      return {};
    }
  }
}
