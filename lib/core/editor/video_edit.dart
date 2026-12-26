// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:dio/dio.dart';
import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import '../network/api.dart';
import 'canvas.dart';
import 'controls.dart';
import 'photo_editor.dart';
import 'video_controls.dart';

/// Whether the video editor can open this file.
bool isEditableVideo(String name) {
  final n = name.toLowerCase();
  return ['.mp4', '.mov', '.webm', '.m4v'].any(n.endsWith);
}

/// Opens a video in the editor. The server reads it and renders the result. Null when the person backs out.
/// [mostSeconds] is the longest the place it is going accepts.
Future<Edited?> openVideoEditor(BuildContext context, XFile file,
    {bool caption = false, String done = 'Done', int? mostSeconds}) async {
  final original = await file.readAsBytes();
  if (original.length > 60 * 1024 * 1024) {
    throw const TooBig('That video is bigger than 60 MB');
  }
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

  Map<String, dynamic> facts;
  final frames = <ui.Image>[];
  try {
    facts = Map<String, dynamic>.from(await Api.postSlow(
        '$social/media/video/open',
        FormData.fromMap({
          'file': MultipartFile.fromBytes(original, filename: file.name),
        })) as Map);
    for (final f in facts['frames'] as List) {
      final codec =
          await ui.instantiateImageCodec(base64Decode(f as String));
      frames.add((await codec.getNextFrame()).image);
      codec.dispose();
    }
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

  final seconds = (facts['seconds'] as num).toDouble();
  final job = facts['job'];
  Future<Uint8List> render(Edit e, Uint8List? overlay) async {
    final made = await Api.postBytes(
        '$social/media/video/render',
        FormData.fromMap({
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
          // Vignette is drawn on the overlay, so only colour goes here.
          if (e.filter != 'Original' || !_plain(e.adjust.matrix))
            'matrix': e.matrix.join(','),
          'blur': e.adjust.blur,
          if (overlay != null)
            'overlay':
                MultipartFile.fromBytes(overlay, filename: 'overlay.png'),
          if (e.song != null)
            'music':
                MultipartFile.fromBytes(e.song!.bytes, filename: e.song!.name),
        }));
    return Uint8List.fromList(made);
  }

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
                clip: Clip(
                    original: original,
                    name: file.name,
                    frames: frames,
                    width: (facts['width'] as num).toDouble(),
                    height: (facts['height'] as num).toDouble(),
                    seconds: seconds,
                    sound: facts['sound'] == true,
                    most: math.min(seconds, (mostSeconds ?? 600).toDouble()),
                    limit: (mostSeconds ?? 600).toDouble(),
                    render: render)),
          )));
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
