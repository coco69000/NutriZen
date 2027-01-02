import 'dart:convert';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'app_version_guard.dart';

class ExerciseItem {
  final String id;
  final String name;
  final String? force;
  final String level;
  final String? mechanic;
  final String? equipment;
  final List<String> primaryMuscles;
  final List<String> secondaryMuscles;
  final List<String> instructions;
  final String category;
  final List<String> images;

  ExerciseItem({
    required this.id,
    required this.name,
    this.force,
    required this.level,
    this.mechanic,
    this.equipment,
    required this.primaryMuscles,
    required this.secondaryMuscles,
    required this.instructions,
    required this.category,
    required this.images,
  });

  factory ExerciseItem.fromJson(Map<String, dynamic> json) {
    String id = json['id'] as String;
    List<String> images = List<String>.from(json['images'] ?? []);
    if (images.isEmpty) {
      images = ['$id/0.jpg', '$id/1.jpg'];
    }

    return ExerciseItem(
      id: id,
      name: json['name'] as String,
      force: json['force'] as String?,
      level: json['level'] as String? ?? 'beginner',
      mechanic: json['mechanic'] as String?,
      equipment: json['equipment'] as String?,
      primaryMuscles: List<String>.from(json['primaryMuscles'] ?? []),
      secondaryMuscles: List<String>.from(json['secondaryMuscles'] ?? []),
      instructions: List<String>.from(json['instructions'] ?? []),
      category: json['category'] as String? ?? 'strength',
      images: images,
    );
  }

  String getImageUrl(int index) {
    if (images.isNotEmpty && index >= 0 && index < images.length) {
      final path = images[index];
      final encodedPath =
          path.split('/').map((e) => Uri.encodeComponent(e)).join('/');
      return 'https://raw.githubusercontent.com/yuhonas/free-exercise-db/main/exercises/$encodedPath';
    }
    return '';
  }
}

class ExerciseTranslation {
  final String? name;
  final List<String>? instructions;

  const ExerciseTranslation({this.name, this.instructions});

  ExerciseTranslation merge({String? name, List<String>? instructions}) {
    return ExerciseTranslation(
      name: (name != null && name.isNotEmpty) ? name : this.name,
      instructions:
          (instructions != null && instructions.isNotEmpty)
              ? instructions
              : this.instructions,
    );
  }
}

class ExerciseLibraryService {
  final String _dbUrl =
      "https://raw.githubusercontent.com/yuhonas/free-exercise-db/main/dist/exercises.json";
  List<ExerciseItem> _cachedExercises = [];

  // Cache mémoire des traductions par langue : langCode -> { exerciseId -> ExerciseTranslation }
  final Map<String, Map<String, ExerciseTranslation>> _translationsByLang = {};
  final Set<String> _inFlightKeys = {};

  static const Map<String, Map<String, String>> _musclesDict = {
    'fr': {
      'abdominals': 'Abdominaux',
      'abductors': 'Abducteurs',
      'adductors': 'Adducteurs',
      'biceps': 'Biceps',
      'calves': 'Mollets',
      'chest': 'Pectoraux',
      'forearms': 'Avant-bras',
      'glutes': 'Fessiers',
      'hamstrings': 'Ischio-jambiers',
      'lats': 'Dorsaux',
      'lower back': 'Lombaires',
      'middle back': 'Milieu du dos',
      'neck': 'Cou',
      'quadriceps': 'Quadriceps',
      'shoulders': 'Épaules',
      'traps': 'Trapèzes',
      'triceps': 'Triceps',
    },
    'es': {
      'abdominals': 'Abdominales',
      'abductors': 'Abductores',
      'adductors': 'Aductores',
      'biceps': 'Bíceps',
      'calves': 'Gemelos',
      'chest': 'Pectorales',
      'forearms': 'Antebrazos',
      'glutes': 'Glúteos',
      'hamstrings': 'Isquiotibiales',
      'lats': 'Dorsales',
      'lower back': 'Zona lumbar',
      'middle back': 'Espalda media',
      'neck': 'Cuello',
      'quadriceps': 'Cuádriceps',
      'shoulders': 'Hombros',
      'traps': 'Trapecios',
      'triceps': 'Tríceps',
    },
    'de': {
      'abdominals': 'Bauchmuskeln',
      'abductors': 'Abduktoren',
      'adductors': 'Adduktoren',
      'biceps': 'Bizeps',
      'calves': 'Waden',
      'chest': 'Brust',
      'forearms': 'Unterarme',
      'glutes': 'Gesäß',
      'hamstrings': 'Beinbeuger',
      'lats': 'Latissimus',
      'lower back': 'Unterer Rücken',
      'middle back': 'Mittlerer Rücken',
      'neck': 'Nacken',
      'quadriceps': 'Quadrizeps',
      'shoulders': 'Schultern',
      'traps': 'Trapezmuskel',
      'triceps': 'Trizeps',
    },
    'it': {
      'abdominals': 'Addominali',
      'abductors': 'Abduttori',
      'adductors': 'Adduttori',
      'biceps': 'Bicipiti',
      'calves': 'Polpacci',
      'chest': 'Pettorali',
      'forearms': 'Avambracci',
      'glutes': 'Glutei',
      'hamstrings': 'Femorali',
      'lats': 'Dorsali',
      'lower back': 'Lombari',
      'middle back': 'Schiena centrale',
      'neck': 'Collo',
      'quadriceps': 'Quadricipiti',
      'shoulders': 'Spalle',
      'traps': 'Trapezi',
      'triceps': 'Tricipiti',
    },
    'pt': {
      'abdominals': 'Abdominais',
      'abductors': 'Abdutores',
      'adductors': 'Adutores',
      'biceps': 'Bíceps',
      'calves': 'Panturrilhas',
      'chest': 'Peitoral',
      'forearms': 'Antebraços',
      'glutes': 'Glúteos',
      'hamstrings': 'Posterior da coxa',
      'lats': 'Dorsais',
      'lower back': 'Lombar',
      'middle back': 'Meio das costas',
      'neck': 'Pescoço',
      'quadriceps': 'Quadríceps',
      'shoulders': 'Ombros',
      'traps': 'Trapézio',
      'triceps': 'Tríceps',
    },
  };

