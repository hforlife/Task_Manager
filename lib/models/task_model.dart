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
    );
  }
}
