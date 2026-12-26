import 'package:dio/dio.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import '../editor/video_controls.dart' show serverMessage;
import '../network/api.dart';

const _fallbackLimit = 60 * 1024 * 1024;
int? _limit;
DateTime _asked = DateTime(2000);

/// The largest file people can post or send, as set on the admin dashboard.
Future<int> uploadLimit() async {
  if (_limit != null &&
      DateTime.now().difference(_asked) < const Duration(seconds: 30)) {
    return _limit!;
  }
  try {
    final said = await Api.get('$auth/auth/upload-limit') as Map;
    _limit = (said['maxMb'] as num).toInt() * 1024 * 1024;
    _asked = DateTime.now();
  } catch (_) {
    // The services check the limit again, so the usual one will do here.
  }
  return _limit ?? _fallbackLimit;
}

String sizeText(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).round()} KB';
  final mb = bytes / (1024 * 1024);
  return '${mb.toStringAsFixed(mb >= 100 || mb == mb.roundToDouble() ? 0 : 1)} MB';
}

/// A file ready to send: its bytes and the name to give it.
class Packed {
  const Packed(this.bytes, this.name);
  final Uint8List bytes;
  final String name;
}

String _nameFor(String name, Uint8List out) {
  final dot = name.lastIndexOf('.');
  final base = dot > 0 ? name.substring(0, dot) : name;
  final was = dot > 0 ? name.substring(dot + 1).toLowerCase() : '';
  bool starts(List<int> m, [int at = 0]) =>
      out.length >= at + m.length &&
      listEquals(out.sublist(at, at + m.length), m);
  if (starts([0x50, 0x4b])) return '$name.zip';
  if (starts([0xff, 0xd8])) return '$base.jpg';
  if (starts([0x89, 0x50, 0x4e, 0x47])) return '$base.png';
  if (starts('GIF8'.codeUnits)) return '$base.gif';
  if (starts('RIFF'.codeUnits)) return '$base.webp';
  if (starts('%PDF'.codeUnits)) return '$base.pdf';
  if (starts('ftyp'.codeUnits, 4)) {
    const audio = ['mp3', 'wav', 'ogg', 'm4a', 'aac', 'flac'];
    return '$base.${audio.contains(was) ? 'm4a' : 'mp4'}';
  }
  return name;
}

/// Saves a file where the person chooses. Returns false when they cancelled.
Future<bool> saveCopy(Packed file) async {
  final data = XFile.fromData(file.bytes, name: file.name);
  if (kIsWeb) {
    await data.saveTo(file.name);
  } else if (defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS) {
    final folder = await getApplicationDocumentsDirectory();
    await data.saveTo('${folder.path}/${file.name}');
  } else {
    final place = await getSaveLocation(suggestedName: file.name);
    if (place == null) return false;
    await data.saveTo(place.path);
  }
  return true;
}

/// The compress dialog. With a [limit] it returns the smaller file to send; without one it offers to save it.
Future<Packed?> showCompressor(BuildContext context, Packed file,
        {int? limit}) =>
    showDialog<Packed>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _Compressor(file: file, limit: limit));

/// Returns the file when it is small enough to send, and otherwise offers to compress it.
Future<Packed?> fitForSending(
    BuildContext context, Uint8List bytes, String name) async {
  final limit = await uploadLimit();
  if (bytes.length <= limit) return Packed(bytes, name);
  if (!context.mounted) return null;
  return showCompressor(context, Packed(bytes, name), limit: limit);
}

/// Lets the person choose any file, make it smaller and save it.
Future<void> pickAndCompress(BuildContext context) async {
  final file = await openFile();
  if (file == null || !context.mounted) return;
  if (await file.length() > 500 * 1024 * 1024) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Choose a file of up to 500 MB')));
    }
    return;
  }
  final bytes = await file.readAsBytes();
  if (!context.mounted) return;
  await showCompressor(context, Packed(bytes, file.name));
}

class _Compressor extends StatefulWidget {
  const _Compressor({required this.file, required this.limit});
  final Packed file;
  final int? limit;

