// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:dio/dio.dart';
import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import '../compress/compressor.dart';
import '../network/api.dart';
import 'canvas.dart';
import 'controls.dart';
import 'photo_editor.dart';
import 'video_controls.dart';

/// Whether the video editor can open this file.
bool isEditableVideo(String name) {
  final n = name.toLowerCase();
  return ['.mp4', '.mov', '.webm', '.m4v', '.gif'].any(n.endsWith);
}

/// Opens a video in the editor. The server reads it and renders the result. Null when the person backs out.
/// [mostSeconds] is the longest the place it is going accepts.
Future<Edited?> openVideoEditor(BuildContext context, XFile file,
    {bool caption = false, String done = 'Done', int? mostSeconds}) async {
  final original = await file.readAsBytes();
  if (original.length > 500 * 1024 * 1024) {
    throw const TooBig('The editor takes videos of up to 500 MB');
  }
  final most = await uploadLimit();
  if (!context.mounted) return null;

  final navigator = Navigator.of(context, rootNavigator: true);
  showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
            content: Row(mainAxisSize: MainAxisSize.min, children: [
              SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2.5)),
              SizedBox(width: 16),
              Flexible(child: Text('Preparing the video')),
            ]),
          ));

  final gif = file.name.toLowerCase().endsWith('.gif');
  // A GIF is shown as a picture, so it has to fit the picture limit too.
  final mostOut = gif ? math.min(most, 5 * 1024 * 1024) : most;
  final places = _Places(
      original: original,
      name: file.name,
      gif: gif,
      mostBytes: mostOut,
      mostSeconds: mostSeconds);
  Clip opened;
  try {
    opened = await places.open(original, file.name);
    navigator.pop();
  } catch (e) {
    navigator.pop();
    if (!context.mounted) return null;
    final asIs = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
              title: Text('This video cannot be edited'),
              content: Text('${serverMessage(e)}. Use it as it is?'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(c, false),
                    child: Text('Cancel')),
                FilledButton(
                    onPressed: () => Navigator.pop(c, true),
                    child: Text('Use as it is')),
              ],
            ));
    return asIs == true ? Edited(original, file.name, '') : null;
  }
  if (!context.mounted) return null;

  return navigator.push<Edited>(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => Theme(
            data: editorTheme,
            child: PhotoEditor(
                image: null,
                name: file.name,
                caption: caption,
                shape: null,
                done: done,
                mostBytes: 0,
                clip: opened),
          )));
}

/// Talks to the video editor on the server and turns what it says into clips.
class _Places {
  _Places(
      {required this.original,
      required this.name,
      required this.gif,
      required this.mostBytes,
      required this.mostSeconds});
  final Uint8List original;
  final String name;
  final bool gif;
  final int mostBytes;
  final int? mostSeconds;

  Future<Clip> open(Uint8List bytes, String fileName) async =>
      read(await Api.postSlow(
          '$social/media/video/open',
          FormData.fromMap({
            'file': MultipartFile.fromBytes(bytes, filename: fileName),
          })));

  Future<Clip> assemble(String parts) async => read(await Api.postSlow(
      '$social/media/video/assemble', FormData.fromMap({'parts': parts})));

  Future<Clip> read(dynamic said) async {
    final facts = Map<String, dynamic>.from(said as Map);
    final frames = <ui.Image>[];
    for (final f in facts['frames'] as List) {
      final codec = await ui.instantiateImageCodec(base64Decode(f as String));
      frames.add((await codec.getNextFrame()).image);
      codec.dispose();
    }
    final job = facts['job'] as String;
    final seconds = (facts['seconds'] as num).toDouble();
    final limit = (mostSeconds ?? 600).toDouble();
    return Clip(
        original: original,
        name: name,
        mostBytes: mostBytes,
        frames: frames,
        width: (facts['width'] as num).toDouble(),
        height: (facts['height'] as num).toDouble(),
        seconds: seconds,
        sound: facts['sound'] == true,
        most: math.min(seconds, limit),
        limit: limit,
        job: job,
        gif: gif,
        open: open,
        assemble: assemble,
        soundUrl: (backwards) =>
            '$social/media/video/$job/sound?backwards=$backwards',
        musicUrl: '$social/media/video/$job/music',
        sendMusic: (song) async {
          await Api.postSlow(
              '$social/media/video/$job/music',
              FormData.fromMap({
                'file':
                    MultipartFile.fromBytes(song.bytes, filename: song.name),
              }));
        },
        render: (e, overlay, layers, times) =>
            render(job, e, overlay, layers, times));
  }

  Future<Uint8List> render(String job, Edit e, Uint8List? overlay,
      List<Uint8List> layers, String times) async {
    final form = FormData.fromMap({
      'job': job,
      'start': e.start,
      'end': e.end,
      'speed': e.speed,
      'mute': e.mute,
      'volume': e.volume,
      'musicVolume': e.musicVolume,
      'reverse': e.reverse,
      'fade': e.fade,
      'quarters': e.quarters,
      'mirrored': e.mirrored,
      'straighten': e.straighten,
      'left': e.crop.left,
      'top': e.crop.top,
      'wide': e.crop.width,
      'high': e.crop.height,
      'gif': gif,
      // Vignette is drawn on the overlay, so only colour goes here.
      if (e.filter != 'Original' || !_plain(e.adjust.matrix))
        'matrix': e.matrix.join(','),
      'blur': e.adjust.blur,
      if (overlay != null)
        'overlay': MultipartFile.fromBytes(overlay, filename: 'overlay.png'),
      if (e.song != null)
        'music':
            MultipartFile.fromBytes(e.song!.bytes, filename: e.song!.name),
      if (layers.isNotEmpty) 'times': times,
    });
    for (var i = 0; i < layers.length; i++) {
      form.files.add(MapEntry('layers',
          MultipartFile.fromBytes(layers[i], filename: 'layer$i.png')));
    }
    return Uint8List.fromList(
        await Api.postBytes('$social/media/video/render', form));
  }
}

bool _plain(Matrix m) {
  for (var i = 0; i < 20; i++) {
    if ((m[i] - identity[i]).abs() > 0.001) return false;
  }
  return true;
}

class TooBig implements Exception {
  const TooBig(this.text);
  final String text;
  @override
  String toString() => text;
}
