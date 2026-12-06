import 'package:flutter/material.dart';

import '../models/coin_dossier.dart';
import '../models/coin_grade.dart';
import '../models/coin_type.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import 'app_card.dart';

class ValueCard extends StatelessWidget {
  const ValueCard({
    super.key,
    required this.coin,
    this.grade = CoinGrade.fine,
    this.note,
    this.caution,
    this.gradeBands = const [],
    this.uahPerUsd,
  });

  final CoinType coin;
  final CoinGrade grade;
  final String? note;
  final String? caution;
  final List<GradeValueBand> gradeBands;
  final double? uahPerUsd;

  @override
  Widget build(BuildContext context) {
    final soldCount = coin.soldComps.length;
    final hasSold = soldCount > 0;
    final hasEstimate = coin.estimateHigh > 0 || coin.estimateLow > 0;
    final confidence = hasSold
        ? soldCount >= 6
            ? 'вища'
            : soldCount >= 4
                ? 'середня'
                : 'низька'
        : hasEstimate
            ? 'орієнтир AI'
            : 'немає даних';
    GradeValueBand? selectedBand;
    for (final band in gradeBands) {
      if (band.grade == grade) selectedBand = band;
    }
    final useBand = !hasSold && selectedBand != null;
    final low = !hasSold && selectedBand != null
        ? selectedBand.lowUsd.toDouble()
        : (hasSold ? coin.p25Sold : coin.estimateLow) * grade.multiplier;
    final high = !hasSold && selectedBand != null
        ? selectedBand.highUsd.toDouble()
        : (hasSold ? coin.p75Sold : coin.estimateHigh) * grade.multiplier;
    final median = !hasSold && selectedBand != null
        ? selectedBand.midUsd.toDouble()
        : (hasSold ? coin.medianSold : coin.estimateMid) * grade.multiplier;
    final adjustment = grade.multiplier >= 1
        ? '+${((grade.multiplier - 1) * 100).round()}%'
        : '−${((1 - grade.multiplier) * 100).round()}%';

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'ОРІЄНТОВНА ВАРТІСТЬ',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                  color: Theme.of(context).textTheme.bodySmall?.color,
                ),
              ),
              const Spacer(),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.bronze.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'дані: $confidence',
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.bronzeDark,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            hasSold || hasEstimate ? formatRange(low, high) : '—',
            style: const TextStyle(
              fontSize: 27,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.6,
            ),
          ),
          if (hasSold || hasEstimate) ...[
            if (uahRangeFor(low, high, uahPerUsd) != null) ...[
              const SizedBox(height: 2),
              Text(
                uahRangeFor(low, high, uahPerUsd)!,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.bronzeDark,
                ),
              ),
            ],
          ],
          const SizedBox(height: 4),
          Text(
            hasSold
                ? 'медіана ${formatUsd(median)} · $soldCount продажів'
                : useBand
                    ? 'типовий діапазон для ${grade.fullLabel}'
                    : hasEstimate
                        ? 'орієнтир за типом · не виписка з аукціону'
                        : 'Даних про продажі немає. Додайте свої лоти — оцінка з’явиться.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (!useBand &&
              (hasSold || hasEstimate) &&
              grade != CoinGrade.fine) ...[
            const SizedBox(height: 6),
            Text(
              'Поправка на стан ${grade.fullLabel}: $adjustment до діапазону (орієнтовно).',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontSize: 10.5,
                    color: AppColors.bronzeDark,
                  ),
            ),
          ],
          if (!hasSold && gradeBands.isNotEmpty) ...[
            const SizedBox(height: 10),
            for (final band in gradeBands)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(
                  children: [
                    Text(
                      band.grade.code,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: band.grade == grade
                            ? FontWeight.w800
                            : FontWeight.w600,
                        color: band.grade == grade
                            ? AppColors.bronzeDark
                            : null,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      formatRange(band.lowUsd, band.highUsd),
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: band.grade == grade
                            ? FontWeight.w800
                            : FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 6),
            Text(
              'Типовий діапазон для стану. Це не сертифікат грейдингу.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontSize: 10,
                  ),
            ),
          ],
          if (note != null && note!.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              note!,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontSize: 11,
                    height: 1.35,
                  ),
            ),
          ],
          if (caution != null && caution!.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              caution!,
              style: const TextStyle(
                fontSize: 11.5,
                height: 1.35,
                color: AppColors.alert,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