  @override
  State<_Compressor> createState() => _CompressorState();
}

class _CompressorState extends State<_Compressor> {
  Packed? made;
  String? problem;
  bool busy = false;
  bool saved = false;

  Future<void> compress() async {
    setState(() {
      busy = true;
      problem = null;
    });
    try {
      final from = made ?? widget.file;
      final limit = widget.limit;
      final out = Uint8List.fromList(await Api.postBytes(
          '$social/media/compress',
          FormData.fromMap({
            'file': MultipartFile.fromBytes(from.bytes, filename: from.name),
            if (limit != null) 'target': (limit * 0.95).round(),
          })));
      if (!mounted) return;
      if (out.length >= from.bytes.length * 0.98) {
        problem = 'This file is already as small as it can be without losing quality.';
      } else {
        made = Packed(out, _nameFor(from.name, out));
        saved = false;
      }
    } catch (e) {
      if (!mounted) return;
      problem = serverMessage(e);
    }
    setState(() => busy = false);
  }

  Future<void> save() async {
    try {
      final done = await saveCopy(made!);
      if (mounted && done) setState(() => saved = true);
    } catch (e) {
      if (mounted) setState(() => problem = Api.message(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final result = made;
    final limit = widget.limit;
    final before = widget.file.bytes.length;
    final fits =
        limit == null || (result?.bytes.length ?? before) <= limit;
    return AlertDialog(
      title: Text('Compress'),
      content: SizedBox(
        width: 380,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            Icon(Icons.insert_drive_file_outlined, color: colors.primary),
            SizedBox(width: 10),
            Expanded(
                child: Text(result?.name ?? widget.file.name,
                    maxLines: 1, overflow: TextOverflow.ellipsis)),
          ]),
          SizedBox(height: 16),
          if (result == null)
            Text(
                limit == null
                    ? '${sizeText(before)}. It will be made about half the size or smaller, keeping its quality.'
                    : '${sizeText(before)}, and the limit is ${sizeText(limit)}. Compress it to send it.',
                textAlign: TextAlign.center)
          else ...[
            Text('${sizeText(before)}  to  ${sizeText(result.bytes.length)}',
                style: Theme.of(context).textTheme.titleLarge),
            SizedBox(height: 4),
            Text('${(100 - result.bytes.length * 100 / before).round()}% smaller',
                style: TextStyle(
                    color: colors.primary, fontWeight: FontWeight.w600)),
            if (!fits)
              Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text('Still over the limit of ${sizeText(limit)}.',
                    style: TextStyle(color: colors.error)),
              ),
          ],
          if (problem != null)
            Padding(
              padding: EdgeInsets.only(top: 12),
              child: Text(problem!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: colors.error)),
            ),
          SizedBox(height: 18),
          if (busy) ...[
            LinearProgressIndicator(),
            SizedBox(height: 8),
            Text('Compressing'),
          ] else if (result == null || !fits)
            DecoratedBox(
              decoration: const ShapeDecoration(
                  shape: StadiumBorder(),
                  gradient: LinearGradient(
                      colors: [Color(0xFF6D4AFF), Color(0xFFE0488B)])),
              child: TextButton.icon(
                  style: TextButton.styleFrom(
                      foregroundColor: Colors.white,
                      shape: const StadiumBorder(),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 34, vertical: 16)),
                  onPressed: compress,
                  icon: Icon(Icons.compress),
                  label: Text('Compress')),
            ),
        ]),
      ),
      actions: [
        TextButton(
            onPressed: busy ? null : () => Navigator.pop(context),
            child: Text(saved ? 'Done' : 'Cancel')),
        if (result != null && !busy)
          OutlinedButton(
              onPressed: save, child: Text(saved ? 'Saved' : 'Save a copy')),
        if (result != null && limit != null && fits && !busy)
          FilledButton(
              onPressed: () => Navigator.pop(context, result),
              child: Text('Send it')),
      ],
    );
  }
}
