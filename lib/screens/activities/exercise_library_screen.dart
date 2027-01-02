import 'dart:async';
import 'package:flutter/material.dart';
import '../../l10n/app_localizations.dart';
import '../../services/service_locator.dart';
import '../../services/exercise_library_service.dart';
import '../../utils/helpers.dart';

class ExerciseLibraryScreen extends StatefulWidget {
  final Function(
    String description,
    double caloriesBurned,
    int durationMinutes,
    String activityType,
  )
  onAddActivity;
  final double userWeight;

  const ExerciseLibraryScreen({
    super.key,
    required this.onAddActivity,
    required this.userWeight,
  });

  @override
  State<ExerciseLibraryScreen> createState() => _ExerciseLibraryScreenState();
}

class _ExerciseLibraryScreenState extends State<ExerciseLibraryScreen> {
  final TextEditingController _searchController = TextEditingController();
  List<ExerciseItem> _exercises = [];
  bool _isLoading = true;
  String _langCode = 'fr';
  final Set<String> _translatingIds = {};

  @override
  void initState() {
    super.initState();
    _loadExercises();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final newLang = Localizations.maybeLocaleOf(context)?.languageCode ?? 'fr';
    if (newLang != _langCode) {
      _langCode = newLang;
      if (_exercises.isNotEmpty) {
        _translateVisibleRange(0);
      }
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadExercises() async {
    setState(() => _isLoading = true);
    await SL.exerciseLibrary.fetchExercises();
    if (!mounted) return;
    _langCode = Localizations.maybeLocaleOf(context)?.languageCode ?? 'fr';
    _updateSearch('');
    setState(() => _isLoading = false);
  }

  void _updateSearch(String query) {
    setState(() {
      _exercises = SL.exerciseLibrary.search(query, langCode: _langCode);
    });
    if (_exercises.isNotEmpty && _langCode != 'en') {
      _translateVisibleRange(0);
    }
  }

  Future<void> _translateVisibleRange(int startIndex) async {
    if (_langCode == 'en' || _exercises.isEmpty) return;
    final end = (startIndex + 20).clamp(0, _exercises.length);
    if (startIndex >= end) return;
    final slice = _exercises.sublist(startIndex, end);
    final updated = await SL.exerciseLibrary.translateBatch(
      slice,
      _langCode,
      includeInstructions: false,
    );
    if (updated && mounted) {
      setState(() {});
    }
  }

  Future<void> _ensureInstructionsTranslated(ExerciseItem exercise) async {
    if (_langCode == 'en' ||
        SL.exerciseLibrary.hasTranslatedInstructions(exercise, _langCode) ||
        _translatingIds.contains(exercise.id)) {
      return;
    }
    setState(() => _translatingIds.add(exercise.id));
    await SL.exerciseLibrary.translateBatch(
      [exercise],
      _langCode,
      includeInstructions: true,
    );
    if (mounted) {
      setState(() => _translatingIds.remove(exercise.id));
    }
  }

  Future<void> _showAddActivityDialog(
    BuildContext parentContext,
    ExerciseItem exercise,
  ) async {
    final l10n = AppLocalizations.of(parentContext);
    final durationController = TextEditingController(text: '10');
    final intensityController = TextEditingController(
      text: l10n?.intensityMedium ?? 'Moyenne',
    );
    final kcalController = TextEditingController();

    final double userWeight = widget.userWeight;
    final String localizedName = SL.exerciseLibrary.getLocalizedName(
      exercise,
      _langCode,
    );
    final String localizedCategory =
        exercise.category.isNotEmpty
            ? SL.exerciseLibrary.translateCategory(exercise.category, _langCode)
            : 'Musculation';

    await showDialog(
      context: parentContext,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (ctx, setStateBuilder) {
            final lowText = l10n?.intensityLow ?? 'Faible';
            final medText = l10n?.intensityMedium ?? 'Moyenne';
            final highText = l10n?.intensityHigh ?? 'Élevée';

            return AlertDialog(
              title: Text(localizedName),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: durationController,
                      decoration: InputDecoration(
                        labelText: l10n?.durationMinutes ?? 'Durée (minutes)',
                      ),
                      keyboardType: TextInputType.number,
                    ),
                    DropdownButtonFormField<String>(
                      initialValue: intensityController.text,
                      items:
                          <String>[lowText, medText, highText]
                              .map(
                                (String e) => DropdownMenuItem<String>(
                                  value: e,
                                  child: Text(e),
                                ),
                              )
                              .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setStateBuilder(() => intensityController.text = val);
                        }
                      },
                      decoration: InputDecoration(
                        labelText: l10n?.intensity ?? 'Intensité',
                      ),
                    ),
                    TextField(
                      controller: kcalController,
                      decoration: InputDecoration(
                        labelText:
                            l10n?.caloriesBurnedOptional ??
                            'Calories brûlées (optionnel)',
                      ),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      autofocus: false,
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: Text(l10n?.cancel ?? 'Annuler'),
                ),
                ElevatedButton(
                  onPressed: () {
                    final duration =
                        int.tryParse(durationController.text.trim()) ?? 10;
                    double? kcal = parseLocalizedDouble(kcalController.text);

                    if (kcal == null) {
                      double met = 5.0;
                      if (intensityController.text == lowText) {
                        met = 3.5;
                      } else if (intensityController.text == highText) {
                        met = 6.0;
                      }
                      kcal = met * userWeight * (duration / 60.0);
                    }

                    widget.onAddActivity(
                      localizedName,
                      kcal,
                      duration,
                      localizedCategory,
                    );
                    Navigator.pop(dialogContext);

                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            '$localizedName (${kcal.toStringAsFixed(0)} kcal)',
                          ),
                        ),
                      );
                    }
                  },
                  child: Text(l10n?.confirm ?? 'Valider'),
                ),
              ],
            );
          },
        );
      },
    ).whenComplete(() {
      durationController.dispose();
      intensityController.dispose();
      kcalController.dispose();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n?.exerciseLibrary ?? 'Bibliothèque d\'exercices'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(60),
          child: Padding(
            padding: const EdgeInsets.all(8.0),
            child: TextField(
              controller: _searchController,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText:
                    l10n?.commonSearchExercisesHint ??
                    'Rechercher (nom, muscle, matériel)...',
                fillColor: Theme.of(context).colorScheme.surfaceBright,
                filled: true,
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
              ),
              onChanged: _updateSearch,
            ),
          ),
        ),
      ),
      body:
          _isLoading
              ? const Center(child: CircularProgressIndicator())
              : ListView.builder(
                itemCount: _exercises.length,
                itemBuilder: (context, index) {
                  final exercise = _exercises[index];
                  if (_langCode != 'en' && index % 15 == 0) {
                    unawaited(_translateVisibleRange(index));
                  }
                  return ExerciseCard(
                    exercise: exercise,
                    langCode: _langCode,
                    isTranslatingDetails: _translatingIds.contains(exercise.id),
                    onExpanded: () => _ensureInstructionsTranslated(exercise),
                    onAdd: () => _showAddActivityDialog(context, exercise),
                  );
                },
              ),
    );
  }
}

