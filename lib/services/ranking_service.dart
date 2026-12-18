// File: services/ranking_service.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../models/ranking_models.dart';

class LeaderboardResult {
  final List<RankingEntry> entries;
  final RankingEntry? me;
  final int? myRank;
  LeaderboardResult({required this.entries, this.me, this.myRank});
}

class UserStatsInput {
  final String displayName;
  final String countryCode;

  final double nutritionAdherence;
  final int mealsLogged;

  final double waterAdherence;

  final double weeklyKcal;
  final int steps;
  final int workoutsCount;

  final int fastingSessions;
  final double fastingAdherence;

  final double goalProgress;
  final String goalType;
  final double weightDelta;
  final double currentWeight;

  final int streak;
  final int badgesUnlocked;
  final int aiAnalyses;
  final int scansCount;

  final double ecoScore;

  const UserStatsInput({
    required this.displayName,
    required this.countryCode,
    this.nutritionAdherence = 0,
    this.mealsLogged = 0,
    this.waterAdherence = 0,
    this.weeklyKcal = 0,
    this.steps = 0,
    this.workoutsCount = 0,
    this.fastingSessions = 0,
    this.fastingAdherence = 0,
    this.goalProgress = 0,
    this.goalType = 'maintain',
    this.weightDelta = 0,
    this.currentWeight = 70,
    this.streak = 0,
    this.badgesUnlocked = 0,
    this.aiAnalyses = 0,
    this.scansCount = 0,
    this.ecoScore = 50,
  });
}

