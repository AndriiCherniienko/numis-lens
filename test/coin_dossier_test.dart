import 'package:flutter_test/flutter_test.dart';
import 'package:numis_lens/models/coin_dossier.dart';
import 'package:numis_lens/models/coin_metal.dart';
import 'package:numis_lens/services/coin_dossier_service.dart';
import 'package:numis_lens/services/measurement_cross_check.dart';
import 'package:numis_lens/services/online_coin_factory.dart';
import 'package:numis_lens/services/online_identification_service.dart';

void main() {
  test('parses a fenced dossier and keeps market bands', () {
    const raw = '''
```json
{
  "supportsIdentification": true,
  "summary": "Срібний денарій Траяна, звичайний тип.",
  "ruler": "Траян",
  "denomination": "денарій",
  "dateLabel": "103–111",
  "catalogRef": "RIC II 123",
  "rarity": "common",
  "uniqueness": "Стандартний тип без ознак рідкісного штемпеля.",
  "valueLowUsd": 80,
  "valueHighUsd": 40,
  "valueConfidence": "70%",
  "valueReason": "Орієнтир для VF raw.",
  "expectedWeightG": 3.4,
  "expectedDiameterMm": 19,
  "expectedMetal": "срібло",
  "facts": [
    {"aspect": "Портрет", "claim": "Бюст Траяна", "verdict": "agrees", "detail": "Видно лавровий вінок"}
  ],
  "market": [
    {
      "venue": "Heritage Auctions",
      "code": "HA",
      "status": "sold",
      "priceLowUsd": 60,
      "priceHighUsd": 120,
      "grade": "VF",
      "basis": "typical",
      "when": "2024"
    },
    {
      "venue": "eBay",
      "code": "EB",
      "status": "asking",
      "priceUsd": 90,
      "grade": "VF",
      "basis": "typical"
    }
  ],
  "caveats": ["Не жива стрічка аукціону"]
}
```
''';

    final dossier = parseCoinDossier(raw);

    expect(dossier.summary, contains('Траяна'));
    expect(dossier.valueLowUsd, 40);
    expect(dossier.valueHighUsd, 80);
    expect(dossier.valueConfidence, closeTo(0.7, 0.001));
    expect(dossier.market, hasLength(2));
    expect(dossier.market.first.priceUsd, 90);
    expect(dossier.market.first.isSold, isTrue);
    expect(dossier.market.first.basis, QuoteBasis.typical);
    expect(dossier.soldQuotes, hasLength(1));
    expect(dossier.askingQuotes, hasLength(1));

    final restored = CoinDossier.tryDecode(dossier.encode());
    expect(restored?.catalogRef, 'RIC II 123');
    expect(restored?.market, hasLength(2));
  });

  test('rejects a dossier without a summary', () {
    expect(
      () => parseCoinDossier('{"market":[]}'),
      throwsA(isA<OnlineIdentificationException>()),
    );
  });

  test('weight outside the catalog norm is a conflict', () {
    const dossier = CoinDossier(
      supportsIdentification: true,
      summary: 'Денарій',
      issuer: '',
      ruler: 'Траян',
      denomination: 'денарій',
      dateLabel: '103',
      mint: '',
      catalogRef: '',
      obverse: '',
      reverse: '',
      composition: '',
      context: '',
      rarity: RarityLevel.common,
      rarityReason: '',
      uniqueness: '',
      valueLowUsd: 40,
      valueHighUsd: 80,
      valueConfidence: 0.5,
      valueReason: '',
      expectedWeightG: 3.4,
      expectedDiameterMm: 19,
      expectedMetal: 'срібло',
      facts: [],
      market: [],
      caveats: [],
    );

    final facts = MeasurementCrossCheck.assemble(
      dossier: dossier,
      weightG: 9.5,
      diameterMm: 19,
      metalLabel: 'Срібло',
    );

    expect(facts.first.verdict, FactVerdict.conflicts);
    expect(facts[1].verdict, FactVerdict.agrees);
    expect(facts[2].verdict, FactVerdict.agrees);
    expect(MeasurementCrossCheck.valueCaution(facts), isNotNull);

    final missing = MeasurementCrossCheck.assemble(
      dossier: dossier,
      weightG: 0,
      diameterMm: 19,
      metalLabel: 'Срібло',
    );
    expect(missing.first.verdict, FactVerdict.unknown);
    expect(missing.first.claim, 'Не виміряно');
  });

  test('a rejected identification does not carry a price', () {
    const guess = OnlineCoinGuess(
      name: 'Денарій',
      country: 'Рим',
      denomination: 'денарій',
      year: '103',
      confidence: 0.4,
      notes: '',
    );
    const dossier = CoinDossier(
      supportsIdentification: false,
      summary: 'Виміри не сходяться з денарієм.',
      issuer: '',
      ruler: '',
      denomination: '',
      dateLabel: '',
      mint: '',
      catalogRef: '',
      obverse: '',
      reverse: '',
      composition: '',
      context: '',
      rarity: RarityLevel.unknown,
      rarityReason: '',
      uniqueness: '',
      valueLowUsd: 200,
      valueHighUsd: 400,
      valueConfidence: 0.2,
      valueReason: '',
      expectedMetal: '',
      facts: [],
      market: [],
      caveats: [],
    );

    final coin = buildOnlineCoinType(
      guess: guess,
      metal: CoinMetal.silver,
      weightG: 9.5,
      diameterMm: 22,
      dossier: dossier,
    );

    expect(coin.estimateLow, 0);
    expect(coin.estimateHigh, 0);
    expect(coin.comps, isEmpty);
  });
}
