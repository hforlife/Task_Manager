import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart'; // <-- AJOUTÉ
import 'package:record/record.dart'; // <-- AJOUTÉ
import '../database/database_helper.dart';
import '../models/task_model.dart';
import '../services/voice_service.dart';
import '../services/ai_assistant.dart';
import '../services/notification_service.dart';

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
  final Record _audioRecorder = Record(); // <-- AJOUTÉ
  bool _isRecordingAudio = false; // <-- AJOUTÉ
  String? _savedAudioPath; // <-- AJOUTÉ

  DateTime _selectedDate = DateTime.now();
  TimeOfDay _selectedTime = TimeOfDay.now();
  String _frequency = 'once';
  int _repeatCount = 1;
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
  }

  /// FONCTION : Démarrer l'enregistrement de la note vocale (Bambara ou autre)
  /// FONCTION : Démarrer l'enregistrement de la note vocale (Syntaxe v4)
  Future<void> _startAudioRecording() async {
    try {
      if (await _audioRecorder.hasPermission()) {
        final directory = await getApplicationDocumentsDirectory();
        final String filePath =
            '${directory.path}/audio_${DateTime.now().millisecondsSinceEpoch}.m4a';

        // En version 4, on passe directement l'encoder dans start()
        await _audioRecorder.start(
          path: filePath,
          encoder: AudioEncoder.aacLc, // L'encoder reste le même
        );

        setState(() {
          _isRecordingAudio = true;
          _savedAudioPath = filePath;
        });
      }
    } catch (e) {
      print("Erreur démarrage enregistrement : $e");
    }
  }

  /// FONCTION : Arrêter l'enregistrement et sauvegarder le fichier
  Future<void> _stopAudioRecording() async {
    try {
      final path = await _audioRecorder.stop();
      setState(() {
        _isRecordingAudio = false;
        _savedAudioPath = path;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('🎙️ Note vocale enregistrée avec succès !'),
          backgroundColor: Colors.green,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      print("Erreur arrêt enregistrement : $e");
    }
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
    );

    final id = await DatabaseHelper.instance.insertTask(task);
    task.id = id;

    await NotificationService.instance.scheduleTaskReminders(task);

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

              // ================= ZONE NOTE VOCALE (STYLE WHATSAPP) =================
              Card(
                color: _isRecordingAudio
                    ? Colors.red.withOpacity(0.1)
                    : theme.colorScheme.surfaceVariant.withOpacity(0.3),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                      color: _isRecordingAudio
                          ? Colors.red
                          : theme.colorScheme.outlineVariant.withOpacity(0.5)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Row(
                    children: [
                      IconButton.filled(
                        onPressed: _isRecordingAudio
                            ? _stopAudioRecording
                            : _startAudioRecording,
                        // 🛠️ REMPLACE LA LIGNE backgroundColor PAR LE STYLE CI-DESSOUS :
                        style: IconButton.styleFrom(
                          backgroundColor: _isRecordingAudio
                              ? Colors.red
                              : theme.colorScheme.primary,
                        ),
                        icon: Icon(
                            _isRecordingAudio
                                ? Icons.stop
                                : Icons.mic_none_rounded,
                            color: Colors.white),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _isRecordingAudio
                                  ? "Enregistrement audio en cours..."
                                  : "Enregistrer une note en Bambara",
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: _isRecordingAudio
                                    ? Colors.red
                                    : theme.colorScheme.onSurface,
                              ),
                            ),
                            Text(
                              _savedAudioPath != null
                                  ? "Audio sauvegardé ! (Prêt à l'envoi)"
                                  : "Maintenez ou cliquez pour enregistrer l'explication",
                              style: const TextStyle(
                                  fontSize: 12, color: Colors.grey),
                            ),
                          ],
                        ),
                      ),
                      if (_savedAudioPath != null && !_isRecordingAudio)
                        const Icon(Icons.check_circle, color: Colors.green)
                    ],
                  ),
                ),
              ),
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
    _titleController.dispose();
    _descriptionController.dispose();
    _audioRecorder.dispose(); // <-- AJOUTÉ : Libère le micro proprement
    super.dispose();
  }
}
