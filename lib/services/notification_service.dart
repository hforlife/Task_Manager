import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:vibration/vibration.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz;
import '../models/task_model.dart';
import '../database/database_helper.dart';

class NotificationService {
  final FlutterLocalNotificationsPlugin _notifications = FlutterLocalNotificationsPlugin();
  final FlutterTts _flutterTts = FlutterTts();

  Future<void> init() async {
    // Initialize timezone
    tz.initializeTimeZones();

    const AndroidInitializationSettings initializationSettingsAndroid =
    AndroidInitializationSettings('@mipmap/ic_launcher');

    const DarwinInitializationSettings initializationSettingsIOS =
    DarwinInitializationSettings();

    const InitializationSettings initializationSettings = InitializationSettings(
      android: initializationSettingsAndroid,
      iOS: initializationSettingsIOS,
    );

    await _notifications.initialize(initializationSettings);

    await _flutterTts.setLanguage("fr-FR");
    await _flutterTts.setSpeechRate(0.5);
  }

  Future<void> scheduleTaskReminder(Task task) async {
    for (int i = 0; i < task.repeatCount; i++) {
      final scheduledTime = task.dueDate.add(Duration(minutes: i * 15));
      if (scheduledTime.isAfter(DateTime.now())) {
        await _scheduleNotification(task, i + 1, scheduledTime);
      }
    }
  }

  Future<void> _scheduleNotification(Task task, int reminderNumber, DateTime scheduledTime) async {
    const androidDetails = AndroidNotificationDetails(
      'task_channel',
      'Task Reminders',
      channelDescription: 'Notifications for task reminders',
      importance: Importance.high,
      priority: Priority.high,
      ticker: 'task reminder',
    );

    const iOSDetails = DarwinNotificationDetails();

    const notificationDetails = NotificationDetails(
      android: androidDetails,
      iOS: iOSDetails,
    );

    // Utilisation de zonedSchedule au lieu de schedule
    await _notifications.zonedSchedule(
      task.id! * 1000 + reminderNumber,
      'Rappel #$reminderNumber: ${task.title}',
      task.description,
      tz.TZDateTime.from(scheduledTime, tz.local),
      notificationDetails,
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
    );
  }

  Future<void> sendImmediateNotification(Task task, int reminderNumber) async {
    // Notification écrite
    await _notifications.show(
      DateTime.now().millisecondsSinceEpoch.remainder(100000),
      '🔔 Rappel: ${task.title}',
      '${task.description}\nRappel #$reminderNumber',
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'task_channel',
          'Task Reminders',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
    );

    // Vibration
    if (await Vibration.hasVibrator() ?? false) {
      Vibration.vibrate(pattern: [0, 500, 200, 500]);
    }

    // Notification vocale
    await _flutterTts.speak('Rappel: N\'oubliez pas de ${task.title}');
  }

  Future<void> checkAndSendPendingNotifications() async {
    final db = DatabaseHelper.instance;
    final tasks = await db.getAllTasks();
    final now = DateTime.now();

    for (var task in tasks) {
      if (!task.isCompleted) {
        for (int i = task.currentRepeat; i < task.repeatCount; i++) {
          final reminderTime = task.dueDate.add(Duration(minutes: i * 15));
          if (reminderTime.isBefore(now) && reminderTime.add(Duration(minutes: 15)).isAfter(now)) {
            await sendImmediateNotification(task, i + 1);
            task.currentRepeat = i + 1;
            await db.updateTask(task);
          }
        }
      }
    }
  }
}