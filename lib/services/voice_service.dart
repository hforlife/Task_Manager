import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:flutter/material.dart';

class VoiceService {
  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _isListening = false;

  Future<bool> initialize() async {
    bool available = await _speech.initialize(
      onStatus: (status) => print('Status: $status'),
      onError: (error) => print('Error: $error'),
    );
    return available;
  }

  Future<String?> listenForCommand(BuildContext context) async {
    if (!_isListening) {
      bool available = await _speech.initialize();
      if (available) {
        _isListening = true;
        String? result;

        await _speech.listen(
          onResult: (resultData) {
            if (resultData.finalResult) {
              result = resultData.recognizedWords;
              _isListening = false;
              Navigator.pop(context, result);
            }
          },
          listenFor: Duration(seconds: 30),
          pauseFor: Duration(seconds: 5),
          localeId: 'fr_FR',
        );

        return result;
      }
    }
    return null;
  }
}