// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:audioplayers/audioplayers.dart';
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
      required this.mostBytes,
      required this.render,
      required this.job,
      required this.gif,
      required this.open,
      required this.assemble,
      required this.sendMusic,
      required this.soundUrl,
      required this.musicUrl});
  final Uint8List original;

  /// The upload limit. A source over it is always rendered again, which shrinks it.
  final int mostBytes;
  final String name;
  final List<ui.Image> frames;
  final double width, height, seconds;
  final bool sound;

  /// Where the trim starts out ending, in seconds.
  final double most;

  /// The longest the finished video may be, in seconds.
  final double limit;
  /// [layers] are pictures that show for part of the time, with their times in [times].
  final Future<Uint8List> Function(Edit edit, Uint8List? overlay,
      List<Uint8List> layers, String times) render;

  /// The server's name for this opened video.
  final String job;

  /// An animated GIF, which has no sound and stays a GIF.
  final bool gif;

  /// Reads another video, for joining.
  final Future<Clip> Function(Uint8List bytes, String name) open;

  /// Joins pieces, given as "job:start:end;...".
  final Future<Clip> Function(String parts) assemble;
  final Future<void> Function(Song song) sendMusic;
  final String Function(bool backwards) soundUrl;
  final String musicUrl;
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

/// Plays the video's own sound and the added music beside the preview frames.
class PreviewSound {
  AudioPlayer? _own;
  AudioPlayer? _music;
  Song? _sent;
  String? _sentTo;
  int _sentCount = 0;
  int _turn = 0;

  Future<void> start(Clip clip, Edit edit, double position) async {
    final turn = ++_turn;
    try {
      await _stopPlayers();
      if (turn != _turn) return;
      final into = edit.reverse ? edit.end - position : position - edit.start;
      if (clip.sound && !edit.mute) {
        final own = _own ??= AudioPlayer();
        final at = edit.reverse ? clip.seconds - position : position;
        await own.play(UrlSource(clip.soundUrl(edit.reverse)),
            volume: edit.volume.clamp(0.0, 1.0),
            position: Duration(milliseconds: (at * 1000).round()));
        await own.setPlaybackRate(edit.speed.clamp(0.5, 2.0));
      }
      final song = edit.song;
      if (song != null) {
        if (!identical(song, _sent) || clip.job != _sentTo) {
          await clip.sendMusic(song);
          _sent = song;
          _sentTo = clip.job;
          _sentCount++;
        }
        if (turn != _turn) return;
        final music = _music ??= AudioPlayer();
        await music.play(UrlSource('${clip.musicUrl}?v=$_sentCount'),
            volume: edit.musicVolume.clamp(0.0, 1.0),
            position:
                Duration(milliseconds: (into / edit.speed * 1000).round()));
      }
      if (turn != _turn) await _stopPlayers();
    } catch (_) {
      // The picture still plays when this computer cannot play the sound.
    }
  }

  Future<void> _stopPlayers() async {
    await _own?.stop();
    await _music?.stop();
  }

  Future<void> stop() async {
    _turn++;
    try {
      await _stopPlayers();
    } catch (_) {
      // Nothing was playing.
    }
  }

  void dispose() {
    _turn++;
    _own?.dispose();
    _music?.dispose();
  }
}

/// Chooses a part of the video between [start] and [end]. Returns (null, null) for all of it, and null when closed.
Future<(double?, double?)?> pickWindow(BuildContext context,
    {required String title,
    required double start,
    required double end,
    double? from,
    double? to,
    bool whole = true}) {
  var range = RangeValues(
      (from ?? start).clamp(start, end), (to ?? end).clamp(start, end));
  return showDialog<(double?, double?)>(
      context: context,
      builder: (c) => Theme(
            data: editorTheme,
            child: StatefulBuilder(
              builder: (c, set) => AlertDialog(
                title: Text(title),
                content: SizedBox(
                  width: 380,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    RangeSlider(
                        min: start,
                        max: end,
                        values: range,
                        onChanged: (v) => set(() => range = v)),
                    Text('From ${clock(range.start)} to ${clock(range.end)}'),
                  ]),
                ),
                actions: [
                  if (whole)
                    TextButton(
                        onPressed: () => Navigator.pop(c, (null, null)),
                        child: Text('Whole video')),
                  TextButton(
                      onPressed: () => Navigator.pop(c),
                      child: Text('Cancel')),
                  FilledButton(
                      onPressed: () =>
                          Navigator.pop(c, (range.start, range.end)),
                      child: Text('Use')),
                ],
              ),
            ),
          ));
}

class ClipsPanel extends StatelessWidget {
  const ClipsPanel(
      {super.key,
      required this.seconds,
      required this.busy,
      required this.onAdd,
      required this.onRemove});
  final double seconds;
  final bool busy;
  final void Function(bool before) onAdd;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) =>
      Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        if (busy) ...[
          SizedBox(width: 160, child: LinearProgressIndicator()),
          SizedBox(height: 10),
          Text('Joining the pieces'),
        ] else ...[
          Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                    onPressed: () => onAdd(false),
                    icon: Icon(Icons.playlist_add),
                    label: Text('Add a video after')),
                OutlinedButton.icon(
                    onPressed: () => onAdd(true),
                    icon: Icon(Icons.playlist_add_check),
                    label: Text('Add a video before')),
                OutlinedButton.icon(
                    onPressed: onRemove,
                    icon: Icon(Icons.content_cut),
                    label: Text('Cut out a part')),
              ]),
          SizedBox(height: 10),
          Text('This video is ${clock(seconds)} long.',
              style: TextStyle(fontSize: 12, color: Colors.white60)),
        ],
      ]);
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
