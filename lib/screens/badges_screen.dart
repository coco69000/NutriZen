import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';
import '../models/badge_model.dart';
import '../services/badge_service.dart';
import '../ui/modern_components.dart';

class BadgesScreen extends StatefulWidget {
  final BadgeService badgeService;

  const BadgesScreen({super.key, required this.badgeService});

  @override
  State<BadgesScreen> createState() => _BadgesScreenState();
}

class _BadgesScreenState extends State<BadgesScreen> {
  BadgeCategory _selectedCategory = BadgeCategory.all;
  List<BadgeItem> _badges = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadBadges();
  }

  Future<void> _loadBadges() async {
    setState(() => _isLoading = true);
    final badges = await widget.badgeService.getUserBadges();
    if (!mounted) return;
    setState(() {
      _badges = badges;
      _isLoading = false;
    });
  }

  List<BadgeItem> get _filteredBadges {
    if (_selectedCategory == BadgeCategory.all) return _badges;
    return _badges.where((b) => b.category == _selectedCategory).toList();
  }

  String _getCategoryName(BadgeCategory cat, AppLocalizations l10n) {
    switch (cat) {
      case BadgeCategory.all: return l10n.commonAll;
      case BadgeCategory.nutrition: return l10n.commonNutrition;
      case BadgeCategory.fasting: return l10n.fasting;
      case BadgeCategory.activity: return l10n.commonSport;
      case BadgeCategory.ecoScan: return l10n.commonScanner;
      case BadgeCategory.streak: return l10n.badgesCategoryStreak;
      case BadgeCategory.social: return l10n.badgesCategorySocial;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final unlockedCount = _badges.where((b) => b.isUnlocked).length;
    final totalCount = _badges.length;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.badges)),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                // Résumé Global
                AnimatedEntrance(
                  child: Container(
                    padding: const EdgeInsets.all(22),
                    margin: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Theme.of(context).colorScheme.primary,
                          Theme.of(context).colorScheme.secondary,
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.25),
                          blurRadius: 18,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.badgesYourRewards,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              l10n.badgesUnlockedProgress(unlockedCount, totalCount),
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.85),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        SizedBox(
                          width: 56,
                          height: 56,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              TweenAnimationBuilder<double>(
                                tween: Tween<double>(
                                  begin: 0,
                                  end: totalCount > 0 ? (unlockedCount / totalCount) : 0,
                                ),
                                duration: const Duration(milliseconds: 700),
                                curve: Curves.easeOutCubic,
                                builder: (context, val, _) => CircularProgressIndicator(
                                  value: val,
                                  valueColor: const AlwaysStoppedAnimation(Colors.amber),
                                  backgroundColor: Colors.white24,
                                  strokeWidth: 6,
                                  strokeCap: StrokeCap.round,
                                ),
                              ),
                              const Icon(Icons.military_tech_rounded, color: Colors.amber, size: 26),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Filtres Catégories
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: BadgeCategory.values.map((cat) {
                      final isSelected = _selectedCategory == cat;
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: FilterChip(
                          label: Text(_getCategoryName(cat, l10n)),
                          selected: isSelected,
                          onSelected: (_) => setState(() => _selectedCategory = cat),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 12),

                // Grille des Badges
                Expanded(
                  child: GridView.builder(
                    padding: const EdgeInsets.all(16),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: 0.85,
                    ),
                    itemCount: _filteredBadges.length,
                    itemBuilder: (context, index) {
                      final badge = _filteredBadges[index];
                      return AnimatedEntrance(
                        delay: Duration(milliseconds: (index * 35).clamp(0, 250)),
                        child: _BadgeCard(badge: badge),
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}

class _BadgeCard extends StatelessWidget {
  final BadgeItem badge;

  const _BadgeCard({required this.badge});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return ModernCard(
      padding: const EdgeInsets.all(14),
      margin: EdgeInsets.zero,
      borderColor: badge.isUnlocked ? badge.color.withValues(alpha: 0.55) : null,
      color: badge.isUnlocked
          ? null
          : theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: badge.isUnlocked
                  ? badge.color.withValues(alpha: 0.16)
                  : theme.colorScheme.surfaceContainerHighest,
              boxShadow: badge.isUnlocked
                  ? [
                      BoxShadow(
                        color: badge.color.withValues(alpha: 0.25),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : null,
            ),
            child: Icon(
              badge.isUnlocked ? badge.icon : Icons.lock_outline_rounded,
              color: badge.isUnlocked
                  ? badge.color
                  : theme.colorScheme.onSurface.withValues(alpha: 0.4),
              size: 28,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            badge.localizedTitle(l10n),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: badge.isUnlocked
                  ? null
                  : theme.colorScheme.onSurface.withValues(alpha: 0.55),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            badge.localizedDescription(l10n),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(fontSize: 11.5),
          ),
          const Spacer(),
          if (!badge.isUnlocked && badge.maxProgress > 1)
            Padding(
              padding: const EdgeInsets.only(top: 6.0),
              child: AnimatedProgressBar(
                value: badge.currentProgress / badge.maxProgress,
                height: 5,
                color: badge.color,
              ),
            ),
        ],
      ),
    );
  }
}
