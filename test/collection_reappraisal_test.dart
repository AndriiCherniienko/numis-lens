import 'package:flutter_test/flutter_test.dart';
import 'package:numis_lens/models/collection_item.dart';
import 'package:numis_lens/models/coin_metal.dart';
import 'package:numis_lens/models/coin_type.dart';
import 'package:numis_lens/services/collection_reappraisal.dart';

void main() {
  test('reappraisal uses the saved name and drops empty placeholders', () {
    final item = CollectionItem(
      id: 'c1',
      coinTypeId: 'ai-1',
      weightG: 3.4,
      diameterMm: 19,
      addedAt: DateTime.utc(2026, 3, 1),
      legend: 'IMP TRAIANO',
      note: 'дірка',
      customName: '  Денарій  ',
      customCountry: 'Рим',
      customYear: '103',
    );
    final coin = CoinType(
      id: 'ai-1',
      name: 'Денарій',
      ruler: '—',
      denomination: '—',
      mint: 'Рим',
      dateLabel: '—',
      metal: CoinMetal.silver,
      weightG: 3.4,
      diameterMm: 19,
      reference: 'RIC 123',
      obverse: 'голова',
      reverse: '—',
      estimateLow: 0,
      estimateHigh: 0,
      comps: const [],
    );

    final guess = collectionAppraisalGuess(item, coin);

    expect(collectionItemCanReappraise(item), isTrue);
    expect(guess.name, 'Денарій');
    expect(guess.country, 'Рим');
    expect(guess.year, '103');
    expect(guess.denomination, isEmpty);
    expect(guess.mint, 'Рим');
    expect(guess.metal, 'Срібло');
    expect(guess.catalogRef, 'RIC 123');
    expect(guess.obverse, 'голова');
    expect(guess.reverse, isEmpty);
    expect(guess.notes, 'IMP TRAIANO\nдірка');
  });

  test('a coin without a name cannot be reappraised', () {
    final item = CollectionItem(
      id: 'c2',
      coinTypeId: 'catalog-1',
      weightG: 1,
      diameterMm: 10,
      addedAt: DateTime.utc(2026, 3, 1),
      customName: '   ',
    );

    expect(collectionItemCanReappraise(item), isFalse);
    expect(collectionItemAppraisalName(item), isEmpty);
  });
}
