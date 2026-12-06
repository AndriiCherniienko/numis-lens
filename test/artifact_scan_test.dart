import 'package:flutter_test/flutter_test.dart';
import 'package:numis_lens/models/artifact_dossier.dart';
import 'package:numis_lens/models/coin_dossier.dart';
import 'package:numis_lens/models/collection_item.dart';
import 'package:numis_lens/models/scan_subject.dart';
import 'package:numis_lens/services/artifact_lookup.dart';
import 'package:numis_lens/services/marketplace_links.dart';

void main() {
  test('an artifact price is kept only when the band is marked reliable', () {
    final priced = parseArtifactDossier('''
{"kind":"artifact","supportsDescription":true,"name":"Ланцюжок",
"category":"прикраса","material":"золото","period":"","condition":"intact",
"markings":"585","summary":"Тонкий ланцюжок із видимою пробою.",
"valueLowUsd":80,"valueHighUsd":140,"valueConfidence":0.4,
"valueReason":"Широка смуга брухту за вказаною вагою.",
"reliableValue":true,"caveats":["Це не експертиза."]}
''');
    expect(priced.hasPrice, isTrue);
    expect(priced.valueMidUsd, 110);

    final open = parseArtifactDossier('''
{"kind":"artifact","supportsDescription":true,"name":"Фрагмент",
"category":"знахідка","material":"залізо","period":"невідомо",
"condition":"fragment","markings":"","summary":"Уламок леза без клейма.",
"valueLowUsd":400,"valueHighUsd":900,"valueConfidence":0.2,
"valueReason":"Унікальний фрагмент не має чесної смуги.",
"reliableValue":false,"caveats":["Не вердикт справжності."]}
''');
    expect(open.hasPrice, isFalse);
    expect(open.valueLowUsd, 0);
    expect(open.valueHighUsd, 0);
  });

  test('a coin dossier ignores an artifact record', () {
    const raw =
        '{"kind":"artifact","summary":"ланцюжок","supportsIdentification":true,"valueLowUsd":10,"valueHighUsd":20}';
    expect(CoinDossier.tryDecode(raw), isNull);
    expect(ArtifactDossier.tryDecode(raw)?.name, isEmpty);
    expect(ArtifactDossier.tryDecode(raw)?.summary, 'ланцюжок');
  });

  test('an old collection row stays a coin', () {
    final item = CollectionItem.fromJson({
      'id': '1',
      'coinTypeId': 'local',
      'weightG': 3.4,
      'diameterMm': 18,
      'addedAt': '2026-01-01T00:00:00.000',
    });
    expect(item.subject, ScanSubject.coin);
    expect(item.isArtifact, isFalse);
    expect(item.lengthMm, 0);

    final stored = CollectionItem(
      id: '2',
      coinTypeId: 'artifact',
      weightG: 12,
      diameterMm: 0,
      lengthMm: 180,
      addedAt: DateTime.utc(2026, 2, 1),
      subject: ScanSubject.artifact,
      pieceForm: PieceForm.fragment.name,
      customName: 'Уламок',
    ).toJson();
    final restored = CollectionItem.fromJson(stored);
    expect(restored.isArtifact, isTrue);
    expect(restored.lengthMm, 180);
    expect(restored.pieceForm, PieceForm.fragment.name);
  });

  test('artifact identification keeps a fragment and drops a fake verdict field', () {
    final result = parseArtifactIdentification('''
{"candidates":[{"name":"Пряжка","category":"побут","material":"бронза",
"period":"середньовіччя","condition":"fragment","confidence":0.62,
"notes":"Видно злам і шпеньок."}],"uncertain":false}
''');
    expect(result.candidates.single.condition, 'fragment');
    expect(result.uncertain, isFalse);
  });

  test('object search does not use the coin category on eBay', () {
    final links = marketplaceLinks('ланцюжок 585', coins: false);
    expect(links.map((link) => link.label), ['Violity', 'eBay']);
    expect(links[1].url.queryParameters.containsKey('_sacat'), isFalse);
  });
}
