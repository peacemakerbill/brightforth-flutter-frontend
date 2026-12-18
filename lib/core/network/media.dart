import 'package:dio/dio.dart';
import 'package:file_selector/file_selector.dart';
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
  static const mostVideoBytes = 60 * 1024 * 1024;

  /// The address of a picture or video, from the id the upload gave back.
  static String url(Object? id) => '$social/media/$id';

  /// The address of a profile picture, from what a profile stores: a path on the social service, or a full link.
  static String? avatar(Object? stored) {
    final s = stored?.toString().trim() ?? '';
    if (s.isEmpty) return null;
    if (s.startsWith('/')) return '$socialUrl$s';
    return s.startsWith('https://') || s.startsWith('http://') ? s : null;
  }

  static Future<Map<String, dynamic>> _send(XFile file, List<int> bytes) async {
    final res = await Api.post(
        '$social/media',
        FormData.fromMap({
          'file': MultipartFile.fromBytes(bytes, filename: file.name),
        }));
    return Map<String, dynamic>.from(res as Map);
  }

  /// Lets the person choose a picture and uploads it. Returns its id, or null when nothing was chosen.
  static Future<String?> pickAndUpload() async {
    final got = await pickPicture();
    return got?.id;
  }

  /// Lets the person choose a picture or a GIF and uploads it.
  static Future<Uploaded?> pickPicture() async {
    final file = await openFile(acceptedTypeGroups: const [
      XTypeGroup(
          label: 'Pictures', extensions: ['jpg', 'jpeg', 'png', 'gif', 'webp'])
    ]);
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    if (bytes.length > mostBytes) {
      throw const _Refused('That picture is bigger than 5 MB');
    }
    final res = await _send(file, bytes);
    final isGif = file.name.toLowerCase().endsWith('.gif');
    return Uploaded(res['id'] as String, isGif ? 'gif' : 'image');
  }

  /// Lets the person choose a video (MP4, MOV or WebM, up to 60 MB) and uploads it.
  static Future<Uploaded?> pickVideo() async {
    final file = await openFile(acceptedTypeGroups: const [
      XTypeGroup(label: 'Videos', extensions: ['mp4', 'mov', 'webm'])
    ]);
    if (file == null) return null;
    if (await file.length() > mostVideoBytes) {
      throw const _Refused('That video is bigger than 60 MB');
    }
    final res = await _send(file, await file.readAsBytes());
    return Uploaded(res['id'] as String, 'video');
  }
}
