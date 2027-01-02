import 'dart:ui';
import '../l10n/app_localizations.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'app_version_guard.dart';
import 'notification_service.dart';
import 'long_term_memory_service.dart';

class SocialFriend {
  final String uid;
  final String displayName;
  final double currentSteps;
  final double targetSteps;
  final double caloriesBurned;
  final double currentWeight;
  final DateTime lastActive;

  SocialFriend({
    required this.uid,
    required this.displayName,
    required this.currentSteps,
    required this.targetSteps,
    required this.caloriesBurned,
    required this.currentWeight,
    required this.lastActive,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is SocialFriend && other.uid == uid);

  @override
  int get hashCode => uid.hashCode;

  factory SocialFriend.fromFirestore(Map<String, dynamic> data, String id) {
    return SocialFriend(
      uid: id,
      displayName: data['displayName'] ?? data['name'] ?? 'Ami NutriZen',
      currentSteps:
          ((data['rank_steps'] ?? data['currentSteps']) ?? 0).toDouble(),
      targetSteps: (data['targetSteps'] ?? 10000).toDouble(),
      caloriesBurned:
          ((data['rank_weeklyKcal'] ?? data['caloriesBurned']) ?? 0).toDouble(),
      currentWeight:
          ((data['rank_currentWeight'] ?? data['currentWeight']) ?? 70.0)
              .toDouble(),
      lastActive:
          (data['rank_lastActive'] ?? data['lastActive']) is Timestamp
              ? ((data['rank_lastActive'] ?? data['lastActive']) as Timestamp)
                  .toDate()
              : DateTime.now(),
    );
  }
}

enum ChallengeType { steps, calories, water, fasting }

extension ChallengeTypeExt on ChallengeType {
  String get typeLabel {
    switch (this) {
      case ChallengeType.steps:
        return 'Pas 🚶';
      case ChallengeType.calories:
        return 'Calories 🔥';
      case ChallengeType.water:
        return 'Hydratation 💧';
      case ChallengeType.fasting:
        return 'Jeûne ⏱️';
    }
  }

  String localizedLabel(AppLocalizations l10n) {
    switch (this) {
      case ChallengeType.steps:
        return '${l10n.unitSteps} 🚶';
      case ChallengeType.calories:
        return '${l10n.calories} 🔥';
      case ChallengeType.water:
        return '${l10n.publicProfileHydration} 💧';
      case ChallengeType.fasting:
        return '${l10n.fasting} ⏱️';
    }
  }

  String localizedUnit(AppLocalizations l10n) {
    switch (this) {
      case ChallengeType.steps:
        return l10n.unitSteps;
      case ChallengeType.calories:
        return 'kcal';
      case ChallengeType.water:
        return 'ml';
      case ChallengeType.fasting:
        return l10n.unitHours;
    }
  }

  String get unit {
    switch (this) {
      case ChallengeType.steps:
        return 'pas';
      case ChallengeType.calories:
        return 'kcal';
      case ChallengeType.water:
        return 'ml';
      case ChallengeType.fasting:
        return 'heures';
    }
  }
}

enum ChallengeStatus { pending, active, finished, declined }

class SocialChallenge {
  final String id;
  final String creatorUid;
  final String creatorName;
  final String opponentUid;
  final String opponentName;
  final ChallengeType type;
  final double targetValue;
  final DateTime startDate;
  final DateTime endDate;
  ChallengeStatus status;
  final String wager;
  double creatorScore;
  double opponentScore;
  String? winnerUid;

  SocialChallenge({
    required this.id,
    required this.creatorUid,
    required this.creatorName,
    required this.opponentUid,
    required this.opponentName,
    required this.type,
    required this.targetValue,
    required this.startDate,
    required this.endDate,
    required this.status,
    required this.wager,
    this.creatorScore = 0.0,
    this.opponentScore = 0.0,
    this.winnerUid,
  });

  String get unit => type.unit;

  String localizedUnit(AppLocalizations l10n) => type.localizedUnit(l10n);

