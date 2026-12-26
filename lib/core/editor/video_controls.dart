// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:dio/dio.dart';
import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import '../network/api.dart';
import 'canvas.dart';
import 'controls.dart';

/// A video opened for editing: its preview frames and how to render the result.
class Clip {
  Clip(
      {required this.original,
      required this.name,
      required this.frames,
      required this.width,
      required this.height,
      required this.seconds,
      required this.sound,
      required this.most,
      required this.limit,
      required this.render});
  final Uint8List original;
  final String name;
  final List<ui.Image> frames;
  final double width, height, seconds;
  final bool sound;

  /// Where the trim starts out ending, in seconds.
  final double most;

  /// The longest the finished video may be, in seconds.
  final double limit;
  final Future<Uint8List> Function(Edit edit, Uint8List? overlay) render;
}

String clock(double seconds) {
  final s = seconds.round();
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

/// What the server said went wrong, also when the answer was asked for as bytes.
String serverMessage(Object e) {
  if (e is DioException) {
    final data = e.response?.data;
    if (data is List<int>) {
      try {
        final said = jsonDecode(utf8.decode(data));
        if (said is Map && said['message'] != null) return '${said['message']}';
      } catch (_) {
        // Not JSON, so the usual message is used.
      }
    }
  }
  return Api.message(e);
}

class TrimPanel extends StatelessWidget {
  const TrimPanel(
      {super.key,
      required this.clip,
      required this.edit,
      required this.onStart,
      required this.onChange});
  final Clip clip;
  final Edit edit;
  final VoidCallback onStart;

  /// The change, and where the preview should jump to.
  final void Function(VoidCallback, double?) onChange;

  @override
  Widget build(BuildContext context) {
    final step = (clip.frames.length / 10).ceil();
    return ListView(padding: EdgeInsets.symmetric(horizontal: 14), children: [
      SizedBox(
        height: 40,
        child: Row(children: [
          for (var i = 0; i < clip.frames.length; i += step)
            Expanded(child: RawImage(image: clip.frames[i], fit: BoxFit.cover)),
        ]),
      ),
      RangeSlider(
        min: 0,
        max: clip.seconds,
        values: RangeValues(edit.start.clamp(0, clip.seconds),
            edit.end.clamp(0, clip.seconds)),
        onChangeStart: (_) => onStart(),
        onChanged: (v) {
          if (v.end - v.start < 0.5) return;
          final movedStart = v.start != edit.start;
          onChange(() {
            edit.start = v.start;
            edit.end = v.end;
          }, movedStart ? v.start : v.end - 0.05);
        },
      ),
      Text('From ${clock(edit.start)} to ${clock(edit.end)}',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: Colors.white70)),
      SizedBox(height: 6),
      Wrap(alignment: WrapAlignment.center, spacing: 6, runSpacing: 6, children: [
        for (final s in const [0.25, 0.5, 1.0, 1.5, 2.0, 3.0])
          ChoiceChip(
              label: Text(s == 1 ? 'Normal' : '${s}x'),
              selected: edit.speed == s,
              onSelected: (_) {
                onStart();
                onChange(() => edit.speed = s, null);
              }),
        FilterChip(
            label: Text('Backwards'),
            selected: edit.reverse,
            onSelected: (v) {
              onStart();
              onChange(() => edit.reverse = v, null);
            }),
        FilterChip(
            label: Text('Fade in and out'),
            selected: edit.fade,
            onSelected: (v) {
              onStart();
              onChange(() => edit.fade = v, null);
            }),
      ]),
    ]);
  }
}

class SoundPanel extends StatelessWidget {
  const SoundPanel(
      {super.key,
      required this.sound,
      required this.edit,
      required this.onStart,
      required this.onChange});

  /// Whether the video has sound of its own.
  final bool sound;
  final Edit edit;
  final VoidCallback onStart;
  final void Function(VoidCallback) onChange;

  Future<void> addMusic(BuildContext context) async {
    final file = await openFile(acceptedTypeGroups: const [
      XTypeGroup(
          label: 'Music', extensions: ['mp3', 'm4a', 'wav', 'ogg', 'flac'])
    ]);
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (bytes.length > 20 * 1024 * 1024) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Music can be up to 20 MB')));
      }
      return;
    }
    onStart();
    onChange(() => edit.song = Song(file.name, bytes));
  }

  @override
  Widget build(BuildContext context) =>
      ListView(padding: EdgeInsets.symmetric(horizontal: 14), children: [
        if (sound) ...[
          SwitchListTile(
              dense: true,
              title: Text('Mute the video'),
              value: edit.mute,
              onChanged: (v) {
                onStart();
                onChange(() => edit.mute = v);
              }),
          if (!edit.mute)
            Labelled('Video volume', edit.volume, 0, 2,
                (v) => onChange(() => edit.volume = v),
                onStart: onStart),
        ] else
          Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text('This video has no sound of its own.',
                  textAlign: TextAlign.center)),
        Center(
          child: OutlinedButton.icon(
              onPressed: () => addMusic(context),
              icon: Icon(Icons.library_music_outlined),
              label: Text(edit.song == null ? 'Add music' : 'Change music')),
        ),
        if (edit.song != null) ...[
          Row(children: [
            Expanded(
                child: Text(edit.song!.name,
                    maxLines: 1, overflow: TextOverflow.ellipsis)),
            IconButton(
                tooltip: 'Remove the music',
                onPressed: () {
                  onStart();
                  onChange(() => edit.song = null);
                },
                icon: Icon(Icons.close)),
          ]),
          Labelled('Music volume', edit.musicVolume, 0, 2,
              (v) => onChange(() => edit.musicVolume = v),
              onStart: onStart),
        ],
      ]);
}
