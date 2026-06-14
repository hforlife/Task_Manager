// lib/widgets/task_card.dart
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../models/task_model.dart';
import '../../theme/app_theme.dart';

// ─────────────────────────────────────────────────────────────────────────────
// TaskCard — v2
//
// AMÉLIORATIONS vs v1 :
//   • Import notification_service supprimé (jamais utilisé dans la v1)
//   • Magic number 999 remplacé par la convention -1 du modèle amélioré
//   • Couleurs : AppColors au lieu de Colors.grey / Colors.red hardcodés
//   • Formatage des dates via intl (DateFormat) — plus de formatage manuel fragile
//   • Checkbox animé (AnimatedContainer) à la place du Material Checkbox
//   • AnimatedContainer sur la carte pour la transition complétion
//   • Indicateurs visuels : bordure colorée selon état (retard, today, terminée)
//   • Chip de fréquence (TaskFrequency.label) et indicateur source voix
//   • Barre de progression des rappels + heure du prochain rappel
//   • Swipe-to-delete via Dismissible avec fond rouge + confirmation dialog
//   • Callback onEdit optionnel (crayon) en plus de onDeleted
//   • Dialog de détail enrichi : toutes les infos + boutons Modifier/Terminer/Rouvrir
//   • 3 sous-widgets privés (_ActionIcon, _MetaChip, _DetailRow) pour un
//     build() lisible et des éléments facilement testables
// ─────────────────────────────────────────────────────────────────────────────

class TaskCard extends StatelessWidget {
  final Task task;
  final VoidCallback onStatusChanged;
  final VoidCallback onDeleted;

  /// Callback optionnel vers l'écran d'édition.
  /// Si null, le bouton crayon est masqué.
  final VoidCallback? onEdit;

  const TaskCard({
    super.key,
    required this.task,
    required this.onStatusChanged,
    required this.onDeleted,
    this.onEdit,
  });

  // ── Formatage des dates ───────────────────────────────────────────────────

  static final _shortFmt = DateFormat('dd/MM · HH:mm', 'fr_FR');
  static final _longFmt  = DateFormat("EEEE dd MMMM yyyy 'à' HH:mm", 'fr_FR');
  static final _timeFmt  = DateFormat('HH:mm', 'fr_FR');

  String _formatShort()   => _shortFmt.format(task.effectiveDueDateTime ?? task.dueDate);
  String _formatLong()    => _longFmt.format(task.effectiveDueDateTime  ?? task.dueDate);
  String _formatTime(DateTime dt) => _timeFmt.format(dt);

  // ── Couleurs contextuelles ────────────────────────────────────────────────

  Color get _borderColor {
    if (task.isCompleted) return AppColors.green.withOpacity(0.25);
    if (task.isOverdue)   return AppColors.red.withOpacity(0.45);
    if (task.isToday)     return AppColors.amber.withOpacity(0.35);
    return AppColors.border;
  }

  Color get _accentColor {
    if (task.isCompleted) return AppColors.green;
    if (task.isOverdue)   return AppColors.red;
    return AppColors.primary;
  }

  Color get _dateColor {
    if (task.isCompleted)               return AppColors.muted;
    if (task.isOverdue)                 return AppColors.red;
    if (task.isToday && !task.isCompleted) return AppColors.amber;
    return AppColors.muted;
  }

