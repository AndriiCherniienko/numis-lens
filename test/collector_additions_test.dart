import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:numis_lens/models/collection_item.dart';
import 'package:numis_lens/models/coin_grade.dart';
import 'package:numis_lens/models/wanted_coin.dart';
import 'package:numis_lens/services/coin_dossier_service.dart';
import 'package:numis_lens/services/collection_backup.dart';
import 'package:numis_lens/services/collection_duplicates.dart';
import 'package:numis_lens/services/collection_summary.dart';
import 'package:numis_lens/services/want_price.dart';
import 'package:numis_lens/utils/formatters.dart';

void main() {
  test('dossier keeps mintage and a band for each wear grade', () {
    final dossier = parseCoinDossier('''
{
  "summary": "Денарій Траяна",
  "mintage": 25000000,
  "mintageNote": "RIC, орієнтовно для типу",
  "gradeBands": [
    {"grade": "UNC", "lowUsd": 180, "highUsd": 260},
    {"grade": "G", "lowUsd": 20, "highUsd": 35},
    {"grade": "VF", "lowUsd": 0, "highUsd": 0},
    {"grade": "F", "lowUsd": 40, "highUsd": 70}
  ]
}
''');

    expect(dossier.mintage, 25000000);
    expect(dossier.mintageNote, 'RIC, орієнтовно для типу');
    expect(
      dossier.gradeBands.map((band) => band.grade),
      [CoinGrade.good, CoinGrade.fine, CoinGrade.uncirculated],
    );
    expect(dossier.gradeBandFor(CoinGrade.fine)?.midUsd, 55);
    expect(dossier.gradeBandFor(CoinGrade.veryFine), isNull);

    final restored = dossier.encode();
    expect(restored.contains('"mintage":25000000'), isTrue);
  });

  test('an unknown mintage stays empty', () {
    final dossier = parseCoinDossier('{"summary":"Монета","mintage":null}');

    expect(dossier.mintage, isNull);
    expect(dossier.mintageNote, isEmpty);
    expect(dossier.gradeBands, isEmpty);
  });

  test('a wanted coin uses the band of the grade being sought', () {
    final dossier = parseCoinDossier('''
{
  "summary": "Денарій",
  "valueLowUsd": 10,
  "valueHighUsd": 20,
  "gradeBands": [
    {"grade": "F", "lowUsd": 40, "highUsd": 70},
    {"grade": "VF", "lowUsd": 80, "highUsd": 120}
  ]
}
''');
    final want = WantedCoin(
      id: 'w1',
      name: 'Денарій',
      addedAt: DateTime.utc(2026, 4, 1),
      grade: CoinGrade.fine,
      maxPriceUsd: 30,
    );

    final band = wantedPriceBand(want, dossier);

    expect(band?.low, 40);
    expect(band?.high, 70);
  });

  test('collection summary groups countries and metals by estimate', () {
    final summary = summarizeCollection(const [
      CollectionSummaryRow(country: 'Рим', metal: 'Срібло', estimateUsd: 80),
      CollectionSummaryRow(country: 'Рим', metal: 'Бронза', estimateUsd: 20),
      CollectionSummaryRow(country: '', metal: 'Срібло', estimateUsd: 10),
    ]);

    expect(summary.countries.first.label, 'Рим');
    expect(summary.countries.first.count, 2);
    expect(summary.countries.first.estimateUsd, 100);
    expect(summary.countries.last.label, 'Без країни');
    expect(summary.metals.first.label, 'Срібло');
    expect(summary.metals.first.count, 2);
    expect(uahFor(10, null), isNull);
    expect(uahFor(10, 40)?.replaceAll('\u00a0', ' '), '400 грн');
  });

  test('duplicate warning needs both the same name and year', () {
    final owned = CollectionItem(
      id: 'c1',
      coinTypeId: 'ai-1',
      weightG: 3,
      diameterMm: 18,
      addedAt: DateTime.utc(2026, 1, 1),
      customName: 'Денарій Траяна',
      customYear: '103',
    );

    expect(
      matchingSpecimens(items: [owned], name: '  денарій   траяна ', year: '103'),
      hasLength(1),
    );
    expect(
      matchingSpecimens(items: [owned], name: 'Денарій Траяна', year: '104'),
      isEmpty,
    );
    expect(
      matchingSpecimens(items: [owned], name: 'Денарій Траяна', year: ''),
      isEmpty,
    );
  });

  test('backup keeps the want list and old copies leave it untouched', () {
    final want = WantedCoin(
      id: 'w1',
      name: 'Ауреус',
      addedAt: DateTime.utc(2026, 4, 1),
      year: '114',
      grade: CoinGrade.veryFine,
      maxPriceUsd: 900,
    );
    final decoded = decodeCollectionBackup(
      encodeCollectionBackup(
        items: const [],
        userComps: const {},
        wants: [want],
      ),
    );

    expect(decoded.wants?.single.name, 'Ауреус');
    expect(decoded.wants?.single.grade, CoinGrade.veryFine);
    expect(decoded.wants?.single.maxPriceUsd, 900);

    final archive = Archive()
      ..addFile(
        ArchiveFile(
          'collection.json',
          utf8.encode('{"version":1,"items":[],"userComps":{}}').length,
          utf8.encode('{"version":1,"items":[],"userComps":{}}'),
        ),
      );
    final legacy = decodeCollectionBackup(ZipEncoder().encode(archive));
    expect(legacy.wants, isNull);
  });
}
