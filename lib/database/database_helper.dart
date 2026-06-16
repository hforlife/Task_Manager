import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/task_model.dart';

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
      version: 1,
      onCreate: _createDB,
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
        voice_command TEXT
      )
    ''');
  }

  Future<int> insertTask(Task task) async {
    final db = await database;
    return await db.insert('tasks', task.toMap());
  }

  Future<List<Task>> getAllTasks() async {
    final db = await database;
    final result = await db.query('tasks', orderBy: 'due_date ASC');
    return result.map((json) => Task.fromMap(json)).toList();
  }

  Future<List<Task>> getTasksByDate(DateTime date) async {
    final db = await database;
    final startOfDay = DateTime(date.year, date.month, date.day);
    final endOfDay = startOfDay.add(Duration(days: 1));

    final result = await db.query(
      'tasks',
      where: 'due_date >= ? AND due_date < ? AND is_completed = 0',
      whereArgs: [startOfDay.toIso8601String(), endOfDay.toIso8601String()],
      orderBy: 'due_date ASC',
    );
    return result.map((json) => Task.fromMap(json)).toList();
  }

  Future<List<Task>> getUpcomingTasks() async {
    final db = await database;
    final now = DateTime.now();

    final result = await db.query(
      'tasks',
      where: 'due_date > ? AND is_completed = 0',
      whereArgs: [now.toIso8601String()],
      orderBy: 'due_date ASC',
      limit: 50,
    );
    return result.map((json) => Task.fromMap(json)).toList();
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
