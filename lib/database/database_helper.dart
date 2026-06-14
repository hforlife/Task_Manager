import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/task_model.dart';

// ─────────────────────────────────────────────────────────────────────────────
// DatabaseHelper — v2
//
// AMÉLIORATIONS vs v1 :
//   • Migration versionnée (v1 → v2) sans perte de données
//   • Nouveaux champs : due_time, repeat_interval, completed_at, source
//   • Indexes SQL sur les colonnes les plus interrogées
//   • Insertion batch transactionnelle (insertTasks)
//   • Suppression batch (deleteTasks)
//   • Nouvelles requêtes : getOverdueTasks, searchTasks, getTaskById,
//     setCompleted, decrementRepeatCount
//   • Statistiques globales en une seule requête (getStatsSummary)
//   • Compteurs optimisés via Sqflite.firstIntValue (évite de charger
//     toutes les lignes en mémoire)
//   • Gestion propre de la fermeture de la connexion
//   • Requêtes BETWEEN pour les dates (plus fiable que >= / <)
//   • assert() et commentaires pour faciliter la maintenance
// ─────────────────────────────────────────────────────────────────────────────

class DatabaseHelper {
  // ── Constantes ─────────────────────────────────────────────────────────────

  static const String _dbName = 'tasks.db';
  static const int _dbVersion = 2;
  static const String _tableTasks = 'tasks';

  // ── Singleton ──────────────────────────────────────────────────────────────

  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  // ── Accès à la base ────────────────────────────────────────────────────────

  Future<Database> get database async {
    // Opérateur ??= : plus idiomatique que le if-null de la v1
    _database ??= await _initDB(_dbName);
    return _database!;
  }