  String localizedLabel(AppLocalizations l10n) => type.localizedLabel(l10n);

  String get typeLabel {
    switch (type) {
      case ChallengeType.steps:
        return 'Pas 🚶';
      case ChallengeType.calories:
        return 'Calories 🔥';
      case ChallengeType.water:
        return 'Hydratation 💧';
      case ChallengeType.fasting:
        return 'Jeûne ⏱️';
    }
  }

  factory SocialChallenge.fromFirestore(Map<String, dynamic> data, String id) {
    return SocialChallenge(
      id: id,
      creatorUid: data['creatorUid'] ?? '',
      creatorName: data['creatorName'] ?? 'Créateur',
      opponentUid: data['opponentUid'] ?? '',
      opponentName: data['opponentName'] ?? 'Adversaire',
      type: ChallengeType.values.firstWhere(
        (e) => e.name == data['type'],
        orElse: () => ChallengeType.steps,
      ),
      targetValue: (data['targetValue'] ?? 0.0).toDouble(),
      startDate: (data['startDate'] as Timestamp?)?.toDate() ?? DateTime.now(),
      endDate: (data['endDate'] as Timestamp?)?.toDate() ?? DateTime.now(),
      status: ChallengeStatus.values.firstWhere(
        (e) => e.name == data['status'],
        orElse: () => ChallengeStatus.pending,
      ),
      wager: data['wager'] ?? '',
      creatorScore: (data['creatorScore'] ?? 0.0).toDouble(),
      opponentScore: (data['opponentScore'] ?? 0.0).toDouble(),
      winnerUid: data['winnerUid'],
    );
  }
}

class FriendRequest {
  final String id;
  final String fromUid;
  final String fromName;
  final String toUid;
  final String toName;
  final String status;
  final DateTime createdAt;

  FriendRequest({
    required this.id,
    required this.fromUid,
    required this.fromName,
    required this.toUid,
    required this.toName,
    required this.status,
    required this.createdAt,
  });

  factory FriendRequest.fromFirestore(Map<String, dynamic> data, String id) {
    return FriendRequest(
      id: id,
      fromUid: (data['fromUid'] ?? '').toString(),
      fromName: (data['fromName'] ?? 'Utilisateur NutriZen').toString(),
      toUid: (data['toUid'] ?? '').toString(),
      toName: (data['toName'] ?? 'Utilisateur NutriZen').toString(),
      status: (data['status'] ?? 'pending').toString(),
      createdAt:
          data['createdAt'] is Timestamp
              ? (data['createdAt'] as Timestamp).toDate()
              : DateTime.now(),
    );
  }
}

class FriendActivityFeed {
  final String id;
  final String friendId;
  final String friendName;
  final String badgeTitle;
  final String description;
  final DateTime timestamp;
  int likesCount;
  bool isLiked;

  FriendActivityFeed({
    required this.id,
    this.friendId = '',
    required this.friendName,
    required this.badgeTitle,
    required this.description,
    required this.timestamp,
    this.likesCount = 0,
    this.isLiked = false,
  });
}

class SocialService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseFunctions _functions = FirebaseFunctions.instance;
  final NotificationService _notificationService;
  final LongTermMemoryService _memoryService;
  final String userId;

  SocialService({
    required this.userId,
    NotificationService? notificationService,
    LongTermMemoryService? memoryService,
  }) : _notificationService = notificationService ?? NotificationService(),
       _memoryService = memoryService ?? LongTermMemoryService();

  AppLocalizations _resolveL10n() {
    return lookupAppLocalizations(
      AppLocalizations.supportedLocales.firstWhere(
        (l) =>
            l.languageCode == PlatformDispatcher.instance.locale.languageCode,
        orElse: () => const Locale('en'),
      ),
    );
  }

  Future<Set<String>> getBlockedUserIds() async {
    if (userId.isEmpty) return {};
    try {
      final snap =
          await _db.collection('users').doc(userId).collection('blocked').get();
      return snap.docs.map((d) => d.id).toSet();
    } catch (_) {
      return {};
    }
  }

