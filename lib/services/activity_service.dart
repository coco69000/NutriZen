import 'package:flutter/foundation.dart';
import 'package:health/health.dart';
import 'package:permission_handler/permission_handler.dart';

class ActivityService {
  final Health _health = Health();
  bool _configured = false;

  Future<void> _ensureConfigured() async {
    if (_configured || kIsWeb) return;
    await _health.configure();
    _configured = true;
  }

  Future<bool> requestPermissions() async {
    if (kIsWeb) return false;
    await _ensureConfigured();

    final types = [
      HealthDataType.STEPS,
      HealthDataType.ACTIVE_ENERGY_BURNED,
    ];

    final permissions = types.map((e) => HealthDataAccess.READ).toList();

    await Permission.activityRecognition.request();

    try {
      final bool authorized = await _health.requestAuthorization(types, permissions: permissions);
      return authorized;
    } catch (e) {
      debugPrint("Erreur d'autorisation Health: $e");
      return false;
    }
  }

  Future<int> getTodaySteps() async {
    if (kIsWeb) return 0;
    await _ensureConfigured();

    final now = DateTime.now();
    final midnight = DateTime(now.year, now.month, now.day);
    try {
      final int? steps = await _health.getTotalStepsInInterval(midnight, now);
      return steps ?? 0;
    } catch (e) {
      debugPrint("Erreur récupération des pas: $e");
      return 0;
    }
  }

  Future<List<HealthDataPoint>> getWorkouts(DateTime start, DateTime end) async {
    if (kIsWeb) return [];
    await _ensureConfigured();

    try {
      final List<HealthDataPoint> data = await _health.getHealthDataFromTypes(
        startTime: start,
        endTime: end,
        types: [HealthDataType.WORKOUT],
      );
      return _health.removeDuplicates(data);
    } catch (e) {
      debugPrint("Erreur récupération des workouts: $e");
      return [];
    }
  }
}
