import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../models/task_model.dart';
import '../../services/notification_service.dart';

class TaskCard extends StatelessWidget {
  final Task task;
  final VoidCallback onStatusChanged;
  final VoidCallback onDeleted;

  const TaskCard({
    super.key,
    required this.task,
    required this.onStatusChanged,
    required this.onDeleted,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final String formattedDate =
        DateFormat('dd MMM yyyy à HH:mm', 'fr_FR').format(task.dueDate);

    // Dictionnaire visuel des fréquences
    final Map<String, String> frequencyLabels = {
      'once': 'Unique',
      'daily': 'Quotidien',
      'weekly': 'Hebdo',
      'monthly': 'Mensuel',
    };

    return Dismissible(
      key: Key('task_${task.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: theme.colorScheme.errorContainer,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Icon(Icons.delete_sweep_rounded,
            color: theme.colorScheme.onErrorContainer, size: 28),
      ),
      onDismissed: (direction) async {
        // Sécurité : Annuler d'abord les alarmes programmées
        if (task.id != null) {
          await NotificationService.instance.cancelTaskReminders(task.id!);
        }
        onDeleted();
      },
      child: Card(
        elevation: task.isCompleted ? 0 : 2,
        margin: EdgeInsets.zero,
        color: task.isCompleted
            ? theme.colorScheme.surfaceVariant.withOpacity(0.3)
            : theme.colorScheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: task.isCompleted
                ? Colors.transparent
                : theme.colorScheme.outlineVariant.withOpacity(0.5),
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _showTaskDetailsDialog(context, theme, formattedDate),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            child: Row(
              children: [
                // Zone interactive du Checkbox
                Transform.scale(
                  scale: 1.1,
                  child: Checkbox(
                    value: task.isCompleted,
                    activeColor: theme.colorScheme.primary,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(5)),
                    onChanged: (_) async {
                      // Si la tâche est marquée comme terminée, on coupe ses rappels futurs
                      if (!task.isCompleted && task.id != null) {
                        await NotificationService.instance
                            .cancelTaskReminders(task.id!);
                      }
                      onStatusChanged();
                    },
                  ),
                ),
                const SizedBox(width: 8),

                // Contenu textuel de la tâche
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        task.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: task.isCompleted
                              ? theme.colorScheme.outline
                              : theme.colorScheme.onSurface,
                          decoration: task.isCompleted
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                      if (task.description.isNotEmpty &&
                          task.description != task.title) ...[
                        const SizedBox(height: 2),
                        Text(
                          task.description,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            fontSize: 13,
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),

                      // Badges et Meta-données temporelles
                      // Badges et Meta-données temporelles
                      Row(
                        crossAxisAlignment:
                            CrossAxisAlignment.center, // <-- Remplacé ici
                        children: [
                          Icon(Icons.calendar_month_rounded,
                              size: 14, color: theme.colorScheme.primary),
                          const SizedBox(width: 4),
                          Text(
                            formattedDate,
                            style: TextStyle(
                                fontSize: 11,
                                color: theme.colorScheme.onSurfaceVariant,
                                fontWeight: FontWeight.w500),
                          ),
                          const SizedBox(width: 12),
                          Icon(Icons.repeat_one_on_rounded,
                              size: 14, color: theme.colorScheme.secondary),
                          const SizedBox(width: 4),
                          Text(
                            '${task.repeatCount == 999 ? '∞' : task.repeatCount} (${frequencyLabels[task.frequency]})',
                            style: TextStyle(
                                fontSize: 11,
                                color: theme.colorScheme.onSurfaceVariant,
                                fontWeight: FontWeight.w500),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Boîte de dialogue détaillée au format Material 3
  void _showTaskDetailsDialog(
      BuildContext context, ThemeData theme, String formattedDate) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Row(
          children: [
            Icon(
              task.isCompleted
                  ? Icons.check_circle_rounded
                  : Icons.pending_actions_rounded,
              color:
                  task.isCompleted ? Colors.green : theme.colorScheme.primary,
            ),
            const SizedBox(width: 10),
            const Expanded(
                child: Text('Détails de la tâche',
                    style: TextStyle(fontWeight: FontWeight.bold))),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Objectif',
                style: TextStyle(
                    fontSize: 12,
                    color: theme.colorScheme.outline,
                    fontWeight: FontWeight.bold)),
            Text(task.title,
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const Divider(height: 20),
            Text('Commande vocale / Description',
                style: TextStyle(
                    fontSize: 12,
                    color: theme.colorScheme.outline,
                    fontWeight: FontWeight.bold)),
            Text(
                task.description.isNotEmpty
                    ? task.description
                    : "Aucune description",
                style:
                    const TextStyle(fontSize: 14, fontStyle: FontStyle.italic)),
            const Divider(height: 20),
            _buildDialogMetaRow(Icons.event_note_rounded, 'Planifié le :',
                formattedDate, theme),
            const SizedBox(height: 8),
            _buildDialogMetaRow(
                Icons.notifications_active_rounded,
                'Rappels :',
                '${task.repeatCount == 999 ? 'Illimités' : '${task.repeatCount} fois'} (Cycle: ${task.currentRepeat}/${task.repeatCount})',
                theme),
            const SizedBox(height: 8),
            _buildDialogMetaRow(
                Icons.flag_rounded,
                'Statut actuel :',
                task.isCompleted
                    ? "Terminée (Hors ligne)"
                    : "Active (Alertes configurées)",
                theme),
          ],
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10))),
            onPressed: () => Navigator.pop(context),
            child: const Text('Fermer',
                style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Widget _buildDialogMetaRow(
      IconData icon, String label, String value, ThemeData theme) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: theme.colorScheme.primary),
        const SizedBox(width: 6),
        Text('$label ',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
        Expanded(child: Text(value, style: const TextStyle(fontSize: 13))),
      ],
    );
  }
}