  Future<List<Map<String, String>>> getBlockedUsers() async {
    if (userId.isEmpty) return [];
    try {
      final snap =
          await _db.collection('users').doc(userId).collection('blocked').get();
      final fallbackName = _resolveL10n().socialDefaultFriendName;
      return snap.docs.map((d) {
        final data = d.data();
        final name = (data['displayName'] ?? '').toString().trim();
        return {
          'uid': d.id,
          'displayName': name.isNotEmpty ? name : fallbackName,
        };
      }).toList();
    } catch (e) {
      debugPrint('Erreur chargement utilisateurs bloqués: $e');
      return [];
    }
  }

  Future<void> unblockUser(String targetUid) async {
    if (userId.isEmpty || targetUid.isEmpty) return;
    await _db
        .collection('users')
        .doc(userId)
        .collection('blocked')
        .doc(targetUid)
        .delete();
  }

  Future<void> removeFriend(String friendUid) async {
    if (userId.isEmpty || friendUid.isEmpty) return;
    try {
      await _functions.httpsCallable('removeFriend').call({
        'friendUid': friendUid,
        'clientBuildNumber': CURRENT_APP_BUILD_NUMBER,
      });
    } catch (e) {
      GlobalSecurityHandler.handleFunctionsError(e);
      debugPrint("Erreur removeFriend Cloud Function, fallback local: $e");
      await _db
          .collection('users')
          .doc(userId)
          .collection('friends')
          .doc(friendUid)
          .delete();
    }
  }

  Future<void> blockUser(String targetUid, {String displayName = ''}) async {
    if (userId.isEmpty || targetUid.isEmpty) return;
    await _db
        .collection('users')
        .doc(userId)
        .collection('blocked')
        .doc(targetUid)
        .set({
          'blockedAt': FieldValue.serverTimestamp(),
          if (displayName.isNotEmpty) 'displayName': displayName,
        });
    // Retirer également des amis
    await removeFriend(targetUid);
    // Décliner les duels actifs ou en attente avec l'utilisateur bloqué
    try {
      final asCreator =
          await _db
              .collection('challenges')
              .where('creatorUid', isEqualTo: userId)
              .where('opponentUid', isEqualTo: targetUid)
              .get();
      final asOpponent =
          await _db
              .collection('challenges')
              .where('creatorUid', isEqualTo: targetUid)
              .where('opponentUid', isEqualTo: userId)
              .get();
      for (final doc in [...asCreator.docs, ...asOpponent.docs]) {
        final status = doc.data()['status'];
        if (status == 'pending' || status == 'active') {
          await doc.reference.update({'status': ChallengeStatus.declined.name});
        }
      }
    } catch (e) {
      debugPrint('Nettoyage duels après blocage: $e');
    }
  }

  /// Envoie une demande d'ami (avec acceptation/refus requis côté destinataire)
  Future<Map<String, dynamic>> sendFriendRequest(String pseudoOrEmail) async {
    final query = pseudoOrEmail.trim();
    if (userId.isEmpty || query.isEmpty) {
      return {'success': false, 'status': 'invalid', 'message': 'Veuillez saisir un pseudo ou un e-mail.'};
    }
    try {
      final res = await _functions.httpsCallable('sendFriendRequest').call({
        'query': query,
        'clientBuildNumber': CURRENT_APP_BUILD_NUMBER,
      });
      if (res.data is Map) {
        return Map<String, dynamic>.from(res.data);
      }
      return {'success': false, 'status': 'error', 'message': 'Réponse invalide du serveur.'};
    } catch (e) {
      GlobalSecurityHandler.handleFunctionsError(e);
      debugPrint("Erreur envoi demande d'ami: $e");
      return {'success': false, 'status': 'error', 'message': 'Impossible d\'envoyer la demande d\'ami.'};
    }
  }

  /// Compatibilité : redirige vers sendFriendRequest
  Future<bool> addFriend(String pseudoOrEmail) async {
    final res = await sendFriendRequest(pseudoOrEmail);
    return res['success'] == true;
  }