  static const Map<String, Map<String, String>> _levelsDict = {
    'fr': {'beginner': 'Débutant', 'intermediate': 'Intermédiaire', 'expert': 'Expert'},
    'es': {'beginner': 'Principiante', 'intermediate': 'Intermedio', 'expert': 'Experto'},
    'de': {'beginner': 'Anfänger', 'intermediate': 'Fortgeschritten', 'expert': 'Experte'},
    'it': {'beginner': 'Principiante', 'intermediate': 'Intermedio', 'expert': 'Esperto'},
    'pt': {'beginner': 'Iniciante', 'intermediate': 'Intermediário', 'expert': 'Avançado'},
  };

  static const Map<String, Map<String, String>> _forcesDict = {
    'fr': {'push': 'Poussée', 'pull': 'Tirage', 'static': 'Statique'},
    'es': {'push': 'Empuje', 'pull': 'Tracción', 'static': 'Estático'},
    'de': {'push': 'Drücken', 'pull': 'Ziehen', 'static': 'Statisch'},
    'it': {'push': 'Spinta', 'pull': 'Trazione', 'static': 'Statico'},
    'pt': {'push': 'Empurrar', 'pull': 'Puxar', 'static': 'Estático'},
  };

  static const Map<String, Map<String, String>> _mechanicsDict = {
    'fr': {'compound': 'Polyarticulaire', 'isolation': 'Isolation'},
    'es': {'compound': 'Compuesto', 'isolation': 'Aislamiento'},
    'de': {'compound': 'Grundübung', 'isolation': 'Isolation'},
    'it': {'compound': 'Multiarticolare', 'isolation': 'Isolamento'},
    'pt': {'compound': 'Composto', 'isolation': 'Isolamento'},
  };

