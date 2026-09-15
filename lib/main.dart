import 'package:flutter/material.dart';
import 'screens/home_screen.dart';
import 'services/notification_service.dart';
import 'package:timezone/data/latest_all.dart' as tz; // <-- AJOUTER CET IMPORT
import 'package:timezone/timezone.dart' as tz;
import 'package:intl/date_symbol_data_local.dart';
import 'package:google_fonts/google_fonts.dart';

void main() async {
  // Assure la liaison avec les composants natifs avant l'exécution asynchrone
  WidgetsFlutterBinding.ensureInitialized();

  //Initialisation asynchrone parallèle (Évite le blocage du thread principal)
  await Future.wait([
    initializeDateFormatting('fr_FR', null),
  ]);

// 1. INITIALISATION DES TIMEZONES (Crucial pour zonedSchedule)
  tz.initializeTimeZones();
  // Optionnel mais recommandé : configurer le fuseau horaire local
  // tz.setLocalLocation(tz.getLocation('Africa/Bamako'));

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
