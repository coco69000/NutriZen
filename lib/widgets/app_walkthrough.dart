import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_localizations.dart';
import '../theme/app_theme.dart';

/// Gère l'état de la visite guidée interactive de NutriZen.
class AppWalkthroughService {
  static const String _keyCompleted = 'app_walkthrough_completed_v1';

  static Future<bool> shouldShowWalkthrough() async {
    final prefs = await SharedPreferences.getInstance();
    return !(prefs.getBool(_keyCompleted) ?? false);
  }

  static Future<void> markCompleted() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyCompleted, true);
  }

  static Future<void> resetWalkthrough() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyCompleted, false);
  }
}

class _WalkthroughStep {
  final String tabId;
  final IconData icon;
  final Color color;
  final String title;
  final String description;
  final List<String> tips;

  const _WalkthroughStep({
    required this.tabId,
    required this.icon,
    required this.color,
    required this.title,
    required this.description,
    required this.tips,
  });
}

/// Affiche la visite guidée interactive en bas de l'écran tout en synchronisant
/// l'onglet actif en arrière-plan pour que l'utilisateur découvre chaque vue.
Future<void> showAppWalkthrough(
  BuildContext context, {
  void Function(String tabId)? onFocusTab,
}) async {
  onFocusTab?.call('dashboard');
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    isDismissible: true,
    enableDrag: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.48),
    builder: (ctx) => _AppWalkthroughSheet(onFocusTab: onFocusTab),
  );
  await AppWalkthroughService.markCompleted();
}

class _AppWalkthroughSheet extends StatefulWidget {
  final void Function(String tabId)? onFocusTab;

  const _AppWalkthroughSheet({this.onFocusTab});

  @override
  State<_AppWalkthroughSheet> createState() => _AppWalkthroughSheetState();
}

class _AppWalkthroughSheetState extends State<_AppWalkthroughSheet> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  List<_WalkthroughStep> _buildSteps(AppLocalizations l10n) {
    return [
      _WalkthroughStep(
        tabId: 'dashboard',
        icon: Icons.dashboard_rounded,
        color: AppTheme.primaryLight,
        title: l10n.walkthroughWelcomeTitle,
        description: l10n.walkthroughWelcomeDesc,
        tips: [l10n.walkthroughWelcomeTip1, l10n.walkthroughWelcomeTip2],
      ),
      _WalkthroughStep(
        tabId: 'calories',
        icon: Icons.qr_code_scanner_rounded,
        color: AppTheme.caloriesColor,
        title: l10n.walkthroughMealsTitle,
        description: l10n.walkthroughMealsDesc,
        tips: [l10n.walkthroughMealsTip1, l10n.walkthroughMealsTip2],
      ),
      _WalkthroughStep(
        tabId: 'menu_planning',
        icon: Icons.restaurant_menu_rounded,
        color: AppTheme.ecoColor,
        title: l10n.walkthroughMenusTitle,
        description: l10n.walkthroughMenusDesc,
        tips: [l10n.walkthroughMenusTip1, l10n.walkthroughMenusTip2],
      ),
      _WalkthroughStep(
        tabId: 'activities',
        icon: Icons.fitness_center_rounded,
        color: AppTheme.carbsColor,
        title: l10n.walkthroughActivitiesTitle,
        description: l10n.walkthroughActivitiesDesc,
        tips: [l10n.walkthroughActivitiesTip1, l10n.walkthroughActivitiesTip2],
      ),
      _WalkthroughStep(
        tabId: 'fasting',
        icon: Icons.timer_rounded,
        color: AppTheme.fastingColor,
        title: l10n.walkthroughFastingTitle,
        description: l10n.walkthroughFastingDesc,
        tips: [l10n.walkthroughFastingTip1, l10n.walkthroughFastingTip2],
      ),
      _WalkthroughStep(
        tabId: 'evolution',
        icon: Icons.auto_graph_rounded,
        color: AppTheme.secondaryLight,
        title: l10n.walkthroughProgressTitle,
        description: l10n.walkthroughProgressDesc,
        tips: [l10n.walkthroughProgressTip1, l10n.walkthroughProgressTip2],
      ),
    ];
  }

  void _onPageChanged(int index, List<_WalkthroughStep> steps) {
    setState(() => _currentPage = index);
    widget.onFocusTab?.call(steps[index].tabId);
  }

  void _goToPage(int index) {
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final steps = _buildSteps(l10n);
    final activeStep = steps[_currentPage];
    final bool isLast = _currentPage == steps.length - 1;

    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.22),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Drag handle
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.colorScheme.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 12),
              // Header row: step counter + skip
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: activeStep.color.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      l10n.walkthroughStepCounter(
                        _currentPage + 1,
                        steps.length,
                      ),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: activeStep.color,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(l10n.walkthroughSkip),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // Progress bar
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: (_currentPage + 1) / steps.length,
                  minHeight: 5,
                  backgroundColor: theme.colorScheme.surfaceContainerHighest,
                  valueColor: AlwaysStoppedAnimation<Color>(activeStep.color),
                ),
              ),
              const SizedBox(height: 16),
              // Swipeable step pages
              SizedBox(
                height: 285,
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: steps.length,
                  onPageChanged: (index) => _onPageChanged(index, steps),
                  itemBuilder: (context, index) {
                    final step = steps[index];
                    return SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 56,
                                height: 56,
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      step.color,
                                      step.color.withValues(alpha: 0.72),
                                    ],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                  borderRadius: BorderRadius.circular(18),
                                  boxShadow: [
                                    BoxShadow(
                                      color: step.color.withValues(alpha: 0.3),
                                      blurRadius: 12,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: Icon(
                                  step.icon,
                                  color: Colors.white,
                                  size: 28,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Text(
                                  step.title,
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Text(
                            step.description,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              height: 1.45,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 16),
                          ...step.tips.map(
                            (tip) => Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color:
                                      theme.colorScheme.surfaceContainerHighest,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(
                                      Icons.check_circle_rounded,
                                      color: step.color,
                                      size: 18,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        tip,
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                              fontSize: 13,
                                              height: 1.35,
                                            ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              // Dot indicators
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(steps.length, (index) {
                  final active = index == _currentPage;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: active ? 22 : 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color:
                          active
                              ? activeStep.color
                              : theme.colorScheme.outlineVariant,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 16),
              // Navigation buttons
              Row(
                children: [
                  if (_currentPage > 0)
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => _goToPage(_currentPage - 1),
                        child: Text(l10n.walkthroughBack),
                      ),
                    ),
                  if (_currentPage > 0) const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: activeStep.color,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () {
                        if (isLast) {
                          Navigator.of(context).pop();
                        } else {
                          _goToPage(_currentPage + 1);
                        }
                      },
                      icon: Icon(
                        isLast
                            ? Icons.check_rounded
                            : Icons.arrow_forward_rounded,
                        size: 18,
                      ),
                      label: Text(
                        isLast ? l10n.walkthroughFinish : l10n.walkthroughNext,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
