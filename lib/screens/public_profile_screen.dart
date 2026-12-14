// File: screens/public_profile_screen.dart
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../l10n/app_localizations.dart';
import '../models/ranking_models.dart';
import '../services/ranking_service.dart';
import 'widgets/evolution_arrow.dart';

class PublicUserProfileScreen extends StatefulWidget {
  final String uid;
  final String myUid;
  final RankingService rankingService;

  const PublicUserProfileScreen({
    super.key,
    required this.uid,
    required this.myUid,
    required this.rankingService,
  });

  @override
  State<PublicUserProfileScreen> createState() => _PublicUserProfileScreenState();
}

class _PublicUserProfileScreenState extends State<PublicUserProfileScreen> {
  RankingEntry? _profile;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final data = await widget.rankingService.getPublicProfile(widget.uid);
    if (mounted) {
      setState(() {
        _profile = data;
        _loading = false;
      });
    }
  }

  String _localizedRankTitle(int level, AppLocalizations l10n) {
    switch (level) {
      case 1:
        return l10n.rankRecruit;
      case 2:
        return l10n.rankBeginner;
      case 3:
        return l10n.rankRegular;
      case 4:
        return l10n.rankAthlete;
      case 5:
        return l10n.rankChampion;
      case 6:
        return l10n.rankElite;
      default:
        return l10n.rankLegend;
    }
  }

  String _localizedGoalType(String type, AppLocalizations l10n) {
    switch (type) {
      case 'lose':
        return l10n.goalLose;
      case 'gain':
        return l10n.goalGain;
      default:
        return l10n.goalMaintain;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isMe = widget.uid == widget.myUid;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.publicProfileTitle),
        actions: [
          if (!isMe)
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert),
              tooltip: l10n.publicProfileModeration,
              onSelected: (val) {
                if (val == 'report') {
                  _showReportDialog();
                } else if (val == 'block') {
                  _showBlockDialog();
                }
              },
              itemBuilder: (ctx) => [
                PopupMenuItem(
                  value: 'report',
                  child: ListTile(
                    leading: const Icon(Icons.flag_outlined, color: Colors.orange),
                    title: Text(l10n.report),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                PopupMenuItem(
                  value: 'block',
                  child: ListTile(
                    leading: const Icon(Icons.block, color: Colors.red),
                    title: Text(l10n.block),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ],
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _profile == null
              ? _buildLockedProfile()
              : _buildContent(),
    );
  }

  void _showReportDialog() {
    final l10n = AppLocalizations.of(context)!;
    final List<String> reasons = [
      l10n.moderationReasonInappropriate,
      l10n.moderationReasonIndecent,
      l10n.moderationReasonHarassment,
      l10n.moderationReasonSpam,
      l10n.moderationReasonOther,
    ];
    String selectedReason = reasons.first;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.flag, color: Colors.orange),
              const SizedBox(width: 8),
              Flexible(child: Text(l10n.moderationReportUserTitle)),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.moderationEulaNotice,
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
              const SizedBox(height: 12),
              Text(l10n.moderationReasonLabel, style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: selectedReason,
                isExpanded: true,
                items: reasons.map((r) => DropdownMenuItem(value: r, child: Text(r, style: const TextStyle(fontSize: 13)))).toList(),
                onChanged: (val) {
                  if (val != null) setDialogState(() => selectedReason = val);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(l10n.cancel),
            ),
            ElevatedButton(
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(this.context);
                Navigator.pop(ctx);
                try {
                  await FirebaseFirestore.instance.collection('reports').add({
                    'reportedUid': widget.uid,
                    'reporterUid': widget.myUid,
                    'reason': selectedReason,
                    'reportedName': _profile?.displayName ?? 'Inconnu',
                    'timestamp': FieldValue.serverTimestamp(),
                    'status': 'pending',
                  });
                  if (mounted) {
                    messenger.showSnackBar(
                      SnackBar(
                        content: Text(l10n.moderationReportSent),
                        backgroundColor: Colors.green,
                      ),
                    );
                  }
                } catch (e) {
                  if (mounted) {
                    messenger.showSnackBar(
                      SnackBar(content: Text(l10n.commonErrorWithDetails('$e')), backgroundColor: Colors.red),
                    );
                  }
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: Colors.orange, foregroundColor: Colors.white),
              child: Text(l10n.moderationSendReport),
            ),
          ],
        ),
      ),
    );
  }

  void _showBlockDialog() {
    final l10n = AppLocalizations.of(context)!;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.block, color: Colors.red),
            const SizedBox(width: 8),
            Flexible(child: Text(l10n.moderationBlockUserTitle)),
          ],
        ),
        content: Text(l10n.moderationBlockUserDesc),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.cancel),
          ),
          ElevatedButton(
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(this.context);
              final navigator = Navigator.of(this.context);
              Navigator.pop(ctx);
              try {
                final userRef = FirebaseFirestore.instance.collection('users').doc(widget.myUid);
                await userRef
                    .collection('blocked')
                    .doc(widget.uid)
                    .set({
                  'blockedAt': FieldValue.serverTimestamp(),
                  'displayName': _profile?.displayName ?? '',
                });
                await userRef.collection('friends').doc(widget.uid).delete();
                if (mounted) {
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text(l10n.moderationUserBlocked),
                      backgroundColor: Colors.grey,
                    ),
                  );
                  navigator.pop();
                }
              } catch (e) {
                if (mounted) {
                  messenger.showSnackBar(
                    SnackBar(content: Text(l10n.commonErrorWithDetails('$e')), backgroundColor: Colors.red),
                  );
                }
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            child: Text(l10n.block),
          ),
        ],
      ),
    );
  }

  Widget _buildLockedProfile() {
    final l10n = AppLocalizations.of(context)!;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.lock_rounded, size: 64, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            Text(l10n.publicProfilePrivateTitle,
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text(
              l10n.publicProfilePrivateDesc,
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade600),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent() {
    final l10n = AppLocalizations.of(context)!;
    final p = _profile!;
    final level = RankLevel.fromScore(p.score);
    final isMe = widget.uid == widget.myUid;
    final initials = p.displayName.trim().isNotEmpty
        ? p.displayName.trim()[0].toUpperCase()
        : 'N';

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        // ═══════════ EN-TÊTE ═══════════
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Theme.of(context).primaryColor,
                Theme.of(context).colorScheme.secondary,
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Column(
            children: [
              CircleAvatar(
                radius: 42,
                backgroundColor: Colors.white24,
                child: Text(initials,
                    style: const TextStyle(
                        fontSize: 36,
                        fontWeight: FontWeight.bold,
                        color: Colors.white)),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                      child: Text(p.displayName,
                          style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: Colors.white),
                          overflow: TextOverflow.ellipsis)),
                  const SizedBox(width: 8),
                  Text(p.countryCode.flagEmoji,
                      style: const TextStyle(fontSize: 22)),
                  if (isMe) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                          color: Colors.white24,
                          borderRadius: BorderRadius.circular(10)),
                      child: Text(l10n.commonMe,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.bold)),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 4),
              Text(
                  '${Countries.nameOf(p.countryCode)} • ${level.emoji} ${_localizedRankTitle(level.level, l10n)}',
                  style: const TextStyle(color: Colors.white70)),
              const SizedBox(height: 16),
              // Score global avec flèche d'évolution
              ScoreBadge(score: p.score, evolution: p.scoreEvolution),
            ],
          ),
        ),

        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ═══════════ ÉVOLUTIONS ═══════════
              Text(l10n.publicProfileEvolutionsTitle,
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      _evolutionRow(l10n.publicProfileGlobalScore, Icons.stars,
                          p.scoreEvolution, false),
                      const Divider(),
                      _evolutionRow(l10n.weight, Icons.monitor_weight,
                          p.weightEvolution, p.goalType == 'lose'),
                      const Divider(),
                      _evolutionRow(l10n.commonActivity, Icons.directions_run,
                          p.activityEvolution, false),
                      const Divider(),
                      _evolutionRow(l10n.commonNutrition, Icons.restaurant,
                          p.nutritionEvolution, false),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // ═══════════ STATISTIQUES ═══════════
              Text(l10n.publicProfileStatsTitle,
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                    child: _statCard(l10n.streak, l10n.publicProfileDaysCount(p.streak),
                        Icons.local_fire_department, Colors.orange)),
                const SizedBox(width: 8),
                Expanded(
                    child: _statCard(l10n.badges, '${p.badgesUnlocked}',
                        Icons.military_tech, Colors.deepPurple)),
              ]),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                    child: _statCard(l10n.publicProfileStepsDay, '${p.steps}',
                        Icons.directions_walk, Colors.blue)),
                const SizedBox(width: 8),
                Expanded(
                    child: _statCard(l10n.publicProfileAiUsed, '${p.aiAnalyses}',
                        Icons.smart_toy, Colors.purple)),
              ]),
              const SizedBox(height: 24),

              // ═══════════ PROGRESSION OBJECTIF ═══════════
              Text(l10n.publicProfileGoalProgress,
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.flag,
                              color: Theme.of(context).primaryColor),
                          const SizedBox(width: 8),
                          Text(_localizedGoalType(p.goalType, l10n),
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold)),
                          const Spacer(),
                          Text('${p.goalProgress.toStringAsFixed(0)} %',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Theme.of(context).primaryColor)),
                        ],
                      ),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                            value: (p.goalProgress / 100).clamp(0.0, 1.0),
                            minHeight: 10),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        p.weightDelta == 0
                            ? l10n.publicProfileNoWeightVariation
                            : l10n.publicProfileWeightVariation(
                                '${p.weightDelta > 0 ? '+' : ''}${p.weightDelta.toStringAsFixed(1)}'),
                        style: TextStyle(color: Colors.grey.shade700),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // ═══════════ HYDRATATION & JEÛNE ═══════════
              Row(children: [
                Expanded(
                    child: Card(
                  child: ListTile(
                    leading:
                        Icon(Icons.water_drop, color: Colors.blue.shade700),
                    title: Text(l10n.publicProfileHydration),
                    subtitle: Text(
                        l10n.publicProfileOfGoal(p.waterAdherence.toStringAsFixed(0))),
                  ),
                )),
                const SizedBox(width: 8),
                Expanded(
                    child: Card(
                  child: ListTile(
                    leading: Icon(Icons.timer, color: Colors.green.shade700),
                    title: Text(l10n.publicProfileFasts),
                    subtitle: Text(l10n.publicProfileSessionsCount(p.fastingSessions)),
                  ),
                )),
              ]),
              const SizedBox(height: 16),

              // ═══════════ DERNIÈRE ACTIVITÉ ═══════════
              Card(
                child: ListTile(
                  leading:
                      const Icon(Icons.access_time, color: Colors.blueGrey),
                  title: Text(l10n.publicProfileLastActivity),
                  trailing: Text(
                    DateFormat.yMMMd(Localizations.maybeLocaleOf(context)?.toString())
                        .add_Hm()
                        .format(p.lastActive),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ],
    );
  }

  Widget _evolutionRow(
      String label, IconData icon, Evolution? evolution, bool invertColors) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 20, color: Theme.of(context).primaryColor),
          const SizedBox(width: 10),
          Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
          const Spacer(),
          EvolutionArrow(
              evolution: evolution, fontSize: 13, invertColors: invertColors),
        ],
      ),
    );
  }

  Widget _statCard(String label, String value, IconData icon, Color color) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(height: 6),
            Text(value,
                style:
                    const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            Text(label,
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
          ],
        ),
      ),
    );
  }
}
