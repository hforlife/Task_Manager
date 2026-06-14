import 'package:flutter/material.dart';
import '../database/database_helper.dart';
import '../models/task_model.dart';
import 'add_task_screen.dart';
import 'history_screen.dart';
import 'widgets/task_card.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;
  List<Task> _todayTasks = [];
  List<Task> _upcomingTasks = [];
  int _totalTasks = 0;
  double _completionRate = 0.0;

  final DatabaseHelper _db = DatabaseHelper.instance;

  // Palette de couleurs moderne
  static const Color primaryColor = Color(0xFF5B67F2);
  static const Color secondaryColor = Color(0xFF7C3AED);
  static const Color successColor = Color(0xFF22C55E);
  static const Color backgroundColor = Color(0xFFF7F8FC);

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final today = DateTime.now();
    final todayTasks = await _db.getTasksByDate(today);
    final upcomingTasks = await _db.getUpcomingTasks();
    final total = await _db.getTotalTasksCount();
    final rate = await _db.getCompletionRate();

    setState(() {
      _todayTasks = todayTasks;
      _upcomingTasks = upcomingTasks;
      _totalTasks = total;
      _completionRate = rate;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,
      body: _selectedIndex == 0 ? _buildHomeScreen() : _buildOtherScreens(),
      bottomNavigationBar: _buildBottomNavigationBar(),
      floatingActionButton: _selectedIndex == 0
          ? FloatingActionButton.extended(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const AddTaskScreen()),
          ).then((_) => _loadData());
        },
        icon: const Icon(Icons.add),
        label: const Text("Nouvelle tâche"),
        backgroundColor: primaryColor,
      )
          : null,
    );
  }

  Widget _buildOtherScreens() {
    final screens = [
      const SizedBox.shrink(), // Placeholder pour l'accueil
      const AddTaskScreen(),
      HistoryScreen(onTaskUpdated: _loadData),
    ];
    return screens[_selectedIndex];
  }

  Widget _buildBottomNavigationBar() {
    return NavigationBar(
      height: 75,
      elevation: 8,
      backgroundColor: Colors.white,
      indicatorColor: primaryColor.withOpacity(0.2),
      selectedIndex: _selectedIndex,
      onDestinationSelected: (index) {
        setState(() {
          _selectedIndex = index;
        });
      },
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.home_outlined),
          selectedIcon: Icon(Icons.home),
          label: "Accueil",
        ),
        NavigationDestination(
          icon: Icon(Icons.add_circle_outline),
          selectedIcon: Icon(Icons.add_circle),
          label: "Ajouter",
        ),
        NavigationDestination(
          icon: Icon(Icons.history_outlined),
          selectedIcon: Icon(Icons.history),
          label: "Historique",
        ),
      ],
    );
  }

  Widget _buildHomeScreen() {
    return CustomScrollView(
      slivers: [
        // Header moderne avec dégradé
        SliverAppBar(
          expandedHeight: 180,
          pinned: true,
          backgroundColor: Colors.transparent,
          elevation: 0,
          flexibleSpace: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Color(0xFF4F46E5),
                  Color(0xFF6366F1),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: const FlexibleSpaceBar(
              title: Text(
                "TaskFlow",
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
          ),
          actions: [
            IconButton(
              onPressed: _loadData,
              icon: const Icon(Icons.refresh_rounded, color: Colors.white),
            )
          ],
        ),

        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Message de bienvenue
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Bonjour 👋",
                      style: Theme.of(context)
                          .textTheme
                          .headlineSmall
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      "Voici vos tâches d'aujourd'hui.",
                      style: TextStyle(
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 20),

                // Dashboard statistiques moderne
                _buildStatsCard(),

                const SizedBox(height: 20),

                // Barre de progression
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Progression",
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.grey.shade700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: LinearProgressIndicator(
                        value: _completionRate,
                        minHeight: 10,
                        backgroundColor: Colors.grey.shade200,
                        color: successColor,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      "${(_completionRate * 100).toInt()}% complété",
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 24),

                // Section Tâches du jour
                _buildSectionTitle('Tâches du jour', Icons.calendar_today),
                const SizedBox(height: 12),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 500),
                  child: Column(
                    key: ValueKey(_todayTasks.length),
                    children: _buildTaskList(_todayTasks, isToday: true),
                  ),
                ),

                const SizedBox(height: 24),

                // Section Tâches à venir
                _buildSectionTitle('Tâches à venir', Icons.schedule),
                const SizedBox(height: 12),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 500),
                  child: Column(
                    key: ValueKey(_upcomingTasks.length),
                    children: _buildTaskList(_upcomingTasks, isToday: false),
                  ),
                ),

                const SizedBox(height: 80), // Espace pour le FAB
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStatsCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          colors: [
            Color(0xff5B67F2),
            Color(0xff7A7DFF),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.blue.withOpacity(.3),
            blurRadius: 20,
            offset: const Offset(0, 10),
          )
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: _buildDashboardItem(
              Icons.task_alt_rounded,
              "Tâches",
              _totalTasks.toString(),
            ),
          ),
          Container(
            width: 1,
            height: 70,
            color: Colors.white24,
          ),
          Expanded(
            child: _buildDashboardItem(
              Icons.check_circle,
              "Réussite",
              "${(_completionRate * 100).toInt()}%",
            ),
          )
        ],
      ),
    );
  }

  Widget _buildDashboardItem(
      IconData icon,
      String title,
      String value,
      ) {
    return Column(
      children: [
        CircleAvatar(
          radius: 25,
          backgroundColor: Colors.white24,
          child: Icon(icon, color: Colors.white),
        ),
        const SizedBox(height: 12),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 28,
          ),
        ),
        Text(
          title,
          style: const TextStyle(
            color: Colors.white70,
          ),
        )
      ],
    );
  }

  Widget _buildSectionTitle(String title, IconData icon) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: primaryColor.withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            icon,
            color: primaryColor,
            size: 24,
          ),
        ),
        const SizedBox(width: 15),
        Text(
          title,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  List<Widget> _buildTaskList(List<Task> tasks, {required bool isToday}) {
    if (tasks.isEmpty) {
      return [
        Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: Column(
              children: [
                Icon(
                  isToday ? Icons.celebration_outlined : Icons.inbox_outlined,
                  size: 80,
                  color: Colors.grey.shade400,
                ),
                const SizedBox(height: 15),
                Text(
                  isToday ? "Aucune tâche" : "Aucune tâche à venir",
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey.shade700,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  isToday
                      ? "Profitez de votre journée 🎉"
                      : "Vous êtes à jour ! ✨",
                  style: TextStyle(
                    color: Colors.grey.shade600,
                    fontSize: 14,
                  ),
                )
              ],
            ),
          ),
        ),
      ];
    }

    return tasks.asMap().entries.map((entry) {
      int index = entry.key;
      Task task = entry.value;
      return AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
        child: FadeTransition(
          opacity: CurvedAnimation(
            parent: const AlwaysStoppedAnimation(1.0),
            curve: Interval(
              index * 0.05,
              1.0,
              curve: Curves.easeOut,
            ),
          ),
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0.1, 0),
              end: Offset.zero,
            ).animate(CurvedAnimation(
              parent: const AlwaysStoppedAnimation(1.0),
              curve: Interval(
                index * 0.05,
                1.0,
                curve: Curves.easeOut,
              ),
            )),
            child: TaskCard(
              task: task,
              onStatusChanged: () async {
                task.isCompleted = !task.isCompleted;
                await _db.updateTask(task);
                _loadData();
              },
              onDeleted: () async {
                await _db.deleteTask(task.id!);
                _loadData();
              },
            ),
          ),
        ),
      );
    }).toList();
  }
}