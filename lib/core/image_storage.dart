import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'backend.dart';

abstract final class ImageStorage {
  static const bucket = 'wafflecim-images';
  static const maxBytes = 5 * 1024 * 1024;

  static Future<String> upload({
    required XFile file,
    required String path,
  }) async {
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty || bytes.length > maxBytes) {
      throw const FormatException('Görsel boş veya 5 MB sınırını aşıyor.');
    }

    final mimeType = file.mimeType ?? _mimeType(file.name);
    if (!const {'image/jpeg', 'image/png', 'image/webp'}.contains(mimeType)) {
      throw const FormatException('Yalnızca JPG, PNG veya WEBP görseller yüklenebilir.');
    }

    await Backend.client.storage.from(bucket).uploadBinary(
      path,
      bytes,
      fileOptions: FileOptions(contentType: mimeType, upsert: true),
    );
    return Backend.client.storage.from(bucket).getPublicUrl(path);
  }

  static String _mimeType(String name) {
    final extension = name.split('.').last.toLowerCase();
    return switch (extension) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      _ => 'image/jpeg',
    };
  }
}
