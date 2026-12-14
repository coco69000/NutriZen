import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../l10n/app_localizations.dart';
import '../services/social_service.dart';
import '../services/challenge_comparator.dart';
import '../services/ranking_service.dart';
import 'ranking_tab.dart';
import 'public_profile_screen.dart';

class SocialTab extends StatefulWidget {
  final SocialService socialService;
  final RankingService rankingService;
  final String myUid;
  final String myCountryCode;
  final bool friendsRankingVisible;
  final bool worldRankingVisible;
  final void Function(bool friends, bool world)? onRankingVisibilityChanged;
  final Future<void> Function()? onPublishRankingStats;
  final Future<void> Function()? onSocialActionCompleted;
  final double userCurrentSteps;
  final double userTargetSteps;
  final double userCaloriesBurned;
  final double userWeight;

  const SocialTab({
    super.key,
    required this.socialService,
    required this.rankingService,
    required this.myUid,
    required this.myCountryCode,
    this.friendsRankingVisible = false,
    this.worldRankingVisible = false,
    this.onRankingVisibilityChanged,
    this.onPublishRankingStats,
    this.onSocialActionCompleted,
    required this.userCurrentSteps,
    required this.userTargetSteps,
    this.userCaloriesBurned = 0.0,
    this.userWeight = 0.0,
  });

  @override
  State<SocialTab> createState() => _SocialTabState();
}

