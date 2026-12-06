import 'package:flutter_test/flutter_test.dart';
import 'package:numis_lens/models/coin_metal.dart';
import 'package:numis_lens/services/identification_service.dart';

void main() {
  group('IdentificationService', () {
    final service = IdentificationService();

    test('exact Caesar metrics match the Caesar denarius first', () {
      final candidates = service.identify(
        weightG: 3.8,
        diameterMm: 18.0,
        metal: CoinMetal.silver,
        legend: 'caesar',
      );

      expect(candidates, isNotEmpty);
      expect(candidates.first.coin.id, 'caesar-denarius');
      expect(candidates.first.score, greaterThan(0.9));
      expect(candidates.first.reasons, isNotEmpty);
    });

    test('returns at most three candidates sorted by score', () {
      final candidates = service.identify(
        weightG: 17.2,
        diameterMm: 26.0,
        metal: CoinMetal.silver,
      );

      expect(candidates.length, lessThanOrEqualTo(3));
      expect(candidates.first.coin.id, 'alexander-tetradrachm');
      for (var i = 1; i < candidates.length; i++) {
        expect(
          candidates[i - 1].score,
          greaterThanOrEqualTo(candidates[i].score),
        );
      }
    });

    test('a modern 1 pound coin stays below the strong match threshold', () {
      // UK £1 (1984): 9.5 g, 22.5 mm, nickel-brass.
      final candidates = service.identify(
        weightG: 9.5,
        diameterMm: 22.5,
        metal: CoinMetal.bronze,
      );

      expect(candidates, isNotEmpty);
      expect(
        candidates.first.score,
        lessThan(IdentificationService.strongMatchThreshold),
      );
    });

    test('a well-measured catalog coin clears the strong match threshold', () {
      final candidates = service.identify(
        weightG: 3.8,
        diameterMm: 18.0,
        metal: CoinMetal.silver,
        legend: 'caesar',
      );

      expect(
        candidates.first.score,
        greaterThan(IdentificationService.strongMatchThreshold),
      );
    });

    test('metal mismatch lowers the score', () {
      final matching = service.identify(
        weightG: 3.8,
        diameterMm: 18.0,
        metal: CoinMetal.silver,
      );
      final mismatching = service.identify(
        weightG: 3.8,
        diameterMm: 18.0,
        metal: CoinMetal.gold,
      );

      expect(
        mismatching.first.score,
        lessThan(matching.first.score),
      );
    });
  });
}
