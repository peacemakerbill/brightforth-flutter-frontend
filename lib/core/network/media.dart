import 'package:dio/dio.dart';
import 'package:file_selector/file_selector.dart';
import 'api.dart';

class _Refused implements Exception {
  const _Refused(this.text);
  final String text;
  @override
  String toString() => text;
}

/// Pictures for posts and campaigns. They are stored by the social service and shown by their address.
class Media {
  static const mostBytes = 5 * 1024 * 1024;

  /// The address of a picture, from the id the upload gave back.
  static String url(Object? id) => '$social/media/$id';

  /// The address of a profile picture, from what a profile stores: a path on the social service, or a full link.
  static String? avatar(Object? stored) {
    final s = stored?.toString().trim() ?? '';
    if (s.isEmpty) return null;
    if (s.startsWith('/')) return '$socialUrl$s';
    return s.startsWith('https://') || s.startsWith('http://') ? s : null;
  }

  /// Lets the person choose a picture and uploads it. Returns its id, or null when nothing was chosen.
  static Future<String?> pickAndUpload() async {
    final file = await openFile(acceptedTypeGroups: const [
      XTypeGroup(
          label: 'Pictures', extensions: ['jpg', 'jpeg', 'png', 'gif', 'webp'])
    ]);
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    if (bytes.length > mostBytes) {
      throw const _Refused('That picture is bigger than 5 MB');
    }
    final res = await Api.post(
        '$social/media',
        FormData.fromMap({
          'file': MultipartFile.fromBytes(bytes, filename: file.name),
        }));
    return res['id'] as String;
  }
}
