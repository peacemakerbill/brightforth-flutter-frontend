import 'package:dio/dio.dart';
import '../../features/messenger/data/repositories/status_repository.dart';
import 'photo_editor.dart';

/// Whether the editor can open this file. A GIF is left alone so that it keeps moving.
bool isEditablePicture(String name) {
  final n = name.toLowerCase();
  return ['.jpg', '.jpeg', '.png', '.webp', '.bmp'].any(n.endsWith);
}

/// The longest video a story may be, or null when the server does not say.
Future<int?> storySeconds() async {
  try {
    final s = await StatusRepository.getStatusSettings();
    return s is Map ? (s['maxVideoSeconds'] as num?)?.toInt() : null;
  } catch (_) {
    return null;
  }
}

/// An edited picture or video, ready to post as a story.
FormData pictureStatus(Edited made) => FormData.fromMap({
      'file': MultipartFile.fromBytes(made.bytes, filename: made.name),
      if (made.caption.isNotEmpty) 'caption': made.caption,
    });
