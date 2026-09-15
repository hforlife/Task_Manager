class TaskCategory {
  const TaskCategory({
    this.id,
    required this.name,
    required this.icon,
    required this.color,
    required this.createdAt,
  });

  final int? id;
  final String name;
  final String icon;
  final int color;
  final DateTime createdAt;

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'icon': icon,
        'color': color,
        'created_at': createdAt.toIso8601String(),
      };

  factory TaskCategory.fromMap(Map<String, Object?> map) => TaskCategory(
        id: map['id'] as int?,
        name: map['name'] as String,
        icon: map['icon'] as String,
        color: map['color'] as int,
        createdAt: DateTime.parse(map['created_at'] as String),
      );
}
