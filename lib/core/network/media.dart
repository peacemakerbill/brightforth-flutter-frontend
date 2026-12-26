import 'package:dio/dio.dart';
import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import '../compress/compressor.dart';
import '../editor/photo_editor.dart';
import '../editor/video_edit.dart';
import 'api.dart';

class _Refused implements Exception {
  const _Refused(this.text);
  final String text;
  @override
  String toString() => text;
}

/// A file that was uploaded: its id and what kind of file it is (image, gif or video).
class Uploaded {
  const Uploaded(this.id, this.kind);
  final String id, kind;
}

/// Pictures, GIFs and videos for posts and campaigns. They are stored by the social service and shown by their address.
class Media {
  static const mostBytes = 5 * 1024 * 1024;

  /// The address of a picture or video, from the id the upload gave back.
  static String url(Object? id) => '$social/media/$id';

  /// The address of a profile picture, from what a profile stores: a path on the social service, or a full link.
  static String? avatar(Object? stored) {
    final s = stored?.toString().trim() ?? '';
    if (s.isEmpty) return null;
    if (s.startsWith('/')) return '$socialUrl$s';
    return s.startsWith('https://') || s.startsWith('http://') ? s : null;
  }

  static Future<Map<String, dynamic>> _send(XFile file, List<int> bytes,
      [String? name]) async {
    final res = await Api.post(
        '$social/media',
        FormData.fromMap({
          'file': MultipartFile.fromBytes(bytes, filename: name ?? file.name),
        }));
    return Map<String, dynamic>.from(res as Map);
  }

  /// The largest photo that may be opened. The editor saves it small enough to upload.
  static const mostSourceBytes = 30 * 1024 * 1024;

  /// Lets the person choose a picture, edit it and upload it. Returns its id, or null when nothing was chosen.
  /// [shape] holds the crop to one width to height ratio.
  static Future<String?> pickAndUpload(
      {BuildContext? context, double? shape}) async {
    final got = await pickPicture(context: context, shape: shape);
    return got?.id;
  }

  /// A picture made from nothing in the editor: colours, words, drawing and stickers.
  static Future<Uploaded?> design(BuildContext context) async {
    final made = await openPhotoEditor(context, done: 'Add');
    if (made == null) return null;
    final res = await _send(XFile(made.name), made.bytes, made.name);
    return Uploaded(res['id'] as String, 'image');
  }

  /// Lets the person choose a picture or a GIF and uploads it. With a [context] the picture opens in the editor
  /// first. A GIF goes as it is, so that it keeps moving.
  static Future<Uploaded?> pickPicture(
      {BuildContext? context, double? shape}) async {
    final file = await openFile(acceptedTypeGroups: const [
      XTypeGroup(
          label: 'Pictures', extensions: ['jpg', 'jpeg', 'png', 'gif', 'webp'])
    ]);
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    final isGif = file.name.toLowerCase().endsWith('.gif');
    if (context != null && isGif) {
      if (!context.mounted) return null;
      final made = await openVideoEditor(context, file, done: 'Add');
      if (made == null) return null;
      final res = await _send(XFile(made.name), made.bytes, made.name);
      return Uploaded(res['id'] as String, 'gif');
    }
    if (context != null && !isGif) {
      if (bytes.length > mostSourceBytes) {
        throw const _Refused('That picture is bigger than 30 MB');
      }
      if (!context.mounted) return null;
      final most = await uploadLimit();
      if (!context.mounted) return null;
      final made = await openPhotoEditor(context,
          source: bytes,
          name: file.name,
          shape: shape,
          done: 'Add',
          mostBytes: most < mostBytes ? most : mostBytes);
      if (made == null) return null;
      final res =
          await _send(XFile(made.name), made.bytes, made.name);
      return Uploaded(res['id'] as String, 'image');
    }
    var out = Packed(bytes, file.name);
    final limit = await uploadLimit();
    final most = limit < mostBytes ? limit : mostBytes;
    if (bytes.length > most) {
      if (context == null || !context.mounted) {
        throw _Refused('That picture is bigger than ${sizeText(most)}');
      }
      final made = await showCompressor(context, out, limit: most);
      if (made == null) return null;
      out = made;
    }
    final res = await _send(XFile(out.name), out.bytes, out.name);
    return Uploaded(res['id'] as String, isGif ? 'gif' : 'image');
  }

  /// Lets the person choose a video (MP4, MOV or WebM, up to 60 MB) and uploads it. With a [context] it opens
  /// in the editor first.
  static Future<Uploaded?> pickVideo({BuildContext? context}) async {
    final file = await openFile(acceptedTypeGroups: const [
      XTypeGroup(label: 'Videos', extensions: ['mp4', 'mov', 'webm'])
    ]);
    if (file == null) return null;
    final limit = await uploadLimit();
    if (context == null && await file.length() > limit) {
      throw _Refused('That video is bigger than ${sizeText(limit)}');
    }
    if (context != null) {
      if (!context.mounted) return null;
      final made = await openVideoEditor(context, file, done: 'Add');
      if (made == null || !context.mounted) return null;
      final out = await fitForSending(context, made.bytes, made.name);
      if (out == null) return null;
      final res = await _send(XFile(out.name), out.bytes, out.name);
      return Uploaded(res['id'] as String, 'video');
    }
    final res = await _send(file, await file.readAsBytes());
    return Uploaded(res['id'] as String, 'video');
  }
}
