import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;

import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

enum PhotoSharpness {
  low('Низька різкість'),
  medium('Середня різкість'),
  high('Висока різкість');

  const PhotoSharpness(this.label);

  final String label;

  static PhotoSharpness fromScore(double score) {
    if (score < 110) return PhotoSharpness.low;
    if (score < 380) return PhotoSharpness.medium;
    return PhotoSharpness.high;
  }
}

class CoinPhotoResult {
  const CoinPhotoResult({
    required this.path,
    required this.width,
    required this.height,
    required this.sharpnessScore,
    this.processed = true,
  });

  final String path;
  final int width;
  final int height;
  final double sharpnessScore;

  /// False when the crop failed or timed out and the untouched capture is used.
  final bool processed;

  PhotoSharpness get sharpness => PhotoSharpness.fromScore(sharpnessScore);
}

/// Crops the central square that matches the on-screen coin guide and
/// measures sharpness. Runs off the UI isolate.
///
/// Processing huge camera files with the pure-Dart codec is slow on phones, so
/// work is bounded by [_maxSide], the decode runs in a background isolate and
/// every step has a deadline; on failure the original capture is kept.
class CoinPhotoProcessor {
  static const _maxSide = 1600;
  static const _processTimeout = Duration(seconds: 25);

  Future<CoinPhotoResult> process(
    String sourcePath, {
    required String side,
    bool cropCoin = true,
  }) async {
    final docs = await getApplicationDocumentsDirectory();
    final folder = Directory(p.join(docs.path, 'coin_images'));
    if (!await folder.exists()) {
      await folder.create(recursive: true);
    }
    final destination = p.join(
      folder.path,
      '${DateTime.now().microsecondsSinceEpoch}_$side.jpg',
    );

    try {
      final result = await Isolate.run(
        () => _processInIsolate(sourcePath, destination, cropCoin),
      ).timeout(_processTimeout);

      await _deleteQuietly(sourcePath);
      return CoinPhotoResult(
        path: result.$1,
        width: result.$2,
        height: result.$3,
        sharpnessScore: result.$4,
      );
    } catch (_) {
      // Never block the flow: keep the untouched capture instead.
      await File(sourcePath).copy(destination);
      await _deleteQuietly(sourcePath);
      return CoinPhotoResult(
        path: destination,
        width: 0,
        height: 0,
        sharpnessScore: 0,
        processed: false,
      );
    }
  }
}

Future<void> _deleteQuietly(String path) async {
  try {
    await File(path).delete();
  } catch (_) {
    // Temporary camera file is cleaned up by the OS if this fails.
  }
}

(String, int, int, double) _processInIsolate(
  String sourcePath,
  String destination,
  bool cropCoin,
) {
  final bytes = File(sourcePath).readAsBytesSync();
  final decoded = img.decodeImage(bytes);
  if (decoded == null) {
    throw const FormatException('Не вдалося прочитати знімок');
  }

  var image = img.bakeOrientation(decoded);
  if (cropCoin) image = cropToCoinFrame(image);
  if (image.width > CoinPhotoProcessor._maxSide ||
      image.height > CoinPhotoProcessor._maxSide) {
    image = image.width >= image.height
        ? img.copyResize(
            image,
            width: CoinPhotoProcessor._maxSide,
            interpolation: img.Interpolation.cubic,
          )
        : img.copyResize(
            image,
            height: CoinPhotoProcessor._maxSide,
            interpolation: img.Interpolation.cubic,
          );
  }

  final sharpness = sharpnessScore(image);
  File(destination).writeAsBytesSync(
    img.encodeJpg(image, quality: 88),
    flush: true,
  );
  return (destination, image.width, image.height, sharpness);
}

/// Square crop centred on the frame, matching the oval guide in the camera.
img.Image cropToCoinFrame(img.Image image, {double ratio = 0.88}) {
  final side = (math.min(image.width, image.height) * ratio).round();
  final x = ((image.width - side) / 2).round();
  final y = ((image.height - side) / 2).round();
  return img.copyCrop(image, x: x, y: y, width: side, height: side);
}

/// Variance of the Laplacian on a downscaled grayscale image.
/// Higher values mean crisper edges; it is a heuristic, not a guarantee.
double sharpnessScore(img.Image image) {
  var small = image;
  if (small.width > 480) {
    small = img.copyResize(
      small,
      width: 480,
      interpolation: img.Interpolation.average,
    );
  }
  final w = small.width;
  final h = small.height;
  if (w < 3 || h < 3) return 0;

  // One packed RGB copy is far faster than per-pixel channel getters.
  final rgb = small.getBytes(order: img.ChannelOrder.rgb);
  if (rgb.length < w * h * 3) return 0;

  final luminance = List<double>.filled(w * h, 0);
  for (var i = 0; i < luminance.length; i++) {
    final offset = i * 3;
    luminance[i] = (rgb[offset] + rgb[offset + 1] + rgb[offset + 2]) / 3;
  }

  var sum = 0.0;
  var sumSquares = 0.0;
  var count = 0;
  for (var y = 1; y < h - 1; y++) {
    final row = y * w;
    for (var x = 1; x < w - 1; x++) {
      final index = row + x;
      final laplacian = luminance[index - w] +
          luminance[index + w] +
          luminance[index - 1] +
          luminance[index + 1] -
          4 * luminance[index];
      sum += laplacian;
      sumSquares += laplacian * laplacian;
      count++;
    }
  }
  if (count == 0) return 0;
  final mean = sum / count;
  return sumSquares / count - mean * mean;
}
