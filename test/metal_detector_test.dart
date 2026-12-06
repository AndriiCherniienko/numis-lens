import 'package:flutter_test/flutter_test.dart';
import 'package:numis_lens/models/coin_metal.dart';
import 'package:numis_lens/services/metal_detector.dart';

void main() {
  group('MetalDetector.classifyAverage', () {
    test('classifies neutral light tone as silver', () {
      final result = MetalDetector.classifyAverage(190, 190, 195);
      expect(result.metal, CoinMetal.silver);
      expect(result.confidence, inInclusiveRange(0.0, 1.0));
    });

    test('classifies warm yellow tone as gold', () {
      final result = MetalDetector.classifyAverage(210, 170, 70);
      expect(result.metal, CoinMetal.gold);
    });

    test('classifies brown tone as bronze', () {
      final result = MetalDetector.classifyAverage(120, 75, 40);
      expect(result.metal, CoinMetal.bronze);
    });

    test('classifies muted grey-brown tone as billon', () {
      final result = MetalDetector.classifyAverage(110, 100, 90);
      expect(result.metal, CoinMetal.billon);
    });

    test('classifies very dark tone as oxidised bronze', () {
      final result = MetalDetector.classifyAverage(20, 18, 15);
      expect(result.metal, CoinMetal.bronze);
      expect(result.note, contains('темний'));
    });
  });
}
