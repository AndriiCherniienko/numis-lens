import 'dart:math' as math;

import '../data/seed_data.dart';
import '../models/coin_metal.dart';
import '../models/scan_candidate.dart';

class IdentificationService {
  /// Below this score the best entry is just the nearest neighbour in a small
  /// ancient catalog and must not be presented as an identification.
  static const strongMatchThreshold = 0.66;

  List<ScanCandidate> identify({
    required double weightG,
    required double diameterMm,
    required CoinMetal metal,
    String legend = '',
  }) {
    final normalizedLegend = legend.toLowerCase().trim();
    final candidates = <ScanCandidate>[];

    for (final coin in catalog) {
      final weightTolerance = math.max(0.45, coin.weightG * 0.15);
      final diameterTolerance = math.max(1.2, coin.diameterMm * 0.10);
      final weightDelta =
          ((weightG - coin.weightG).abs() / weightTolerance).clamp(0.0, 1.0);
      final diameterDelta =
          ((diameterMm - coin.diameterMm).abs() / diameterTolerance)
              .clamp(0.0, 1.0);
      // Both dimensions must agree: a matching weight alone is not enough
      // (e.g. a 9.5 g modern pound coin vs a 9.5 g Roman follis).
      final geometryScore = 1 - math.max(weightDelta, diameterDelta);

      final metalScore = metal == coin.metal
          ? 1.0
          : (metal == CoinMetal.billon && coin.metal == CoinMetal.silver)
              ? 0.55
              : 0.12;

      final legendScore = normalizedLegend.isEmpty
          ? 0.55
          : coin.searchText.contains(normalizedLegend)
              ? 1.0
              : 0.15;

      final score = (geometryScore * 0.55 +
              metalScore * 0.25 +
              legendScore * 0.20)
          .clamp(0.0, 1.0);

      candidates.add(
        ScanCandidate(
          coin: coin,
          score: score,
          reasons: _reasons(
            coin: coin.name,
            weightDelta: weightDelta,
            diameterDelta: diameterDelta,
            metalMatch: metal == coin.metal,
            legendMatch: normalizedLegend.isNotEmpty &&
                coin.searchText.contains(normalizedLegend),
          ),
        ),
      );
    }

    candidates.sort((a, b) => b.score.compareTo(a.score));
    return candidates.take(3).toList(growable: false);
  }

  List<String> _reasons({
    required String coin,
    required double weightDelta,
    required double diameterDelta,
    required bool metalMatch,
    required bool legendMatch,
  }) {
    final reasons = <String>[];
    if (legendMatch) reasons.add('Легенда збігається з каталогом');
    if (weightDelta < 0.3) reasons.add('Вага близька до еталонної');
    if (diameterDelta < 0.3) reasons.add('Діаметр збігається');
    if (metalMatch) reasons.add('Метал збігається');
    if (reasons.isEmpty) reasons.add('Оцінка за сукупністю метрик');
    return reasons;
  }
}
