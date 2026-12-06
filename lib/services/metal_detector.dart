import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../models/coin_metal.dart';

class MetalDetection {
  const MetalDetection({
    required this.metal,
    required this.confidence,
    required this.note,
  });

  final CoinMetal metal;
  final double confidence;
  final String note;
}

class MetalDetector {
  Future<MetalDetection?> detectFromFile(String path) async {
    try {
      final file = File(path);
      if (!file.existsSync()) return null;
      final bytes = await file.readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes, targetWidth: 96);
      final frame = await codec.getNextFrame();
      final image = frame.image;
      final data = await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );
      if (data == null) {
        image.dispose();
        return null;
      }

      final width = image.width;
      final height = image.height;
      final startX = (width * 0.25).round();
      final endX = (width * 0.75).round();
      final startY = (height * 0.25).round();
      final endY = (height * 0.75).round();

      var red = 0;
      var green = 0;
      var blue = 0;
      var count = 0;

      for (var y = startY; y < endY; y += 2) {
        for (var x = startX; x < endX; x += 2) {
          final offset = (y * width + x) * 4;
          final alpha = data.getUint8(offset + 3);
          if (alpha < 128) continue;
          red += data.getUint8(offset);
          green += data.getUint8(offset + 1);
          blue += data.getUint8(offset + 2);
          count++;
        }
      }
      image.dispose();

      if (count == 0) return null;
      return classifyAverage(
        (red / count).round(),
        (green / count).round(),
        (blue / count).round(),
      );
    } catch (_) {
      return null;
    }
  }

  static MetalDetection classifyAverage(int red, int green, int blue) {
    final hsv = HSVColor.fromColor(Color.fromARGB(255, red, green, blue));
    final hue = hsv.hue;
    final saturation = hsv.saturation;
    final value = hsv.value;

    if (value < 0.18) {
      return const MetalDetection(
        metal: CoinMetal.bronze,
        confidence: 0.45,
        note: 'Дуже темний тон — можлива окиснена бронза або мідь.',
      );
    }

    final warmHue = hue < 35 || hue > 330;
    final goldHue = hue >= 30 && hue <= 65;

    if (goldHue && saturation >= 0.28 && value >= 0.3) {
      return MetalDetection(
        metal: CoinMetal.gold,
        confidence: (0.55 + (saturation - 0.28)).clamp(0.55, 0.88),
        note: 'Теплий жовтий відтінок — схоже на золото.',
      );
    }

    if (warmHue && saturation >= 0.22) {
      return MetalDetection(
        metal: CoinMetal.bronze,
        confidence: (0.55 + (saturation - 0.22)).clamp(0.55, 0.88),
        note: 'Коричнево-мідний відтінок — схоже на бронзу або мідь.',
      );
    }

    if (saturation >= 0.14 && saturation <= 0.36 &&
        value >= 0.22 && value <= 0.62) {
      return const MetalDetection(
        metal: CoinMetal.billon,
        confidence: 0.5,
        note: 'Приглушений сірувато-коричневий тон — можливий білон.',
      );
    }

    if (saturation < 0.28 && value >= 0.3) {
      return MetalDetection(
        metal: CoinMetal.silver,
        confidence: (0.6 + (0.22 - saturation)).clamp(0.6, 0.86),
        note: 'Низька насиченість і світлий тон — схоже на срібло.',
      );
    }

    return MetalDetection(
      metal: value > 0.45 ? CoinMetal.silver : CoinMetal.bronze,
      confidence: 0.4,
      note: 'Колір неоднозначний — перевірте метал вручну.',
    );
  }
}
