import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:numis_lens/services/photo_processor.dart';

img.Image _noise({int width = 400, int height = 300, int seed = 7}) {
  final random = Random(seed);
  final image = img.Image(width: width, height: height);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final value = 80 + random.nextInt(120);
      image.setPixelRgb(x, y, value, value, value);
    }
  }
  return image;
}

void main() {
  test('cropToCoinFrame returns a centered square of 88% of the short side', () {
    final cropped = cropToCoinFrame(_noise(width: 400, height: 300));

    final expectedSide = (300 * 0.88).round();
    expect(cropped.width, expectedSide);
    expect(cropped.height, expectedSide);
  });

  test('sharpness score drops after gaussian blur', () {
    final sharp = sharpnessScore(_noise());
    final blurred = sharpnessScore(
      img.gaussianBlur(_noise(), radius: 6),
    );

    expect(sharp, greaterThan(blurred));
  });

  test('sharpness level is lower for a blurred frame', () {
    final blurred = sharpnessScore(
      img.gaussianBlur(_noise(), radius: 6),
    );
    final sharp = sharpnessScore(_noise());

    expect(
      PhotoSharpness.fromScore(blurred).index,
      lessThan(PhotoSharpness.fromScore(sharp).index),
    );
  });
}
