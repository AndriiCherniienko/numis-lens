import 'dart:math' as math;

import '../data/seed_data.dart';
import '../models/coin_type.dart';
import 'online_identification_service.dart';

export 'online_coin_factory.dart' show onlineCoinId, buildOnlineCoinType;

/// Catalog coin that matches an online guess closely enough to be shown with
/// the app's own valuation data (estimate, sales, comps).
class CatalogVariant {
  const CatalogVariant({
    required this.coin,
    required this.textScore,
    required this.geometryScore,
  });

  final CoinType coin;
  final double textScore;
  final double geometryScore;

  String get reason => geometryScore >= 0.6
      ? 'Назва й метрики збігаються'
      : 'Назва збігається з каталогом';
}

const _stopWords = {
  'монета', 'монети', 'монету', 'coin', 'coins', 'тип', 'type', 'series',
  'стародавній', 'стародавня', 'стародавні', 'рим', 'римська', 'римський',
  'римської', 'римське', 'імперія', 'імперії', 'республіка', 'республіки',
  'греція', 'греції', 'грецька', 'грецький', 'the', 'and', 'of', 'for',
  'рік', 'році', 'року', 'близько', 'approx', 'around', 'uncertain',
  'невідомо', 'невідома', 'невідомий',
};

/// Generic denomination words alone cannot identify a coin; they need
/// supporting measurements so a modern pound is never mapped to a follis.
const _genericDenominations = {
  'denarius', 'denarii', 'денарій', 'денарія', 'денаріїв',
  'follis', 'фоліс', 'фоліса', 'tetradrachm', 'тетрадрахма', 'тетрадрахми',
  'solidus', 'солід', 'соліда', 'stater', 'статер', 'статера',
  'drachm', 'drachma', 'драхма', 'драхми', 'shekel', 'шекель', 'шекеля',
  'hexagram', 'гексаграм', 'гексаграма', 'antoninianus', 'антонініан',
  'антонініана', 'pound', 'фунт', 'фунта',
};

Set<String> _tokens(String text) {
  final normalized = text
      .toLowerCase()
      .replaceAll('ё', 'е')
      .replaceAll(RegExp(r'[^a-zа-яіїєґ0-9]+'), ' ')
      .trim();
  if (normalized.isEmpty) return const <String>{};
  return normalized
      .split(' ')
      .where((token) => token.length >= 3 && !_stopWords.contains(token))
      .toSet();
}

bool _sameStem(String a, String b) {
  final length = math.min(a.length, b.length);
  if (length < 4) return a == b;
  return a.substring(0, length) == b.substring(0, length);
}

bool _isGeneric(String token) =>
    _genericDenominations.any((word) => _sameStem(token, word));

double _geometryScore(CoinType coin, double weightG, double diameterMm) {
  final weightTolerance = math.max(0.45, coin.weightG * 0.15);
  final diameterTolerance = math.max(1.2, coin.diameterMm * 0.10);
  final weightDelta =
      ((weightG - coin.weightG).abs() / weightTolerance).clamp(0.0, 1.0);
  final diameterDelta =
      ((diameterMm - coin.diameterMm).abs() / diameterTolerance)
          .clamp(0.0, 1.0);
  return 1 - math.max(weightDelta, diameterDelta);
}

/// Resolves an online AI guess to a coin from the local catalog, or returns
/// null when no entry is convincing enough to carry catalog valuation data.
CatalogVariant? matchCatalogVariant({
  required OnlineCoinGuess guess,
  required double weightG,
  required double diameterMm,
}) {
  final guessTokens = _tokens('${guess.name} ${guess.denomination}');
  if (guessTokens.isEmpty) return null;

  CatalogVariant? best;
  var bestRank = 0.0;
  for (final coin in catalog) {
    final coinTokens = _tokens('${coin.name} ${coin.ruler} ${coin.denomination}');
    final matched = guessTokens.where(
      (token) => coinTokens.any((word) => _sameStem(token, word)),
    );
    if (matched.isEmpty) continue;

    final textScore = matched.length / guessTokens.length;
    if (textScore < 0.5) continue;

    final geometryScore = _geometryScore(coin, weightG, diameterMm);
    final onlyGeneric = matched.every(_isGeneric);
    if (onlyGeneric && geometryScore < 0.5) continue;

    final rank = textScore * 0.75 + geometryScore * 0.25;
    if (rank > bestRank) {
      bestRank = rank;
      best = CatalogVariant(
        coin: coin,
        textScore: textScore,
        geometryScore: geometryScore,
      );
    }
  }
  return best;
}
