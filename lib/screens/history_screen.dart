import 'package:flutter/material.dart';
import '../database/database_helper.dart';
import '../models/task_model.dart';

class HistoryScreen extends StatefulWidget {
  final VoidCallback onTaskUpdated;
  
  const HistoryScreen({super.key, required this.onTaskUpdated});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  List<Task> _completedTasks = [];
  double _completionRate = 0.0;
  int _totalTasks = 0;
  
  final DatabaseHelper _db = DatabaseHelper.instance;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final completed = await _db.getCompletedTasks();
    final rate = await _db.getCompletionRate();
    final total = await _db.getTotalTasksCount();
    
    setState(() {
      _completedTasks = completed;
      _completionRate = rate;
      _totalTasks = total;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Historique & Statistiques'),
        elevation: 0,
      ),
      body: Column(
        children: [
          _buildStatisticsCard(),
          Expanded(
            child: _completedTasks.isEmpty
                ? const Center(child: Text('Aucune tâche terminée'))
                : ListView.builder(
                    itemCount: _completedTasks.length,
                    itemBuilder: (context, index) {
                      final task = _completedTasks[index];
                      return Card(
                        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                        child: ListTile(
                          leading: const Icon(Icons.check_circle, color: Colors.green),
                          title: Text(task.title),
                          subtitle: Text(
                            'Terminée le ${task.dueDate.day}/${task.dueDate.month}/${task.dueDate.year}',
                          ),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline, color: Colors.red),
                            onPressed: () async {
                              await _db.deleteTask(task.id!);
                              _loadData();
                              widget.onTaskUpdated();
                            },
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatisticsCard() {
    final completedCount = _completedTasks.length;
    final remainingTasks = _totalTasks - completedCount;
    
    return Card(
      margin: const EdgeInsets.all(16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            const Text(
              'Statistiques',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            LinearProgressIndicator(
              value: _completionRate,
              backgroundColor: Colors.grey[300],
              valueColor: const AlwaysStoppedAnimation<Color>(Colors.green),
              minHeight: 10,
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildStatCircle(
                  'Terminées',
                  completedCount.toString(),
                  Colors.green,
                ),
                _buildStatCircle(
                  'Restantes',
                  remainingTasks.toString(),
                  Colors.orange,
                ),
                _buildStatCircle(
                  'Total',
                  _totalTasks.toString(),
                  Colors.blue,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatCircle(String label, String value, Color color) {
    return Column(
      children: [
        Container(
          width: 60,
          height: 60,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color.withOpacity(0.1),
            border: Border.all(color: color, width: 2),
          ),
          child: Center(
            child: Text(
              value,
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: color),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(label, style: const TextStyle(fontSize: 12)),
      ],
    );
  }
}