  /// Récupère les demandes d'amis reçues en attente
  Future<List<FriendRequest>> getIncomingFriendRequests() async {
    if (userId.isEmpty) return [];
    try {
      final snap =
          await _db
              .collection('friend_requests')
              .where('toUid', isEqualTo: userId)
              .where('status', isEqualTo: 'pending')
              .get();
      final list =
          snap.docs
              .map((d) => FriendRequest.fromFirestore(d.data(), d.id))
              .toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    } catch (e) {
      debugPrint("Erreur chargement demandes d'amis reçues: $e");
      return [];
    }
  }

  /// Récupère les demandes d'amis envoyées en attente
  Future<List<FriendRequest>> getOutgoingFriendRequests() async {
    if (userId.isEmpty) return [];
    try {
      final snap =
          await _db
              .collection('friend_requests')
              .where('fromUid', isEqualTo: userId)
              .where('status', isEqualTo: 'pending')
              .get();
      final list =
          snap.docs
              .map((d) => FriendRequest.fromFirestore(d.data(), d.id))
              .toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    } catch (e) {
      debugPrint("Erreur chargement demandes d'amis envoyées: $e");
      return [];
    }
  }

  Future<bool> respondFriendRequest(String requestId, {required bool accept}) async {
    if (userId.isEmpty || requestId.isEmpty) return false;
    try {
      final res = await _functions.httpsCallable('respondFriendRequest').call({
        'requestId': requestId,
        'action': accept ? 'accept' : 'decline',
        'clientBuildNumber': CURRENT_APP_BUILD_NUMBER,
      });
      return res.data is Map && res.data['success'] == true;
    } catch (e) {
      GlobalSecurityHandler.handleFunctionsError(e);
      debugPrint("Erreur réponse demande d'ami: $e");
      return false;
    }
  }

  Future<bool> cancelFriendRequest(String requestId) async {
    if (userId.isEmpty || requestId.isEmpty) return false;
    try {
      final res = await _functions.httpsCallable('respondFriendRequest').call({
        'requestId': requestId,
        'action': 'cancel',
        'clientBuildNumber': CURRENT_APP_BUILD_NUMBER,
      });
      return res.data is Map && res.data['success'] == true;
    } catch (e) {
      GlobalSecurityHandler.handleFunctionsError(e);
      debugPrint("Erreur annulation demande d'ami: $e");
      return false;
    }
  }

  /// Récupère la liste des amis depuis public_profiles en filtrant les utilisateurs bloqués (Points 6, 64, 65)
  Future<List<SocialFriend>> getFriends() async {
    if (userId.isEmpty) return [];
    try {
      final blocked = await getBlockedUserIds();
      final snapshot =
          await _db.collection('users').doc(userId).collection('friends').get();
      if (snapshot.docs.isEmpty) return [];

      final friendDocsMap = {
        for (var d in snapshot.docs)
          if (!blocked.contains(d.id)) d.id: d.data(),
      };
      final friendIds = friendDocsMap.keys.toList();
      if (friendIds.isEmpty) return [];

      final List<SocialFriend> friends = [];
      final defaultFriendName = _resolveL10n().socialDefaultFriendName;
      for (var i = 0; i < friendIds.length; i += 30) {
        final chunk = friendIds.sublist(
          i,
          i + 30 > friendIds.length ? friendIds.length : i + 30,
        );
        final foundIds = <String>{};
        try {
          // Filtre explicite privacyFriends == true pour respecter les règles Firestore
          final pubQuery =
              await _db
                  .collection('public_profiles')
                  .where(FieldPath.documentId, whereIn: chunk)
                  .where('privacyFriends', isEqualTo: true)
                  .get();

          for (var doc in pubQuery.docs) {
            foundIds.add(doc.id);
            friends.add(SocialFriend.fromFirestore(doc.data(), doc.id));
          }
        } catch (e) {
          debugPrint("Fallback amis privés (chunk): $e");
        }
        // Fallback pour les amis qui n'ont pas activé le partage ou sans public_profile
        for (final id in chunk) {
          if (!foundIds.contains(id)) {
            friends.add(
              SocialFriend(
                uid: id,
                displayName:
                    (friendDocsMap[id]?['displayName'] ?? defaultFriendName)
                        .toString(),
                currentSteps: 0,
                targetSteps: 10000,
                caloriesBurned: 0,
                currentWeight: 70.0,
                lastActive: DateTime.now(),
              ),
            );
          }
        }
      }
      return friends;
    } catch (e) {
      debugPrint("Erreur chargement amis: $e");
      return [];
    }
  }

