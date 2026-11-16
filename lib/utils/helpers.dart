// File: lib/utils/helpers.dart

double safeParseDouble(dynamic val, [double defaultVal = 0.0]) {
  if (val == null) return defaultVal;
  if (val is num) return val.toDouble();
  final str = val.toString().trim().replaceAll(',', '.');

  // Extraire le premier nombre (entier ou décimal) présent dans la chaîne
  final match = RegExp(r'[-+]?\d*\.?\d+').firstMatch(str);
  if (match != null) {
    return double.tryParse(match.group(0)!) ?? defaultVal;
  }
  return defaultVal;
}

double? parseLocalizedDouble(String? text) {
  if (text == null) return null;
  final normalized = text.trim().replaceAll(',', '.');
  if (normalized.isEmpty) return null;
  return double.tryParse(normalized);
}

int safeParseInt(dynamic val, [int defaultVal = 0]) {
  if (val == null) return defaultVal;
  if (val is num) return val.toInt();
  final d = safeParseDouble(val, defaultVal.toDouble());
  return d.round();
}

bool isSameDay(DateTime? a, DateTime? b) {
  if (a == null || b == null) return false;
  return a.year == b.year && a.month == b.month && a.day == b.day;
}
