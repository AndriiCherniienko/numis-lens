import 'coin_metal.dart';
import 'market_comp.dart';

class CoinType {
  const CoinType({
    required this.id,
    required this.name,
    required this.ruler,
    required this.denomination,
    required this.mint,
    required this.dateLabel,
    required this.metal,
    required this.weightG,
    required this.diameterMm,
    required this.reference,
    required this.obverse,
    required this.reverse,
    required this.estimateLow,
    required this.estimateHigh,
    required this.comps,
  });

  final String id;
  final String name;
  final String ruler;
  final String denomination;
  final String mint;
  final String dateLabel;
  final CoinMetal metal;
  final double weightG;
  final double diameterMm;
  final String reference;
  final String obverse;
  final String reverse;
  final int estimateLow;
  final int estimateHigh;
  final List<MarketComp> comps;

  CoinType withComps(List<MarketComp> comps) => CoinType(
        id: id,
        name: name,
        ruler: ruler,
        denomination: denomination,
        mint: mint,
        dateLabel: dateLabel,
        metal: metal,
        weightG: weightG,
        diameterMm: diameterMm,
        reference: reference,
        obverse: obverse,
        reverse: reverse,
        estimateLow: estimateLow,
        estimateHigh: estimateHigh,
        comps: comps,
      );

  String get searchText =>
      '$name $ruler $denomination $mint $dateLabel $reference $obverse $reverse'
          .toLowerCase();

  int get estimateMid => ((estimateLow + estimateHigh) / 2).round();

  List<MarketComp> get soldComps =>
      comps.where((comp) => comp.isSold).toList(growable: false);

  List<MarketComp> get activeComps =>
      comps.where((comp) => !comp.isSold).toList(growable: false);

  double get medianSold => _percentile(
        soldComps.map((comp) => comp.price).toList(),
        0.5,
      );

  double get p25Sold => _percentile(
        soldComps.map((comp) => comp.price).toList(),
        0.25,
      );

  double get p75Sold => _percentile(
        soldComps.map((comp) => comp.price).toList(),
        0.75,
      );

  double get minActive => activeComps.isEmpty
      ? 0
      : activeComps.map((comp) => comp.price).reduce((a, b) => a < b ? a : b);

  double get maxActive => activeComps.isEmpty
      ? 0
      : activeComps.map((comp) => comp.price).reduce((a, b) => a > b ? a : b);

  static double _percentile(List<double> values, double p) {
    if (values.isEmpty) return 0;
    final sorted = [...values]..sort();
    final index = (sorted.length - 1) * p;
    final lower = sorted[index.floor()];
    final upper = sorted[index.ceil()];
    return lower + (upper - lower) * (index - index.floor());
  }
}