class RankingService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final String userId;

  RankingService({required this.userId});

  static ScoreBreakdown computeBreakdown(UserStatsInput stats) {
    final nutrition = (stats.nutritionAdherence.clamp(0.0, 100.0) * 1.0) +
        (stats.mealsLogged.clamp(0, 10) * 5.0);

    final hydration = stats.waterAdherence.clamp(0.0, 100.0) * 0.5;

    final activity = (stats.weeklyKcal / 500).clamp(0.0, 30.0) +
        (stats.steps / 10000).clamp(0.0, 1.0) * 20.0 +
        (stats.workoutsCount.clamp(0, 10) * 5.0);

    final fasting = (stats.fastingSessions.clamp(0, 5) * 5.0) +
        (stats.fastingAdherence.clamp(0.0, 100.0) * 0.25);

    final goal = stats.goalProgress.clamp(0.0, 100.0) * 1.0;

    final engagement = (stats.streak.clamp(0, 60) * 2.0) +
        (stats.badgesUnlocked.clamp(0, 50) * 1.0) +
        (stats.aiAnalyses.clamp(0, 10) * 2.0) +
        (stats.scansCount.clamp(0, 10) * 1.0);

    final eco = stats.ecoScore.clamp(0.0, 100.0) * 0.3;

    return ScoreBreakdown(
      nutrition: double.parse(nutrition.toStringAsFixed(1)),
      hydration: double.parse(hydration.toStringAsFixed(1)),
      activity: double.parse(activity.toStringAsFixed(1)),
      fasting: double.parse(fasting.toStringAsFixed(1)),
      goal: double.parse(goal.toStringAsFixed(1)),
      engagement: double.parse(engagement.toStringAsFixed(1)),
      eco: double.parse(eco.toStringAsFixed(1)),
    );
  }

  static double computeTotalScore(ScoreBreakdown b) {
    return double.parse((b.nutrition +
            b.hydration +
            b.activity +
            b.fasting +
            b.goal +
            b.engagement +
            b.eco)
        .toStringAsFixed(1));
  }

  Future<Set<String>> _getBlockedUserIds() async {
    if (userId.isEmpty) return {};
    try {
      final snap = await _db.collection('users').doc(userId).collection('blocked').get();
      return snap.docs.map((d) => d.id).toSet();
    } catch (_) {
      return {};
    }
  }

  Future<void> publishMyStats(UserStatsInput stats, {bool? privacyFriends, bool? privacyWorld}) async {
    if (userId.isEmpty) return;
    try {
      final breakdown = computeBreakdown(stats);
      final score = computeTotalScore(breakdown).clamp(0.0, 700.0);

      final history = await _getScoreHistory();
      final lastWeekEntry = _getLastWeekEntry(history);

      double? evoScore, evoWeight, evoActivity, evoNutrition;

      if (lastWeekEntry != null) {
        if (lastWeekEntry['score'] != null && (lastWeekEntry['score'] as num) > 0) {
          evoScore = ((score - (lastWeekEntry['score'] as num).toDouble()) /
                  (lastWeekEntry['score'] as num).toDouble()) *
              100;
        }
        if (lastWeekEntry['weight'] != null) {
          final lastWeight = (lastWeekEntry['weight'] as num).toDouble();
          if (lastWeight > 0) {
            evoWeight = ((stats.currentWeight - lastWeight) / lastWeight) * 100;
            if (stats.goalType == 'lose') evoWeight = -evoWeight;
          }
        }
        if (lastWeekEntry['activity'] != null &&
            (lastWeekEntry['activity'] as num) > 0) {
          evoActivity = ((breakdown.activity -
                      (lastWeekEntry['activity'] as num).toDouble()) /
                  (lastWeekEntry['activity'] as num).toDouble()) *
              100;
        }
        if (lastWeekEntry['nutrition'] != null &&
            (lastWeekEntry['nutrition'] as num) > 0) {
          evoNutrition = ((breakdown.nutrition -
                      (lastWeekEntry['nutrition'] as num).toDouble()) /
                  (lastWeekEntry['nutrition'] as num).toDouble()) *
              100;
        }
      }

      await _saveScoreSnapshot(score, breakdown, stats.currentWeight);

      // Publication dans public_profiles (séparé des données privées users/{uid})
      await _db.collection('public_profiles').doc(userId).set({
        'displayName': stats.displayName,
        'displayNameLower': stats.displayName.trim().toLowerCase(),
        'countryCode': stats.countryCode,
        if (privacyFriends != null) 'privacyFriends': privacyFriends,
        if (privacyWorld != null) 'privacyWorld': privacyWorld,
        'rank_score': score,
        'rank_breakdown': breakdown.toMap(),
        'rank_streak': stats.streak.clamp(0, 365),
        'rank_badges': stats.badgesUnlocked.clamp(0, 100),
        'rank_goalProgress': stats.goalProgress.clamp(0.0, 100.0),
        'rank_weeklyKcal': stats.weeklyKcal.clamp(0.0, 35000.0),
        'rank_steps': stats.steps.clamp(0, 100000),
        'rank_goalType': stats.goalType,
        'rank_weightDelta': stats.weightDelta.clamp(-50.0, 50.0),
        'rank_currentWeight': stats.currentWeight.clamp(20.0, 300.0),
        'rank_waterAdherence': stats.waterAdherence.clamp(0.0, 100.0),
        'rank_mealsLogged': stats.mealsLogged.clamp(0, 50),
        'rank_fastingSessions': stats.fastingSessions.clamp(0, 50),
        'rank_aiAnalyses': stats.aiAnalyses.clamp(0, 100),
        'evo_score': evoScore,
        'evo_weight': evoWeight,
        'evo_activity': evoActivity,
        'evo_nutrition': evoNutrition,
        'rank_lastActive': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      debugPrint('✅ Stats publiques publiées: score=$score');
    } catch (e) {
      debugPrint('Erreur publication stats: $e');
    }
  }

  Future<List<Map<String, dynamic>>> _getScoreHistory() async {
    try {
      final snap = await _db
          .collection('users')
          .doc(userId)
          .collection('scoreHistory')
          .orderBy('date', descending: true)
          .limit(10)
          .get();
      return snap.docs.map((d) => d.data()).toList();
    } catch (e) {
      return [];
    }
  }

  Map<String, dynamic>? _getLastWeekEntry(List<Map<String, dynamic>> history) {
    final oneWeekAgo = DateTime.now().subtract(const Duration(days: 7));
    for (var entry in history) {
      final date = (entry['date'] as Timestamp?)?.toDate();
      if (date != null && date.isBefore(oneWeekAgo)) {
        return entry;
      }
    }
    return null;
  }

  Future<void> _saveScoreSnapshot(
      double score, ScoreBreakdown breakdown, double weight) async {
    try {
      final today = DateTime.now();
      final docId =
          '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';

      await _db
          .collection('users')
          .doc(userId)
          .collection('scoreHistory')
          .doc(docId)
          .set({
        'date': FieldValue.serverTimestamp(),
        'score': score,
        'weight': weight,
        'nutrition': breakdown.nutrition,
        'activity': breakdown.activity,
        'hydration': breakdown.hydration,
        'fasting': breakdown.fasting,
        'goal': breakdown.goal,
        'engagement': breakdown.engagement,
        'eco': breakdown.eco,
      });
    } catch (e) {
      debugPrint('Erreur sauvegarde snapshot: $e');
    }
  }

  Future<void> setVisibility({bool? friends, bool? world}) async {
    if (userId.isEmpty) return;
    try {
      await _db.collection('public_profiles').doc(userId).set({
        if (friends != null) 'privacyFriends': friends,
        if (world != null) 'privacyWorld': world,
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('Erreur visibilité: $e');
    }
  }

  Future<LeaderboardResult> getFriendsLeaderboard(List<String> friendIds) async {
    try {
      final blocked = await _getBlockedUserIds();
      final ids = <String>{...friendIds.where((id) => !blocked.contains(id)), userId}.toList();
      if (ids.isEmpty) return LeaderboardResult(entries: []);

      final List<RankingEntry> pool = [];
      final friendOnlyIds = friendIds.where((id) => !blocked.contains(id) && id != userId).toList();
      for (var i = 0; i < friendOnlyIds.length; i += 30) {
        final chunk = friendOnlyIds.sublist(
            i, (i + 30) > friendOnlyIds.length ? friendOnlyIds.length : (i + 30));
        try {
          final snap = await _db
              .collection('public_profiles')
              .where(FieldPath.documentId, whereIn: chunk)
              .where('privacyFriends', isEqualTo: true)
              .get();
          for (final doc in snap.docs) {
            pool.add(RankingEntry.fromFirestore(doc));
          }
        } catch (e) {
          debugPrint('Chunk classement amis fallback: $e');
        }
      }
      // Toujours inclure mon propre profil public s'il existe
      try {
        final myDoc = await _db.collection('public_profiles').doc(userId).get();
        if (myDoc.exists) {
          pool.add(RankingEntry.fromFirestore(myDoc));
        }
      } catch (e) {
        debugPrint('Erreur récupération mon profil classement: $e');
      }
      pool.sort((a, b) => b.score.compareTo(a.score));
      final myIndex = pool.indexWhere((e) => e.uid == userId);
      return LeaderboardResult(
        entries: pool,
        me: myIndex >= 0 ? pool[myIndex] : null,
        myRank: myIndex >= 0 ? myIndex + 1 : null,
      );
    } catch (e) {
      debugPrint('Erreur classement amis: $e');
      return LeaderboardResult(entries: []);
    }
  }

  Future<LeaderboardResult> getCountryLeaderboard(String countryCode) async {
    try {
      final blocked = await _getBlockedUserIds();
      final snap = await _db
          .collection('public_profiles')
          .where('countryCode', isEqualTo: countryCode)
          .where('privacyWorld', isEqualTo: true)
          .orderBy('rank_score', descending: true)
          .limit(100)
          .get();
      final entries = snap.docs
          .where((d) => !blocked.contains(d.id))
          .map((d) => RankingEntry.fromFirestore(d))
          .toList();
      return await _attachMyRank(entries, countryCode: countryCode);
    } catch (e) {
      debugPrint('Erreur classement pays: $e');
      return LeaderboardResult(entries: []);
    }
  }

  Future<LeaderboardResult> getWorldLeaderboard() async {
    try {
      final blocked = await _getBlockedUserIds();
      final snap = await _db
          .collection('public_profiles')
          .where('privacyWorld', isEqualTo: true)
          .orderBy('rank_score', descending: true)
          .limit(100)
          .get();
      final entries = snap.docs
          .where((d) => !blocked.contains(d.id))
          .map((d) => RankingEntry.fromFirestore(d))
          .toList();
      return await _attachMyRank(entries);
    } catch (e) {
      debugPrint('Erreur classement monde: $e');
      return LeaderboardResult(entries: []);
    }
  }

  Future<LeaderboardResult> _attachMyRank(List<RankingEntry> entries, {String? countryCode}) async {
    final myIndex = entries.indexWhere((e) => e.uid == userId);
    if (myIndex >= 0) {
      return LeaderboardResult(
          entries: entries, me: entries[myIndex], myRank: myIndex + 1);
    }
    RankingEntry? me;
    int? rank;
    try {
      final myDoc = await _db.collection('public_profiles').doc(userId).get();
      if (myDoc.exists && myDoc.data()?['privacyWorld'] == true) {
        me = RankingEntry.fromFirestore(myDoc);
        // Si classement pays et mon pays est différent, ne pas calculer un rang mondial erroné
        if (countryCode != null && me.countryCode.toUpperCase() != countryCode.toUpperCase()) {
          return LeaderboardResult(entries: entries, me: me, myRank: null);
        }
        Query<Map<String, dynamic>> query = _db
            .collection('public_profiles')
            .where('privacyWorld', isEqualTo: true);
        if (countryCode != null) {
          query = query.where('countryCode', isEqualTo: countryCode);
        }
        final countSnap = await query
            .where('rank_score', isGreaterThan: me.score)
            .count()
            .get();
        rank = (countSnap.count ?? 0) + 1;
      }
    } catch (e) {
      debugPrint('Erreur calcul rang: $e');
    }
    return LeaderboardResult(entries: entries, me: me, myRank: rank);
  }

  Future<RankingEntry?> getPublicProfile(String uid) async {
    try {
      final blocked = await _getBlockedUserIds();
      if (blocked.contains(uid)) return null;
      final doc = await _db.collection('public_profiles').doc(uid).get();
      if (!doc.exists) return null;
      final d = doc.data() ?? {};
      final isPublic =
          (d['privacyFriends'] == true) || (d['privacyWorld'] == true) || uid == userId;
      if (!isPublic) return null;
      return RankingEntry.fromFirestore(doc);
    } catch (e) {
      debugPrint('Erreur profil public: $e');
      return null;
    }
  }
}
