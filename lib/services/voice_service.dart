import 'package:speech_to_text/speech_to_text.dart' as stt;

class VoiceService {
  static final VoiceService instance = VoiceService._init();
  final stt.SpeechToText _speech = stt.SpeechToText();
  
  bool _isListening = false;
  bool get isListening => _isListening;

  VoiceService._init();

  /// Initialise le moteur de reconnaissance vocale hors ligne si disponible
  Future<bool> initialize() async {
    try {
      // Si déjà initialisé, on ne le refait pas inutilement
      if (_speech.isAvailable) return true;
      
      return await _speech.initialize(
        onStatus: (status) => print('STT Status: $status'),
        onError: (error) => print('STT Error: ${error.errorMsg}'),
      );
    } catch (e) {
      print('Erreur d\'initialisation STT: $e');
      return false;
    }
  }

  /// Démarre l'écoute active avec des callbacks pour mettre à jour l'UI en temps réel
  Future<void> startListening({
    required Function(String words, bool isFinal) onResult,
    required Function(bool isListening) onStatusChanged,
  }) async {
    bool available = await initialize();
    
    if (available && !_isListening) {
      _isListening = true;
      onStatusChanged(true);

      await _speech.listen(
        onResult: (resultData) {
          // Retourne les mots capturés (partiels ou finaux)
          onResult(resultData.recognizedWords, resultData.finalResult);
          
          if (resultData.finalResult) {
            _isListening = false;
            onStatusChanged(false);
          }
        },
        listenFor: const Duration(seconds: 30), // Temps d'écoute maximum
        pauseFor: const Duration(seconds: 4),  // S'arrête si l'utilisateur ne parle plus pendant 4s
        localeId: 'fr_FR',                     // Force la reconnaissance en français
        cancelOnError: true,
        partialResults: true,                  // Permet d'afficher le texte pendant que l'utilisateur parle
      );
    }
  }

  /// Arrête manuellement l'écoute (ex: si l'utilisateur clique à nouveau sur le micro)
  Future<void> stopListening() async {
    if (_isListening) {
      await _speech.stop();
      _isListening = false;
    }
  }
}