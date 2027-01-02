import 'package:flutter/material.dart';
import 'dart:async';
import '../../l10n/app_localizations.dart';
import '../../services/service_locator.dart';
import '../../services/exercise_library_service.dart';
import '../../utils/helpers.dart';

class ExerciseLibraryScreen extends StatefulWidget {
  final Function(String description, double caloriesBurned, int durationMinutes, String activityType) onAddActivity;
  final double userWeight;

  const ExerciseLibraryScreen({super.key, required this.onAddActivity, required this.userWeight});

  @override
  State<ExerciseLibraryScreen> createState() => _ExerciseLibraryScreenState();
}

class _ExerciseLibraryScreenState extends State<ExerciseLibraryScreen> {
  final TextEditingController _searchController = TextEditingController();
  List<ExerciseItem> _exercises = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadExercises();
  }

  Future<void> _loadExercises() async {
    setState(() => _isLoading = true);
    await SL.exerciseLibrary.fetchExercises();
    if (!mounted) return;
    _updateSearch('');
    setState(() => _isLoading = false);
  }

  void _updateSearch(String query) {
    setState(() {
      _exercises = SL.exerciseLibrary.search(query);
    });
  }

  Future<void> _showAddActivityDialog(BuildContext parentContext, ExerciseItem exercise) async {
    final l10n = AppLocalizations.of(parentContext);
    final durationController = TextEditingController(text: '10');
    final intensityController = TextEditingController(text: l10n?.intensityMedium ?? 'Moyenne');
    final kcalController = TextEditingController();

    final double userWeight = widget.userWeight;

    await showDialog(
      context: parentContext,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (ctx, setStateBuilder) {
            final lowText = l10n?.intensityLow ?? 'Faible';
            final medText = l10n?.intensityMedium ?? 'Moyenne';
            final highText = l10n?.intensityHigh ?? 'Élevée';

            return AlertDialog(
              title: Text(exercise.name),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: durationController,
                      decoration: InputDecoration(labelText: l10n?.durationMinutes ?? 'Durée (minutes)'),
                      keyboardType: TextInputType.number,
                    ),
                    DropdownButtonFormField<String>(
                      initialValue: intensityController.text,
                      items: <String>[lowText, medText, highText].map((String e) => DropdownMenuItem<String>(value: e, child: Text(e))).toList(),
                      onChanged: (val) {
                        if (val != null) setStateBuilder(() => intensityController.text = val);
                      },
                      decoration: InputDecoration(labelText: l10n?.intensity ?? 'Intensité'),
                    ),
                    TextField(
                      controller: kcalController,
                      decoration: InputDecoration(labelText: l10n?.caloriesBurnedOptional ?? 'Calories brûlées (optionnel)'),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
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
                    final duration = int.tryParse(durationController.text.trim()) ?? 10;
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

                    final activityType = exercise.category.isNotEmpty ? exercise.category : 'Musculation';
                    widget.onAddActivity(exercise.name, kcal, duration, activityType);
                    Navigator.pop(dialogContext);

                    if (mounted) {
                      ScaffoldMessenger.of(this.context).showSnackBar(
                        SnackBar(content: Text('${exercise.name} (${kcal.toStringAsFixed(0)} kcal)')),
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
    );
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
              decoration: InputDecoration(
                hintText: l10n?.commonSearchExercisesHint ?? 'Rechercher (nom, muscle, matériel)...',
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
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
              itemCount: _exercises.length,
              itemBuilder: (context, index) {
                final exercise = _exercises[index];
                return ExerciseCard(
                  exercise: exercise,
                  onAdd: () => _showAddActivityDialog(context, exercise),
                );
              },
            ),
    );
  }
}

class ExerciseCard extends StatelessWidget {
  final ExerciseItem exercise;
  final VoidCallback? onAdd;

  const ExerciseCard({super.key, required this.exercise, this.onAdd});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final imageUrl0 = exercise.getImageUrl(0);
    final imageUrl1 = exercise.getImageUrl(1);

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ExpansionTile(
        leading: imageUrl0.isNotEmpty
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
        title: Text(exercise.name, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text('${exercise.primaryMuscles.join(', ')} • ${exercise.level}'),
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (imageUrl1.isNotEmpty || imageUrl0.isNotEmpty) ...[
                  AnimatedExerciseImage(imageUrl0: imageUrl0, imageUrl1: imageUrl1),
                  const SizedBox(height: 16),
                ],
                if (exercise.force != null) ...[
                  Text(l10n?.exerciseForceLabel(exercise.force!) ?? 'Force: ${exercise.force}', style: const TextStyle(fontStyle: FontStyle.italic)),
                  const SizedBox(height: 4),
                ],
                if (exercise.mechanic != null) ...[
                  Text(l10n?.commonMechanicLabel(exercise.mechanic!) ?? 'Mécanique: ${exercise.mechanic}', style: const TextStyle(fontStyle: FontStyle.italic)),
                  const SizedBox(height: 4),
                ],
                if (exercise.equipment != null) ...[
                  Text('${l10n?.equipment ?? 'Matériel'}: ${exercise.equipment}', style: const TextStyle(fontStyle: FontStyle.italic)),
                  const SizedBox(height: 8),
                ],
                Text('${l10n?.instructions ?? 'Instructions'}:', style: const TextStyle(fontWeight: FontWeight.bold)),
                ...exercise.instructions.map((i) => Padding(
                      padding: const EdgeInsets.only(top: 4.0),
                      child: Text('• $i', style: const TextStyle(fontSize: 14)),
                    )),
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
      return SizedBox(
        width: widget.width,
        height: widget.height,
      );
    }
    List<String> images = [];
    if (widget.imageUrl0.isNotEmpty) images.add(widget.imageUrl0);
    if (widget.imageUrl1.isNotEmpty) images.add(widget.imageUrl1);

    int idx = images.length > 1 ? _currentIndex : 0;
    String currentUrl = images[idx];

    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 800), // Transition douce
        child: Image.network(
          currentUrl,
          key: ValueKey<String>(currentUrl),
          height: widget.height ?? 150,
          width: widget.width ?? double.infinity,
          fit: BoxFit.cover,
          errorBuilder: (c, e, s) => SizedBox(
            height: widget.height ?? 150, 
            width: widget.width ?? double.infinity,
            child: const Center(child: Icon(Icons.image_not_supported))
          ),
        ),
      ),
    );
  }
}