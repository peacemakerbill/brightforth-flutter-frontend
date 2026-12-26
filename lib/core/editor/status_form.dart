import 'package:dio/dio.dart';
import 'photo_editor.dart';

/// Whether the editor can open this file. A GIF is left alone so that it keeps moving.
bool isEditablePicture(String name) {
  final n = name.toLowerCase();
  return ['.jpg', '.jpeg', '.png', '.webp', '.bmp'].any(n.endsWith);
}

/// An edited picture, ready to post as a story.
FormData pictureStatus(Edited made) => FormData.fromMap({
      'file': MultipartFile.fromBytes(made.bytes, filename: made.name),
      if (made.caption.isNotEmpty) 'caption': made.caption,
    });
