import 'dart:convert';

import '../utils/json_readers.dart';
import 'coin_grade.dart';

enum FactVerdict { agrees, conflicts, unknown }

enum RarityLevel { common, scarce, rare, veryRare, unknown }

enum QuoteBasis { typical, recalled }

enum QuoteStatus { sold, asking }

class FactCheck {
  const FactCheck({
    required this.aspect,
    required this.claim,
    required this.verdict,
    required this.detail,
  });

  final String aspect;
  final String claim;
  final FactVerdict verdict;
  final String detail;

  String get verdictLabel => switch (verdict) {
        FactVerdict.agrees => 'Підтверджено',
        FactVerdict.conflicts => 'Суперечить',
        FactVerdict.unknown => 'Не перевірено',
      };

  Map<String, dynamic> toJson() => {
        'aspect': aspect,
        'claim': claim,
        'verdict': verdict.name,
        'detail': detail,
      };

  factory FactCheck.fromJson(Map<String, dynamic> json) {
    return FactCheck(
      aspect: clipText(readFirst(json, ['aspect', 'topic', 'name']), 40),
      claim: clipText(readFirst(json, ['claim', 'statement']), 180),
      verdict: _verdict(readFirst(json, ['verdict', 'status'])),
      detail: clipText(readFirst(json, ['detail', 'evidence', 'note']), 180),
    );
  }
}

class MarketQuote {
  const MarketQuote({
    required this.venue,
    required this.code,
    required this.status,
    required this.basis,
    required this.grade,
    required this.whenLabel,
    required this.title,
    required this.note,
    this.priceUsd,
    this.priceLowUsd,
    this.priceHighUsd,
  });

  final String venue;
  final String code;
  final QuoteStatus status;
  final QuoteBasis basis;
  final double? priceUsd;
  final double? priceLowUsd;
  final double? priceHighUsd;
  final String grade;
  final String whenLabel;
  final String title;
  final String note;

  bool get isSold => status == QuoteStatus.sold;

  String get basisLabel =>
      basis == QuoteBasis.recalled ? 'Згаданий продаж' : 'Типовий діапазон';

  Map<String, dynamic> toJson() => {
        'venue': venue,
        'code': code,
        'status': status.name,
        'basis': basis.name,
        'priceUsd': priceUsd,
        'priceLowUsd': priceLowUsd,
        'priceHighUsd': priceHighUsd,
        'grade': grade,
        'when': whenLabel,
        'title': title,
        'note': note,
      };
}

/// Typical raw-coin band for one wear grade. Not a certified grade.
class GradeValueBand {
  const GradeValueBand({
    required this.grade,
    required this.lowUsd,
    required this.highUsd,
  });

  final CoinGrade grade;
  final int lowUsd;
  final int highUsd;

  int get midUsd => ((lowUsd + highUsd) / 2).round();

  Map<String, dynamic> toJson() => {
        'grade': grade.code,
        'lowUsd': lowUsd,
        'highUsd': highUsd,
      };
}

/// Checked portrait of one coin: identity, facts, rarity and market bands.
class CoinDossier {
  const CoinDossier({
    required this.supportsIdentification,
    required this.summary,
    required this.issuer,
    required this.ruler,
    required this.denomination,
    required this.dateLabel,
    required this.mint,
    required this.catalogRef,
    required this.obverse,
    required this.reverse,
    required this.composition,
    required this.context,
    required this.rarity,
    required this.rarityReason,
    required this.uniqueness,
    required this.valueLowUsd,
    required this.valueHighUsd,
    required this.valueConfidence,
    required this.valueReason,
    required this.expectedMetal,
    required this.facts,
    required this.market,
    required this.caveats,
    this.expectedWeightG,
    this.expectedDiameterMm,
    this.mintage,
    this.mintageNote = '',
    this.gradeBands = const [],
  });

