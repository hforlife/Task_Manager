import 'package:flutter/foundation.dart';

// ─────────────────────────────────────────────────────────────────────────────
// task_model.dart — v2
//
// AMÉLIORATIONS vs v1 :
//   • Enums TaskFrequency et TaskSource à la place des String bruts
//     → impossible de stocker une valeur invalide en base
//   • @immutable + tous les champs en final → Thread-safe, prêt pour Provider
//   • Nouveaux champs : dueTime, repeatInterval, completedAt, source, voiceCommand (non-nullable)
//   • copyWith() : mises à jour partielles sans reconstruire à la main
//   • Propriétés calculées : isOverdue, isToday, isPending,
//     remainingRepeats, allRepeatsSent, nextReminderAt, repeatProgress,
//     effectiveDueDateTime
//   • fromMap null-safe avec _parseDate() (plus aucun crash sur données corrompues)
//   • toMap() n'inclut 'id' que s'il est non-null → l'AUTOINCREMENT SQLite
//     fonctionne correctement sur INSERT
//   • == et hashCode basés sur l'ID (comparaison structurelle correcte)
//   • toString() lisible pour les logs/debugger
// ─────────────────────────────────────────────────────────────────────────────

// ── Énumérations ──────────────────────────────────────────────────────────────

/// Fréquence de récurrence d'une tâche.
enum TaskFrequency {
  once,
  daily,
  weekly,
  monthly;

  /// Libellé affiché à l'utilisateur (français).
  String get label => switch (this) {
        TaskFrequency.once    => 'Une fois',
        TaskFrequency.daily   => 'Quotidien',
        TaskFrequency.weekly  => 'Hebdomadaire',
        TaskFrequency.monthly => 'Mensuel',
      };

  /// Valeur persistée en base de données.
  String get dbValue => name; // 'once' | 'daily' | 'weekly' | 'monthly'

  /// Reconstruit l'enum depuis la valeur SQLite avec fallback sécurisé.
  static TaskFrequency fromString(String? value) => switch (value) {
        'daily'   => TaskFrequency.daily,
        'weekly'  => TaskFrequency.weekly,
        'monthly' => TaskFrequency.monthly,
        _         => TaskFrequency.once, // valeur inconnue → 'once' par défaut
      };
}

/// Origine de la saisie d'une tâche.
enum TaskSource {
  text,
  voice;

  String get dbValue => name; // 'text' | 'voice'

  static TaskSource fromString(String? value) =>
      value == 'voice' ? TaskSource.voice : TaskSource.text;
}

// ── Modèle principal ──────────────────────────────────────────────────────────

/// Représente une tâche avec son planning de rappels.
///
/// La classe est **immuable** : toute modification passe par [copyWith].
/// Cela la rend compatible avec Provider/Riverpod et évite les mutations
/// accidentelles en dehors de la couche données.
@immutable
class Task {
  final int? id;

  /// Titre court affiché dans les listes et les notifications.
  final String title;

  /// Description longue (optionnelle).
  final String description;

  /// Date d'échéance (sans heure — stockée séparément dans [dueTime]).
  final DateTime dueDate;

  /// Heure d'échéance au format "HH:mm" (ex : "08:30").
  /// Chaîne vide si aucune heure précise n'est définie.
  final String dueTime;

  /// Type de récurrence de la tâche.
  final TaskFrequency frequency;

  /// Nombre total de rappels à envoyer. -1 signifie infini (jusqu'à validation).
  final int repeatCount;

  /// Intervalle en minutes entre deux rappels successifs.
  final int repeatInterval;

  /// Nombre de rappels déjà déclenchés.
  final int currentRepeat;

  final bool isCompleted;

  /// Horodatage de complétion (null si la tâche est encore en cours).
  final DateTime? completedAt;

  /// Indique si la tâche a été créée par saisie clavier ou commande vocale.
  final TaskSource source;

  /// Transcription brute de la commande vocale (vide si source == text).
  final String voiceCommand;

  final DateTime createdAt;

  const Task({
    this.id,
    required this.title,
    this.description = '',
    required this.dueDate,
    this.dueTime = '',
    this.frequency = TaskFrequency.once,
    this.repeatCount = 1,
    this.repeatInterval = 15,
    this.currentRepeat = 0,
    this.isCompleted = false,
    this.completedAt,
    this.source = TaskSource.text,
    this.voiceCommand = '',
    required this.createdAt,
  });

  // ── Propriétés calculées ───────────────────────────────────────────────────

