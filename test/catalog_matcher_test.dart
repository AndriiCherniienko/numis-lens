import 'package:flutter_test/flutter_test.dart';
import 'package:numis_lens/services/catalog_matcher.dart';
import 'package:numis_lens/services/online_identification_service.dart';

OnlineCoinGuess _guess({
  required String name,
  String country = '',
  String denomination = '',
  String year = '',
}) {
  return OnlineCoinGuess(
    name: name,
    country: country,
    denomination: denomination,
    year: year,
    confidence: 0.9,
    notes: '',
  );
}

void main() {
  group('matchCatalogVariant', () {
    test('maps a matching AI name to the catalog coin', () {
      final variant = matchCatalogVariant(
        guess: _guess(
          name: 'Денарій Траяна',
          country: 'Римська імперія',
          denomination: 'денарій',
          year: '103–111',
        ),
        weightG: 3.4,
        diameterMm: 18.5,
      );
      expect(variant, isNotNull);
      expect(variant!.coin.id, 'trajan-denarius');
      expect(variant.reason, contains('збігаються'));
    });

    test('modern pound coin is not mapped to a Roman follis', () {
      final variant = matchCatalogVariant(
        guess: _guess(
          name: '1 фунт (шотландський будяк)',
          country: 'Велика Британія',
          denomination: '1 фунт',
          year: '1984',
        ),
        weightG: 9.5,
        diameterMm: 22.5,
      );
      expect(variant, isNull);
    });

    test('generic denomination alone needs matching measurements', () {
      final variant = matchCatalogVariant(
        guess: _guess(name: 'Денарій', denomination: 'денарій'),
        weightG: 9.5,
        diameterMm: 22.5,
      );
      expect(variant, isNull);
    });

    test('unknown modern coin produces a stable custom coin id', () {
      final first = _guess(
        name: '1 фунт (шотландський будяк)',
        denomination: '1 фунт',
        year: '1984',
      );
      final second = _guess(
        name: '1 фунт (шотландський будяк)',
        denomination: '1 фунт',
        year: '1984',
      );
      final other = _guess(
        name: '1 фунт (шотландський будяк)',
        denomination: '1 фунт',
        year: '1985',
      );
      expect(onlineCoinId(first), startsWith('ai-'));
      expect(onlineCoinId(first), onlineCoinId(second));
      expect(onlineCoinId(first), isNot(onlineCoinId(other)));
    });
  });
}
