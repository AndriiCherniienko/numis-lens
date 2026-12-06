import 'package:flutter_test/flutter_test.dart';
import 'package:numis_lens/services/online_identification_service.dart';

void main() {
  test('parses fenced JSON with candidates', () {
    const raw = '''
```json
{
  "candidates": [
    {
      "name": "1 гривня",
      "country": "Україна",
      "denomination": "1 ₴",
      "year": "2018",
      "confidence": 0.82,
      "notes": "Герб і цифра номіналу"
    },
    {
      "name": "1 гривня зразка 1992",
      "country": "Україна",
      "denomination": "1 ₴",
      "year": "1992–1996",
      "confidence": 0.35,
      "notes": "Схожий аверс"
    }
  ],
  "uncertain": false
}
```
''';

    final result = parseOnlineIdentification(raw);

    expect(result.candidates, hasLength(2));
    expect(result.candidates.first.name, '1 гривня');
    expect(result.candidates.first.country, 'Україна');
    expect(result.candidates.first.confidence, closeTo(0.82, 0.0001));
    expect(result.uncertain, isFalse);
  });

  test('clamps confidence and accepts percentages', () {
    const raw = '''
{"candidates":[
  {"name":"A","confidence":1.7},
  {"name":"B","confidence":"88%"},
  {"name":"C","confidence":"0,4"}
]}
''';
    final result = parseOnlineIdentification(raw);

    expect(result.candidates[0].confidence, 1.0);
    expect(result.candidates[1].confidence, closeTo(0.88, 0.0001));
    expect(result.candidates[2].confidence, closeTo(0.4, 0.0001));
  });

  test('accepts a single candidate object without a wrapper', () {
    const raw = '{"name":"Солід","country":"Візантія","confidence":0.9}';
    final result = parseOnlineIdentification(raw);

    expect(result.candidates.single.name, 'Солід');
    expect(result.uncertain, isFalse);
  });

  test('marks low confidence as uncertain', () {
    const raw = '{"candidates":[{"name":"Невідомо","confidence":0.2}]}';
    expect(parseOnlineIdentification(raw).uncertain, isTrue);
  });

  test('throws on a reply without JSON', () {
    expect(
      () => parseOnlineIdentification('Не можу визначити монету.'),
      throwsA(isA<OnlineIdentificationException>()),
    );
  });

  test('config is ready only when all fields are set and enabled', () {
    const ready = OnlineAiConfig(
      enabled: true,
      baseUrl: 'https://api.openai.com/v1',
      model: 'gpt-4o-mini',
      apiKey: 'sk-test',
    );
    expect(ready.isReady, isTrue);
    expect(ready.copyWith(enabled: false).isReady, isFalse);
    expect(ready.copyWith(apiKey: '  ').isReady, isFalse);
    expect(ready.copyWith(baseUrl: '').isReady, isFalse);
  });
}