  // ── Build principal ───────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Dismissible(
      key: ValueKey(task.id ?? task.title),
      direction: DismissDirection.endToStart,
      background: _SwipeBackground(),
      confirmDismiss: (_) => _confirmDelete(context),
      onDismissed: (_) => onDeleted(),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeInOut,
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: task.isCompleted
              ? AppColors.card.withOpacity(0.55)
              : AppColors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _borderColor),
          boxShadow: task.isOverdue && !task.isCompleted
              ? [
                  BoxShadow(
                    color: AppColors.red.withOpacity(0.08),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ]
              : null,
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => _showDetailDialog(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(),
                if (task.description.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  _buildDescription(),
                ],
                const SizedBox(height: 8),
                _buildMetaRow(),
                if (task.repeatCount != 1) ...[
                  const SizedBox(height: 8),
                  _buildRepeatProgress(),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── Sections ──────────────────────────────────────────────────────────────

  Widget _buildHeader() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Checkbox animé
        GestureDetector(
          onTap: onStatusChanged,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            width: 24,
            height: 24,
            margin: const EdgeInsets.only(top: 1, right: 10),
            decoration: BoxDecoration(
              color: task.isCompleted ? _accentColor : Colors.transparent,
              borderRadius: BorderRadius.circular(7),
              border: Border.all(color: _accentColor, width: 2),
            ),
            child: task.isCompleted
                ? const Icon(Icons.check, size: 14, color: Colors.white)
                : null,
          ),
        ),

        // Titre + icône micro si source vocale
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 220),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: task.isCompleted
                        ? AppColors.dim
                        : task.isOverdue
                            ? AppColors.red
                            : AppColors.text,
                    decoration: task.isCompleted
                        ? TextDecoration.lineThrough
                        : TextDecoration.none,
                    decorationColor: AppColors.dim,
                  ),
                  child: Text(task.title),
                ),
              ),
              if (task.source == TaskSource.voice)
                Padding(
                  padding: const EdgeInsets.only(left: 6, top: 2),
                  child: Icon(Icons.mic_rounded, size: 14, color: AppColors.muted),
                ),
            ],
          ),
        ),

        // Boutons d'action (crayon optionnel + corbeille)
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (onEdit != null)
              _ActionIcon(
                icon: Icons.edit_outlined,
                color: AppColors.primary,
                onTap: onEdit!,
              ),
            _ActionIcon(
              icon: Icons.delete_outline,
              color: AppColors.red,
              onTap: (context) async {
                final ok = await _confirmDelete(context);
                if (ok ?? false) onDeleted();
              },
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildDescription() {
    return Padding(
      padding: const EdgeInsets.only(left: 34),
      child: Text(
        task.description,
        style: const TextStyle(
          fontSize: 12,
          color: AppColors.muted,
          height: 1.4,
        ),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }

  Widget _buildMetaRow() {
    final repeatsLabel = switch (task.repeatCount) {
      -1 => '∞ rappels',
      1  => '1 rappel',
      _  => '${task.remainingRepeats} rappel${task.remainingRepeats > 1 ? "s" : ""} restant${task.remainingRepeats > 1 ? "s" : ""}',
    };

    return Padding(
      padding: const EdgeInsets.only(left: 34),
      child: Wrap(
        spacing: 6,
        runSpacing: 5,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          // Date d'échéance
          _MetaChip(
            icon: task.isOverdue && !task.isCompleted
                ? Icons.warning_amber_rounded
                : Icons.access_time_rounded,
            label: _formatShort(),
            color: _dateColor,
          ),

          // Fréquence (masquée si 'once')
          if (task.frequency != TaskFrequency.once)
            _MetaChip(
              icon: Icons.repeat_rounded,
              label: task.frequency.label,
              color: AppColors.teal,
              filled: true,
            ),

          // Nombre de rappels
          if (task.repeatCount != 1)
            _MetaChip(
              icon: Icons.notifications_outlined,
              label: repeatsLabel,
              color: AppColors.amber,
            ),
        ],
      ),
    );
  }

  Widget _buildRepeatProgress() {
    final isIndeterminate = task.repeatCount == -1;

    return Padding(
      padding: const EdgeInsets.only(left: 34, right: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                isIndeterminate
                    ? '${task.currentRepeat} envoyé(s)'
                    : '${task.currentRepeat} / ${task.repeatCount} envoyés',
                style: const TextStyle(fontSize: 10, color: AppColors.muted),
              ),
              if (task.nextReminderAt != null)
                Text(
                  'Prochain : ${_formatTime(task.nextReminderAt!)}',
                  style: const TextStyle(fontSize: 10, color: AppColors.muted),
                ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              // null = animation indéfinie pour repeatCount == -1
              value: isIndeterminate ? null : task.repeatProgress,
              minHeight: 3,
              backgroundColor: AppColors.border,
              valueColor: AlwaysStoppedAnimation<Color>(
                task.isCompleted ? AppColors.green : AppColors.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Dialog de détail ──────────────────────────────────────────────────────

  void _showDetailDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: AppColors.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // En-tête dialog
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      task.title,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: AppColors.text,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () => Navigator.pop(ctx),
                    child: const Icon(Icons.close, color: AppColors.muted, size: 20),
                  ),
                ],
              ),

              if (task.description.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  task.description,
                  style: const TextStyle(color: AppColors.muted, fontSize: 13, height: 1.5),
                ),
              ],

              const SizedBox(height: 14),
              const Divider(color: AppColors.border, height: 1),
              const SizedBox(height: 14),

              // Lignes de détail
              _DetailRow(
                icon: Icons.calendar_today_outlined,
                label: 'Échéance',
                value: _formatLong(),
              ),
              _DetailRow(
                icon: Icons.repeat_rounded,
                label: 'Fréquence',
                value: task.frequency.label,
              ),
              _DetailRow(
                icon: Icons.notifications_outlined,
                label: 'Rappels',
                value: task.repeatCount == -1
                    ? 'Infinis (jusqu\'à validation)'
                    : '${task.currentRepeat} / ${task.repeatCount} envoyés',
              ),
              _DetailRow(
                icon: Icons.timer_outlined,
                label: 'Intervalle',
                value: '${task.repeatInterval} min entre rappels',
              ),
              _DetailRow(
                icon: task.source == TaskSource.voice
                    ? Icons.mic_outlined
                    : Icons.keyboard_outlined,
                label: 'Source',
                value: task.source == TaskSource.voice
                    ? 'Commande vocale'
                    : 'Saisie manuelle',
              ),
              _DetailRow(
                icon: task.isCompleted
                    ? Icons.check_circle_outline
                    : task.isOverdue
                        ? Icons.warning_amber_outlined
                        : Icons.radio_button_unchecked,
                label: 'Statut',
                value: task.isCompleted
                    ? 'Terminée${task.completedAt != null ? " le ${DateFormat("dd/MM à HH:mm").format(task.completedAt!)}" : ""}'
                    : task.isOverdue
                        ? 'En retard'
                        : 'En cours',
                valueColor: task.isCompleted
                    ? AppColors.green
                    : task.isOverdue
                        ? AppColors.red
                        : AppColors.amber,
              ),

              const SizedBox(height: 20),

              // Boutons d'action
              Row(
                children: [
                  if (onEdit != null) ...[
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(ctx);
                          onEdit!();
                        },
                        icon: const Icon(Icons.edit_outlined, size: 15),
                        label: const Text('Modifier'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.primary,
                          side: const BorderSide(color: AppColors.primary),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        onStatusChanged();
                      },
                      icon: Icon(
                        task.isCompleted ? Icons.undo : Icons.check,
                        size: 15,
                      ),
                      label: Text(task.isCompleted ? 'Rouvrir' : 'Terminer'),
                      style: FilledButton.styleFrom(
                        backgroundColor:
                            task.isCompleted ? AppColors.amber : AppColors.green,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Confirmation de suppression ───────────────────────────────────────────

  Future<bool?> _confirmDelete(BuildContext context) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Supprimer cette tâche ?',
          style: TextStyle(
            color: AppColors.text,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          '"${task.title}" sera supprimée définitivement.',
          style: const TextStyle(color: AppColors.muted, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler', style: TextStyle(color: AppColors.muted)),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.red,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
  }
}

// ── Fond de swipe ─────────────────────────────────────────────────────────────

class _SwipeBackground extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.only(right: 20),
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppColors.red.withOpacity(0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.red.withOpacity(0.3)),
      ),
      child: const Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Icon(Icons.delete_outline, color: AppColors.red),
          SizedBox(width: 6),
          Text(
            'Supprimer',
            style: TextStyle(
              color: AppColors.red,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
          SizedBox(width: 4),
        ],
      ),
    );
  }
}

// ── Bouton icône compact ──────────────────────────────────────────────────────

/// Icône tapable avec fond coloré semi-transparent (crayon, corbeille).
class _ActionIcon extends StatelessWidget {
  final IconData icon;
  final Color color;

  /// Reçoit le BuildContext pour pouvoir ouvrir des dialogs de confirmation.
  final void Function(BuildContext context) onTap;

  const _ActionIcon({
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => onTap(context),
      child: Container(
        width: 28,
        height: 28,
        margin: const EdgeInsets.only(left: 4),
        decoration: BoxDecoration(
          color: color.withOpacity(0.12),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, size: 15, color: color),
      ),
    );
  }
}

// ── Puce de métadonnée ────────────────────────────────────────────────────────

/// Puce compacte affichant une icône + un libellé (date, fréquence, rappels).
class _MetaChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  /// Si true, ajoute un fond coloré semi-transparent (fréquences récurrentes).
  final bool filled;

  const _MetaChip({
    required this.icon,
    required this.label,
    required this.color,
    this.filled = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: filled
          ? BoxDecoration(
              color: color.withOpacity(0.15),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: color.withOpacity(0.3)),
            )
          : null,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Ligne de détail du dialog ─────────────────────────────────────────────────

/// Ligne `icône | Label : Valeur` utilisée dans le dialog de détail.
class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;

  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 14, color: AppColors.muted),
          const SizedBox(width: 8),
          Expanded(
            child: RichText(
              text: TextSpan(
                style: const TextStyle(fontSize: 13, height: 1.4),
                children: [
                  TextSpan(
                    text: '$label : ',
                    style: const TextStyle(color: AppColors.muted),
                  ),
                  TextSpan(
                    text: value,
                    style: TextStyle(
                      color: valueColor ?? AppColors.text,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}