import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:audioplayers/audioplayers.dart'; // <-- AJOUTÉ
import '../../models/task_model.dart';
import '../../services/notification_service.dart';

class TaskCard extends StatefulWidget {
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
  State<TaskCard> createState() => _TaskCardState();
}

class _TaskCardState extends State<TaskCard> {
  // Gestion de la lecture audio
  final AudioPlayer _audioPlayer = AudioPlayer();
  bool _isPlaying = false;
  Duration _duration = Duration.zero;
  Duration _position = Duration.zero;

  @override
  void initState() {
    super.initState();

    // Écouter les changements d'état du lecteur audio
    _audioPlayer.onPlayerStateChanged.listen((state) {
      if (mounted) {
        setState(() {
          _isPlaying = state == PlayerState.playing;
        });
      }
    });

    _audioPlayer.onDurationChanged.listen((newDuration) {
      if (mounted) setState(() => _duration = newDuration);
    });

    _audioPlayer.onPositionChanged.listen((newPosition) {
      if (mounted) setState(() => _position = newPosition);
    });
  }

  @override
  void dispose() {
    _audioPlayer.dispose(); // Très important pour éviter les fuites de mémoire
    super.dispose();
  }

  /// Basculer entre Lecture et Pause
  Future<void> _togglePlay() async {
    if (widget.task.audioPath == null) return;

    if (_isPlaying) {
      await _audioPlayer.pause();
    } else {
      // 🛠️ REMPLACE DeviceFilePathSource PAR DeviceSource POUR LA VERSION 5.2.1
      await _audioPlayer.play(DeviceFileSource(widget.task.audioPath!));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final String formattedDate =
        DateFormat('dd MMM yyyy à HH:mm', 'fr_FR').format(widget.task.dueDate);
    final overdue = !widget.task.isCompleted && widget.task.dueDate.isBefore(DateTime.now());

    final Map<String, String> frequencyLabels = {
      'once': 'Unique',
      'daily': 'Quotidien',
      'weekly': 'Hebdo',
      'monthly': 'Mensuel',
    };

    return Dismissible(
      key: Key('task_${widget.task.id}'),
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
        if (widget.task.id != null) {
          await NotificationService.instance
              .cancelTaskReminders(widget.task.id!);
        }
        widget.onDeleted();
      },
      child: Card(
        elevation: widget.task.isCompleted ? 0 : 2,
        margin: EdgeInsets.zero,
        color: widget.task.isCompleted
            ? theme.colorScheme.surfaceVariant.withOpacity(0.3)
            : theme.colorScheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: widget.task.isCompleted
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
                // Checkbox Statut
                Transform.scale(
                  scale: 1.1,
                  child: Checkbox(
                    value: widget.task.isCompleted,
                    activeColor: theme.colorScheme.primary,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(5)),
                    onChanged: (_) async {
                      if (!widget.task.isCompleted && widget.task.id != null) {
                        await NotificationService.instance
                            .cancelTaskReminders(widget.task.id!);
                      }
                      widget.onStatusChanged();
                    },
                  ),
                ),
                const SizedBox(width: 8),

                // Textes de la tâche
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.task.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: widget.task.isCompleted
                              ? theme.colorScheme.outline
                              : theme.colorScheme.onSurface,
                          decoration: widget.task.isCompleted
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                      if (widget.task.categoryName != null || overdue) ...[
                        const SizedBox(height: 6),
                        Wrap(spacing: 6, children: [
                          if (widget.task.categoryName != null)
                            Chip(
                              visualDensity: VisualDensity.compact,
                              avatar: Text(widget.task.categoryIcon ?? '📌'),
                              label: Text(widget.task.categoryName!, style: const TextStyle(fontSize: 11)),
                            ),
                          if (overdue)
                            Chip(
                              visualDensity: VisualDensity.compact,
                              avatar: Icon(Icons.warning_amber_rounded, size: 15, color: theme.colorScheme.error),
                              label: Text('EN RETARD', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: theme.colorScheme.error)),
                            ),
                        ]),
                      ],
                      if (widget.task.description.isNotEmpty &&
                          widget.task.description != widget.task.title) ...[
                        const SizedBox(height: 2),
                        Text(
                          widget.task.description,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            fontSize: 13,
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),

                      // Meta-données
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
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
                            '${widget.task.repeatCount == 999 ? '∞' : widget.task.repeatCount} (${frequencyLabels[widget.task.frequency]})',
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

                // ================= COMPOSANT AUDIO SUR LA CARTE =================
                if (widget.task.audioPath != null) ...[
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    onPressed: _togglePlay,
                    style: IconButton.styleFrom(
                      backgroundColor: _isPlaying
                          ? Colors.red.withOpacity(0.15)
                          : theme.colorScheme.primaryContainer,
                    ),
                    icon: Icon(
                      _isPlaying
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                      color: _isPlaying
                          ? Colors.red
                          : theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                ],
                // ================================================================
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Boîte de dialogue détaillée mise à jour avec barre de progression audio
  void _showTaskDetailsDialog(
      BuildContext context, ThemeData theme, String formattedDate) {
    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        // Permet de mettre à jour le slider dans le dialogue
        builder: (context, setDialogState) {
          // On synchronise les écouteurs pour mettre à jour la boîte de dialogue en temps réel
          _audioPlayer.onPositionChanged.listen((p) {
            if (context.mounted) setDialogState(() => _position = p);
          });

          return AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            title: Row(
              children: [
                Icon(
                  widget.task.isCompleted
                      ? Icons.check_circle_rounded
                      : Icons.pending_actions_rounded,
                  color: widget.task.isCompleted
                      ? Colors.green
                      : theme.colorScheme.primary,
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
                Text(widget.task.title,
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.bold)),
                const Divider(height: 20),
                Text('Commande vocale / Description',
                    style: TextStyle(
                        fontSize: 12,
                        color: theme.colorScheme.outline,
                        fontWeight: FontWeight.bold)),
                Text(
                    widget.task.description.isNotEmpty
                        ? widget.task.description
                        : "Aucune description",
                    style: const TextStyle(
                        fontSize: 14, fontStyle: FontStyle.italic)),

                // ============ LECTEUR AUDIO AVANCÉ DANS LES DÉTAILS ============
                if (widget.task.audioPath != null) ...[
                  const Divider(height: 20),
                  Text('Note Vocale (Bambara)',
                      style: TextStyle(
                          fontSize: 12,
                          color: theme.colorScheme.outline,
                          fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      IconButton.filled(
                        onPressed: () async {
                          await _togglePlay();
                          setDialogState(
                              () {}); // Force la mise à jour de l'icône dans la boîte
                        },
                        icon: Icon(_isPlaying
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded),
                      ),
                      Expanded(
                        child: Slider(
                          min: 0.0,
                          max: _duration.inMilliseconds.toDouble() > 0
                              ? _duration.inMilliseconds.toDouble()
                              : 1.0,
                          value: _position.inMilliseconds.toDouble(),
                          onChanged: (value) async {
                            final position =
                                Duration(milliseconds: value.toInt());
                            await _audioPlayer.seek(position);
                          },
                        ),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(_formatDuration(_position),
                            style: const TextStyle(
                                fontSize: 11, color: Colors.grey)),
                        Text(_formatDuration(_duration),
                            style: const TextStyle(
                                fontSize: 11, color: Colors.grey)),
                      ],
                    ),
                  ),
                ],
                // ===============================================================

                const Divider(height: 20),
                _buildDialogMetaRow(Icons.event_note_rounded, 'Planifié le :',
                    formattedDate, theme),
                const SizedBox(height: 8),
                _buildDialogMetaRow(
                    Icons.notifications_active_rounded,
                    'Rappels :',
                    '${widget.task.repeatCount == 999 ? 'Illimités' : '${widget.task.repeatCount} fois'} (Cycle: ${widget.task.currentRepeat}/${widget.task.repeatCount})',
                    theme),
                const SizedBox(height: 8),
                _buildDialogMetaRow(
                    Icons.flag_rounded,
                    'Statut actuel :',
                    widget.task.isCompleted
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
                onPressed: () {
                  _audioPlayer.stop(); // Coupe le son proprement si on ferme
                  Navigator.pop(context);
                },
                child: const Text('Fermer',
                    style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          );
        },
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

  /// Outil pour formater proprement le temps (0:15)
  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, "0");
    String twoDigitMinutes = twoDigits(duration.inMinutes.remainder(60));
    String twoDigitSeconds = twoDigits(duration.inSeconds.remainder(60));
    return "$twoDigitMinutes:$twoDigitSeconds";
  }
}
