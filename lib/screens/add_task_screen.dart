import 'dart:io';

import 'package:flutter/material.dart';
import '../database/database_helper.dart';
import '../models/task_model.dart';
import '../models/category_model.dart';
import '../services/voice_service.dart';
import '../services/ai_assistant.dart';
import '../services/notification_service.dart';
import 'widgets/voice_recorder_card.dart';
import 'categories_screen.dart';

class AddTaskScreen extends StatefulWidget {
  const AddTaskScreen({super.key});

  @override
  State<AddTaskScreen> createState() => _AddTaskScreenState();
}

class _AddTaskScreenState extends State<AddTaskScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();

  // Gestion de l'enregistrement Audio (Style WhatsApp)
  String? _savedAudioPath; // <-- AJOUTÉ
  ReminderMode _reminderMode = ReminderMode.voice;
  bool _taskSaved = false;
  List<TaskCategory> _categories = const [];
  int? _categoryId;

  DateTime _selectedDate = DateTime.now();
  TimeOfDay _selectedTime = TimeOfDay.now();
  String _frequency = 'once';
  int _repeatCount = 999;
  bool _isListening = false; // Pour le Speech-to-Text classique

  final List<String> _frequencyOptions = ['once', 'daily', 'weekly', 'monthly'];
  final Map<String, String> _frequencyLabels = {
    'once': 'Une fois',
    'daily': 'Chaque jour',
    'weekly': 'Chaque semaine',
    'monthly': 'Chaque mois',
  };

  final List<int> _repeatOptions = [1, 3, 5, 10, 999];
  final Map<int, String> _repeatLabels = {
    1: '1 fois',
    3: '3 fois',
    5: '5 fois',
    10: '10 fois',
    999: 'Jusqu\'à validation',
  };

  TaskCategory? get _selectedCategory {
    for (final category in _categories) {
      if (category.id == _categoryId) return category;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        await VoiceService.instance.initialize();
      } catch (e) {
        print("Erreur d'initialisation vocale non critique : $e");
      }
    });
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    final values = await DatabaseHelper.instance.getCategories();
    if (mounted) setState(() => _categories = values);
  }

  /// Ouvre la BottomSheet d'écoute vocale dynamique (Speech to text en Français)
  void _openVoiceInputOverlay() {
    String textSpoken = "";
    showModalBottomSheet(
      context: context,
      isDismissible: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Container(
              padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 20),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.outlineVariant,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Text(
                    _isListening ? "Je vous écoute..." : "Prêt à enregistrer",
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 20),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    constraints:
                        const BoxConstraints(minHeight: 80, maxHeight: 120),
                    decoration: BoxDecoration(
                      color: Theme.of(context)
                          .colorScheme
                          .surfaceVariant
                          .withOpacity(0.4),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: SingleChildScrollView(
                      child: Text(
                        textSpoken.isEmpty
                            ? "Ex: « Acheter du pain demain à 18h »"
                            : textSpoken,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 16,
                          color: textSpoken.isEmpty
                              ? Colors.grey
                              : Theme.of(context).colorScheme.onSurface,
                          fontStyle: textSpoken.isEmpty
                              ? FontStyle.italic
                              : FontStyle.normal,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  IconButton.filled(
                    style: IconButton.styleFrom(
                      padding: const EdgeInsets.all(20),
                      backgroundColor: _isListening
                          ? Colors.red
                          : Theme.of(context).colorScheme.primary,
                    ),
                    icon: Icon(
                        _isListening ? Icons.stop_rounded : Icons.mic_rounded,
                        size: 36,
                        color: Colors.white),
                    onPressed: () async {
                      if (_isListening) {
                        await VoiceService.instance.stopListening();
                        setModalState(() => _isListening = false);
                      } else {
                        setModalState(() => _isListening = true);
                        await VoiceService.instance.startListening(
                          onStatusChanged: (listeningStatus) {
                            if (mounted)
                              setModalState(
                                  () => _isListening = listeningStatus);
                          },
                          onResult: (words, isFinal) {
                            setModalState(() => textSpoken = words);
                            if (isFinal && words.isNotEmpty) {
                              Navigator.pop(sheetContext, words);
                            }
                          },
                        );
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  Text(
                      _isListening
                          ? "Appuyez pour arrêter"
                          : "Appuyez pour parler",
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.outline,
                          fontSize: 12))
                ],
              ),
            );
          },
        );
      },
    ).then((result) {
      if (result != null && result is String && result.isNotEmpty) {
        final parsedData = AIAssistant.parseNaturalLanguage(result);
        setState(() {
          _titleController.text = parsedData['title'];
          _descriptionController.text = parsedData['description'];
          _selectedDate = parsedData['dueDate'];
          _selectedTime = TimeOfDay.fromDateTime(parsedData['dueDate']);
          _frequency = parsedData['frequency'];
          _repeatCount = parsedData['repeatCount'];
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('✨ Assistant IA : Tâche configurée !'),
            backgroundColor: Theme.of(context).colorScheme.primary,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    });
  }

  Future<void> _selectDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) setState(() => _selectedDate = picked);
  }

  Future<void> _selectTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
    );
    if (picked != null) setState(() => _selectedTime = picked);
  }

  Future<void> _saveTask() async {
    if (!_formKey.currentState!.validate()) return;

    final dueDateTime = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
      _selectedTime.hour,
      _selectedTime.minute,
    );

    if (dueDateTime.isBefore(DateTime.now())) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Oups ! La date/heure doit être dans le futur.'),
          backgroundColor: Colors.orange,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final task = Task(
      title: _titleController.text.trim(),
      description: _descriptionController.text.trim(),
      dueDate: dueDateTime,
      frequency: _frequency,
      repeatCount: _repeatCount,
      createdAt: DateTime.now(),
      voiceCommand: _descriptionController.text.isNotEmpty
          ? _descriptionController.text
          : null,
      audioPath: _savedAudioPath, // <-- SAUVEGARDE DU CHEMIN AUDIO HORS LIGNE
      reminderMode: _reminderMode,
      categoryId: _categoryId,
      categoryName: _selectedCategory?.name,
      categoryIcon: _selectedCategory?.icon,
    );

    final id = await DatabaseHelper.instance.insertTask(task);
    task.id = id;
    _taskSaved = true;

    await NotificationService.instance.scheduleTaskReminders(task);
    await NotificationService.instance.updateWidget();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tâche enregistrée avec son audio !'),
          backgroundColor: Colors.green,
          behavior: SnackBarBehavior.floating,
        ),
      );
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Créer un objectif',
            style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Champ Titre (Saisie ou Dictée Fr)
              TextFormField(
                controller: _titleController,
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.w500),
                decoration: InputDecoration(
                  labelText: 'Que voulez-vous accomplir ? *',
                  hintText: 'Ex: Payer la facture de courant',
                  prefixIcon: const Icon(Icons.assignment_outlined),
                  suffixIcon: Container(
                    margin: const EdgeInsets.only(right: 8),
                    child: IconButton.filledTonal(
                      onPressed: _openVoiceInputOverlay,
                      icon: const Icon(Icons.mic_rounded),
                    ),
                  ),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16)),
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Donnez un nom à votre tâche'
                    : null,
              ),
              const SizedBox(height: 18),

              // Champ Description
              TextFormField(
                controller: _descriptionController,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: 'Notes ou description',
                  hintText: 'Ajouter des détails complémentaires...',
                  prefixIcon: const Icon(Icons.description_outlined),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16)),
                ),
              ),
              const SizedBox(height: 16),

              Row(children: [
                Expanded(
                  child: DropdownButtonFormField<int?>(
                    value: _categoryId,
                    decoration: const InputDecoration(
                      labelText: 'Catégorie',
                      prefixIcon: Icon(Icons.category_outlined),
                    ),
                    items: [
                      const DropdownMenuItem<int?>(value: null, child: Text('Sans catégorie')),
                      ..._categories.map((category) => DropdownMenuItem<int?>(
                            value: category.id,
                            child: Text('${category.icon}  ${category.name}'),
                          )),
                    ],
                    onChanged: (value) => setState(() => _categoryId = value),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  tooltip: 'Gérer les catégories',
                  onPressed: () async {
                    await Navigator.push(context, MaterialPageRoute(builder: (_) => const CategoriesScreen()));
                    await _loadCategories();
                  },
                  icon: const Icon(Icons.tune_rounded),
                ),
              ]),
              const SizedBox(height: 16),

              // ================= ZONE NOTE VOCALE (STYLE WHATSAPP) =================
              VoiceRecorderCard(onChanged: (value) => _savedAudioPath = value),
              // =====================================================================

              const SizedBox(height: 24),
              Text('Planification temporelle',
                  style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.primary)),
              const SizedBox(height: 10),

              // Date et Heure
              Row(
                children: [
                  Expanded(
                    child: Card(
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                          side: BorderSide(
                              color: theme.colorScheme.outlineVariant),
                          borderRadius: BorderRadius.circular(14)),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: _selectDate,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              vertical: 14, horizontal: 12),
                          child: Row(
                            children: [
                              Icon(Icons.calendar_month_rounded,
                                  color: theme.colorScheme.primary),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('Date',
                                        style: TextStyle(
                                            fontSize: 11, color: Colors.grey)),
                                    Text(
                                        '${_selectedDate.day.toString().padLeft(2, '0')}/${_selectedDate.month.toString().padLeft(2, '0')}/${_selectedDate.year}',
                                        style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Card(
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                          side: BorderSide(
                              color: theme.colorScheme.outlineVariant),
                          borderRadius: BorderRadius.circular(14)),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: _selectTime,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              vertical: 14, horizontal: 12),
                          child: Row(
                            children: [
                              Icon(Icons.access_time_filled_rounded,
                                  color: theme.colorScheme.primary),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('Heure',
                                        style: TextStyle(
                                            fontSize: 11, color: Colors.grey)),
                                    Text(_selectedTime.format(context),
                                        style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              SegmentedButton<ReminderMode>(
                segments: const [
                  ButtonSegment(value: ReminderMode.notification, icon: Icon(Icons.notifications_outlined), label: Text('Notification')),
                  ButtonSegment(value: ReminderMode.voice, icon: Icon(Icons.volume_up_outlined), label: Text('Vocal')),
                  ButtonSegment(value: ReminderMode.voiceAndNotification, icon: Icon(Icons.campaign_outlined), label: Text('Les deux')),
                ],
                selected: {_reminderMode},
                onSelectionChanged: (value) => setState(() => _reminderMode = value.first),
                showSelectedIcon: false,
              ),
              const SizedBox(height: 20),

              // Fréquence
              DropdownButtonFormField<String>(
                value: _frequency,
                decoration: InputDecoration(
                  labelText: 'Fréquence de répétition',
                  prefixIcon: const Icon(Icons.loop_rounded),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16)),
                ),
                items: _frequencyOptions.map((freq) {
                  return DropdownMenuItem(
                      value: freq, child: Text(_frequencyLabels[freq]!));
                }).toList(),
                onChanged: (value) => setState(() => _frequency = value!),
              ),
              const SizedBox(height: 18),

              // Répétitions
              DropdownButtonFormField<int>(
                value: _repeatCount,
                decoration: InputDecoration(
                  labelText: 'Insistance (Rappels rapprochés)',
                  prefixIcon: const Icon(Icons.repeat_one_on_rounded),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16)),
                ),
                items: _repeatOptions.map((count) {
                  return DropdownMenuItem(
                      value: count, child: Text(_repeatLabels[count]!));
                }).toList(),
                onChanged: (value) => setState(() => _repeatCount = value!),
              ),
              const SizedBox(height: 40),

              // Validation
              FilledButton.icon(
                onPressed: _saveTask,
                icon: const Icon(Icons.check_circle_outline_rounded),
                label: const Text('Créer l\'alerte',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    if (!_taskSaved && _savedAudioPath != null) {
      File(_savedAudioPath!).delete().catchError((_) => File(_savedAudioPath!));
    }
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }
}