  Future<String?> createDuel({
    required String opponentUid,
    required String opponentName,
    required ChallengeType type,
    required double targetValue,
    required DateTime startDate,
    required DateTime endDate,
    required String wager,
  }) async {
    if (userId.isEmpty || opponentUid.isEmpty) return null;
    try {
      final blocked = await getBlockedUserIds();
      if (blocked.contains(opponentUid)) return null;

      final pubDoc = await _db.collection('public_profiles').doc(userId).get();
      final userDoc = await _db.collection('users').doc(userId).get();
      final creatorName =
          pubDoc.data()?['displayName'] ??
          userDoc.data()?['displayName'] ??
          userDoc.data()?['firstName'] ??
          'Moi';

      final docRef = await _db.collection('challenges').add({
        'creatorUid': userId,
        'creatorName': creatorName,
        'opponentUid': opponentUid,
        'opponentName': opponentName,
        'type': type.name,
        'targetValue': targetValue,
        'startDate': Timestamp.fromDate(startDate),
        'endDate': Timestamp.fromDate(endDate),
        'status': ChallengeStatus.pending.name,
        'wager': wager,
        'creatorScore': 0.0,
        'opponentScore': 0.0,
        'winnerUid': null,
        'createdAt': FieldValue.serverTimestamp(),
      });

      final notificationId = 10000 + (docRef.id.hashCode.abs() % 80000);
      final l10n = lookupAppLocalizations(
        AppLocalizations.supportedLocales.firstWhere(
          (l) =>
              l.languageCode == PlatformDispatcher.instance.locale.languageCode,
          orElse: () => const Locale('en'),
        ),
      );
      await _notificationService.showInstantNotification(
        id: notificationId,
        title: l10n.notifDuelCreatedTitle,
        body: l10n.notifDuelCreatedBody(
          opponentName,
          type.localizedLabel(l10n),
        ),
        channelId: NotificationService.channelSocialId,
      );

      return docRef.id;
    } catch (e) {
      debugPrint("Erreur création duel: $e");
      return null;
    }
  }

  Future<void> acceptDuel(String challengeId) async {
    try {
      final docRef = _db.collection('challenges').doc(challengeId);
      final snap = await docRef.get();
      final now = DateTime.now();
      Duration originalDuration = const Duration(days: 7);
      if (snap.exists) {
        final data = snap.data() ?? {};
        final oldStart = (data['startDate'] as Timestamp?)?.toDate();
        final oldEnd = (data['endDate'] as Timestamp?)?.toDate();
        if (oldStart != null && oldEnd != null && oldEnd.isAfter(oldStart)) {
          originalDuration = oldEnd.difference(oldStart);
        }
      }
      await docRef.update({
        'status': ChallengeStatus.active.name,
        'startDate': Timestamp.fromDate(now),
        'endDate': Timestamp.fromDate(now.add(originalDuration)),
      });

      final l10n = _resolveL10n();
      await _notificationService.showInstantNotification(
        id: 10000 + (challengeId.hashCode.abs() % 80000),
        title: l10n.notifDuelAcceptedTitle,
        body: l10n.notifDuelAcceptedBody,
        channelId: NotificationService.channelSocialId,
      );
    } catch (e) {
      debugPrint("Erreur acceptation duel: $e");
    }
  }

  Future<void> declineDuel(String challengeId) async {
    try {
      await _db.collection('challenges').doc(challengeId).update({
        'status': ChallengeStatus.declined.name,
      });
    } catch (e) {
      debugPrint("Erreur refus duel: $e");
    }
  }

