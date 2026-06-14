import '../models/task_model.dart';

class AIAssistant {
  static Map<String, dynamic> parseNaturalLanguage(String text) {
    final lowerText = text.toLowerCase();
    Map<String, dynamic> result = {
      'title': text,
      'description': text,
      'dueDate': DateTime.now(),
      'frequency': 'once',
      'repeatCount': 1,
    };

    // Parse les expressions temporelles
    if (lowerText.contains('dans 5 minutes')) {
      result['dueDate'] = DateTime.now().add(Duration(minutes: 5));
      result['frequency'] = 'once';
      result['repeatCount'] = 1;
    } else if (lowerText.contains('dans 30 minutes')) {
      result['dueDate'] = DateTime.now().add(Duration(minutes: 30));
    } else if (lowerText.contains('dans 1 heure')) {
      result['dueDate'] = DateTime.now().add(Duration(hours: 1));
    } else if (lowerText.contains('demain')) {
      result['dueDate'] = DateTime.now().add(Duration(days: 1));
    } else if (lowerText.contains('la semaine prochaine')) {
      result['dueDate'] = DateTime.now().add(Duration(days: 7));
    }

    // Parse la fréquence
    if (lowerText.contains('tous les jours') || lowerText.contains('chaque jour')) {
      result['frequency'] = 'daily';
    } else if (lowerText.contains('toutes les semaines') || lowerText.contains('chaque semaine')) {
      result['frequency'] = 'weekly';
    } else if (lowerText.contains('tous les mois') || lowerText.contains('chaque mois')) {
      result['frequency'] = 'monthly';
    }

    // Parse le nombre de répétitions
    if (lowerText.contains('répète le rappel 3 fois')) {
      result['repeatCount'] = 3;
    } else if (lowerText.contains('répète le rappel 5 fois')) {
      result['repeatCount'] = 5;
    } else if (lowerText.contains('répète le rappel 10 fois')) {
      result['repeatCount'] = 10;
    } else if (lowerText.contains('jusqu\'à validation')) {
      result['repeatCount'] = 999; // Illimité
    }

    // Extrait l'heure si spécifiée
    final hourRegex = RegExp(r'(\d{1,2})h');
    final match = hourRegex.firstMatch(lowerText);
    if (match != null) {
      int hour = int.parse(match.group(1)!);
      result['dueDate'] = DateTime(
        result['dueDate'].year,
        result['dueDate'].month,
        result['dueDate'].day,
        hour,
      );
    }

    return result;
  }
}