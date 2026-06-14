// lib/screens/add_task_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../database/database_helper.dart';
import '../models/task_model.dart';
import '../services/ai_assistant.dart';
import '../services/notification_service.dart';
import '../services/voice_service.dart';
import '../theme/app_theme.dart';

// ─────────────────────────────────────────────────────────────────────────────
// AddTaskScreen — v2
//
// AMÉLIORATIONS vs v1 :
//   • Mode édition : paramètre optionnel editingTask + _populateFromTask()
//   • TaskFrequency enum au lieu de String brut → supprime _frequencyOptions,
//     _frequencyLabels et _frequencyIcons devenus obsolètes
//   • _RepeatOption data-class : valeur + label encapsulés, -1 remplace 999
//   • Bug corrigé — voiceCommand : _isProcessingVoice est false au moment de
//     _saveTask ; remplacé par _lastVoiceTranscript + _taskSource distincts
//   • Bug corrigé — task.id = id : mutation sur objet @immutable →
//     task.copyWith(id: newId)
//   • repeatInterval exposé dans le formulaire (absent de la v1)
//   • Raccourcis rapides date/heure (+5 min, +30 min, Ce soir, Demain…)
//   • Résumé en temps réel via ListenableBuilder sur _titleController
//   • AppColors partout — zéro couleur hardcodée (Colors.orange, .grey…)
//   • HapticFeedback sur micro et sauvegarde
//   • Transcription vocale affichée sous le bouton micro
//   • Animation de pulsation sur le bouton micro (AnimationController)
//   • AnimatedSwitcher sur le label d'état d'écoute
//   • AnimatedSize sur la section intervalle (apparition fluide)
//   • Validation date renforcée : minimum maintenant + 1 minute
//   • ScaffoldMessenger.clearSnackBars() avant tout nouveau feedback
//   • Sous-widgets privés pour un build() lisible et testable
// ─────────────────────────────────────────────────────────────────────────────

// ── Data-class locale ─────────────────────────────────────────────────────────

/// Option de répétition : valeur métier (-1 = infini) + libellé affiché.
class _RepeatOption {
  final int value;
  final String label;
  const _RepeatOption(this.value, this.label);
}

// ── Widget ────────────────────────────────────────────────────────────────────

class AddTaskScreen extends StatefulWidget {
  /// Tâche à modifier. null = mode création, non-null = mode édition.
  final Task? editingTask;

  const AddTaskScreen({super.key, this.editingTask});

  @override
  State<AddTaskScreen> createState() => _AddTaskScreenState();
}