  /// DateTime combinant [dueDate] et [dueTime], utilisé pour programmer
  /// les notifications locales.
  DateTime? get effectiveDueDateTime {
    if (dueTime.isEmpty) return dueDate;
    final parts = dueTime.split(':');
    if (parts.length < 2) return dueDate;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null) return dueDate;
    return DateTime(dueDate.year, dueDate.month, dueDate.day, h, m);
  }

  /// Vrai si la tâche est en retard (échéance passée, non terminée).
  bool get isOverdue {
    if (isCompleted) return false;
    final due = effectiveDueDateTime;
    return due != null && due.isBefore(DateTime.now());
  }

  /// Vrai si la tâche est prévue pour aujourd'hui.
  bool get isToday {
    final now = DateTime.now();
    return dueDate.year == now.year &&
        dueDate.month == now.month &&
        dueDate.day == now.day;
  }

  /// Vrai si la tâche est dans le futur (pas encore échue, non terminée).
  bool get isUpcoming {
    if (isCompleted) return false;
    final due = effectiveDueDateTime ?? dueDate;
    return due.isAfter(DateTime.now());
  }

  /// Vrai si la tâche n'est pas encore terminée.
  bool get isPending => !isCompleted;

  /// Nombre de rappels restants à envoyer. Retourne -1 si infini.
  int get remainingRepeats {
    if (repeatCount == -1) return -1;
    return (repeatCount - currentRepeat).clamp(0, repeatCount);
  }

  /// Vrai si tous les rappels programmés ont été envoyés.
  bool get allRepeatsSent =>
      repeatCount != -1 && currentRepeat >= repeatCount;

  /// Prochain déclenchement calculé à partir de l'échéance + les intervalles
  /// déjà écoulés. Retourne null si la tâche est terminée ou épuisée.
  DateTime? get nextReminderAt {
    if (isCompleted || allRepeatsSent) return null;
    final base = effectiveDueDateTime;
    if (base == null) return null;
    return base.add(Duration(minutes: repeatInterval * currentRepeat));
  }

  /// Progression des rappels envoyés entre 0.0 et 1.0 (pour ProgressBar).
  double get repeatProgress {
    if (repeatCount <= 0) return 0.0;
    return (currentRepeat / repeatCount).clamp(0.0, 1.0);
  }

  // ── copyWith ───────────────────────────────────────────────────────────────

  /// Retourne une nouvelle instance avec les champs modifiés.
  ///
  /// Utilisez [clearCompletedAt] à true pour explicitement remettre
  /// [completedAt] à null (cas : désarchivage d'une tâche).
  Task copyWith({
    int? id,
    String? title,
    String? description,
    DateTime? dueDate,
    String? dueTime,
    TaskFrequency? frequency,
    int? repeatCount,
    int? repeatInterval,
    int? currentRepeat,
    bool? isCompleted,
    DateTime? completedAt,
    bool clearCompletedAt = false,
    TaskSource? source,
    String? voiceCommand,
    DateTime? createdAt,
  }) {
    return Task(
      id:             id             ?? this.id,
      title:          title          ?? this.title,
      description:    description    ?? this.description,
      dueDate:        dueDate        ?? this.dueDate,
      dueTime:        dueTime        ?? this.dueTime,
      frequency:      frequency      ?? this.frequency,
      repeatCount:    repeatCount    ?? this.repeatCount,
      repeatInterval: repeatInterval ?? this.repeatInterval,
      currentRepeat:  currentRepeat  ?? this.currentRepeat,
      isCompleted:    isCompleted    ?? this.isCompleted,
      // clearCompletedAt permet de forcer null sans ambiguïté
      completedAt: clearCompletedAt ? null : completedAt ?? this.completedAt,
      source:         source         ?? this.source,
      voiceCommand:   voiceCommand   ?? this.voiceCommand,
      createdAt:      createdAt      ?? this.createdAt,
    );
  }

  // ── Sérialisation SQLite ───────────────────────────────────────────────────

  /// Convertit la tâche en Map pour sqflite.
  ///
  /// L'ID est omis s'il est null pour que SQLite génère l'AUTOINCREMENT.
  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'title':           title,
      'description':     description,
      'due_date':        dueDate.toIso8601String(),
      'due_time':        dueTime,
      'frequency':       frequency.dbValue,
      'repeat_count':    repeatCount,
      'repeat_interval': repeatInterval,
      'current_repeat':  currentRepeat,
      'is_completed':    isCompleted ? 1 : 0,
      'completed_at':    completedAt?.toIso8601String(),
      'source':          source.dbValue,
      'voice_command':   voiceCommand,
      'created_at':      createdAt.toIso8601String(),
    };
  }

  /// Reconstruit une Task depuis une ligne SQLite.
  ///
  /// Tous les champs ont des valeurs par défaut : aucun crash possible
  /// même si la base contient des colonnes manquantes (migration partielle).
  factory Task.fromMap(Map<String, dynamic> map) {
    return Task(
      id:             map['id'] as int?,
      title:          (map['title']        as String?) ?? '',
      description:    (map['description']  as String?) ?? '',
      dueDate:        _parseDate(map['due_date']),
      dueTime:        (map['due_time']     as String?) ?? '',
      frequency:      TaskFrequency.fromString(map['frequency'] as String?),
      repeatCount:    (map['repeat_count']    as int?) ?? 1,
      repeatInterval: (map['repeat_interval'] as int?) ?? 15,
      currentRepeat:  (map['current_repeat']  as int?) ?? 0,
      isCompleted:    (map['is_completed']    as int?) == 1,
      completedAt:    map['completed_at'] != null
                          ? _parseDate(map['completed_at'])
                          : null,
      source:         TaskSource.fromString(map['source'] as String?),
      voiceCommand:   (map['voice_command'] as String?) ?? '',
      createdAt:      _parseDate(map['created_at']),
    );
  }

  /// Parse une date ISO8601 avec fallback sur [DateTime.now()] en cas d'erreur.
  /// Évite tout crash sur des données corrompues ou des migrations incomplètes.
  static DateTime _parseDate(dynamic value) {
    if (value is String && value.isNotEmpty) {
      return DateTime.tryParse(value) ?? DateTime.now();
    }
    return DateTime.now();
  }

  // ── Égalité & débogage ─────────────────────────────────────────────────────

  /// Deux tâches sont égales si elles partagent le même ID.
  /// Les instances sans ID (avant insertion) ne sont jamais égales.
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Task && id != null && id == other.id);

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() =>
      'Task('
      'id: $id, '
      'title: "$title", '
      'due: ${dueDate.toIso8601String().substring(0, 10)} $dueTime, '
      'freq: ${frequency.name}, '
      'repeats: $currentRepeat/$repeatCount, '
      'completed: $isCompleted'
      ')';
}