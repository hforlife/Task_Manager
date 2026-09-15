import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

import '../../services/audio_recording_service.dart';

class VoiceRecorderCard extends StatefulWidget {
  const VoiceRecorderCard({
    super.key,
    required this.onChanged,
    this.initialPath,
  });

  final String? initialPath;
  final ValueChanged<String?> onChanged;

  @override
  State<VoiceRecorderCard> createState() => _VoiceRecorderCardState();
}

class _VoiceRecorderCardState extends State<VoiceRecorderCard> {
  final _recording = AudioRecordingService();
  final _player = AudioPlayer();
  Timer? _timer;
  String? _audioPath;
  bool _isRecording = false;
  bool _isPlaying = false;
  Duration _elapsed = Duration.zero;
  Duration _duration = Duration.zero;
  Duration _position = Duration.zero;

  @override
  void initState() {
    super.initState();
    _audioPath = widget.initialPath;
    _player.onPlayerStateChanged.listen((state) {
      if (mounted) setState(() => _isPlaying = state == PlayerState.playing);
    });
    _player.onDurationChanged.listen((value) {
      if (mounted) setState(() => _duration = value);
    });
    _player.onPositionChanged.listen((value) {
      if (mounted) setState(() => _position = value);
    });
  }

  Future<void> _start() async {
    final createdPath = await _recording.start();
    if (!mounted) return;
    if (createdPath == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Autorisez le microphone pour enregistrer votre rappel.')),
      );
      return;
    }
    setState(() {
      _isRecording = true;
      _elapsed = Duration.zero;
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _elapsed += const Duration(seconds: 1));
    });
  }

  Future<void> _stop() async {
    final value = await _recording.stop();
    _timer?.cancel();
    if (!mounted) return;
    setState(() {
      _isRecording = false;
      _audioPath = value;
    });
    widget.onChanged(value);
  }

  Future<void> _playPause() async {
    final value = _audioPath;
    if (value == null || !await File(value).exists()) return;
    if (_isPlaying) {
      await _player.pause();
    } else if (_position >= _duration && _duration > Duration.zero) {
      await _player.play(DeviceFileSource(value));
    } else if (_position > Duration.zero) {
      await _player.resume();
    } else {
      await _player.play(DeviceFileSource(value));
    }
  }

  Future<void> _delete() async {
    await _player.stop();
    await _recording.delete(_audioPath);
    if (!mounted) return;
    setState(() {
      _audioPath = null;
      _duration = Duration.zero;
      _position = Duration.zero;
    });
    widget.onChanged(null);
  }

  String _format(Duration value) {
    final minutes = value.inMinutes.toString().padLeft(2, '0');
    final seconds = value.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      elevation: 0,
      color: _isRecording ? colors.errorContainer : colors.surfaceVariant.withOpacity(.35),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: _isRecording ? colors.error : colors.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: _isRecording
            ? Row(children: [
                IconButton.filled(
                  onPressed: _stop,
                  style: IconButton.styleFrom(backgroundColor: colors.error),
                  icon: const Icon(Icons.stop_rounded),
                ),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('●  Enregistrement', style: TextStyle(color: colors.error, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text(_format(_elapsed), style: Theme.of(context).textTheme.titleMedium),
                ])),
              ])
            : _audioPath == null
                ? ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: IconButton.filled(onPressed: _start, icon: const Icon(Icons.mic_rounded)),
                    title: const Text('Ajouter un rappel vocal', style: TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: const Text('Votre voix sera lue automatiquement à l’heure choisie.'),
                    onTap: _start,
                  )
                : Column(children: [
                    Row(children: [
                      IconButton.filledTonal(onPressed: _playPause, icon: Icon(_isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded)),
                      Expanded(child: Slider(
                        min: 0,
                        max: _duration.inMilliseconds <= 0 ? 1 : _duration.inMilliseconds.toDouble(),
                        value: _position.inMilliseconds.clamp(0, _duration.inMilliseconds <= 0 ? 1 : _duration.inMilliseconds).toDouble(),
                        onChanged: (value) => _player.seek(Duration(milliseconds: value.round())),
                      )),
                      Text(_format(_duration)),
                    ]),
                    Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                      TextButton.icon(onPressed: _delete, icon: const Icon(Icons.refresh_rounded), label: const Text('Réenregistrer')),
                      IconButton(onPressed: _delete, tooltip: 'Supprimer', icon: const Icon(Icons.delete_outline_rounded)),
                    ]),
                  ]),
      ),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _player.dispose();
    _recording.dispose();
    super.dispose();
  }
}
