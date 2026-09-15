// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter_test/flutter_test.dart';
import 'package:maestro/models/task_model.dart';

void main() {
  test('Task conserve le mode et le chemin du rappel vocal', () {
    final task = Task(
      id: 7,
      title: 'Appeler Moussa',
      description: 'Concernant le dossier client',
      dueDate: DateTime(2026, 9, 12, 8),
      frequency: 'once',
      repeatCount: 1,
      createdAt: DateTime(2026, 9, 11),
      audioPath: '/documents/reminder.m4a',
      reminderMode: ReminderMode.voiceAndNotification,
      categoryId: 3,
      categoryName: 'Travail',
      categoryIcon: '💼',
    );

    final restored = Task.fromMap(task.toMap());
    expect(restored.audioPath, task.audioPath);
    expect(restored.reminderMode, ReminderMode.voiceAndNotification);
    expect(restored.categoryId, 3);
  });

  test('Les anciennes tâches utilisent le rappel vocal par défaut', () {
    final map = Task(
      title: 'Ancienne tâche',
      description: '',
      dueDate: DateTime(2026, 9, 12),
      frequency: 'once',
      repeatCount: 1,
      createdAt: DateTime(2026, 9, 11),
    ).toMap()
      ..remove('reminder_mode');
    expect(Task.fromMap(map).reminderMode, ReminderMode.voice);
  });
}