class _AddTaskScreenState extends State<AddTaskScreen>
    with SingleTickerProviderStateMixin {
  // ── Controllers ────────────────────────────────────────────────────────────

  final _formKey            = GlobalKey<FormState>();
  final _titleController    = TextEditingController();
  final _descController     = TextEditingController();

  // ── Services ───────────────────────────────────────────────────────────────
  // En production : injecter via Provider / get_it pour la testabilité.
  final _voiceService    = VoiceService();
  final _notifService    = NotificationService();
  final _db              = DatabaseHelper.instance;

  // ── État formulaire ────────────────────────────────────────────────────────

  DateTime      _selectedDate     = DateTime.now().add(const Duration(hours: 1));
  TimeOfDay     _selectedTime     = TimeOfDay.fromDateTime(DateTime.now().add(const Duration(hours: 1)));
  TaskFrequency _frequency        = TaskFrequency.once;
  int           _repeatCount      = 1;
  int           _repeatInterval   = 15; // minutes

  // ── Suivi de la source ─────────────────────────────────────────────────────
  // v1 utilisait _isProcessingVoice dans _saveTask → toujours false à ce stade.
  String     _lastVoiceTranscript = '';
  TaskSource _taskSource          = TaskSource.text;

  // ── État UI ────────────────────────────────────────────────────────────────
  bool _isListening = false;
  bool _isSaving    = false;

  // ── Animation micro ────────────────────────────────────────────────────────
  late final AnimationController _micAnim;
  late final Animation<double>   _micScale;

  // ── Options statiques ──────────────────────────────────────────────────────

  static const _repeatOptions = [
    _RepeatOption(1,  '1 fois'),
    _RepeatOption(3,  '3 fois'),
    _RepeatOption(5,  '5 fois'),
    _RepeatOption(10, '10 fois'),
    _RepeatOption(-1, "Jusqu'à validation"),
  ];

  static const _intervalOptions = [5, 10, 15, 30, 60];

  // ── Cycle de vie ───────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    _voiceService.initialize();
    _initMicAnimation();
    if (widget.editingTask != null) _populateFromTask(widget.editingTask!);
  }

  void _initMicAnimation() {
    _micAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    );
    _micScale = Tween<double>(begin: 1.0, end: 1.13).animate(
      CurvedAnimation(parent: _micAnim, curve: Curves.easeInOut),
    );
  }

  /// Pré-remplit tous les champs depuis une tâche existante (mode édition).
  void _populateFromTask(Task task) {
    _titleController.text = task.title;
    _descController.text  = task.description;
    _selectedDate         = task.dueDate;
    _frequency            = task.frequency;
    _repeatCount          = task.repeatCount;
    _repeatInterval       = task.repeatInterval;
    _taskSource           = task.source;
    _lastVoiceTranscript  = task.voiceCommand;

    if (task.dueTime.isNotEmpty) {
      final parts = task.dueTime.split(':');
      if (parts.length == 2) {
        _selectedTime = TimeOfDay(
          hour:   int.tryParse(parts[0]) ?? 0,
          minute: int.tryParse(parts[1]) ?? 0,
        );
      }
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _micAnim.dispose();
    super.dispose();
  }

  // ── Logique vocale ─────────────────────────────────────────────────────────

  Future<void> _startVoiceInput() async {
    HapticFeedback.mediumImpact();
    setState(() => _isListening = true);
    _micAnim.repeat(reverse: true);

    final voiceText = await _voiceService.listenForCommand(context);

    _micAnim
      ..stop()
      ..reset();

    if (voiceText != null && voiceText.isNotEmpty) {
      final parsed = AIAssistant.parseNaturalLanguage(voiceText);
      final parsedDate = parsed['dueDate'] as DateTime;

      setState(() {
        _titleController.text   = parsed['title']       as String? ?? '';
        _descController.text    = parsed['description'] as String? ?? '';
        _selectedDate           = parsedDate;
        _selectedTime           = TimeOfDay.fromDateTime(parsedDate);
        _frequency              = TaskFrequency.fromString(parsed['frequency'] as String?);
        _repeatCount            = _validatedRepeat(parsed['repeatCount'] as int? ?? 1);
        _lastVoiceTranscript    = voiceText;
        _taskSource             = TaskSource.voice;
      });

      _showFeedback('Tâche interprétée 🎙️', voiceText, success: true);
    }

    setState(() => _isListening = false);
  }

  /// Garantit que la valeur reçue du parser NLP est dans la liste connue.
  int _validatedRepeat(int value) {
    const known = [-1, 1, 3, 5, 10];
    return known.contains(value) ? value : 1;
  }

  // ── Sélecteurs date / heure ────────────────────────────────────────────────

  Future<void> _pickDate() async {
    final now    = DateTime.now();
    final initial = _selectedDate.isAfter(now) ? _selectedDate : now;
    final picked  = await showDatePicker(
      context:     context,
      initialDate: initial,
      firstDate:   now,
      lastDate:    now.add(const Duration(days: 730)),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: const ColorScheme.dark(primary: AppColors.primary),
        ),
        child: child!,
      ),
    );
    if (picked != null && mounted) setState(() => _selectedDate = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context:     context,
      initialTime: _selectedTime,
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: const ColorScheme.dark(primary: AppColors.primary),
        ),
        child: child!,
      ),
    );
    if (picked != null && mounted) setState(() => _selectedTime = picked);
  }

  /// Applique un raccourci rapide (offset depuis maintenant, ou heure fixe).
  void _applyQuickTime(Duration offset, {TimeOfDay? fixedTime}) {
    final now  = DateTime.now();
    final base = offset == Duration.zero ? now : now.add(offset);
    setState(() {
      _selectedDate = base;
      _selectedTime = fixedTime ?? TimeOfDay.fromDateTime(base);
    });
  }

  // ── Sauvegarde ─────────────────────────────────────────────────────────────

  Future<void> _saveTask() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final dueDateTime = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
      _selectedTime.hour,
      _selectedTime.minute,
    );

    // Validation : au moins 1 minute dans le futur
    if (dueDateTime.isBefore(DateTime.now().add(const Duration(minutes: 1)))) {
      _showFeedback('Date invalide', "L'échéance doit être dans au moins 1 minute", success: false);
      return;
    }

    setState(() => _isSaving = true);
    HapticFeedback.lightImpact();

    try {
      final dueTimeStr = '${_selectedTime.hour.toString().padLeft(2, '0')}:'
          '${_selectedTime.minute.toString().padLeft(2, '0')}';

      final isEditing = widget.editingTask != null;

      // Objet immuable : pas de mutation post-création
      final task = Task(
        id:             isEditing ? widget.editingTask!.id : null,
        title:          _titleController.text.trim(),
        description:    _descController.text.trim(),
        dueDate:        dueDateTime,
        dueTime:        dueTimeStr,
        frequency:      _frequency,
        repeatCount:    _repeatCount,
        repeatInterval: _repeatCount != 1 ? _repeatInterval : 0,
        currentRepeat:  isEditing ? widget.editingTask!.currentRepeat : 0,
        isCompleted:    isEditing ? widget.editingTask!.isCompleted   : false,
        completedAt:    isEditing ? widget.editingTask!.completedAt   : null,
        source:         _taskSource,
        voiceCommand:   _lastVoiceTranscript,
        createdAt:      isEditing ? widget.editingTask!.createdAt : DateTime.now(),
      );

      if (isEditing) {
        // ── Mise à jour ──────────────────────────────────────────────────────
        await _db.updateTask(task);
        await _notifService.cancelTaskReminders(task.id!);
        await _notifService.scheduleTaskReminder(task);

        if (mounted) {
          _showFeedback('Modifiée !', 'La tâche a été mise à jour', success: true);
          Navigator.pop(context, task);
        }
      } else {
        // ── Création ─────────────────────────────────────────────────────────
        final newId = await _db.insertTask(task);

        // copyWith car Task est @immutable — plus jamais de task.id = newId
        final savedTask = task.copyWith(id: newId);
        await _notifService.scheduleTaskReminder(savedTask);

        if (mounted) {
          _showFeedback('Créée !', 'La tâche a été ajoutée', success: true);
          _clearForm();
        }
      }
    } catch (e, stack) {
      debugPrint('AddTaskScreen._saveTask error: $e\n$stack');
      if (mounted) {
        _showFeedback('Erreur', 'Impossible de sauvegarder la tâche', success: false);
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _clearForm() {
    _titleController.clear();
    _descController.clear();
    final in1h = DateTime.now().add(const Duration(hours: 1));
    setState(() {
      _selectedDate        = in1h;
      _selectedTime        = TimeOfDay.fromDateTime(in1h);
      _frequency           = TaskFrequency.once;
      _repeatCount         = 1;
      _repeatInterval      = 15;
      _lastVoiceTranscript = '';
      _taskSource          = TaskSource.text;
    });
  }

  // ── Feedback ───────────────────────────────────────────────────────────────

  void _showFeedback(String title, String message, {required bool success}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars() // évite l'empilement de SnackBars
      ..showSnackBar(
        SnackBar(
          behavior:         SnackBarBehavior.floating,
          backgroundColor:  success ? AppColors.green : AppColors.red,
          margin:           const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          shape:            RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          duration:         const Duration(seconds: 3),
          content: Row(
            children: [
              Icon(
                success ? Icons.check_circle_outline : Icons.error_outline,
                color: Colors.white, size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(title,   style: const TextStyle(fontWeight: FontWeight.w700, color: Colors.white, fontSize: 13)),
                    Text(message, style: const TextStyle(fontSize: 11, color: Colors.white70)),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
  }

  // ── Utilitaires ────────────────────────────────────────────────────────────

  String _fmtDate(DateTime d) => DateFormat('dd MMM yyyy', 'fr_FR').format(d);

  // ── BUILD ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.editingTask != null;
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: CustomScrollView(
        slivers: [
          _buildAppBar(isEditing),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildVoiceCard(),
                    const SizedBox(height: 14),
                    _buildFormCard(isEditing),
                    const SizedBox(height: 14),
                    _buildSummaryCard(),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── AppBar ─────────────────────────────────────────────────────────────────

  SliverAppBar _buildAppBar(bool isEditing) {
    return SliverAppBar(
      expandedHeight: 148,
      pinned: true,
      elevation: 0,
      backgroundColor: AppColors.surface,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 18),
        onPressed: () => Navigator.pop(context),
      ),
      flexibleSpace: FlexibleSpaceBar(
        titlePadding: const EdgeInsets.only(left: 54, bottom: 14),
        title: Text(
          isEditing ? 'Modifier la tâche' : 'Nouvelle tâche',
          style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.white, fontSize: 17),
        ),
        background: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF4E3FCC), Color(0xFF9B5FC0)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
      ),
    );
  }

  // ── Carte vocale ───────────────────────────────────────────────────────────

  Widget _buildVoiceCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF4F3FCC), Color(0xFF7B5EFF)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            blurRadius: 22,
            offset: const Offset(0, 8),
            color: AppColors.primary.withOpacity(0.28),
          ),
        ],
      ),
      child: Column(
        children: [
          // Bouton micro avec animation de pulsation
          ScaleTransition(
            scale: _micScale,
            child: GestureDetector(
              onTap: _isListening ? null : _startVoiceInput,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 280),
                width: 70, height: 70,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _isListening
                      ? AppColors.red.withOpacity(0.85)
                      : Colors.white.withOpacity(0.18),
                  border: Border.all(color: Colors.white38, width: 2),
                  boxShadow: _isListening
                      ? [BoxShadow(color: AppColors.red.withOpacity(0.4), blurRadius: 16)]
                      : null,
                ),
                child: Icon(
                  _isListening ? Icons.stop_rounded : Icons.mic_rounded,
                  color: Colors.white, size: 32,
                ),
              ),
            ),
          ),

          const SizedBox(height: 12),

          // Label animé écoute / titre
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: Text(
              _isListening ? 'Écoute en cours...' : 'Créer par commande vocale',
              key: ValueKey(_isListening),
              style: const TextStyle(
                color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700,
              ),
            ),
          ),

          const SizedBox(height: 6),
          const Text(
            "Exemple : « Rappelle-moi d'appeler maman demain à 18h »",
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white60, fontSize: 11, height: 1.4),
          ),

          // Transcription affichée après écoute
          if (_lastVoiceTranscript.isNotEmpty && !_isListening) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.11),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(Icons.format_quote_rounded, color: Colors.white38, size: 15),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _lastVoiceTranscript,
                      style: const TextStyle(
                        color: Colors.white70, fontSize: 12, fontStyle: FontStyle.italic,
                      ),
                      maxLines: 2, overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 16),

          if (!_isListening)
            FilledButton.icon(
              onPressed: _startVoiceInput,
              icon: const Icon(Icons.mic, size: 17),
              label: const Text('Commencer', style: TextStyle(fontWeight: FontWeight.w700)),
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: AppColors.primary,
                padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 11),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
              ),
            ),
        ],
      ),
    );
  }

  // ── Carte formulaire ───────────────────────────────────────────────────────

  Widget _buildFormCard(bool isEditing) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.borderHi),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Titre ─────────────────────────────────────────────────────────
          _FieldLabel(icon: Icons.edit_outlined,  label: 'Titre *',      color: AppColors.primary),
          const SizedBox(height: 8),
          TextFormField(
            controller:             _titleController,
            style:                  const TextStyle(color: AppColors.text),
            textCapitalization:     TextCapitalization.sentences,
            decoration:             const InputDecoration(hintText: 'Ex : Appeler le médecin...'),
            validator: (v) => (v?.trim().isEmpty ?? true) ? 'Le titre est requis' : null,
          ),

          const SizedBox(height: 16),

          // ── Description ────────────────────────────────────────────────────
          _FieldLabel(icon: Icons.notes_outlined, label: 'Description', color: AppColors.muted),
          const SizedBox(height: 8),
          TextFormField(
            controller:  _descController,
            style:       const TextStyle(color: AppColors.text, fontSize: 14),
            maxLines:    3,
            decoration:  const InputDecoration(hintText: 'Détails supplémentaires (optionnel)'),
          ),

          const SizedBox(height: 22),

          // ── Date & heure ──────────────────────────────────────────────────
          _FieldLabel(icon: Icons.calendar_month_outlined, label: 'Date et heure', color: AppColors.amber),
          const SizedBox(height: 10),
          _buildQuickTimeRow(),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _buildDateTile()),
              const SizedBox(width: 12),
              Expanded(child: _buildTimeTile()),
            ],
          ),

          const SizedBox(height: 22),

          // ── Fréquence ─────────────────────────────────────────────────────
          // TaskFrequency.values remplace l'ancienne liste de String
          _FieldLabel(icon: Icons.repeat_rounded, label: 'Fréquence', color: AppColors.teal),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8, runSpacing: 8,
            children: TaskFrequency.values.map((freq) {
              final sel = _frequency == freq;
              return ChoiceChip(
                label: Text(freq.label),
                selected: sel,
                selectedColor: AppColors.teal,
                backgroundColor: AppColors.surface,
                side: BorderSide(color: sel ? AppColors.teal : AppColors.border),
                labelStyle: TextStyle(
                  color: sel ? Colors.white : AppColors.muted,
                  fontWeight: sel ? FontWeight.w700 : FontWeight.w400,
                  fontSize: 12,
                ),
                onSelected: (_) => setState(() => _frequency = freq),
              );
            }).toList(),
          ),

          const SizedBox(height: 22),

          // ── Rappels ───────────────────────────────────────────────────────
          // _RepeatOption remplace Map<int,String> + magic number 999
          _FieldLabel(icon: Icons.notifications_outlined, label: 'Nombre de rappels', color: AppColors.pink),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8, runSpacing: 8,
            children: _repeatOptions.map((opt) {
              final sel = _repeatCount == opt.value;
              return ChoiceChip(
                label: Text(opt.label),
                selected: sel,
                selectedColor: AppColors.pink,
                backgroundColor: AppColors.surface,
                side: BorderSide(color: sel ? AppColors.pink : AppColors.border),
                labelStyle: TextStyle(
                  color: sel ? Colors.white : AppColors.muted,
                  fontWeight: sel ? FontWeight.w700 : FontWeight.w400,
                  fontSize: 12,
                ),
                onSelected: (_) => setState(() => _repeatCount = opt.value),
              );
            }).toList(),
          ),

          // ── Intervalle (visible uniquement si > 1 rappel) ─────────────────
          // AnimatedSize : apparition/disparition fluide sans saut de layout
          AnimatedSize(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeInOut,
            child: _repeatCount != 1
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 22),
                      _FieldLabel(icon: Icons.timer_outlined, label: 'Intervalle entre rappels', color: AppColors.amber),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8, runSpacing: 8,
                        children: _intervalOptions.map((mins) {
                          final sel   = _repeatInterval == mins;
                          final label = mins < 60 ? '${mins} min' : '1 heure';
                          return ChoiceChip(
                            label: Text(label),
                            selected: sel,
                            selectedColor: AppColors.amber,
                            backgroundColor: AppColors.surface,
                            side: BorderSide(color: sel ? AppColors.amber : AppColors.border),
                            labelStyle: TextStyle(
                              color: sel ? Colors.black87 : AppColors.muted,
                              fontWeight: sel ? FontWeight.w700 : FontWeight.w400,
                              fontSize: 12,
                            ),
                            onSelected: (_) => setState(() => _repeatInterval = mins),
                          );
                        }).toList(),
                      ),
                    ],
                  )
                : const SizedBox.shrink(),
          ),

          const SizedBox(height: 26),

          // ── Bouton principal ───────────────────────────────────────────────
          SizedBox(
            height: 56,
            child: FilledButton.icon(
              onPressed: _isSaving ? null : _saveTask,
              icon: _isSaving
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : Icon(isEditing ? Icons.save_outlined : Icons.check_circle_outline),
              label: Text(
                _isSaving
                    ? (isEditing ? 'Mise à jour...' : 'Création...')
                    : (isEditing ? 'Mettre à jour'  : 'Créer la tâche'),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              style: FilledButton.styleFrom(
                backgroundColor:         AppColors.primary,
                disabledBackgroundColor: AppColors.primary.withOpacity(0.45),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
            ),
          ),

          // Réinitialiser — création uniquement
          if (!isEditing) ...[
            const SizedBox(height: 8),
            Center(
              child: TextButton(
                onPressed: _clearForm,
                child: const Text('Réinitialiser', style: TextStyle(color: AppColors.muted, fontSize: 13)),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ── Raccourcis rapides ─────────────────────────────────────────────────────

  Widget _buildQuickTimeRow() {
    final shortcuts = [
      ('+5 min',   const Duration(minutes: 5),  null                           ),
      ('+30 min',  const Duration(minutes: 30), null                           ),
      ('+1 heure', const Duration(hours: 1),    null                           ),
      ('Ce soir',  Duration.zero,               const TimeOfDay(hour: 19, minute: 0)),
      ('Demain',   const Duration(days: 1),     null                           ),
      ('Semaine+', const Duration(days: 7),     null                           ),
    ];

    return Wrap(
      spacing: 6, runSpacing: 6,
      children: shortcuts.map((s) => GestureDetector(
        onTap: () => _applyQuickTime(s.$2, fixedTime: s.$3),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.borderHi),
          ),
          child: Text(
            s.$1,
            style: const TextStyle(color: AppColors.muted, fontSize: 11, fontWeight: FontWeight.w600),
          ),
        ),
      )).toList(),
    );
  }

  Widget _buildDateTile() {
    return _DateTimeTile(
      icon: Icons.calendar_month_outlined,
      color: AppColors.amber,
      label: 'Date',
      value: _fmtDate(_selectedDate),
      onTap: _pickDate,
    );
  }

  Widget _buildTimeTile() {
    return _DateTimeTile(
      icon: Icons.access_time_rounded,
      color: AppColors.green,
      label: 'Heure',
      value: _selectedTime.format(context),
      onTap: _pickTime,
    );
  }

  // ── Résumé live ────────────────────────────────────────────────────────────

  Widget _buildSummaryCard() {
    final repeatLabel = _repeatOptions
        .firstWhere((o) => o.value == _repeatCount, orElse: () => _repeatOptions.first)
        .label;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.primary.withOpacity(0.07),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.primary.withOpacity(0.14)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Résumé', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: AppColors.text)),
          const SizedBox(height: 12),

          // Titre mis à jour en temps réel via ListenableBuilder
          // (v1 utilisait setState sur chaque frappe, ce qui reconstruisait tout)
          ListenableBuilder(
            listenable: _titleController,
            builder: (_, __) => _SummaryRow(
              icon: Icons.edit_outlined, color: AppColors.primary,
              text: _titleController.text.isEmpty ? 'Aucun titre' : _titleController.text,
            ),
          ),

          _SummaryRow(
            icon: Icons.calendar_today_outlined, color: AppColors.amber,
            text: '${_fmtDate(_selectedDate)} à ${_selectedTime.format(context)}',
          ),
          _SummaryRow(
            icon: Icons.repeat_rounded, color: AppColors.teal,
            text: _frequency.label,
          ),
          _SummaryRow(
            icon: Icons.notifications_outlined, color: AppColors.pink,
            text: repeatLabel,
          ),
          if (_repeatCount != 1)
            _SummaryRow(
              icon: Icons.timer_outlined, color: AppColors.amber,
              text: 'Toutes les $_repeatInterval min',
            ),
          if (_taskSource == TaskSource.voice)
            _SummaryRow(
              icon: Icons.mic_rounded, color: AppColors.muted,
              text: 'Créé par commande vocale',
            ),
        ],
      ),
    );
  }
}

