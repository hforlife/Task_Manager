import '../models/task_model.dart';

class AIAssistant {
  static Map<String, dynamic> parseNaturalLanguage(String text) {
    final lowerText = text.toLowerCase().trim();
    
    // Valeurs par défaut
    DateTime now = DateTime.now();
    DateTime calculatedDate = DateTime(now.year, now.month, now.day, now.hour, now.minute);
    String frequency = 'once';
    int repeatCount = 1;
    String cleanTitle = text;

    // 1. ANALYSE DU DÉLAI RELATIF (dans X minutes/heures)
    final inMinutesRegex = RegExp(r"dans (\d+)\s*min");
    final inHoursRegex = RegExp(r"dans (\d+)\s*h");
    
    if (inMinutesRegex.hasMatch(lowerText)) {
      final mins = int.parse(inMinutesRegex.firstMatch(lowerText)!.group(1)!);
      calculatedDate = now.add(Duration(minutes: mins));
    } else if (inHoursRegex.hasMatch(lowerText)) {
      final hours = int.parse(inHoursRegex.firstMatch(lowerText)!.group(1)!);
      calculatedDate = now.add(Duration(hours: hours));
    } 
    // 2. ANALYSE DES JOURS (Demain, Semaine prochaine, Jours spécifiques)
    else if (lowerText.contains('demain')) {
      calculatedDate = now.add(const Duration(days: 1));
    } else if (lowerText.contains('la semaine prochaine')) {
      calculatedDate = now.add(const Duration(days: 7));
    } else if (lowerText.contains('lundi')) {
      calculatedDate = _nextWeekday(DateTime.monday);
    } else if (lowerText.contains('mardi')) {
      calculatedDate = _nextWeekday(DateTime.tuesday);
    } // ... Tu peux ajouter les autres jours si nécessaire

    // 3. EXTRACTION DE L'HEURE PRÉCISE (ex: "à 18h", "à 8h30", "à 9 h")
    final timeRegex = RegExp(r"(?:à|vers)\s*(\d{1,2})\s*h\s*(\d{2})?");
    final timeMatch = timeRegex.firstMatch(lowerText);
    if (timeMatch != null) {
      int hour = int.parse(timeMatch.group(1)!);
      int minute = timeMatch.group(2) != null ? int.parse(timeMatch.group(2)!) : 0;
      
      calculatedDate = DateTime(
        calculatedDate.year,
        calculatedDate.month,
        calculatedDate.day,
        hour,
        minute,
      );
    }

    // 4. ANALYSE DE LA FRÉQUENCE
    if (lowerText.contains('tous les jours') || lowerText.contains('chaque jour')) {
      frequency = 'daily';
    } else if (lowerText.contains('toutes les semaines') || lowerText.contains('chaque semaine') || lowerText.contains('chaque lundi')) {
      frequency = 'weekly';
    } else if (lowerText.contains('tous les mois') || lowerText.contains('chaque mois')) {
      frequency = 'monthly';
    }

    // 5. ANALYSE DU NOMBRE DE RÉPÉTITIONS
    final repeatRegex = RegExp(r"(?:répète|relance)\s*(?:\w+\s*){0,2}(\d+)\s*fois");
    final repeatMatch = repeatRegex.firstMatch(lowerText);
    if (repeatMatch != null) {
      repeatCount = int.parse(repeatMatch.group(1)!);
    } else if (lowerText.contains('jusqu\'à validation') || lowerText.contains('jusquà validation')) {
      repeatCount = 999; // Code pour infini ou jusqu'à complétion
    }

    // 6. NETTOYAGE DU TITRE (Supprimer les déclencheurs pour ne garder que l'action)
    cleanTitle = _cleanUpTitle(text);

    return {
      'title': cleanTitle,
      'description': text, // On garde la commande vocale entière en description
      'dueDate': calculatedDate,
      'frequency': frequency,
      'repeatCount': repeatCount,
    };
  }

  // Calcule le prochain jour de la semaine cible
  static DateTime _nextWeekday(int weekday) {
    DateTime now = DateTime.now();
    int daysToAdd = (weekday - now.weekday + 7) % 7;
    if (daysToAdd == 0) daysToAdd = 7; // Si c'est aujourd'hui, on passe au lundi suivant
    return DateTime(now.year, now.month, now.day).add(Duration(days: daysToAdd));
  }

  // Supprime proprement les mots clés temporels pour extraire le titre de la tâche
  static String _cleanUpTitle(String originalText) {
    String clean = originalText;
    
    // Liste des expressions à nettoyer via Regex (insensible à la casse)
    final expressionsToRemove = [
      RegExp(r"rappelle-moi d[e']\s*", caseSensitive: false),
      RegExp(r"rappelle-moi à\s*", caseSensitive: false),
      RegExp(r"rappelle moi de\s*", caseSensitive: false),
      RegExp(r"dans \d+\s*(minutes|min|heures|h)\s*", caseSensitive: false),
      RegExp(r"demain\s*", caseSensitive: false),
      RegExp(r"la semaine prochaine\s*", caseSensitive: false),
      RegExp(r"(?:à|vers)\s*\d{1,2}\s*h\s*(\d{2})?\s*", caseSensitive: false),
      RegExp(r"tous les jours|chaque jour\s*", caseSensitive: false),
      RegExp(r"toutes les semaines|chaque semaine\s*", caseSensitive: false),
      RegExp(r"tous les mois|chaque mois\s*", caseSensitive: false),
      RegExp(r"(répète|relance).*fois\s*", caseSensitive: false),
      RegExp(r"jusqu['àa] validation\s*", caseSensitive: false),
    ];

    for (var regex in expressionsToRemove) {
      clean = clean.replaceAll(regex, '');
    }

    // Nettoyer les espaces en trop et mettre la première lettre en majuscule
    clean = clean.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (clean.isNotEmpty) {
      clean = clean[0].toUpperCase() + clean.substring(1);
    } else {
      clean = originalText; // Sécurité si tout a été effacé
    }

    return clean;
  }
}