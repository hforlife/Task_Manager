import 'package:flutter/material.dart';
import 'package:workmanager/workmanager.dart';
import 'database/database_helper.dart';
import 'screens/home_screen.dart';
import 'services/notification_service.dart';
import 'package:timezone/data/latest_all.dart' as tz; // <-- AJOUTER CET IMPORT
import 'package:timezone/timezone.dart' as tz;
import 'package:intl/date_symbol_data_local.dart';
import 'package:google_fonts/google_fonts.dart';

/// Point d'entrée unique pour les tâches d'arrière-plan (S'exécute dans un isolat Dart séparé)
@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((taskName, inputData) async {
    // 1. Initialisation des briques minimales requises en arrière-plan
    final db = DatabaseHelper.instance;
    final tasks = await db.getAllTasks();
    final now = DateTime.now();

    for (var task in tasks) {
      if (!task.isCompleted) {
        for (int i = task.currentRepeat; i < task.repeatCount; i++) {
          final reminderTime = task.dueDate.add(Duration(minutes: i * 15));

          // Si le moment du rappel est arrivé ou légèrement dépassé (marge de 15 min)
          if (reminderTime.isBefore(now) &&
              reminderTime.add(const Duration(minutes: 15)).isAfter(now)) {
            // Initialisation flash du service de notification pour l'alerte locale (Audio + Vibreur)
            await NotificationService.instance.init();
            await NotificationService.instance
                .triggerImmediateAlert(task, i + 1);

            // Sauvegarde de la progression du cycle de rappels dans SQLite
            task.currentRepeat = i + 1;
            await db.updateTask(task);
          }
        }
      }
    }
    return Future.value(true);
  });
}

void main() async {
  await initializeDateFormatting('fr_FR', null);
  // Assure la liaison avec les composants natifs avant l'exécution asynchrone
  WidgetsFlutterBinding.ensureInitialized();

  //Initialisation asynchrone parallèle (Évite le blocage du thread principal)
  await Future.wait([
    initializeDateFormatting('fr_FR', null),
    Workmanager().initialize(callbackDispatcher, isInDebugMode: false),
  ]);

// 1. INITIALISATION DES TIMEZONES (Crucial pour zonedSchedule)
  tz.initializeTimeZones();
  // Optionnel mais recommandé : configurer le fuseau horaire local
  // tz.setLocalLocation(tz.getLocation('Africa/Bamako'));

  // 1. Initialisation et planification du gestionnaire de tâches périodiques
  await Workmanager().initialize(
    callbackDispatcher,
    isInDebugMode:
        false, // Passe à true uniquement durant tes phases de tests intensifs
  );

  await Workmanager().registerPeriodicTask(
    "1", // Identifiant unique de la tâche
    "checkPendingTasks",
    frequency:
        const Duration(minutes: 15), // Fréquence minimale autorisée par Android
    existingWorkPolicy: ExistingWorkPolicy.keep,
  );

  // 2. Initialisation globale du service de notifications au premier plan
  await NotificationService.instance.init();

  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  @override
  void initState() {
    super.initState();
    // Demander les permissions nécessaires dès le lancement pour éviter les blocages système
    _requestNotificationPermissions();
  }

  Future<void> _requestNotificationPermissions() async {
    // On appelle proprement notre méthode centralisée dans le service
    final bool? granted =
        await NotificationService.instance.requestPermissions();

    if (granted == false) {
      print("Avertissement : L'utilisateur a refusé les notifications.");
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Maestro',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF006B54), // <-- Corrigé ici avec 0xFF
          brightness: Brightness.light,
          background: const Color(0xFFF8FAFC),
          surface: Colors.white,
        ),
        textTheme: GoogleFonts.interTextTheme(ThemeData.light().textTheme),
      ),

      // THEME SOMBRE
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF006B54), // <-- Corrigé ici aussi avec 0xFF
          brightness: Brightness.dark,
          background: const Color(0xFF0F172A),
          surface: const Color(0xFF1E293B),
        ),
        textTheme: GoogleFonts.interTextTheme(ThemeData.dark().textTheme),
      ),
      themeMode: ThemeMode.system,
      home: const HomeScreen(),
      debugShowCheckedModeBanner: false,
    );
  }
}
