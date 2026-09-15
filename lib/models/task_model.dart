enum ReminderMode {
  notification,
  voice,
  voiceAndNotification;

  static ReminderMode fromDatabase(String? value) {
    return ReminderMode.values.firstWhere(
      (mode) => mode.name == value,
      orElse: () => ReminderMode.voice,
    );
  }
}

class Task {
  int? id;
  String title;
  String description;
  DateTime dueDate;
  String frequency; // 'once', 'daily', 'weekly', 'monthly'
  int repeatCount;
  int currentRepeat;
  bool isCompleted;
  DateTime createdAt;
  String? voiceCommand;
  String? audioPath;
  ReminderMode reminderMode;
  int? categoryId;
  String? categoryName;
  String? categoryIcon;
  int? categoryColor;

  Task({
    this.id,
    required this.title,
    required this.description,
    required this.dueDate,
    required this.frequency,
    required this.repeatCount,
    this.currentRepeat = 0,
    this.isCompleted = false,
    required this.createdAt,
    this.voiceCommand,
    this.audioPath,
    this.reminderMode = ReminderMode.voice,
    this.categoryId,
    this.categoryName,
    this.categoryIcon,
    this.categoryColor,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'due_date': dueDate.toIso8601String(),
      'frequency': frequency,
      'repeat_count': repeatCount,
      'current_repeat': currentRepeat,
      'is_completed': isCompleted ? 1 : 0,
      'created_at': createdAt.toIso8601String(),
      'voice_command': voiceCommand,
      'audio_path': audioPath, // <-- AJOUTÉ POUR SQLITE
      'reminder_mode': reminderMode.name,
      'category_id': categoryId,
    };
  }

  factory Task.fromMap(Map<String, dynamic> map) {
    return Task(
      id: map['id'],
      title: map['title'],
      description: map['description'],
      dueDate: DateTime.parse(map['due_date']),
      frequency: map['frequency'],
      repeatCount: map['repeat_count'],
      currentRepeat: map['current_repeat'],
      isCompleted: map['is_completed'] == 1,
      createdAt: DateTime.parse(map['created_at']),
      voiceCommand: map['voice_command'],
      audioPath: map['audio_path'], // <-- AJOUTÉ POUR LA RÉCUPÉRATION
      reminderMode: ReminderMode.fromDatabase(map['reminder_mode'] as String?),
      categoryId: map['category_id'] as int?,
      categoryName: map['category_name'] as String?,
      categoryIcon: map['category_icon'] as String?,
      categoryColor: map['category_color'] as int?,
    );
  }
}
