import 'dart:ui' as ui;
import 'package:dio/dio.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:gal/gal.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import '../network/api.dart';
import '../network/media.dart';
import '../ui/ui.dart';

/// One picture or video ready to be kept on the device.
class Keep {
  const Keep(this.name, this.type, this.bytes);
  final String name;
  final String type;
  final Uint8List bytes;
  bool get video => type.startsWith('video/');
}

const _endings = {
  'image/jpeg': 'jpg',
  'image/png': 'png',
  'image/gif': 'gif',
  'image/webp': 'webp',
  'video/mp4': 'mp4',
  'video/webm': 'webm',
  'video/quicktime': 'mov',
};

Future<Keep> _fetch(Map<String, dynamic> item) async {
  final r = await Dio().get<List<int>>(Media.url(item['id']),
      options: Options(responseType: ResponseType.bytes));
  final video = item['kind'] == 'video';
  final type = (r.headers.value('content-type') ?? '').split(';').first.trim();
  final ending = _endings[type] ??
      (video ? 'mp4' : (item['kind'] == 'gif' ? 'gif' : 'jpg'));
  return Keep('brightsist-${item['id']}.$ending',
      type.isEmpty ? (video ? 'video/mp4' : 'image/jpeg') : type,
      Uint8List.fromList(r.data ?? const []));
}

/// Saves the pictures or video of a post: into the gallery on a phone, as a download on the web,
/// and where the person chooses on a computer.
Future<void> saveMedia(
    BuildContext context, List<Map<String, dynamic>> items) async {
  try {
    toast(context, 'Downloading...');
    final files = [for (final item in items) await _fetch(item)];
    if (context.mounted) await _keep(context, files);
  } on GalException catch (e) {
    if (context.mounted) toast(context, e.type.message);
  } catch (e) {
    if (context.mounted) toast(context, Api.message(e));
  }
}

/// Saves a picture that the app drew itself.
Future<void> savePicture(BuildContext context, Uint8List png, Object? id) async {
  try {
    await _keep(context, [Keep('brightsist-$id.png', 'image/png', png)]);
  } on GalException catch (e) {
    if (context.mounted) toast(context, e.type.message);
  } catch (e) {
    if (context.mounted) toast(context, Api.message(e));
  }
}

Future<void> _keep(BuildContext context, List<Keep> files) async {
  final phone = !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);
  if (phone) {
    if (!await Gal.hasAccess() && !await Gal.requestAccess()) {
      if (context.mounted) {
        toast(context, 'Allow access to your photos to save this');
      }
      return;
    }
    for (final file in files) {
      if (file.video) {
        final path = '${(await getTemporaryDirectory()).path}/${file.name}';
        await _data(file).saveTo(path);
        await Gal.putVideo(path);
      } else {
        await Gal.putImageBytes(file.bytes);
      }
    }
    if (context.mounted) toast(context, 'Saved to your gallery');
    return;
  }
  if (kIsWeb) {
    for (final file in files) {
      await _data(file).saveTo(file.name);
    }
  } else if (files.length == 1) {
    final place = await getSaveLocation(suggestedName: files.first.name);
    if (place == null) return;
    await _data(files.first).saveTo(place.path);
  } else {
    final folder = await getDirectoryPath(confirmButtonText: 'Save here');
    if (folder == null) return;
    for (final file in files) {
      await _data(file).saveTo('$folder/${file.name}');
    }
  }
  if (context.mounted) toast(context, 'Saved');
}

XFile _data(Keep file) =>
    XFile.fromData(file.bytes, name: file.name, mimeType: file.type);

/// A post made of words alone, drawn as a picture with the writer's name under it.
Future<Uint8List> wordsAsPicture(String words, String writer) async {
  const width = 1080.0, edge = 72.0;
  TextPainter lay(String text, double size, Color color, FontWeight weight) =>
      TextPainter(
          text: TextSpan(
              text: text,
              style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: size,
                  height: 1.4,
                  color: color,
                  fontWeight: weight)),
          textDirection: TextDirection.ltr)
        ..layout(maxWidth: width - edge * 2);

  final body = lay(words, words.length > 3000 ? 26 : 38,
      const Color(0xFF101014), FontWeight.w400);
  final credit = lay('$writer  |  BrightSist', 28, const Color(0xFFFF5A36),
      FontWeight.w700);
  final height = body.height + credit.height + edge * 2 + 40;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(Rect.fromLTWH(0, 0, width, height),
      Paint()..color = const Color(0xFFFFFFFF));
  body.paint(canvas, const Offset(edge, edge));
  credit.paint(canvas, Offset(edge, edge + body.height + 40));
  return _png(await recorder.endRecording().toImage(
      width.toInt(), height.ceil()));
}

/// What is on screen inside [key], as a picture.
Future<Uint8List?> widgetAsPicture(GlobalKey key) async {
  final box = key.currentContext?.findRenderObject();
  if (box is! RenderRepaintBoundary) return null;
  return _png(await box.toImage(pixelRatio: 3));
}

Future<Uint8List> _png(ui.Image image) async {
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}
