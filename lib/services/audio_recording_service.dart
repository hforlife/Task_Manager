import 'dart:io';

import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

class AudioRecordingService {
  AudioRecordingService({Record? recorder}) : _recorder = recorder ?? Record();

  final Record _recorder;
  String? _pendingPath;

  Future<String?> start() async {
    if (!await _recorder.hasPermission()) return null;
    final root = await getApplicationDocumentsDirectory();
    final directory = Directory(path.join(root.path, 'voice_reminders'));
    await directory.create(recursive: true);
    _pendingPath = path.join(
      directory.path,
      'reminder_${DateTime.now().microsecondsSinceEpoch}.m4a',
    );
    await _recorder.start(path: _pendingPath!, encoder: AudioEncoder.aacLc);
    return _pendingPath;
  }

  Future<String?> stop() => _recorder.stop();

  Future<void> cancelPending() async {
    if (await _recorder.isRecording()) await _recorder.stop();
    await delete(_pendingPath);
    _pendingPath = null;
  }

  Future<void> delete(String? audioPath) async {
    if (audioPath == null) return;
    final file = File(audioPath);
    if (await file.exists()) await file.delete();
  }

  Future<void> dispose() => _recorder.dispose();
}