  static const Map<String, Map<String, String>> _equipmentDict = {
    'fr': {
      'body only': 'Poids du corps',
      'dumbbell': 'Haltères',
      'barbell': 'Barre',
      'cable': 'Poulie',
      'machine': 'Machine',
      'kettlebells': 'Kettlebells',
      'bands': 'Élastiques',
      'medicine ball': 'Médecine-ball',
      'exercise ball': 'Swiss ball',
      'foam roll': 'Rouleau de massage',
      'e-z curl bar': 'Barre EZ',
      'other': 'Autre',
    },
    'es': {
      'body only': 'Peso corporal',
      'dumbbell': 'Mancuernas',
      'barbell': 'Barra',
      'cable': 'Polea',
      'machine': 'Máquina',
      'kettlebells': 'Pesas rusas',
      'bands': 'Bandas elásticas',
      'medicine ball': 'Balón medicinal',
      'exercise ball': 'Pelota de ejercicio',
      'foam roll': 'Rodillo de espuma',
      'e-z curl bar': 'Barra Z',
      'other': 'Otro',
    },
    'de': {
      'body only': 'Eigengewicht',
      'dumbbell': 'Kurzhanteln',
      'barbell': 'Langhantel',
      'cable': 'Kabelzug',
      'machine': 'Maschine',
      'kettlebells': 'Kettlebells',
      'bands': 'Widerstandsbänder',
      'medicine ball': 'Medizinball',
      'exercise ball': 'Gymnastikball',
      'foam roll': 'Faszienrolle',
      'e-z curl bar': 'SZ-Stange',
      'other': 'Sonstiges',
    },
    'it': {
      'body only': 'Corpo libero',
      'dumbbell': 'Manubri',
      'barbell': 'Bilanciere',
      'cable': 'Cavi',
      'machine': 'Macchina',
      'kettlebells': 'Kettlebell',
      'bands': 'Elastici',
      'medicine ball': 'Palla medica',
      'exercise ball': 'Fitball',
      'foam roll': 'Foam roller',
      'e-z curl bar': 'Bilanciere EZ',
      'other': 'Altro',
    },
    'pt': {
      'body only': 'Peso corporal',
      'dumbbell': 'Halteres',
      'barbell': 'Barra',
      'cable': 'Cabo',
      'machine': 'Máquina',
      'kettlebells': 'Kettlebells',
      'bands': 'Elásticos',
      'medicine ball': 'Bola medicinal',
      'exercise ball': 'Bola suíça',
      'foam roll': 'Rolo de espuma',
      'e-z curl bar': 'Barra W',
      'other': 'Outro',
    },
  };

  static const Map<String, Map<String, String>> _categoriesDict = {
    'fr': {
      'strength': 'Musculation',
      'stretching': 'Étirements',
      'plyometrics': 'Pliométrie',
      'strongman': 'Strongman',
      'powerlifting': 'Force athlétique',
      'cardio': 'Cardio',
      'olympic weightlifting': 'Haltérophilie',
    },
    'es': {
      'strength': 'Fuerza',
      'stretching': 'Estiramientos',
      'plyometrics': 'Pliometría',
      'strongman': 'Strongman',
      'powerlifting': 'Levantamiento de potencia',
      'cardio': 'Cardio',
      'olympic weightlifting': 'Halterofilia',
    },
    'de': {
      'strength': 'Krafttraining',
      'stretching': 'Dehnen',
      'plyometrics': 'Plyometrie',
      'strongman': 'Strongman',
      'powerlifting': 'Kraftdreikampf',
      'cardio': 'Cardio',
      'olympic weightlifting': 'Gewichtheben',
    },
    'it': {
      'strength': 'Forza',
      'stretching': 'Stretching',
      'plyometrics': 'Pliometria',
      'strongman': 'Strongman',
      'powerlifting': 'Powerlifting',
      'cardio': 'Cardio',
      'olympic weightlifting': 'Sollevamento pesi',
    },
    'pt': {
      'strength': 'Musculação',
      'stretching': 'Alongamento',
      'plyometrics': 'Pliometria',
      'strongman': 'Strongman',
      'powerlifting': 'Powerlifting',
      'cardio': 'Cardio',
      'olympic weightlifting': 'Levantamento olímpico',
    },
  };

  String _lookupDict(
    Map<String, Map<String, String>> dict,
    String value,
    String langCode,
  ) {
    final key = value.trim().toLowerCase();
    final langMap = dict[langCode];
    if (langMap != null && langMap.containsKey(key)) {
      return langMap[key]!;
    }
    if (value.isEmpty) return value;
    return value[0].toUpperCase() + value.substring(1);
  }

  String translateMuscle(String muscle, String langCode) =>
      _lookupDict(_musclesDict, muscle, langCode);

  String translateLevel(String level, String langCode) =>
      _lookupDict(_levelsDict, level, langCode);

  String translateForce(String force, String langCode) =>
      _lookupDict(_forcesDict, force, langCode);

  String translateMechanic(String mechanic, String langCode) =>
      _lookupDict(_mechanicsDict, mechanic, langCode);

  String translateEquipment(String equipment, String langCode) =>
      _lookupDict(_equipmentDict, equipment, langCode);

  String translateCategory(String category, String langCode) =>
      _lookupDict(_categoriesDict, category, langCode);

  String getLocalizedName(ExerciseItem item, String langCode) {
    if (langCode == 'en') return item.name;
    final tr = _translationsByLang[langCode]?[item.id];
    if (tr?.name != null && tr!.name!.isNotEmpty) return tr.name!;
    return item.name;
  }

  List<String> getLocalizedInstructions(ExerciseItem item, String langCode) {
    if (langCode == 'en') return item.instructions;
    final tr = _translationsByLang[langCode]?[item.id];
    if (tr?.instructions != null && tr!.instructions!.isNotEmpty) {
      return tr.instructions!;
    }
    return item.instructions;
  }