  Future<Database> _initDB(String fileName) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, fileName);

    return openDatabase(
      path,
      version: _dbVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
      // Active les clés étrangères à chaque ouverture de connexion
      onOpen: (db) => db.execute('PRAGMA foreign_keys = ON'),
    );
  }

  // ── Création & migrations ──────────────────────────────────────────────────

  /// Crée le schéma complet (nouvelle installation).
  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE $_tableTasks (
        id               INTEGER PRIMARY KEY AUTOINCREMENT,
        title            TEXT    NOT NULL,
        description      TEXT    NOT NULL DEFAULT '',
        due_date         TEXT    NOT NULL,
        due_time         TEXT    NOT NULL DEFAULT '',
        frequency        TEXT    NOT NULL DEFAULT 'once',
        repeat_count     INTEGER NOT NULL DEFAULT 1,
        repeat_interval  INTEGER NOT NULL DEFAULT 15,
        current_repeat   INTEGER NOT NULL DEFAULT 0,
        is_completed     INTEGER NOT NULL DEFAULT 0,
        completed_at     TEXT,
        source           TEXT    NOT NULL DEFAULT 'text',
        voice_command    TEXT    NOT NULL DEFAULT '',
        created_at       TEXT    NOT NULL
      )
    ''');

    // Index 1 : filtrage par date (requête la plus fréquente)
    await db.execute(
      'CREATE INDEX idx_due_date ON $_tableTasks (due_date)',
    );
    // Index 2 : filtrage par statut (terminé / en cours)
    await db.execute(
      'CREATE INDEX idx_completed ON $_tableTasks (is_completed)',
    );
    // Index 3 : combiné date+statut (getTasksByDate, getOverdueTasks)
    await db.execute(
      'CREATE INDEX idx_due_completed ON $_tableTasks (due_date, is_completed)',
    );
  }

  /// Migration incrémentale : ajoute les nouvelles colonnes sans recréer la table.
  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      // v1 → v2 : colonnes manquantes + indexes
      for (final sql in const [
        'ALTER TABLE $_tableTasks ADD COLUMN due_time TEXT NOT NULL DEFAULT ""',
        'ALTER TABLE $_tableTasks ADD COLUMN repeat_interval INTEGER NOT NULL DEFAULT 15',
        'ALTER TABLE $_tableTasks ADD COLUMN completed_at TEXT',
        'ALTER TABLE $_tableTasks ADD COLUMN source TEXT NOT NULL DEFAULT "text"',
        'CREATE INDEX IF NOT EXISTS idx_due_date ON $_tableTasks (due_date)',
        'CREATE INDEX IF NOT EXISTS idx_completed ON $_tableTasks (is_completed)',
        'CREATE INDEX IF NOT EXISTS idx_due_completed ON $_tableTasks (due_date, is_completed)',
      ]) {
        await db.execute(sql);
      }
    }
    // Ajoutez ici de nouveaux blocs `if (oldVersion < 3)` pour les versions futures
  }

  // ── CRUD ───────────────────────────────────────────────────────────────────

  /// Insère une tâche et retourne son ID auto-généré.
  Future<int> insertTask(Task task) async {
    final db = await database;
    final map = task.toMap()..remove('id'); // laisse l'AUTOINCREMENT agir
    return db.insert(
      _tableTasks,
      map,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Insère plusieurs tâches en une seule transaction batch (import, seed…).
  Future<void> insertTasks(List<Task> tasks) async {
    if (tasks.isEmpty) return;
    final db = await database;
    await db.transaction((txn) async {
      final batch = txn.batch();
      for (final task in tasks) {
        batch.insert(
          _tableTasks,
          task.toMap()..remove('id'),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  /// Met à jour une tâche complète. Exige un ID valide.
  Future<int> updateTask(Task task) async {
    assert(task.id != null, 'updateTask : l\'ID est requis');
    final db = await database;
    return db.update(
      _tableTasks,
      task.toMap(),
      where: 'id = ?',
      whereArgs: [task.id],
    );
  }

  /// Supprime une tâche et retourne le nombre de lignes supprimées.
  Future<int> deleteTask(int id) async {
    final db = await database;
    return db.delete(_tableTasks, where: 'id = ?', whereArgs: [id]);
  }

  /// Supprime plusieurs tâches en une seule opération SQL (évite N requêtes).
  Future<int> deleteTasks(List<int> ids) async {
    if (ids.isEmpty) return 0;
    final db = await database;
    final placeholders = List.filled(ids.length, '?').join(',');
    return db.delete(
      _tableTasks,
      where: 'id IN ($placeholders)',
      whereArgs: ids,
    );
  }

  // ── Requêtes de lecture ────────────────────────────────────────────────────

  /// Récupère une tâche par son ID (retourne null si introuvable).
  Future<Task?> getTaskById(int id) async {
    final db = await database;
    final rows = await db.query(
      _tableTasks,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isEmpty ? null : Task.fromMap(rows.first);
  }

  /// Toutes les tâches, triées par échéance croissante.
  Future<List<Task>> getAllTasks() async {
    final db = await database;
    final rows = await db.query(_tableTasks, orderBy: 'due_date ASC');
    return rows.map(Task.fromMap).toList();
  }

  /// Tâches non terminées pour un jour précis.
  Future<List<Task>> getTasksByDate(DateTime date) async {
    final db = await database;
    // BETWEEN est plus lisible et évite le bug de la v1 (endOfDay exclusif)
    final start = DateTime(date.year, date.month, date.day).toIso8601String();
    final end   = DateTime(date.year, date.month, date.day, 23, 59, 59).toIso8601String();

    final rows = await db.query(
      _tableTasks,
      where: 'due_date BETWEEN ? AND ? AND is_completed = 0',
      whereArgs: [start, end],
      orderBy: 'due_date ASC',
    );
    return rows.map(Task.fromMap).toList();
  }

  /// Tâches à venir (non terminées, échéance future).
  Future<List<Task>> getUpcomingTasks({int limit = 50}) async {
    final db = await database;
    final rows = await db.query(
      _tableTasks,
      where: 'due_date > ? AND is_completed = 0',
      whereArgs: [DateTime.now().toIso8601String()],
      orderBy: 'due_date ASC',
      limit: limit,
    );
    return rows.map(Task.fromMap).toList();
  }

  /// Tâches en retard (échéance dépassée, non terminées) — absent de la v1.
  Future<List<Task>> getOverdueTasks() async {
    final db = await database;
    final rows = await db.query(
      _tableTasks,
      where: 'due_date < ? AND is_completed = 0',
      whereArgs: [DateTime.now().toIso8601String()],
      orderBy: 'due_date ASC',
    );
    return rows.map(Task.fromMap).toList();
  }

  /// Tâches terminées, de la plus récente à la plus ancienne.
  Future<List<Task>> getCompletedTasks({int limit = 100}) async {
    final db = await database;
    final rows = await db.query(
      _tableTasks,
      where: 'is_completed = 1',
      orderBy: 'completed_at DESC',
      limit: limit,
    );
    return rows.map(Task.fromMap).toList();
  }

  /// Recherche textuelle sur titre ET description.
  Future<List<Task>> searchTasks(String query) async {
    if (query.trim().isEmpty) return getAllTasks();
    final db = await database;
    final like = '%${query.trim()}%';
    final rows = await db.query(
      _tableTasks,
      where: '(title LIKE ? OR description LIKE ?) AND is_completed = 0',
      whereArgs: [like, like],
      orderBy: 'due_date ASC',
    );
    return rows.map(Task.fromMap).toList();
  }

  // ── Actions rapides ────────────────────────────────────────────────────────

  /// Marque une tâche terminée ou non et met à jour la date de complétion.
  Future<void> setCompleted(int id, {bool completed = true}) async {
    final db = await database;
    await db.update(
      _tableTasks,
      {
        'is_completed': completed ? 1 : 0,
        'completed_at': completed ? DateTime.now().toIso8601String() : null,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Incrémente le compteur de rappels déclenchés et retourne la valeur courante.
  /// Utilisé par le [NotificationService] après chaque rappel.
  Future<int> incrementCurrentRepeat(int id) async {
    final db = await database;
    final rows = await db.query(
      _tableTasks,
      columns: ['current_repeat', 'repeat_count'],
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return 0;

    final current = (rows.first['current_repeat'] as int?) ?? 0;
    final max     = (rows.first['repeat_count']   as int?) ?? 1;
    final next    = (current + 1).clamp(0, max);

    await db.update(
      _tableTasks,
      {'current_repeat': next},
      where: 'id = ?',
      whereArgs: [id],
    );
    return next;
  }

  // ── Statistiques ───────────────────────────────────────────────────────────

  /// Nombre total de tâches — utilise firstIntValue, pas de chargement mémoire.
  Future<int> getTotalCount() async {
    final db = await database;
    return Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM $_tableTasks'),
    ) ?? 0;
  }

  Future<int> getCompletedCount() async {
    final db = await database;
    return Sqflite.firstIntValue(
      await db.rawQuery(
        'SELECT COUNT(*) FROM $_tableTasks WHERE is_completed = 1',
      ),
    ) ?? 0;
  }

  Future<int> getPendingCount() async {
    final db = await database;
    return Sqflite.firstIntValue(
      await db.rawQuery(
        'SELECT COUNT(*) FROM $_tableTasks WHERE is_completed = 0',
      ),
    ) ?? 0;
  }

  Future<int> getOverdueCount() async {
    final db = await database;
    return Sqflite.firstIntValue(
      await db.rawQuery(
        'SELECT COUNT(*) FROM $_tableTasks WHERE due_date < ? AND is_completed = 0',
        [DateTime.now().toIso8601String()],
      ),
    ) ?? 0;
  }

  /// Taux de réalisation global (0.0 → 1.0).
  Future<double> getCompletionRate() async {
    final total = await getTotalCount();
    if (total == 0) return 0.0;
    return (await getCompletedCount()) / total;
  }

  /// Toutes les statistiques en une seule requête SQL (dashboard).
  /// Évite 4 allers-retours base de données séparés.
  Future<Map<String, int>> getStatsSummary() async {
    final db = await database;
    final now = DateTime.now().toIso8601String();

    final rows = await db.rawQuery('''
      SELECT
        COUNT(*)                                                      AS total,
        SUM(is_completed)                                             AS completed,
        SUM(CASE WHEN is_completed = 0              THEN 1 ELSE 0 END) AS pending,
        SUM(CASE WHEN due_date < ? AND is_completed = 0 THEN 1 ELSE 0 END) AS overdue
      FROM $_tableTasks
    ''', [now]);

    if (rows.isEmpty) {
      return {'total': 0, 'completed': 0, 'pending': 0, 'overdue': 0};
    }
    final r = rows.first;
    return {
      'total':     (r['total']     as int?) ?? 0,
      'completed': (r['completed'] as int?) ?? 0,
      'pending':   (r['pending']   as int?) ?? 0,
      'overdue':   (r['overdue']   as int?) ?? 0,
    };
  }

  // ── Maintenance ────────────────────────────────────────────────────────────

  /// Supprime toutes les tâches terminées (nettoyage historique).
  Future<int> clearCompleted() async {
    final db = await database;
    return db.delete(_tableTasks, where: 'is_completed = 1');
  }

  /// Réinitialise complètement la base (à n'utiliser qu'en développement).
  Future<void> resetDatabase() async {
    final db = await database;
    await db.delete(_tableTasks);
  }

  /// Ferme proprement la connexion et réinitialise le singleton.
  Future<void> close() async {
    if (_database?.isOpen ?? false) {
      await _database!.close();
      _database = null;
    }
  }
}