  final bool supportsIdentification;
  final String summary;
  final String issuer;
  final String ruler;
  final String denomination;
  final String dateLabel;
  final String mint;
  final String catalogRef;
  final String obverse;
  final String reverse;
  final String composition;
  final String context;
  final RarityLevel rarity;
  final String rarityReason;
  final String uniqueness;
  final int valueLowUsd;
  final int valueHighUsd;
  final double valueConfidence;
  final String valueReason;
  final double? expectedWeightG;
  final double? expectedDiameterMm;
  final String expectedMetal;
  final List<FactCheck> facts;
  final List<MarketQuote> market;
  final List<String> caveats;

  /// Official strike figure when known. Null means the dossier does not claim one.
  final int? mintage;
  final String mintageNote;
  final List<GradeValueBand> gradeBands;

  GradeValueBand? gradeBandFor(CoinGrade grade) {
    for (final band in gradeBands) {
      if (band.grade == grade) return band;
    }
    return null;
  }

  String get rarityLabel => switch (rarity) {
        RarityLevel.common => 'Звичайна',
        RarityLevel.scarce => 'Нечаста',
        RarityLevel.rare => 'Рідкісна',
        RarityLevel.veryRare => 'Дуже рідкісна',
        RarityLevel.unknown => 'Невідома',
      };

  List<MarketQuote> get soldQuotes =>
      market.where((quote) => quote.isSold).toList(growable: false);

  List<MarketQuote> get askingQuotes =>
      market.where((quote) => !quote.isSold).toList(growable: false);

  String encode() => jsonEncode(toJson());

  static CoinDossier? tryDecode(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final json = Map<String, dynamic>.from(decoded);
      if (json['kind'] == 'artifact') return null;
      return CoinDossier.fromJson(json);
    } catch (_) {
      return null;
    }
  }

  Map<String, dynamic> toJson() => {
        'supportsIdentification': supportsIdentification,
        'summary': summary,
        'issuer': issuer,
        'ruler': ruler,
        'denomination': denomination,
        'dateLabel': dateLabel,
        'mint': mint,
        'catalogRef': catalogRef,
        'obverse': obverse,
        'reverse': reverse,
        'composition': composition,
        'context': context,
        'rarity': rarity.name,
        'rarityReason': rarityReason,
        'uniqueness': uniqueness,
        'valueLowUsd': valueLowUsd,
        'valueHighUsd': valueHighUsd,
        'valueConfidence': valueConfidence,
        'valueReason': valueReason,
        'expectedWeightG': expectedWeightG,
        'expectedDiameterMm': expectedDiameterMm,
        'expectedMetal': expectedMetal,
        'mintage': mintage,
        'mintageNote': mintageNote,
        'gradeBands': gradeBands.map((band) => band.toJson()).toList(),
        'facts': facts.map((fact) => fact.toJson()).toList(),
        'market': market.map((quote) => quote.toJson()).toList(),
        'caveats': caveats,
      };

  factory CoinDossier.fromJson(Map<String, dynamic> json) {
    final facts = _maps(json['facts'] ?? json['checks'])
        .map(FactCheck.fromJson)
        .where((fact) => fact.aspect.isNotEmpty || fact.claim.isNotEmpty)
        .take(8)
        .toList(growable: false);
    final market = _maps(json['market'] ?? json['comps'] ?? json['sales'])
        .map(_quoteFromJson)
        .whereType<MarketQuote>()
        .take(8)
        .toList(growable: false);
    final caveats = _stringList(json['caveats'] ?? json['warnings']).take(4);

    var low = (readMoney(json['valueLowUsd'] ?? json['valueLow']) ?? 0).round();
    var high =
        (readMoney(json['valueHighUsd'] ?? json['valueHigh']) ?? 0).round();
    if (high > 0 && low > high) {
      final swap = low;
      low = high;
      high = swap;
    }

    return CoinDossier(
      supportsIdentification: readBool(
        json['supportsIdentification'] ?? json['agreesWithGuess'],
        fallback: true,
      ),
      summary: clipText(
        readFirst(json, ['summary', 'overview', 'description']),
        500,
      ),
      issuer: clipText(readFirst(json, ['issuer', 'authority', 'state']), 80),
      ruler: clipText(readFirst(json, ['ruler', 'issuerName']), 80),
      denomination: clipText(readFirst(json, ['denomination']), 60),
      dateLabel: clipText(readFirst(json, ['dateLabel', 'year', 'date']), 40),
      mint: clipText(readFirst(json, ['mint']), 60),
      catalogRef: clipText(
        readFirst(json, ['catalogRef', 'reference', 'catalog']),
        80,
      ),
      obverse: clipText(readFirst(json, ['obverse']), 240),
      reverse: clipText(readFirst(json, ['reverse']), 240),
      composition: clipText(
        readFirst(json, ['composition', 'metal']),
        80,
      ),
      context: clipText(readFirst(json, ['context', 'history']), 320),
      rarity: _rarity(readFirst(json, ['rarity'])),
      rarityReason: clipText(readFirst(json, ['rarityReason']), 280),
      uniqueness: clipText(readFirst(json, ['uniqueness']), 280),
      valueLowUsd: low,
      valueHighUsd: high,
      valueConfidence: readUnitInterval(
        json['valueConfidence'] ?? json['confidence'],
      ),
      valueReason: clipText(readFirst(json, ['valueReason']), 280),
      expectedWeightG: readDecimal(
        json['expectedWeightG'] ?? json['standardWeightG'],
      ),
      expectedDiameterMm: readDecimal(
        json['expectedDiameterMm'] ?? json['standardDiameterMm'],
      ),
      expectedMetal: clipText(readFirst(json, ['expectedMetal']), 40),
      mintage: _mintage(json['mintage'] ?? json['mintageCount']),
      mintageNote: clipText(readFirst(json, ['mintageNote', 'mintageLabel']), 80),
      gradeBands: _gradeBands(json['gradeBands'] ?? json['grades']),
      facts: facts,
      market: market,
      caveats: caveats.toList(growable: false),
    );
  }
}

