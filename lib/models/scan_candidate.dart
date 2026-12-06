import 'coin_type.dart';

class ScanCandidate {
  const ScanCandidate({
    required this.coin,
    required this.score,
    required this.reasons,
  });

  final CoinType coin;
  final double score;
  final List<String> reasons;

  String get confidenceLabel {
    if (score >= 0.8) return 'Висока';
    if (score >= 0.6) return 'Середня';
    return 'Низька';
  }
}