class _SocialTabState extends State<SocialTab>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<SocialFriend> _friends = [];
  List<SocialChallenge> _duels = [];
  List<FriendActivityFeed> _activityFeed = [];
  bool _isLoading = true;

  final TextEditingController _emailController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _loadSocialData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  String _getTimeAgo(DateTime timestamp) {
    final l10n = AppLocalizations.of(context)!;
    final difference = DateTime.now().difference(timestamp);
    if (difference.inMinutes < 1) return l10n.timeAgoJustNow;
    if (difference.inMinutes < 60) {
      return l10n.timeAgoMinutes('${difference.inMinutes}');
    }
    if (difference.inHours < 24) {
      return l10n.timeAgoHours('${difference.inHours}');
    }
    if (difference.inDays < 7) {
      return l10n.timeAgoDays('${difference.inDays}');
    }
    final locale = Localizations.maybeLocaleOf(context)?.toString();
    return DateFormat('d MMM', locale).format(timestamp);
  }

  Future<void> _loadSocialData() async {
    setState(() => _isLoading = true);
    final friends = await widget.socialService.getFriends();
    final duels = await widget.socialService.getMyDuels();
    final feed = await widget.socialService.getFriendActivityFeed();
    await widget.socialService.checkFriendsInactivity();

    if (mounted) {
      setState(() {
        _friends = friends;
        _duels = duels;
        _activityFeed = feed;
        _isLoading = false;
      });
    }
  }

  void _showAddFriendDialog() {
    final l10n = AppLocalizations.of(context)!;
    showDialog(
      context: context,
      builder:
          (ctx) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: Row(
              children: [
                Icon(Icons.person_add, color: Theme.of(context).primaryColor),
                const SizedBox(width: 10),
                Text(l10n.socialAddFriend),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.socialAddFriendDesc,
                  style: const TextStyle(fontSize: 13, color: Colors.grey),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _emailController,
                  decoration: InputDecoration(
                    labelText: l10n.socialUsernameLabel,
                    hintText: l10n.socialUsernameHint,
                    prefixIcon: const Icon(Icons.person_search),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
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
                  final query = _emailController.text.trim();
                  if (query.isNotEmpty) {
                    final success = await widget.socialService.addFriend(query);
                    if (ctx.mounted) {
                      Navigator.pop(ctx);
                      _emailController.clear();
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              success
                                  ? l10n.socialFriendAdded
                                  : l10n.socialUserNotFound,
                            ),
                            backgroundColor:
                                success ? Colors.green : Colors.red,
                          ),
                        );
                      }
                      if (success) {
                        widget.onSocialActionCompleted?.call();
                      }
                      _loadSocialData();
                    }
                  }
                },
                child: Text(l10n.commonAdd),
              ),
            ],
          ),
    );
  }

  void _showCreateDuelDialog({SocialFriend? preselectedFriend}) {
    final l10n = AppLocalizations.of(context)!;
    if (_friends.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.socialNoFriendsDesc),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    SocialFriend selectedFriend = preselectedFriend ?? _friends.first;
    ChallengeType selectedType = ChallengeType.steps;
    int durationDays = 3;
    final targetController = TextEditingController(text: '10000');
    final wagerController = TextEditingController(
      text: l10n.duelLoserPaysCoffee,
    );

    showDialog(
      context: context,
      builder:
          (ctx) => StatefulBuilder(
            builder: (context, setDialogState) {
              return AlertDialog(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                title: Row(
                  children: [
                    const Icon(Icons.sports_kabaddi, color: Colors.deepOrange),
                    const SizedBox(width: 10),
                    Text(l10n.newDuel),
                  ],
                ),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${l10n.duelOpponent} :',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<SocialFriend>(
                        initialValue: selectedFriend,
                        decoration: InputDecoration(
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                        ),
                        items:
                            _friends.map((f) {
                              return DropdownMenuItem(
                                value: f,
                                child: Text(f.displayName),
                              );
                            }).toList(),
                        onChanged: (val) {
                          if (val != null)
                            setDialogState(() => selectedFriend = val);
                        },
                      ),
                      const SizedBox(height: 14),
                      Text(
                        l10n.socialDuelTypeLabel,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<ChallengeType>(
                        initialValue: selectedType,
                        decoration: InputDecoration(
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                        ),
                        items: [
                          DropdownMenuItem(
                            value: ChallengeType.steps,
                            child: Text('${l10n.publicProfileStepsDay} 🚶'),
                          ),
                          DropdownMenuItem(
                            value: ChallengeType.calories,
                            child: Text(l10n.socialDuelTypeSport),
                          ),
                          DropdownMenuItem(
                            value: ChallengeType.water,
                            child: Text(l10n.socialDuelTypeHydration),
                          ),
                          DropdownMenuItem(
                            value: ChallengeType.fasting,
                            child: Text(l10n.socialDuelTypeFasting),
                          ),
                        ],
                        onChanged: (val) {
                          if (val != null) {
                            setDialogState(() {
                              selectedType = val;
                              if (val == ChallengeType.steps) {
                                targetController.text = '10000';
                              } else if (val == ChallengeType.calories) {
                                targetController.text = '500';
                              } else if (val == ChallengeType.water) {
                                targetController.text = '2000';
                              } else if (val == ChallengeType.fasting) {
                                targetController.text = '16';
                              }
                            });
                          }
                        },
                      ),
                      const SizedBox(height: 14),
                      Text(
                        l10n.socialDuelGoalLabel(selectedType.unit),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: targetController,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          suffixText: selectedType.unit,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        l10n.socialDuelDurationLabel,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children:
                            [1, 3, 7].map((days) {
                              final isSelected = durationDays == days;
                              return ChoiceChip(
                                label: Text(l10n.publicProfileDaysCount(days)),
                                selected: isSelected,
                                onSelected: (selected) {
                                  if (selected) {
                                    setDialogState(() => durationDays = days);
                                  }
                                },
                              );
                            }).toList(),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        '${l10n.duelWager} 🏆 :',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: wagerController,
                        decoration: InputDecoration(
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          hintText: l10n.duelLoserPaysCoffee,
                        ),
                      ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(l10n.cancel),
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.deepOrange,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () async {
                      final targetVal =
                          double.tryParse(targetController.text.trim()) ??
                          10000;
                      final startDate = DateTime.now();
                      final endDate = startDate.add(
                        Duration(days: durationDays),
                      );

                      final challengeId = await widget.socialService.createDuel(
                        opponentUid: selectedFriend.uid,
                        opponentName: selectedFriend.displayName,
                        type: selectedType,
                        targetValue: targetVal,
                        startDate: startDate,
                        endDate: endDate,
                        wager: wagerController.text.trim(),
                      );

                      if (ctx.mounted) {
                        Navigator.pop(ctx);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                challengeId != null
                                    ? l10n.socialDuelLaunched(
                                      selectedFriend.displayName,
                                    )
                                    : l10n.socialDuelLaunchError,
                              ),
                              backgroundColor:
                                  challengeId != null
                                      ? Colors.green
                                      : Colors.red,
                            ),
                          );
                        }
                        _loadSocialData();
                      }
                    },
                    child: Text(l10n.socialLaunchDuel),
                  ),
                ],
              );
            },
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    double userProgressPercent =
        widget.userTargetSteps > 0
            ? (widget.userCurrentSteps / widget.userTargetSteps) * 100
            : 0;

    return Scaffold(
      body: Column(
        children: [
          // ── EN-TÊTE SOCIAL ET ACTIONS RAPIDES ──
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF141414) : Colors.white,
              border: Border(
                bottom: BorderSide(
                  color:
                      isDark ? const Color(0xFF262626) : Colors.grey.shade200,
                ),
              ),
            ),
            child: Column(
              children: [
                // Boutons d'actions rapides stylisés
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          side: BorderSide(
                            color: Theme.of(
                              context,
                            ).primaryColor.withValues(alpha: 0.5),
                          ),
                        ),
                        icon: const Icon(Icons.person_add, size: 18),
                        label: Text(
                          l10n.socialAddFriend,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                        onPressed: _showAddFriendDialog,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.deepOrange,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        icon: const Icon(Icons.sports_kabaddi, size: 18),
                        label: Text(
                          l10n.newDuel,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                        onPressed: () => _showCreateDuelDialog(),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Onglets en pilules arrondies
                Container(
                  height: 42,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color:
                        isDark ? const Color(0xFF222222) : Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: TabBar(
                    controller: _tabController,
                    indicatorSize: TabBarIndicatorSize.tab,
                    dividerColor: Colors.transparent,
                    indicator: BoxDecoration(
                      color: Theme.of(context).primaryColor,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Theme.of(
                            context,
                          ).primaryColor.withValues(alpha: 0.3),
                          blurRadius: 4,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    labelColor: Colors.white,
                    unselectedLabelColor:
                        isDark ? Colors.grey.shade400 : Colors.grey.shade700,
                    labelStyle: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                    unselectedLabelStyle: const TextStyle(fontSize: 12),
                    tabs: [
                      Tab(text: l10n.rankingFriends),
                      Tab(text: l10n.socialTabDuels),
                      Tab(text: l10n.socialTabRanking),
                      Tab(text: l10n.socialTabSuccess),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // ── CONTENU DES ONGLETS ──
          Expanded(
            child:
                _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : TabBarView(
                      controller: _tabController,
                      children: [
                        // 1. TABLEAU DE BORD COMPARATIF
                        _buildComparativeDashboard(userProgressPercent),

                        // 2. DUELS PRIVÉS
                        _buildDuelsList(),

                        // 3. CLASSEMENT
                        RankingTab(
                          rankingService: widget.rankingService,
                          myUid: widget.myUid,
                          myCountryCode: widget.myCountryCode,
                          friendIds: _friends.map((f) => f.uid).toList(),
                          initialFriendsVisible: widget.friendsRankingVisible,
                          initialWorldVisible: widget.worldRankingVisible,
                          onVisibilityChanged:
                              widget.onRankingVisibilityChanged,
                          onStatsPublished: widget.onPublishRankingStats,
                        ),

                        // 4. FIL D'ACTUALITÉ & SUCCÈS
                        _buildFriendActivityFeedList(),
                      ],
                    ),
          ),
        ],
      ),
    );
  }

  /// 1. Vue du Tableau de Bord Comparatif
  Widget _buildComparativeDashboard(double userProgressPercent) {
    final l10n = AppLocalizations.of(context)!;
    return RefreshIndicator(
      onRefresh: _loadSocialData,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Carte Mon Résumé
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              color: Theme.of(context).primaryColor,
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    Row(
                      children: [
                        const CircleAvatar(
                          radius: 26,
                          backgroundColor: Colors.white24,
                          child: Icon(
                            Icons.person,
                            size: 30,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.dashboardDaySummary,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${widget.userCurrentSteps.toInt()} • ${widget.userCaloriesBurned.toInt()} kcal • ${widget.userWeight} kg',
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: (userProgressPercent / 100).clamp(0.0, 1.0),
                        backgroundColor: Colors.white24,
                        valueColor: const AlwaysStoppedAnimation(Colors.amber),
                        minHeight: 6,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  l10n.socialCompareFriends,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  '${_friends.length} ${l10n.rankingFriends.toLowerCase()}',
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                ),
              ],
            ),
            const SizedBox(height: 10),

            if (_friends.isEmpty)
              Card(
                elevation: 0,
                color: Theme.of(
                  context,
                ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: Colors.grey.withValues(alpha: 0.2)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(28.0),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.group_add_outlined,
                        size: 54,
                        color: Colors.grey,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        l10n.socialNoFriendsTitle,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        l10n.socialNoFriendsDesc,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        icon: const Icon(Icons.person_add),
                        label: Text(l10n.socialAddFriend),
                        onPressed: _showAddFriendDialog,
                      ),
                    ],
                  ),
                ),
              )
            else
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _friends.length,
                itemBuilder: (context, index) {
                  final friend = _friends[index];
                  final duelResult = ChallengeComparator.calculateFairDuel(
                    userAActualSteps: widget.userCurrentSteps,
                    userATargetSteps: widget.userTargetSteps,
                    userBActualSteps: friend.currentSteps,
                    userBTargetSteps: friend.targetSteps,
                  );

                  final double friendProgress =
                      (duelResult['progressB'] as double);
                  final bool isAhead = userProgressPercent >= friendProgress;

                  return Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    elevation: 1.5,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(14.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              CircleAvatar(
                                backgroundColor:
                                    isAhead
                                        ? Colors.amber.shade100
                                        : Colors.grey.shade200,
                                child: Icon(
                                  isAhead
                                      ? Icons.emoji_events
                                      : Icons.directions_walk,
                                  color:
                                      isAhead
                                          ? Colors.amber.shade800
                                          : Colors.grey.shade700,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: InkWell(
                                  onTap: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder:
                                            (_) => PublicUserProfileScreen(
                                              uid: friend.uid,
                                              myUid: widget.myUid,
                                              rankingService:
                                                  widget.rankingService,
                                            ),
                                      ),
                                    );
                                  },
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        friend.displayName,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15,
                                        ),
                                      ),
                                      Text(
                                        '${friend.currentSteps.toInt()} pas • ${friend.caloriesBurned.toInt()} kcal',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey.shade600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(
                                  Icons.sports_kabaddi,
                                  color: Colors.deepOrange,
                                ),
                                tooltip: l10n.socialChallengeFriend,
                                onPressed:
                                    () => _showCreateDuelDialog(
                                      preselectedFriend: friend,
                                    ),
                              ),
                              IconButton(
                                icon: const Icon(
                                  Icons.bolt,
                                  color: Colors.amber,
                                ),
                                tooltip: l10n.socialSendStrength,
                                onPressed: () {
                                  widget.socialService.sendEncouragement(
                                    friend.uid,
                                    friend.displayName,
                                  );
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        l10n.socialStrengthSent(
                                          friend.displayName,
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                          const Divider(height: 20),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              _buildMetricColumn(
                                l10n.publicProfileStepsDay,
                                '${friend.currentSteps.toInt()} / ${friend.targetSteps.toInt()}',
                                Icons.directions_walk,
                                Colors.blue,
                              ),
                              _buildMetricColumn(
                                l10n.calories,
                                '${friend.caloriesBurned.toInt()} kcal',
                                Icons.local_fire_department,
                                Colors.orange,
                              ),
                              _buildMetricColumn(
                                l10n.weight,
                                '${friend.currentWeight} kg',
                                Icons.monitor_weight,
                                Colors.purple,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetricColumn(
    String label,
    String value,
    IconData icon,
    Color color,
  ) {
    return Column(
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 4),
            Text(
              label,
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
        ),
      ],
    );
  }

  /// 2. Vue des Duels Privés
  Widget _buildDuelsList() {
    final l10n = AppLocalizations.of(context)!;
    final pendingDuels =
        _duels.where((d) => d.status == ChallengeStatus.pending).toList();
    final activeDuels =
        _duels.where((d) => d.status == ChallengeStatus.active).toList();
    final finishedDuels =
        _duels.where((d) => d.status == ChallengeStatus.finished).toList();

    return RefreshIndicator(
      onRefresh: _loadSocialData,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (pendingDuels.isNotEmpty) ...[
              Text(
                '📨 ${l10n.socialTabDuels}',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              ...pendingDuels.map((duel) {
                final isMyInvitation =
                    duel.creatorUid == widget.socialService.userId;
                final isDark = Theme.of(context).brightness == Brightness.dark;
                return Card(
                  color:
                      isDark
                          ? Colors.amber.shade900.withValues(alpha: 0.28)
                          : Colors.amber.shade50,
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.all(14.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.mark_email_unread,
                              color: Colors.amber,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                isMyInvitation
                                    ? l10n.socialInvitationSent(
                                      duel.opponentName,
                                    )
                                    : l10n.socialChallengesYou(
                                      duel.creatorName,
                                    ),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                            if (!isMyInvitation)
                              PopupMenuButton<String>(
                                icon: const Icon(Icons.more_vert, size: 20),
                                tooltip: l10n.publicProfileModeration,
                                onSelected: (val) {
                                  if (val == 'report') {
                                    _showReportContentDialog(
                                      reportedUid: duel.creatorUid,
                                      reportedName: duel.creatorName,
                                      contentType: 'duel_wager',
                                      contentDetails:
                                          '${duel.targetValue} ${duel.unit}, ${duel.wager}',
                                    );
                                  } else if (val == 'block') {
                                    _showBlockUserDialog(
                                      targetUid: duel.creatorUid,
                                      targetName: duel.creatorName,
                                    );
                                  }
                                },
                                itemBuilder:
                                    (ctx) => [
                                      PopupMenuItem(
                                        value: 'report',
                                        child: ListTile(
                                          leading: const Icon(
                                            Icons.flag_outlined,
                                            color: Colors.orange,
                                          ),
                                          title: Text(
                                            l10n.moderationReportDuelTitle,
                                          ),
                                          contentPadding: EdgeInsets.zero,
                                        ),
                                      ),
                                      PopupMenuItem(
                                        value: 'block',
                                        child: ListTile(
                                          leading: const Icon(
                                            Icons.block,
                                            color: Colors.red,
                                          ),
                                          title: Text(
                                            l10n.moderationBlockUserAction,
                                          ),
                                          contentPadding: EdgeInsets.zero,
                                        ),
                                      ),
                                    ],
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${duel.targetValue.toInt()} ${duel.unit} (${duel.typeLabel})',
                          style: TextStyle(
                            color:
                                isDark
                                    ? Colors.grey.shade200
                                    : Colors.grey.shade800,
                          ),
                        ),
                        if (duel.wager.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            '${l10n.duelWager} 🏆 : ${duel.wager}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.deepOrange,
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),
                        if (!isMyInvitation)
                          Row(
                            children: [
                              Expanded(
                                child: ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.green,
                                  ),
                                  onPressed: () async {
                                    await widget.socialService.acceptDuel(
                                      duel.id,
                                    );
                                    _loadSocialData();
                                  },
                                  child: Text(l10n.socialAcceptDuel),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () async {
                                    await widget.socialService.declineDuel(
                                      duel.id,
                                    );
                                    _loadSocialData();
                                  },
                                  child: Text(l10n.decline),
                                ),
                              ),
                            ],
                          )
                        else
                          Text(
                            l10n.socialWaitingFriend,
                            style: const TextStyle(
                              fontStyle: FontStyle.italic,
                              color: Colors.grey,
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              }),
              const SizedBox(height: 16),
            ],

            Text(
              l10n.socialActiveDuels,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),

            if (activeDuels.isEmpty)
              Card(
                elevation: 0,
                color: Theme.of(
                  context,
                ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: Colors.grey.withValues(alpha: 0.2)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: Center(
                    child: Text(
                      l10n.socialNoRecentActivityTitle,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.grey),
                    ),
                  ),
                ),
              )
            else
              ...activeDuels.map((duel) {
                final isCreator =
                    duel.creatorUid == widget.socialService.userId;
                final myScore =
                    isCreator ? duel.creatorScore : duel.opponentScore;
                final opponentScore =
                    isCreator ? duel.opponentScore : duel.creatorScore;
                final opponentName =
                    isCreator ? duel.opponentName : duel.creatorName;

                final myPercent =
                    duel.targetValue > 0
                        ? (myScore / duel.targetValue).clamp(0.0, 1.0)
                        : 0.0;
                final opponentPercent =
                    duel.targetValue > 0
                        ? (opponentScore / duel.targetValue).clamp(0.0, 1.0)
                        : 0.0;

                final bool iAmLeading = myScore >= opponentScore;

                return Card(
                  margin: const EdgeInsets.only(bottom: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              duel.typeLabel,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Chip(
                                  label: Text(
                                    iAmLeading
                                        ? l10n.socialYouLead
                                        : '👑 $opponentName',
                                  ),
                                  backgroundColor:
                                      iAmLeading
                                          ? Colors.green.shade50
                                          : Colors.orange.shade50,
                                  labelStyle: TextStyle(
                                    color:
                                        iAmLeading
                                            ? Colors.green.shade800
                                            : Colors.orange.shade800,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                PopupMenuButton<String>(
                                  icon: const Icon(Icons.more_vert, size: 20),
                                  tooltip: l10n.publicProfileModeration,
                                  onSelected: (val) {
                                    final targetUid =
                                        duel.creatorUid == widget.myUid
                                            ? duel.opponentUid
                                            : duel.creatorUid;
                                    if (val == 'report') {
                                      _showReportContentDialog(
                                        reportedUid: targetUid,
                                        reportedName: opponentName,
                                        contentType: 'duel_wager',
                                        contentDetails:
                                            '${duel.targetValue} ${duel.unit}, ${duel.wager}',
                                      );
                                    } else if (val == 'block') {
                                      _showBlockUserDialog(
                                        targetUid: targetUid,
                                        targetName: opponentName,
                                      );
                                    }
                                  },
                                  itemBuilder:
                                      (ctx) => [
                                        PopupMenuItem(
                                          value: 'report',
                                          child: ListTile(
                                            leading: const Icon(
                                              Icons.flag_outlined,
                                              color: Colors.orange,
                                            ),
                                            title: Text(
                                              l10n.moderationReportDuelTitle,
                                            ),
                                            contentPadding: EdgeInsets.zero,
                                          ),
                                        ),
                                        PopupMenuItem(
                                          value: 'block',
                                          child: ListTile(
                                            leading: const Icon(
                                              Icons.block,
                                              color: Colors.red,
                                            ),
                                            title: Text(
                                              l10n.moderationBlockUserAction,
                                            ),
                                            contentPadding: EdgeInsets.zero,
                                          ),
                                        ),
                                      ],
                                ),
                              ],
                            ),
                          ],
                        ),
                        if (duel.wager.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            '${l10n.duelWager} 🏆 : ${duel.wager}',
                            style: const TextStyle(
                              color: Colors.deepOrange,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ],
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${l10n.commonMe} : ${myScore.toInt()} ${duel.unit}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  LinearProgressIndicator(
                                    value: myPercent,
                                    color: Colors.teal,
                                    backgroundColor: Colors.teal.shade50,
                                    minHeight: 8,
                                  ),
                                ],
                              ),
                            ),
                            const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 12.0),
                              child: Text(
                                'VS',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 16,
                                  color: Colors.red,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    '$opponentName : ${opponentScore.toInt()} ${duel.unit}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  LinearProgressIndicator(
                                    value: opponentPercent,
                                    color: Colors.orange,
                                    backgroundColor: Colors.orange.shade50,
                                    minHeight: 8,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Builder(
                          builder: (context) {
                            final locale =
                                Localizations.maybeLocaleOf(
                                  context,
                                )?.toString();
                            return Text(
                              DateFormat(
                                'd MMM HH:mm',
                                locale,
                              ).format(duel.endDate),
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey.shade600,
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                );
              }),

            if (finishedDuels.isNotEmpty) ...[
              const SizedBox(height: 20),
              Text(
                l10n.socialFinishedDuels,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              ...finishedDuels.map((duel) {
                final bool isDraw = duel.winnerUid == 'draw';
                final bool iWon =
                    !isDraw && duel.winnerUid == widget.socialService.userId;
                final String otherName =
                    duel.creatorUid == widget.socialService.userId
                        ? duel.opponentName
                        : duel.creatorName;
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor:
                          isDraw
                              ? Colors.blueGrey
                              : (iWon ? Colors.amber : Colors.grey.shade400),
                      child: Icon(
                        isDraw
                            ? Icons.handshake
                            : (iWon
                                ? Icons.emoji_events
                                : Icons.sentiment_dissatisfied),
                        color: Colors.white,
                      ),
                    ),
                    title: Text(
                      isDraw
                          ? '🤝 $otherName'
                          : (iWon
                              ? '🎉 $otherName'
                              : l10n.socialDefeatAgainst(otherName)),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      '${duel.creatorScore.toInt()} vs ${duel.opponentScore.toInt()} • ${l10n.duelWager} : ${duel.wager}',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }

  /// 3. Vue des Notifications et Succès des Amis
  Widget _buildFriendActivityFeedList() {
    final l10n = AppLocalizations.of(context)!;
    if (_activityFeed.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.notifications_none,
                size: 50,
                color: Colors.grey,
              ),
              const SizedBox(height: 12),
              Text(
                l10n.socialNoRecentActivityTitle,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                l10n.socialNoRecentActivityDesc,
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16.0),
      itemCount: _activityFeed.length,
      itemBuilder: (context, index) {
        final activity = _activityFeed[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: ListTile(
            leading: const CircleAvatar(
              backgroundColor: Colors.amber,
              child: Icon(Icons.workspace_premium, color: Colors.white),
            ),
            title: Text(
              l10n.socialFriendUnlockedBadge(
                activity.friendName,
                activity.badgeTitle,
              ),
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 4),
                Text(
                  activity.description,
                  style: const TextStyle(fontSize: 13),
                ),
                const SizedBox(height: 4),
                Text(
                  _getTimeAgo(activity.timestamp),
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                ),
              ],
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: Icon(
                    activity.isLiked ? Icons.favorite : Icons.favorite_border,
                    color: activity.isLiked ? Colors.red : Colors.grey,
                  ),
                  onPressed: () async {
                    final messenger = ScaffoldMessenger.of(context);
                    final bool wasLiked = activity.isLiked;
                    final int prevCount = activity.likesCount;
                    setState(() {
                      activity.isLiked = !wasLiked;
                      activity.likesCount = (prevCount +
                              (activity.isLiked ? 1 : -1))
                          .clamp(0, 1000000);
                    });

                    final serverRes = await widget.socialService
                        .toggleLikeOnFeed(activity.id, wasLiked);
                    if (mounted) {
                      if (serverRes != null) {
                        setState(() {
                          activity.isLiked = serverRes['isLiked'] == true;
                          activity.likesCount =
                              (serverRes['likesCount'] as num?)?.toInt() ??
                              activity.likesCount;
                        });
                      } else {
                        setState(() {
                          activity.isLiked = wasLiked;
                          activity.likesCount = prevCount;
                        });
                      }
                    }

                    messenger.showSnackBar(
                      SnackBar(
                        content: Text(
                          activity.isLiked
                              ? l10n.socialCongratsSent(activity.friendName)
                              : l10n.socialLikeRemoved,
                        ),
                      ),
                    );
                  },
                ),
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert, size: 20),
                  tooltip: l10n.publicProfileModeration,
                  onSelected: (val) {
                    if (val == 'report') {
                      _showReportContentDialog(
                        reportedUid: activity.friendId,
                        reportedName: activity.friendName,
                        contentType: 'feed_activity',
                        contentDetails:
                            '${activity.badgeTitle} - ${activity.description}',
                      );
                    } else if (val == 'block') {
                      _showBlockUserDialog(
                        targetUid: activity.friendId,
                        targetName: activity.friendName,
                      );
                    }
                  },
                  itemBuilder:
                      (ctx) => [
                        PopupMenuItem(
                          value: 'report',
                          child: ListTile(
                            leading: const Icon(
                              Icons.flag_outlined,
                              color: Colors.orange,
                            ),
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
          ),
        );
      },
    );
  }

  void _showReportContentDialog({
    required String reportedUid,
    required String reportedName,
    required String contentType,
    String? contentDetails,
  }) {
    final l10n = AppLocalizations.of(context)!;
    String selectedReason = l10n.moderationReasonInappropriate;
    final List<String> reasons = [
      l10n.moderationReasonInappropriate,
      l10n.moderationReasonVulgarWager,
      l10n.moderationReasonHarassment,
      l10n.moderationReasonSpam,
      l10n.moderationReasonOther,
    ];

    showDialog(
      context: context,
      builder:
          (ctx) => StatefulBuilder(
            builder:
                (context, setDialogState) => AlertDialog(
                  title: Row(
                    children: [
                      const Icon(Icons.flag, color: Colors.orange),
                      const SizedBox(width: 8),
                      Expanded(child: Text(l10n.moderationReportContentTitle)),
                    ],
                  ),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.moderationEulaNotice,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.grey,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        l10n.moderationReasonLabel,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        initialValue: selectedReason,
                        isExpanded: true,
                        items:
                            reasons
                                .map(
                                  (r) => DropdownMenuItem(
                                    value: r,
                                    child: Text(
                                      r,
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                  ),
                                )
                                .toList(),
                        onChanged: (val) {
                          if (val != null)
                            setDialogState(() => selectedReason = val);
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
                          await FirebaseFirestore.instance
                              .collection('reports')
                              .add({
                                'reportedUid': reportedUid,
                                'reporterUid': widget.myUid,
                                'contentType': contentType,
                                'contentDetails': contentDetails ?? '',
                                'reason': selectedReason,
                                'reportedName': reportedName,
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
                              SnackBar(
                                content: Text(
                                  l10n.commonErrorWithDetails(e.toString()),
                                ),
                                backgroundColor: Colors.red,
                              ),
                            );
                          }
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.orange,
                        foregroundColor: Colors.white,
                      ),
                      child: Text(l10n.moderationSendReport),
                    ),
                  ],
                ),
          ),
    );
  }

  void _showBlockUserDialog({
    required String targetUid,
    required String targetName,
  }) {
    final l10n = AppLocalizations.of(context)!;
    showDialog(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: Row(
              children: [
                const Icon(Icons.block, color: Colors.red),
                const SizedBox(width: 8),
                Expanded(child: Text(l10n.moderationBlockUserTitle)),
              ],
            ),
            content: Text(l10n.moderationBlockNamedDesc(targetName)),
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
                    if (targetUid.isNotEmpty) {
                      await widget.socialService.blockUser(targetUid);
                    }
                    if (mounted) {
                      messenger.showSnackBar(
                        SnackBar(
                          content: Text(
                            l10n.moderationNamedBlocked(targetName),
                          ),
                          backgroundColor: Colors.grey,
                        ),
                      );
                      _loadSocialData();
                    }
                  } catch (e) {
                    if (mounted) {
                      messenger.showSnackBar(
                        SnackBar(
                          content: Text(
                            l10n.commonErrorWithDetails(e.toString()),
                          ),
                          backgroundColor: Colors.red,
                        ),
                      );
                    }
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                ),
                child: Text(l10n.block),
              ),
            ],
          ),
    );
  }
}