  bool hasTranslatedInstructions(ExerciseItem item, String langCode) {
    if (langCode == 'en') return true;
    final tr = _translationsByLang[langCode]?[item.id];
    return tr?.instructions != null && tr!.instructions!.isNotEmpty;
  }

  /// Traduit un lot d'exercices (noms seuls ou noms + instructions) via la Cloud Function cachée.
  Future<bool> translateBatch(
    List<ExerciseItem> items,
    String langCode, {
    bool includeInstructions = false,
  }) async {
    if (langCode == 'en' || items.isEmpty) return false;
    final langCache = _translationsByLang.putIfAbsent(langCode, () => {});

    final pending = <ExerciseItem>[];
    for (final item in items) {
      final cached = langCache[item.id];
      final needsName = cached?.name == null || cached!.name!.isEmpty;
      final needsInst =
          includeInstructions &&
          item.instructions.isNotEmpty &&
          (cached?.instructions == null || cached!.instructions!.isEmpty);
      final flightKey = '${langCode}_${item.id}_${includeInstructions ? 'full' : 'name'}';
      if ((needsName || needsInst) && !_inFlightKeys.contains(flightKey)) {
        pending.add(item);
        _inFlightKeys.add(flightKey);
      }
      if (pending.length >= 20) break;
    }

    if (pending.isEmpty) return false;

    try {
      final res = await FirebaseFunctions.instance
          .httpsCallable('translateExercises')
          .call({
            'targetLang': langCode,
            'includeInstructions': includeInstructions,
            'clientBuildNumber': CURRENT_APP_BUILD_NUMBER,
            'exercises':
                pending
                    .map(
                      (e) => {
                        'id': e.id,
                        'name': e.name,
                        if (includeInstructions) 'instructions': e.instructions,
                      },
                    )
                    .toList(),
          });

      bool updated = false;
      if (res.data is Map && res.data['exercises'] is List) {
        for (final raw in (res.data['exercises'] as List)) {
          if (raw is! Map) continue;
          final id = raw['id']?.toString() ?? '';
          if (id.isEmpty) continue;
          final trName = raw['name']?.toString();
          final trInst =
              raw['instructions'] is List
                  ? (raw['instructions'] as List)
                      .map((s) => s.toString())
                      .where((s) => s.isNotEmpty)
                      .toList()
                  : null;
          final prev = langCache[id] ?? const ExerciseTranslation();
          langCache[id] = prev.merge(name: trName, instructions: trInst);
          updated = true;
        }
      }
      return updated;
    } catch (e) {
      GlobalSecurityHandler.handleFunctionsError(e);
      debugPrint('Erreur traduction exercices ($langCode): $e');
      return false;
    } finally {
      for (final item in pending) {
        _inFlightKeys.remove(
          '${langCode}_${item.id}_${includeInstructions ? 'full' : 'name'}',
        );
      }
    }
  }

  Future<List<ExerciseItem>> fetchExercises() async {
    if (_cachedExercises.isNotEmpty) return _cachedExercises;

    try {
      final response = await http.get(Uri.parse(_dbUrl));
      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        _cachedExercises = data.map((e) => ExerciseItem.fromJson(e)).toList();
        return _cachedExercises;
      } else {
        throw Exception('Failed to load exercises');
      }
    } catch (e) {
      debugPrint('Error fetching exercises: $e');
      return [];
    }
  }

  ExerciseItem? getExerciseById(String id) {
    try {
      return _cachedExercises.firstWhere((e) => e.id == id);
    } catch (_) {
      return null;
    }
  }

  List<ExerciseItem> search(String query, {String langCode = 'en'}) {
    if (query.isEmpty) return _cachedExercises;
    final lowerQuery = query.toLowerCase();
    return _cachedExercises.where((e) {
      final localizedName = getLocalizedName(e, langCode).toLowerCase();
      if (e.name.toLowerCase().contains(lowerQuery) ||
          localizedName.contains(lowerQuery)) {
        return true;
      }
      if (e.primaryMuscles.any(
        (m) =>
            m.toLowerCase().contains(lowerQuery) ||
            translateMuscle(m, langCode).toLowerCase().contains(lowerQuery),
      )) {
        return true;
      }
      if (e.equipment != null &&
          (e.equipment!.toLowerCase().contains(lowerQuery) ||
              translateEquipment(
                e.equipment!,
                langCode,
              ).toLowerCase().contains(lowerQuery))) {
        return true;
      }
      if (e.category.toLowerCase().contains(lowerQuery) ||
          translateCategory(
            e.category,
            langCode,
          ).toLowerCase().contains(lowerQuery)) {
        return true;
      }
      return false;
    }).toList();
  }
}