FactVerdict _verdict(String raw) {
  final text = raw.toLowerCase();
  if (text.contains('conflict') ||
      text.contains('contradict') ||
      text.contains('mismatch') ||
      text.contains('супереч') ||
      text == 'no' ||
      text == 'ні') {
    return FactVerdict.conflicts;
  }
  if (text.contains('agree') ||
      text.contains('confirm') ||
      text.contains('match') ||
      text.contains('підтвер') ||
      text == 'yes' ||
      text == 'так') {
    return FactVerdict.agrees;
  }
  return FactVerdict.unknown;
}

RarityLevel _rarity(String raw) {
  final text = raw.toLowerCase().replaceAll('-', '_').replaceAll(' ', '_');
  return switch (text) {
    'common' || 'звичайна' || 'часта' => RarityLevel.common,
    'scarce' || 'нечаста' || 'обмежена' => RarityLevel.scarce,
    'rare' || 'рідкісна' => RarityLevel.rare,
    'very_rare' || 'veryrare' || 'дуже_рідкісна' => RarityLevel.veryRare,
    _ => RarityLevel.unknown,
  };
}

MarketQuote? _quoteFromJson(Map<String, dynamic> json) {
  final venue = clipText(readFirst(json, ['venue', 'source', 'market']), 48);
  var low = readMoney(json['priceLowUsd'] ?? json['low']);
  var high = readMoney(json['priceHighUsd'] ?? json['high']);
  var price = readMoney(json['priceUsd'] ?? json['price']);
  if (low != null && high != null && low > high) {
    final swap = low;
    low = high;
    high = swap;
  }
  if (price == null && low != null && high != null) {
    price = (low + high) / 2;
  }
  if (venue.isEmpty || price == null) return null;

  final codeRaw = readFirst(json, ['code', 'sourceCode']).toUpperCase();
  final code = codeRaw.isEmpty
      ? venue.substring(0, venue.length < 2 ? 1 : 2).toUpperCase()
      : (codeRaw.length > 3 ? codeRaw.substring(0, 3) : codeRaw);
  final statusText = readFirst(json, ['status']).toLowerCase();
  final sold = statusText.contains('sold') ||
      statusText.contains('sale') ||
      statusText.contains('hammer') ||
      statusText.contains('bought') ||
      statusText.contains('прода');
  final basisText = readFirst(json, ['basis', 'kind']).toLowerCase();
  final recalled = basisText.contains('recall') ||
      basisText.contains('memory') ||
      basisText.contains('згад');

  return MarketQuote(
    venue: venue,
    code: code,
    status: sold ? QuoteStatus.sold : QuoteStatus.asking,
    basis: recalled ? QuoteBasis.recalled : QuoteBasis.typical,
    priceUsd: price,
    priceLowUsd: low,
    priceHighUsd: high,
    grade: clipText(readFirst(json, ['grade', 'condition']), 16),
    whenLabel: clipText(readFirst(json, ['when', 'date', 'year']), 24),
    title: clipText(readFirst(json, ['title', 'lot']), 80),
    note: clipText(readFirst(json, ['note']), 180),
  );
}