class ExerciseCard extends StatelessWidget {
  final ExerciseItem exercise;
  final String langCode;
  final bool isTranslatingDetails;
  final VoidCallback? onExpanded;
  final VoidCallback? onAdd;

  const ExerciseCard({
    super.key,
    required this.exercise,
    this.langCode = 'fr',
    this.isTranslatingDetails = false,
    this.onExpanded,
    this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final imageUrl0 = exercise.getImageUrl(0);
    final imageUrl1 = exercise.getImageUrl(1);
    final lib = SL.exerciseLibrary;

    final displayName = lib.getLocalizedName(exercise, langCode);
    final displayMuscles =
        exercise.primaryMuscles
            .map((m) => lib.translateMuscle(m, langCode))
            .join(', ');
    final displayLevel = lib.translateLevel(exercise.level, langCode);
    final displayForce =
        exercise.force != null
            ? lib.translateForce(exercise.force!, langCode)
            : null;
    final displayMechanic =
        exercise.mechanic != null
            ? lib.translateMechanic(exercise.mechanic!, langCode)
            : null;
    final displayEquipment =
        exercise.equipment != null
            ? lib.translateEquipment(exercise.equipment!, langCode)
            : null;
    final displayInstructions = lib.getLocalizedInstructions(
      exercise,
      langCode,
    );

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ExpansionTile(
        onExpansionChanged: (expanded) {
          if (expanded) onExpanded?.call();
        },
        leading:
            imageUrl0.isNotEmpty
                ? ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.network(
                    imageUrl0,
                    width: 50,
                    height: 50,
                    fit: BoxFit.cover,
                    errorBuilder: (c, e, s) => const Icon(Icons.fitness_center),
                  ),
                )
                : const Icon(Icons.fitness_center, size: 50),
        title: Text(
          displayName,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text('$displayMuscles • $displayLevel'),
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (imageUrl1.isNotEmpty || imageUrl0.isNotEmpty) ...[
                  AnimatedExerciseImage(
                    imageUrl0: imageUrl0,
                    imageUrl1: imageUrl1,
                  ),
                  const SizedBox(height: 16),
                ],
                if (displayForce != null) ...[
                  Text(
                    l10n?.exerciseForceLabel(displayForce) ??
                        'Force: $displayForce',
                    style: const TextStyle(fontStyle: FontStyle.italic),
                  ),
                  const SizedBox(height: 4),
                ],
                if (displayMechanic != null) ...[
                  Text(
                    l10n?.commonMechanicLabel(displayMechanic) ??
                        'Mécanique: $displayMechanic',
                    style: const TextStyle(fontStyle: FontStyle.italic),
                  ),
                  const SizedBox(height: 4),
                ],
                if (displayEquipment != null) ...[
                  Text(
                    '${l10n?.equipment ?? 'Matériel'}: $displayEquipment',
                    style: const TextStyle(fontStyle: FontStyle.italic),
                  ),
                  const SizedBox(height: 8),
                ],
                Row(
                  children: [
                    Text(
                      '${l10n?.instructions ?? 'Instructions'}:',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    if (isTranslatingDetails) ...[
                      const SizedBox(width: 8),
                      const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ],
                  ],
                ),
                ...displayInstructions.map(
                  (i) => Padding(
                    padding: const EdgeInsets.only(top: 4.0),
                    child: Text('• $i', style: const TextStyle(fontSize: 14)),
                  ),
                ),
                const SizedBox(height: 16),
                if (onAdd != null)
                  Center(
                    child: ElevatedButton.icon(
                      onPressed: onAdd,
                      icon: const Icon(Icons.check),
                      label: Text(l10n?.iFinished ?? "J'ai terminé"),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class AnimatedExerciseImage extends StatefulWidget {
  final String imageUrl0;
  final String imageUrl1;
  final double? width;
  final double? height;

  const AnimatedExerciseImage({
    super.key,
    required this.imageUrl0,
    required this.imageUrl1,
    this.width,
    this.height,
  });

  @override
  State<AnimatedExerciseImage> createState() => _AnimatedExerciseImageState();
}

class _AnimatedExerciseImageState extends State<AnimatedExerciseImage> {
  int _currentIndex = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 3), (timer) {
      if (mounted) {
        setState(() {
          _currentIndex = _currentIndex == 0 ? 1 : 0;
        });
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.imageUrl0.isEmpty && widget.imageUrl1.isEmpty) {
      return SizedBox(width: widget.width, height: widget.height);
    }
    List<String> images = [];
    if (widget.imageUrl0.isNotEmpty) images.add(widget.imageUrl0);
    if (widget.imageUrl1.isNotEmpty) images.add(widget.imageUrl1);

    int idx = images.length > 1 ? _currentIndex : 0;
    String currentUrl = images[idx];

    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 800),
        child: Image.network(
          currentUrl,
          key: ValueKey<String>(currentUrl),
          height: widget.height ?? 150,
          width: widget.width ?? double.infinity,
          fit: BoxFit.cover,
          errorBuilder:
              (c, e, s) => SizedBox(
                height: widget.height ?? 150,
                width: widget.width ?? double.infinity,
                child: const Center(child: Icon(Icons.image_not_supported)),
              ),
        ),
      ),
    );
  }
}
