import 'coin_grade.dart';

/// A coin the collector is looking for, kept apart from owned specimens.
class WantedCoin {
  const WantedCoin({
    required this.id,
    required this.name,
    required this.addedAt,
    this.year = '',
    this.country = '',
    this.grade,
    this.maxPriceUsd,
    this.note = '',
    this.estimateLowUsd,
    this.estimateHighUsd,
    this.estimateNote = '',
  });

  final String id;
  final String name;
  final String year;
  final String country;
  final CoinGrade? grade;
  final double? maxPriceUsd;
  final String note;
  final DateTime addedAt;

  /// Typical USD band for the wanted type. Not a quote for a specific coin.
  final int? estimateLowUsd;
  final int? estimateHighUsd;
  final String estimateNote;

  WantedCoin copyWith({
    String? name,
    String? year,
    String? country,
    CoinGrade? grade,
    double? maxPriceUsd,
    String? note,
    int? estimateLowUsd,
    int? estimateHighUsd,
    String? estimateNote,
    bool clearGrade = false,
    bool clearMaxPrice = false,
    bool clearEstimate = false,
  }) {
    return WantedCoin(
      id: id,
      name: name ?? this.name,
      addedAt: addedAt,
      year: year ?? this.year,
      country: country ?? this.country,
      grade: clearGrade ? null : grade ?? this.grade,
      maxPriceUsd: clearMaxPrice ? null : maxPriceUsd ?? this.maxPriceUsd,
      note: note ?? this.note,
      estimateLowUsd:
          clearEstimate ? null : estimateLowUsd ?? this.estimateLowUsd,
      estimateHighUsd:
          clearEstimate ? null : estimateHighUsd ?? this.estimateHighUsd,
      estimateNote: clearEstimate ? '' : estimateNote ?? this.estimateNote,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'year': year,
        'country': country,
        'grade': grade?.code,
        'maxPriceUsd': maxPriceUsd,
        'note': note,
        'addedAt': addedAt.toIso8601String(),
        'estimateLowUsd': estimateLowUsd,
        'estimateHighUsd': estimateHighUsd,
        'estimateNote': estimateNote,
      };

  factory WantedCoin.fromJson(Map<String, dynamic> json) {
    final price = json['maxPriceUsd'];
    return WantedCoin(
      id: '${json['id'] ?? ''}',
      name: '${json['name'] ?? ''}'.trim(),
      year: '${json['year'] ?? ''}'.trim(),
      country: '${json['country'] ?? ''}'.trim(),
      grade: CoinGrade.fromCode(json['grade'] as String?),
      maxPriceUsd: price is num ? price.toDouble() : null,
      note: '${json['note'] ?? ''}'.trim(),
      addedAt: DateTime.tryParse('${json['addedAt'] ?? ''}') ?? DateTime.now(),
      estimateLowUsd: _usd(json['estimateLowUsd']),
      estimateHighUsd: _usd(json['estimateHighUsd']),
      estimateNote: '${json['estimateNote'] ?? ''}'.trim(),
    );
  }
}

int? _usd(Object? value) {
  if (value is! num) return null;
  final rounded = value.round();
  if (rounded <= 0) return null;
  return rounded;
}
