import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../database/database_helper.dart';
import '../models/task_model.dart';
import '../models/category_model.dart';
import '../services/notification_service.dart';

class TaskDetailScreen extends StatefulWidget {
  const TaskDetailScreen({super.key, required this.taskId});
  final int taskId;

  @override
  State<TaskDetailScreen> createState() => _TaskDetailScreenState();
}

class _TaskDetailScreenState extends State<TaskDetailScreen> {
  Task? _task;

  @override
  void initState() {
    super.initState();
    DatabaseHelper.instance.getTask(widget.taskId).then((value) {
      if (mounted) setState(() => _task = value);
    });
  }

  Future<void> _complete() async {
    final task = _task;
    if (task == null) return;
    task.isCompleted = true;
    await DatabaseHelper.instance.updateTask(task);
    await NotificationService.instance.cancelTaskReminders(task.id!);
    await NotificationService.instance.updateWidget();
    if (mounted) Navigator.pop(context, true);
  }

  Future<void> _changeCategory() async {
    final task = _task;
    if (task == null) return;
    final categories = await DatabaseHelper.instance.getCategories();
    if (!mounted) return;
    final selected = await showModalBottomSheet<TaskCategory?>(
      context: context,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const ListTile(title: Text('Choisir une catégorie', style: TextStyle(fontWeight: FontWeight.w800))),
            ListTile(
              title: const Text('Sans catégorie'),
              onTap: () => Navigator.pop(
                context,
                TaskCategory(name: '', icon: '', color: 0, createdAt: DateTime.now()),
              ),
            ),
            ...categories.map((category) => ListTile(
                  leading: Text(category.icon),
                  title: Text(category.name),
                  trailing: category.id == task.categoryId ? const Icon(Icons.check_rounded) : null,
                  onTap: () => Navigator.pop(context, category),
                )),
          ],
        ),
      ),
    );
    if (selected == null) return;
    task.categoryId = selected.id;
    task.categoryName = selected.id == null ? null : selected.name;
    task.categoryIcon = selected.id == null ? null : selected.icon;
    await DatabaseHelper.instance.updateTask(task);
    if (task.dueDate.isAfter(DateTime.now())) {
      await NotificationService.instance.scheduleTaskReminders(task);
    }
    await NotificationService.instance.updateWidget();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final task = _task;
    return Scaffold(
      appBar: AppBar(title: const Text('Détail de la tâche')),
      body: task == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.all(24), children: [
              if (task.categoryName != null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: Chip(label: Text('${task.categoryIcon ?? '📌'}  ${task.categoryName}')),
                ),
              TextButton.icon(onPressed: _changeCategory, icon: const Icon(Icons.edit_rounded), label: const Text('Modifier la catégorie')),
              const SizedBox(height: 18),
              Text(task.title, style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
              if (task.description.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(task.description, style: Theme.of(context).textTheme.bodyLarge),
              ],
              const SizedBox(height: 28),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.alarm_rounded),
                title: const Text('Échéance'),
                subtitle: Text(DateFormat('EEEE d MMMM à HH:mm', 'fr_FR').format(task.dueDate)),
              ),
              const SizedBox(height: 32),
              FilledButton.icon(
                onPressed: task.isCompleted ? null : _complete,
                icon: const Icon(Icons.check_circle_rounded),
                label: Text(task.isCompleted ? 'Tâche terminée' : 'Marquer comme terminée'),
                style: FilledButton.styleFrom(padding: const EdgeInsets.all(18)),
              ),
            ]),
    );
  }
}