  Future<void> cancelDuel(String challengeId) async {
    try {
      await _db.collection('challenges').doc(challengeId).delete();
    } catch (e) {
      debugPrint("Erreur annulation duel: $e");
    }
  }

  /// Récupère mes duels et délègue l'évaluation des duels actifs au serveur (Points 4, 5, 6, 68, 69)
  Future<List<SocialChallenge>> getMyDuels() async {
    if (userId.isEmpty) return [];
    try {
      final blocked = await getBlockedUserIds();
      final snapCreator =
          await _db
              .collection('challenges')
              .where('creatorUid', isEqualTo: userId)
              .get();
      final snapOpponent =
          await _db
              .collection('challenges')
              .where('opponentUid', isEqualTo: userId)
              .get();

      final Map<String, DocumentSnapshot<Map<String, dynamic>>> allDocs = {};
      for (var doc in snapCreator.docs) {
        allDocs[doc.id] = doc;
      }
      for (var doc in snapOpponent.docs) {
        allDocs[doc.id] = doc;
      }

      final List<SocialChallenge> challenges = [];
      for (var entry in allDocs.entries) {
        final challenge = SocialChallenge.fromFirestore(
          entry.value.data()!,
          entry.value.id,
        );
        final otherUid =
            challenge.creatorUid == userId
                ? challenge.opponentUid
                : challenge.creatorUid;
        if (challenge.status != ChallengeStatus.declined &&
            !blocked.contains(otherUid)) {
          challenges.add(challenge);
        }
      }

      await Future.wait(
        challenges.map((challenge) async {
          if (challenge.status == ChallengeStatus.active) {
            try {
              final res = await _functions.httpsCallable('evaluateDuel').call({
                'challengeId': challenge.id,
                'clientBuildNumber': CURRENT_APP_BUILD_NUMBER,
              });
              final data = res.data;
              if (data is Map) {
                challenge.creatorScore =
                    (data['creatorScore'] as num?)?.toDouble() ??
                    challenge.creatorScore;
                challenge.opponentScore =
                    (data['opponentScore'] as num?)?.toDouble() ??
                    challenge.opponentScore;
                if (data['status'] == 'finished') {
                  challenge.status = ChallengeStatus.finished;
                  challenge.winnerUid = data['winnerUid']?.toString();
                }
              }
            } catch (e) {
              GlobalSecurityHandler.handleFunctionsError(e);
              debugPrint("Erreur évaluation duel ${challenge.id}: $e");
            }
          }
        }),
      );

      challenges.sort((a, b) => b.startDate.compareTo(a.startDate));
      return challenges;
    } catch (e) {
      debugPrint("Erreur chargement mes duels: $e");
      return [];
    }
  }

