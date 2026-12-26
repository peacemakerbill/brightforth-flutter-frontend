import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/ui.dart';
import '../../data/repositories/assistant_repository.dart';

/// Tap to speak, tap again to stop. What was said is put in the message box to check before sending.
class DictateButton extends StatefulWidget {
  const DictateButton({super.key, required this.onWords});
  final ValueChanged<String> onWords;
  @override
  State<DictateButton> createState() => _DictateButtonState();
}

class _DictateButtonState extends State<DictateButton> {
  final recorder = AudioRecorder();
  bool recording = false, working = false;

  Future<void> toggle() async {
    try {
      if (!recording) {
        if (!await recorder.hasPermission()) {
          if (mounted) toast(context, 'Allow the microphone to speak.');
          return;
        }
        var path = '';
        if (!kIsWeb) {
          final folder = await getTemporaryDirectory();
          path = '${folder.path}/assistant-voice.wav';
        }
        await recorder.start(
            const RecordConfig(
                encoder: AudioEncoder.wav, numChannels: 1, sampleRate: 16000),
            path: path);
        if (mounted) setState(() => recording = true);
        return;
      }
      final path = await recorder.stop();
      if (!mounted) return;
      setState(() {
        recording = false;
        working = true;
      });
      if (path == null) return;
      final r = await AssistantRepository.words(await XFile(path).readAsBytes());
      if (mounted) widget.onWords('${(r as Map)['text']}');
    } catch (e) {
      if (mounted) toast(context, Api.message(e));
    } finally {
      if (mounted) setState(() => working = false);
    }
  }

  @override
  void dispose() {
    recorder.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: recording ? 'Stop recording' : 'Speak',
        color: recording ? accent : null,
        icon: working
            ? SizedBox(
                width: 18,
                height: 18,
                child:
                    CircularProgressIndicator(strokeWidth: 2, color: accent))
            : Icon(recording ? Icons.stop_circle : Icons.mic_none),
        onPressed: working ? null : toggle,
      );
}

final _player = AudioPlayer();

Future<void> readAloud(BuildContext context, String text) async {
  try {
    await _player.stop();
    final audio =
        Uint8List.fromList(await AssistantRepository.aloud(text));
    if (kIsWeb) {
      await _player.play(BytesSource(audio, mimeType: 'audio/mpeg'));
      return;
    }
    // Desktop players take a file rather than bytes.
    final folder = await getTemporaryDirectory();
    final path = '${folder.path}/assistant-answer.mp3';
    await XFile.fromData(audio).saveTo(path);
    await _player.play(DeviceFileSource(path));
  } catch (e) {
    if (context.mounted) toast(context, Api.message(e));
  }
}

Future<void> stopReading() => _player.stop();
