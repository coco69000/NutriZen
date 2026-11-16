// File: lib/utils/helpers.dart

double safeParseDouble(dynamic val, [double defaultVal = 0.0]) {
  if (val == null) return defaultVal;
  if (val is num) return val.toDouble();
  return double.tryParse(val.toString().trim().replaceAll(',', '.')) ?? defaultVal;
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
  final parsed = double.tryParse(val.toString().trim().replaceAll(',', '.'));
  return parsed?.round() ?? defaultVal;
}

bool isSameDay(DateTime? a, DateTime? b) {
  if (a == null || b == null) return false;
  return a.year == b.year && a.month == b.month && a.day == b.day;
}
