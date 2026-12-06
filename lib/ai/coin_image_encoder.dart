import 'dart:convert';
import 'dart:io';

import 'package:image/image.dart' as img;

import 'ai_provider_exception.dart';

/// Shrinks coin photos and returns data-URLs the vision endpoint can read.
List<String> encodeCoinImages(List<String> paths) {
  final urls = <String>[];
  for (final path in paths.take(2)) {
    try {
      final bytes = File(path).readAsBytesSync();
      var image = img.decodeImage(bytes);
      if (image == null) continue;
      image = img.bakeOrientation(image);
      if (image.width > 1280 || image.height > 1280) {
        image = image.width >= image.height
            ? img.copyResize(image, width: 1280)
            : img.copyResize(image, height: 1280);
      }
      final jpg = img.encodeJpg(image, quality: 85);
      urls.add('data:image/jpeg;base64,${base64Encode(jpg)}');
    } catch (_) {
      // Skip a broken side; the other photo can still be sent.
    }
  }
  if (urls.isEmpty) {
    throw const OnlineIdentificationException(
      'Не вдалося підготувати фото для надсилання',
    );
  }
  return urls;
}