  /// Récupère le fil d'actualité des amis (filtre bloqués + vérifie isLiked réel) (Points 6 & 67)
  Future<List<FriendActivityFeed>> getFriendActivityFeed() async {
    if (userId.isEmpty) return [];
    try {
      final blocked = await getBlockedUserIds();
      final friendsSnap =
          await _db.collection('users').doc(userId).collection('friends').get();
      final friendIds =
          friendsSnap.docs
              .map((d) => d.id)
              .where((id) => !blocked.contains(id))
              .toList();

      if (friendIds.isEmpty) return [];

      final feedQuery =
          await _db
              .collection('social_feed')
              .where('userId', whereIn: friendIds.take(30).toList())
              .orderBy('timestamp', descending: true)
              .limit(20)
              .get();

      final items = await Future.wait(
        feedQuery.docs.map((doc) async {
          final data = doc.data();
          bool liked = false;
          try {
            final likeDoc =
                await doc.reference.collection('likes').doc(userId).get();
            liked = likeDoc.exists;
          } catch (_) {}

          return FriendActivityFeed(
            id: doc.id,
            friendId: data['userId'] ?? '',
            friendName: data['displayName'] ?? 'Ami',
            badgeTitle: data['badgeTitle'] ?? 'Succès',
            description: data['description'] ?? '',
            timestamp:
                (data['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now(),
            likesCount: (data['likesCount'] as num?)?.toInt() ?? 0,
            isLiked: liked,
          );
        }),
      );

      return items;
    } catch (e) {
      debugPrint("Erreur chargement feed: $e");
      return [];
    }
  }

  Future<void> publishSuccessActivity(
    String badgeTitle,
    String description,
  ) async {
    if (userId.isEmpty) return;
    try {
      final pubDoc = await _db.collection('public_profiles').doc(userId).get();
      final userDoc = await _db.collection('users').doc(userId).get();
      final displayName =
          pubDoc.data()?['displayName'] ??
          userDoc.data()?['displayName'] ??
          userDoc.data()?['firstName'] ??
          'Moi';

      await _db.collection('social_feed').add({
        'userId': userId,
        'displayName': displayName,
        'badgeTitle': badgeTitle,
        'description': description,
        'timestamp': FieldValue.serverTimestamp(),
        'likesCount': 0,
      });
    } catch (e) {
      debugPrint("Erreur publication succès: $e");
    }
  }

  Future<void> checkFriendsInactivity({
    List<SocialFriend>? cachedFriends,
  }) async {
    final friends = cachedFriends ?? await getFriends();
    final now = DateTime.now();
    final l10n = _resolveL10n();
    for (var friend in friends) {
      final daysInactive = now.difference(friend.lastActive).inDays;
      if (daysInactive >= 3) {
        final bool alreadyNotified = await _memoryService
            .hasReceivedAdviceRecently(
              'friend_inactivity_${friend.uid}',
              thresholdHours: 72,
            );
        if (!alreadyNotified) {
          final notificationId = 10000 + ('friend_${friend.uid}'.hashCode.abs() % 80000);
          await _notificationService.showInstantNotification(
            id: notificationId,
            title: l10n.socialProactiveTitle,
            body: l10n.socialProactiveBody(friend.displayName),
            channelId: NotificationService.channelSocialId,
          );
          await _memoryService.recordAdvice('friend_inactivity_${friend.uid}');
        }
      }
    }
  }

  /// Like/Unlike atomique par utilisateur via Cloud Function (Points 5 & 67)
  Future<Map<String, dynamic>?> toggleLikeOnFeed(
    String feedId,
    bool isCurrentlyLiked,
  ) async {
    try {
      final res = await _functions.httpsCallable('toggleFeedLike').call({
        'feedId': feedId,
        'clientBuildNumber': CURRENT_APP_BUILD_NUMBER,
      });
      if (res.data is Map) {
        return Map<String, dynamic>.from(res.data);
      }
    } catch (e) {
      GlobalSecurityHandler.handleFunctionsError(e);
      debugPrint("Erreur like/unlike: $e");
    }
    return null;
  }

  /// Envoie de la force (FCM Push au destinataire + confirmation locale) (Point 66)
  Future<bool> sendEncouragement(String friendUid, String friendName) async {
    bool sent = false;
    try {
      final res = await _functions.httpsCallable('sendEncouragementPush').call({
        'friendUid': friendUid,
        'clientBuildNumber': CURRENT_APP_BUILD_NUMBER,
      });
      if (res.data is Map) {
        sent = res.data['sent'] != false;
      } else {
        sent = true;
      }
    } catch (e) {
      GlobalSecurityHandler.handleFunctionsError(e);
      debugPrint("Erreur envoi push encouragement: $e");
      return false;
    }

    if (!sent) return false;

    final notificationId =
        10000 +
        ('enc_${friendUid}_${DateTime.now().millisecondsSinceEpoch}'.hashCode
                .abs() %
            80000);
    final l10n = _resolveL10n();
    await _notificationService.showInstantNotification(
      id: notificationId,
      title: l10n.notifEncouragementSentTitle,
      body: l10n.notifEncouragementSentBody(friendName),
      channelId: NotificationService.channelSocialId,
    );
    return true;
  }
}
