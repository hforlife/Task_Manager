import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:vibration/vibration.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:flutter_timezone/flutter_timezone.dart';
import '../models/task_model.dart';
import '../database/database_helper.dart';

class NotificationService {
  static final NotificationService instance = NotificationService._init();
  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();
  final FlutterTts _flutterTts = FlutterTts();

  NotificationService._init();

  Future<void> init() async {
    // 1. Initialisation des fuseaux horaires (Obligatoire pour zonedSchedule)
    tz.initializeTimeZones();
    final String timeZoneName = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(timeZoneName));

    // 2. Configuration Android & iOS
    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings(
            '@mipmap/ic_launcher'); // Assure-toi que l'icône existe

    const DarwinInitializationSettings initializationSettingsIOS =
        DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const InitializationSettings initializationSettings =
        InitializationSettings(
      android: initializationSettingsAndroid,
      iOS: initializationSettingsIOS,
    );

    // 3. Gestion du clic ou du cycle de vie de la notification
    await _notifications.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse: _onNotificationReceived,
    );

    // 4. Configuration de la synthèse vocale locale
    await _flutterTts.setLanguage("fr-FR");
    await _flutterTts.setSpeechRate(0.5);
    await _flutterTts.setVolume(1.0);
  }

  // Callback déclenché au clic ou à la réception selon la config
  static void _onNotificationReceived(NotificationResponse response) async {
    // Optionnel : Gérer l'action ici si l'utilisateur clique sur la notification
  }

  /// Planifie les répétitions d'une tâche de manière robuste
  Future<void> scheduleTaskReminders(Task task) async {
    if (task.id == null) return;

    // Annuler d'éventuels anciens rappels résiduels pour cette tâche
    await cancelTaskReminders(task.id!);

    for (int i = 0; i < task.repeatCount; i++) {
      // Calcul du décalage (Exemple: toutes les 15 minutes)
      final scheduledTime = task.dueDate.add(Duration(minutes: i * 15));

      if (scheduledTime.isAfter(DateTime.now())) {
        // ID unique combinant l'ID de la tâche et l'index du rappel
        final int notificationId = (task.id! * 100) + i;
        await _scheduleZonedNotification(
            task, notificationId, i + 1, scheduledTime);
      }
    }
  }

  /// Utilisation de zonedSchedule pour la précision temporelle hors ligne
  Future<void> _scheduleZonedNotification(Task task, int notificationId,
      int reminderNumber, DateTime scheduledTime) async {
    // 1. Par défaut, on tente le mode exact
    AndroidScheduleMode scheduleMode = AndroidScheduleMode.exactAllowWhileIdle;

    // 2. Si on est sur Android, on vérifie si on a le droit d'être ultra-précis
    final androidPlugin = _notifications.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();

    if (androidPlugin != null) {
      final bool? canScheduleExact =
          await androidPlugin.canScheduleExactNotifications();
      if (canScheduleExact == false) {
        // Si le système refuse le mode exact, on bascule en mode inexact pour éviter le crash
        scheduleMode = AndroidScheduleMode.inexactAllowWhileIdle;
      }
    }

    await _notifications.zonedSchedule(
      notificationId,
      '🔔 Rappel #$reminderNumber : ${task.title}',
      task.description.isNotEmpty
          ? task.description
          : "Il est temps de traiter cette tâche.",
      tz.TZDateTime.from(scheduledTime, tz.local),
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'task_reminders_channel',
          'Rappels de Tâches',
          channelDescription:
              'Canal pour les alertes vocales et vibratoires des tâches',
          importance: Importance.max,
          priority: Priority.high,
          playSound: true,
          enableVibration: true,
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentSound: true,
          presentBadge: true,
        ),
      ),
      androidScheduleMode:
          scheduleMode, // <-- Utilise la variable dynamique ici
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );
  }

  /// Déclenche instantanément le triptyque (Écrit + Vibration + Voix)
  /// Utile pour les tests ou lorsque l'app est active
  Future<void> triggerImmediateAlert(Task task, int reminderNumber) async {
    // 1. Affichage écrit
    final int alertId = DateTime.now().millisecondsSinceEpoch.remainder(100000);
    await _notifications.show(
      alertId,
      '🚨 Alerte : ${task.title}',
      'Rappel #$reminderNumber - En attente de validation',
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'task_reminders_channel',
          'Rappels de Tâches',
          importance: Importance.max,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
    );

    // 2. Vibration immédiate (Pattern: Pause 0s, Vibre 0.5s, Pause 0.2s, Vibre 0.5s)
    if (await Vibration.hasVibrator() ?? false) {
      Vibration.vibrate(pattern: [0, 500, 200, 500]);
    }

    // 3. Synthèse vocale
    await _flutterTts.speak("Rappel. N'oubliez pas de : ${task.title}");
  }

  /// Annule tous les rappels programmés d'une tâche (en cas de suppression ou complétion)
  Future<void> cancelTaskReminders(int taskId) async {
    // On boucle sur un spectre large (ex: jusqu'à 20 répétitions max) pour nettoyer les IDs générés
    for (int i = 0; i < 20; i++) {
      await _notifications.cancel((taskId * 100) + i);
    }
  }

  /// Demande l'autorisation de notifier (Android 13+ et iOS)
  Future<bool?> requestPermissions() async {
    return await _notifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
  }
}