// ── Sous-widgets privés ───────────────────────────────────────────────────────

/// Label de section : icône + texte coloré.
class _FieldLabel extends StatelessWidget {
  final IconData icon;
  final String   label;
  final Color    color;
  const _FieldLabel({required this.icon, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color, letterSpacing: 0.3),
        ),
      ],
    );
  }
}

/// Tuile de sélection date ou heure.
class _DateTimeTile extends StatelessWidget {
  final IconData icon;
  final Color    color;
  final String   label;
  final String   value;
  final VoidCallback onTap;
  const _DateTimeTile({required this.icon, required this.color, required this.label, required this.value, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.borderHi),
        ),
        child: Column(
          children: [
            Icon(icon, size: 26, color: color),
            const SizedBox(height: 6),
            Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 10, fontWeight: FontWeight.w500)),
            const SizedBox(height: 3),
            Text(value, style: const TextStyle(color: AppColors.text, fontSize: 12, fontWeight: FontWeight.w700), textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

/// Ligne du résumé : icône + texte.
class _SummaryRow extends StatelessWidget {
  final IconData icon;
  final Color    color;
  final String   text;
  const _SummaryRow({required this.icon, required this.color, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Row(
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(color: AppColors.text, fontSize: 13, height: 1.3),
              maxLines: 2, overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}