import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:health/health.dart';
import 'package:intl/intl.dart';
import 'package:pedometer/pedometer.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ActivityService {
  final Health _health = Health();
  bool _configured = false;

  StreamSubscription<StepCount>? _pedometerSub;
  final StreamController<int> _todayStepsController =
      StreamController<int>.broadcast();
  int _hardwareTodaySteps = 0;
  int _healthTodaySteps = 0;
  String? _healthStepsDate;

  static const String _prefDateKey = 'pedometer_baseline_date';
  static const String _prefBaselineKey = 'pedometer_baseline_steps';
  static const String _prefTodayStepsKey = 'pedometer_last_today_steps';
  static const String _prefRebootOffsetKey = 'pedometer_reboot_offset';
  static const String _prefLastCumulativeKey = 'pedometer_last_cumulative';

  Stream<int> get todayStepsStream => _todayStepsController.stream;

  Future<void> _ensureConfigured() async {
    if (_configured || kIsWeb) return;
    try {
      await _health.configure();
      _configured = true;
    } catch (e) {
      debugPrint("Erreur configuration Health: $e");
    }
  }

  /// Demande les permissions nécessaires sur Android (ACTIVITY_RECOGNITION + Health Connect)
  /// et iOS (Motion / Sensors + Apple HealthKit), puis démarre le capteur matériel.
  Future<bool> requestPermissions() async {
    if (kIsWeb) return false;
    await _ensureConfigured();

    bool motionGranted = false;
    try {
      if (Platform.isAndroid) {
        final status = await Permission.activityRecognition.request();
        motionGranted = status.isGranted;
      } else if (Platform.isIOS) {
        final status = await Permission.sensors.request();
        motionGranted = status.isGranted || status.isLimited;
      }
    } catch (e) {
      debugPrint("Erreur permission mouvement: $e");
    }

    // Démarrer l'écoute du podomètre matériel dès que la permission mouvement est accordée
    if (motionGranted) {
      await startHardwarePedometer();
    }

    bool healthGranted = false;
    final types = [
      HealthDataType.STEPS,
      HealthDataType.ACTIVE_ENERGY_BURNED,
      HealthDataType.WORKOUT,
    ];
    final permissions = types.map((e) => HealthDataAccess.READ).toList();

    try {
      final bool? alreadyAuthorized = await _health.hasPermissions(
        types,
        permissions: permissions,
      );
      if (alreadyAuthorized == true) {
        healthGranted = true;
      } else {
        healthGranted = await _health.requestAuthorization(
          types,
          permissions: permissions,
        );
      }
    } catch (e) {
      debugPrint("Erreur d'autorisation Health (fallback podomètre matériel actif): $e");
    }

    return motionGranted || healthGranted;
  }

  /// Démarre l'écoute temps réel du capteur podomètre matériel (Android TYPE_STEP_COUNTER / iOS CMPedometer).
  Future<void> startHardwarePedometer() async {
    if (kIsWeb || _pedometerSub != null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
      if (prefs.getString(_prefDateKey) == todayStr) {
        _hardwareTodaySteps = prefs.getInt(_prefTodayStepsKey) ?? 0;
      } else {
        _hardwareTodaySteps = 0;
      }

      _pedometerSub = Pedometer.stepCountStream.listen(
        (StepCount event) async {
          await _handleSensorSteps(event.steps);
        },
        onError: (Object err) {
          debugPrint("Erreur flux podomètre matériel: $err");
        },
      );
    } catch (e) {
      debugPrint("Impossible de démarrer le podomètre matériel: $e");
    }
  }

  Future<void> _handleSensorSteps(int cumulativeSteps) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
      final savedDate = prefs.getString(_prefDateKey);
      int? baseline = prefs.getInt(_prefBaselineKey);
      int rebootOffset = prefs.getInt(_prefRebootOffsetKey) ?? 0;
      int lastCumulative = prefs.getInt(_prefLastCumulativeKey) ?? cumulativeSteps;

      // Réinitialiser le cache Health si on a passé minuit
      if (_healthStepsDate != null && _healthStepsDate != todayStr) {
        _healthTodaySteps = 0;
        _healthStepsDate = todayStr;
      }

      if (savedDate != todayStr || baseline == null) {
        // Nouveau jour : on fixe la référence au cumul actuel du capteur
        baseline = cumulativeSteps;
        rebootOffset = 0;
        await prefs.setString(_prefDateKey, todayStr);
        await prefs.setInt(_prefBaselineKey, baseline);
        await prefs.setInt(_prefRebootOffsetKey, 0);
        await prefs.setInt(_prefLastCumulativeKey, cumulativeSteps);
        await prefs.setInt(_prefTodayStepsKey, 0);
        _hardwareTodaySteps = 0;
      } else if (cumulativeSteps < lastCumulative || cumulativeSteps < baseline) {
        // Le téléphone a redémarré (compteur matériel remis à 0) :
        // on conserve tous les pas déjà accumulés aujourd'hui dans rebootOffset
        final previousToday = prefs.getInt(_prefTodayStepsKey) ?? _hardwareTodaySteps;
        rebootOffset = previousToday;
        baseline = 0;
        final newToday = rebootOffset + cumulativeSteps;
        await prefs.setInt(_prefBaselineKey, 0);
        await prefs.setInt(_prefRebootOffsetKey, rebootOffset);
        await prefs.setInt(_prefLastCumulativeKey, cumulativeSteps);
        await prefs.setInt(_prefTodayStepsKey, newToday);
        _hardwareTodaySteps = newToday;
      } else {
        final todaySteps = rebootOffset + (cumulativeSteps - baseline);
        if (todaySteps >= 0) {
          _hardwareTodaySteps = todaySteps;
          await prefs.setInt(_prefLastCumulativeKey, cumulativeSteps);
          await prefs.setInt(_prefTodayStepsKey, todaySteps);
        }
      }

      final best = math.max(_hardwareTodaySteps, _healthTodaySteps);
      if (!_todayStepsController.isClosed) {
        _todayStepsController.add(best);
      }
    } catch (e) {
      debugPrint("Erreur calcul pas matériel: $e");
    }
  }

  /// Retourne le nombre de pas du jour (max entre HealthKit/Health Connect et capteur matériel).
  Future<int> getTodaySteps() async {
    if (kIsWeb) return 0;
    await _ensureConfigured();

    final now = DateTime.now();
    final todayStr = DateFormat('yyyy-MM-dd').format(now);
    if (_healthStepsDate != null && _healthStepsDate != todayStr) {
      _healthTodaySteps = 0;
    }

    // Lire le cache du capteur matériel si actif
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getString(_prefDateKey) == todayStr) {
        _hardwareTodaySteps = math.max(
          _hardwareTodaySteps,
          prefs.getInt(_prefTodayStepsKey) ?? 0,
        );
      } else {
        _hardwareTodaySteps = 0;
      }
    } catch (_) {}

    final midnight = DateTime(now.year, now.month, now.day);
    try {
      final int? steps = await _health.getTotalStepsInInterval(midnight, now);
      if (steps != null && steps >= 0) {
        _healthTodaySteps = steps;
        _healthStepsDate = todayStr;
      }
    } catch (e) {
      debugPrint("Erreur récupération des pas Health: $e");
    }

    final best = math.max(_hardwareTodaySteps, _healthTodaySteps);
    if (best > 0 && !_todayStepsController.isClosed) {
      _todayStepsController.add(best);
    }
    return best;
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

  void dispose() {
    _pedometerSub?.cancel();
    _pedometerSub = null;
    _todayStepsController.close();
  }
}
