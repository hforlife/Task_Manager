import 'dart:io';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import '../database/database_helper.dart';
import '../models/task_model.dart';
import '../models/category_model.dart';
import 'add_task_screen.dart';
import 'history_screen.dart';
import 'widgets/task_card.dart';
import 'task_detail_screen.dart';
import '../services/notification_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentTabIndex = 0;
  List<Task> _todayTasks = [];
  List<Task> _upcomingTasks = [];
  List<Task> _overdueTasks = [];
  List<TaskCategory> _categories = const [];
  int? _categoryFilter;
  StreamSubscription<Map<Object?, Object?>>? _routeSubscription;
  int _totalTasks = 0;
  double _completionRate = 0.0;

  final DatabaseHelper _db = DatabaseHelper.instance;

  @override
  void initState() {
    super.initState();
    _loadData();
    _routeSubscription = NotificationService.instance.routes.listen(_handleRoute);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final target = await NotificationService.instance.getLaunchTarget();
      if (target != null) _handleRoute(target);
    });
  }

  void _handleRoute(Map<Object?, Object?> value) {
    if (!mounted) return;
    if (value['route'] == 'add') {
      _navigateToAddTask();
    } else if (value['route'] == 'task') {
      final id = value['taskId'];
      if (id is int && id >= 0) {
        Navigator.push(context, MaterialPageRoute(builder: (_) => TaskDetailScreen(taskId: id)))
            .then((_) => _loadData());
      }
    }
  }

  Future<void> _loadData() async {
    final today = DateTime.now();
    final startTomorrow = DateTime(today.year, today.month, today.day + 1);
    final todayTasks = (await _db.getTasksByDate(today))
        .where((task) => !task.dueDate.isBefore(today))
        .toList();
    final upcomingTasks = (await _db.getUpcomingTasks())
        .where((task) => !task.dueDate.isBefore(startTomorrow))
        .toList();
    final overdueTasks = await _db.getOverdueTasks();
    final categories = await _db.getCategories();
    final total = await _db.getTotalTasksCount();
    final rate = await _db.getCompletionRate();

    if (mounted) {
      setState(() {
        _todayTasks = todayTasks;
        _upcomingTasks = upcomingTasks;
        _overdueTasks = overdueTasks;
        _categories = categories;
        _totalTasks = total;
        _completionRate = rate;
      });
    }
  }

  /// Ouvre l'écran d'ajout sous forme de route ou de BottomSheet
  void _navigateToAddTask() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const AddTaskScreen()),
    );
    // Si une tâche a été ajoutée, on rafraîchit les données
    _loadData();
  }

  @override
  Widget build(BuildContext context) {
    // Liste des vues principales (Le bouton Ajouter est maintenant un FAB global)
    final views = [
      _buildHomeDashboard(),
      HistoryScreen(onTaskUpdated: _loadData),
    ];

    return Scaffold(
      body: views[_currentTabIndex],

      // FloatingActionButton moderne et flottant pour l'ajout rapide
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _navigateToAddTask,
        elevation: 4,
        icon: const Icon(Icons.add_rounded),
        label: const Text("Nouvelle tâche",
            style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,

      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentTabIndex,
        onDestinationSelected: (index) {
          setState(() {
            _currentTabIndex = index;
          });
        },
        height: 65,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_customize_outlined),
            selectedIcon: Icon(Icons.dashboard_customize),
            label: 'Tableau de bord',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_toggle_off_outlined),
            selectedIcon: Icon(Icons.history_rounded),
            label: 'Historique',
          ),
        ],
      ),
    );
  }

  /// Vue du Tableau de Bord Principal
  Widget _buildHomeDashboard() {
    final theme = Theme.of(context);

    return RefreshIndicator(
      onRefresh: _loadData,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverAppBar.large(
            title: Row(
              children: [
                // Intégration de l'icône seule de manière fluide
                Image.asset(
                  'assets/logo_icon.png',
                  height: 32,
                  width: 32,
                  fit: BoxFit.contain,
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Maestro',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        color: theme.colorScheme.onBackground,
                        fontSize: 24, // Ajustement de la taille pour la Row
                      ),
                    ),
                    Text(
                      'Vos objectifs hors ligne',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.refresh_rounded),
                onPressed: _loadData,
              ),
              const SizedBox(width: 8),
            ],
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                  16, 8, 16, 100), // Marge en bas pour ne pas cacher par le FAB
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildModernStatsCard(theme),
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 42,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: FilterChip(
                            selected: _categoryFilter == null,
                            label: const Text('Toutes'),
                            onSelected: (_) => setState(() => _categoryFilter = null),
                          ),
                        ),
                        ..._categories.map((category) => Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: FilterChip(
                                selected: _categoryFilter == category.id,
                                avatar: Text(category.icon),
                                label: Text(category.name),
                                onSelected: (_) => setState(() => _categoryFilter = category.id),
                              ),
                            )),
                      ],
                    ),
                  ),
                  if (_filtered(_overdueTasks).isNotEmpty) ...[
                    const SizedBox(height: 28),
                    _buildSectionHeader('En retard', _filtered(_overdueTasks).length),
                    const SizedBox(height: 12),
                    ..._buildTaskList(_filtered(_overdueTasks)),
                  ],
                  const SizedBox(height: 28),
                  _buildSectionHeader('Aujourd’hui', _filtered(_todayTasks).length),
                  const SizedBox(height: 12),
                  ..._buildTaskList(_filtered(_todayTasks)),
                  const SizedBox(height: 28),
                  _buildSectionHeader('À venir', _filtered(_upcomingTasks).length),
                  const SizedBox(height: 12),
                  ..._buildTaskList(_filtered(_upcomingTasks)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Task> _filtered(List<Task> tasks) => _categoryFilter == null
      ? tasks
      : tasks.where((task) => task.categoryId == _categoryFilter).toList();

  /// Widget de Statistiques Premium avec un graphique Circulaire (PieChart)
  Widget _buildModernStatsCard(ThemeData theme) {
    final int completedTasks = (_totalTasks * _completionRate).round();
    final int remainingTasks = _totalTasks - completedTasks;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            theme.colorScheme.primaryContainer.withOpacity(0.7),
            theme.colorScheme.surfaceVariant.withOpacity(0.4)
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
            color: theme.colorScheme.outlineVariant.withOpacity(0.5)),
      ),
      child: Row(
        children: [
          // Graphique en anneau dynamique
          SizedBox(
            height: 85,
            width: 85,
            child: PieChart(
              PieChartData(
                sectionsSpace: 4,
                centerSpaceRadius: 28,
                startDegreeOffset: -90,
                sections: [
                  PieChartSectionData(
                    color: theme.colorScheme.primary,
                    value: _totalTasks == 0 ? 0 : completedTasks.toDouble(),
                    title: '',
                    radius: 12,
                  ),
                  PieChartSectionData(
                    color: theme.colorScheme.outlineVariant,
                    value: _totalTasks == 0 ? 1 : remainingTasks.toDouble(),
                    title: '',
                    radius: 10,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 24),
          // Indicateurs textuels
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Progression',
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(
                  '${(_completionRate * 100).toInt()}% des tâches accomplies',
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
                const Divider(height: 16, thickness: 0.5),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _buildMiniIndicator(
                        'Total', _totalTasks, theme.colorScheme.onSurface),
                    _buildMiniIndicator(
                        'Faites', completedTasks, theme.colorScheme.primary),
                  ],
                ),
              ],
            ),
          )
        ],
      ),
    );
  }

  Widget _buildMiniIndicator(String label, int count, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)),
        Text(
          '$count',
          style: TextStyle(
              fontSize: 16, fontWeight: FontWeight.bold, color: color),
        ),
      ],
    );
  }

  Widget _buildSectionHeader(String title, int count) {
    final theme = Theme.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: theme.textTheme.titleLarge
              ?.copyWith(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        Container(
          // padding: const EdgeInsets.symmetric(horizontal: 10, py: 4),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: theme.colorScheme.primary.withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            '$count',
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: theme.colorScheme.primary),
          ),
        ),
      ],
    );
  }

  List<Widget> _buildTaskList(List<Task> tasks) {
    if (tasks.isEmpty) {
      return [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 32),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Column(
            children: [
              Icon(Icons.assignment_turned_in_outlined,
                  color: Colors.grey, size: 40),
              SizedBox(height: 8),
              Text('Aucune tâche pour le moment',
                  style: TextStyle(color: Colors.grey, fontSize: 14)),
            ],
          ),
        ),
      ];
    }

    return tasks
        .map((task) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: TaskCard(
                task: task,
                onStatusChanged: () async {
                  task.isCompleted = !task.isCompleted;
                  await _db.updateTask(task);
                  await NotificationService.instance.updateWidget();
                  _loadData();
                },
                onDeleted: () async {
                  final audioPath = task.audioPath;
                  await _db.deleteTask(task.id!);
                  if (audioPath != null &&
                      await _db.countTasksUsingAudio(audioPath) == 0) {
                    final file = File(audioPath);
                    if (await file.exists()) await file.delete();
                  }
                  await NotificationService.instance.updateWidget();
                  _loadData();
                },
              ),
            ))
        .toList();
  }

  @override
  void dispose() {
    _routeSubscription?.cancel();
    super.dispose();
  }
}