List<Map<String, dynamic>> _maps(Object? value) {
  if (value is! List) return const [];
  return value
      .whereType<Map>()
      .map((entry) => Map<String, dynamic>.from(entry))
      .toList(growable: false);
}

int? _mintage(Object? value) {
  if (value == null || value is bool) return null;
  num? parsed;
  if (value is num) {
    parsed = value;
  } else if (value is String) {
    final digits = value.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return null;
    parsed = int.tryParse(digits);
  }
  if (parsed == null || parsed.isNaN) return null;
  final rounded = parsed.round();
  if (rounded <= 0 || rounded > 100000000000) return null;
  return rounded;
}

CoinGrade? gradeFromLabel(String raw) {
  final text = raw.trim().toUpperCase().replaceAll('-', ' ').replaceAll('_', ' ');
  return switch (text) {
    'P' || 'POOR' || 'ПОГАНИЙ' => CoinGrade.poor,
    'FR' || 'FAIR' || 'ЗАДОВІЛЬНИЙ' => CoinGrade.fair,
    'G' || 'GOOD' || 'ДОБРИЙ' => CoinGrade.good,
    'VG' || 'VERY GOOD' || 'ДУЖЕ ДОБРИЙ' => CoinGrade.veryGood,
    'F' || 'FINE' || 'ХОРОШИЙ' => CoinGrade.fine,
    'VF' || 'VERY FINE' || 'ДУЖЕ ХОРОШИЙ' => CoinGrade.veryFine,
    'XF' || 'EF' || 'EXTREMELY FINE' || 'ВІДМІННИЙ' => CoinGrade.extremelyFine,
    'UNC' || 'AU' || 'MS' || 'UNCIRCULATED' || 'НЕЦИРКУЛЬОВАНИЙ' =>
      CoinGrade.uncirculated,
    _ => CoinGrade.fromCode(raw.trim()),
  };
}

List<GradeValueBand> _gradeBands(Object? value) {
  final byGrade = <CoinGrade, GradeValueBand>{};
  for (final row in _maps(value)) {
    final grade = gradeFromLabel(readFirst(row, ['grade', 'condition', 'code']));
    if (grade == null) continue;
    var low = (readMoney(row['lowUsd'] ?? row['valueLowUsd'] ?? row['low']) ?? 0)
        .round();
    var high =
        (readMoney(row['highUsd'] ?? row['valueHighUsd'] ?? row['high']) ?? 0)
            .round();
    if (high > 0 && low > high) {
      final swap = low;
      low = high;
      high = swap;
    }
    if (high <= 0) continue;
    byGrade.putIfAbsent(
      grade,
      () => GradeValueBand(grade: grade, lowUsd: low, highUsd: high),
    );
  }
  final bands = byGrade.values.toList(growable: false)
    ..sort((a, b) => a.grade.index.compareTo(b.grade.index));
  return bands;
}

List<String> _stringList(Object? value) {
  if (value is! List) return const [];
  return value
      .map(readText)
      .where((item) => item.isNotEmpty)
      .map((item) => clipText(item, 180))
      .toList(growable: false);
}
