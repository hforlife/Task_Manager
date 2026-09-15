import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/task_model.dart';
import '../models/category_model.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('tasks.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 3,
      onCreate: _createDB,
      onUpgrade: _upgradeDB,
    );
  }

  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE tasks(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        description TEXT,
        due_date TEXT NOT NULL,
        frequency TEXT NOT NULL,
        repeat_count INTEGER NOT NULL,
        current_repeat INTEGER NOT NULL,
        is_completed INTEGER NOT NULL,
        created_at TEXT NOT NULL,
        voice_command TEXT,
        audio_path TEXT,
        reminder_mode TEXT NOT NULL DEFAULT 'voice',
        category_id INTEGER REFERENCES categories(id) ON DELETE SET NULL
      )
    ''');
    await _createCategories(db);
    await _seedDefaultCategories(db);
  }

  Future<void> _upgradeDB(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      final columns = await db.rawQuery('PRAGMA table_info(tasks)');
      final names = columns.map((column) => column['name']).toSet();
      if (!names.contains('audio_path')) {
        await db.execute('ALTER TABLE tasks ADD COLUMN audio_path TEXT');
      }
      if (!names.contains('reminder_mode')) {
        await db.execute(
          "ALTER TABLE tasks ADD COLUMN reminder_mode TEXT NOT NULL DEFAULT 'voice'",
        );
      }
    }
    if (oldVersion < 3) {
      await _createCategories(db);
      final columns = await db.rawQuery('PRAGMA table_info(tasks)');
      if (!columns.any((column) => column['name'] == 'category_id')) {
        await db.execute(
          'ALTER TABLE tasks ADD COLUMN category_id INTEGER REFERENCES categories(id) ON DELETE SET NULL',
        );
      }
      await _seedDefaultCategories(db);
    }
  }

  Future<void> _createCategories(Database db) => db.execute('''
    CREATE TABLE IF NOT EXISTS categories(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      name TEXT NOT NULL COLLATE NOCASE UNIQUE,
      icon TEXT NOT NULL,
      color INTEGER NOT NULL,
      created_at TEXT NOT NULL
    )
  ''');

  Future<void> _seedDefaultCategories(Database db) async {
    const defaults = [
      ['Travail', '💼', 4280391411],
      ['Personnel', '🏠', 4283215696],
      ['Rendez-vous', '📅', 4288423856],
      ['Courses', '🛒', 4284955319],
      ['Santé', '❤️', 4294198070],
      ['Important', '⭐', 4294951175],
      ['Autre', '📌', 4286611584],
    ];
    final createdAt = DateTime.now().toIso8601String();
    for (final item in defaults) {
      await db.insert(
        'categories',
        {'name': item[0], 'icon': item[1], 'color': item[2], 'created_at': createdAt},
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
  }

  String get _taskSelect => '''
    SELECT t.*, c.name AS category_name, c.icon AS category_icon,
           c.color AS category_color
    FROM tasks t LEFT JOIN categories c ON c.id = t.category_id
  ''';

  Future<int> insertTask(Task task) async {
    final db = await database;
    return await db.insert('tasks', task.toMap());
  }

  Future<List<Task>> getAllTasks() async {
    final db = await database;
    final result = await db.rawQuery('$_taskSelect ORDER BY t.due_date ASC');
    return result.map((json) => Task.fromMap(json)).toList();
  }

  Future<Task?> getTask(int id) async {
    final db = await database;
    final rows = await db.rawQuery('$_taskSelect WHERE t.id = ? LIMIT 1', [id]);
    return rows.isEmpty ? null : Task.fromMap(rows.first);
  }

  Future<List<Task>> getTasksByDate(DateTime date) async {
    final db = await database;
    final startOfDay = DateTime(date.year, date.month, date.day);
    final endOfDay = startOfDay.add(Duration(days: 1));

    final result = await db.rawQuery(
      '$_taskSelect WHERE t.due_date >= ? AND t.due_date < ? AND t.is_completed = 0 ORDER BY t.due_date ASC',
      [startOfDay.toIso8601String(), endOfDay.toIso8601String()],
    );
    return result.map((json) => Task.fromMap(json)).toList();
  }

  Future<List<Task>> getUpcomingTasks() async {
    final db = await database;
    final now = DateTime.now();

    final result = await db.rawQuery(
      '$_taskSelect WHERE t.due_date > ? AND t.is_completed = 0 ORDER BY t.due_date ASC LIMIT 50',
      [now.toIso8601String()],
    );
    return result.map((json) => Task.fromMap(json)).toList();
  }

  Future<List<Task>> getOverdueTasks() async {
    final db = await database;
    final rows = await db.rawQuery(
      '$_taskSelect WHERE t.due_date < ? AND t.is_completed = 0 ORDER BY t.due_date ASC',
      [DateTime.now().toIso8601String()],
    );
    return rows.map(Task.fromMap).toList();
  }

  Future<List<Task>> getCompletedTasks() async {
    final db = await database;
    final result = await db.query(
      'tasks',
      where: 'is_completed = 1',
      orderBy: 'created_at DESC',
      limit: 100,
    );
    return result.map((json) => Task.fromMap(json)).toList();
  }

  Future<int> updateTask(Task task) async {
    final db = await database;
    return await db.update(
      'tasks',
      task.toMap(),
      where: 'id = ?',
      whereArgs: [task.id],
    );
  }

  Future<int> deleteTask(int id) async {
    final db = await database;
    return await db.delete(
      'tasks',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> countTasksUsingAudio(String audioPath, {int? exceptTaskId}) async {
    final db = await database;
    final result = await db.rawQuery(
      'SELECT COUNT(*) AS count FROM tasks WHERE audio_path = ?${exceptTaskId == null ? '' : ' AND id != ?'}',
      [audioPath, if (exceptTaskId != null) exceptTaskId],
    );
    return Sqflite.firstIntValue(result) ?? 0;
  }

  Future<List<TaskCategory>> getCategories() async {
    final db = await database;
    final rows = await db.query('categories', orderBy: 'name COLLATE NOCASE');
    return rows.map(TaskCategory.fromMap).toList();
  }

  Future<int> insertCategory(TaskCategory category) async {
    final db = await database;
    return db.insert('categories', category.toMap()..remove('id'));
  }

  Future<int> updateCategory(TaskCategory category) async {
    final db = await database;
    return db.update('categories', category.toMap()..remove('id'),
        where: 'id = ?', whereArgs: [category.id]);
  }

  Future<int> deleteCategory(int id) async {
    final db = await database;
    return db.transaction((txn) async {
      await txn.update('tasks', {'category_id': null},
          where: 'category_id = ?', whereArgs: [id]);
      return txn.delete('categories', where: 'id = ?', whereArgs: [id]);
    });
  }

  Future<int> getTotalTasksCount() async {
    final db = await database;
    final result = await db.query('tasks', columns: ['id']);
    return result.length;
  }

  Future<double> getCompletionRate() async {
    final db = await database;
    final total = await getTotalTasksCount();
    if (total == 0) return 0.0;

    final completed = await db.query(
      'tasks',
      columns: ['id'],
      where: 'is_completed = 1',
    );
    return completed.length / total;
  }

  Future<void> close() async {
    final db = await database;
    db.close();
  }
}
