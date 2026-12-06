import 'package:flutter/material.dart';

import '../models/artifact_dossier.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import 'app_card.dart';

class ArtifactDossierPanel extends StatelessWidget {
  const ArtifactDossierPanel({
    super.key,
    required this.dossier,
    this.uahPerUsd,
  });

  final ArtifactDossier dossier;
  final double? uahPerUsd;

  @override
  Widget build(BuildContext context) {
    final rows = <(String, String)>[
      if (dossier.category.isNotEmpty) ('Категорія', dossier.category),
      if (dossier.material.isNotEmpty) ('Матеріал', dossier.material),
      if (dossier.period.isNotEmpty) ('Період', dossier.period),
      ('Цілісність', dossier.conditionLabel),
      if (dossier.markings.isNotEmpty) ('Позначки', dossier.markings),
    ];
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'ОПИС ПРЕДМЕТА',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
            ),
          ),
          if (dossier.summary.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              dossier.summary,
              style: const TextStyle(fontSize: 13, height: 1.4),
            ),
          ],
          for (final row in rows) ...[
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 96,
                  child: Text(
                    row.$1,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                Expanded(
                  child: Text(
                    row.$2,
                    style: const TextStyle(fontSize: 13, height: 1.35),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Text(
            dossier.hasPrice
                ? 'Орієнтир ${formatRange(dossier.valueLowUsd, dossier.valueHighUsd)}'
                : 'Надійного цінового орієнтира немає',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: AppColors.bronzeDark,
            ),
          ),
          if (uahFor(
                dossier.hasPrice ? dossier.valueMidUsd : 0,
                uahPerUsd,
              ) !=
              null &&
              dossier.hasPrice) ...[
            const SizedBox(height: 2),
            Text(
              uahRangeFor(
                dossier.valueLowUsd,
                dossier.valueHighUsd,
                uahPerUsd,
              )!,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.bronzeDark,
              ),
            ),
          ],
          if (dossier.valueReason.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              dossier.valueReason,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
          if (dossier.caveats.isNotEmpty) ...[
            const SizedBox(height: 10),
            for (final caveat in dossier.caveats)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  caveat,
                  style: const TextStyle(fontSize: 12, height: 1.35),
                ),
              ),
          ],
          const SizedBox(height: 10),
          Text(
            'Це опис за фото, не вердикт справжності і не ціна з аукціону.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 10.5),
          ),
        ],
      ),
    );
  }
}
