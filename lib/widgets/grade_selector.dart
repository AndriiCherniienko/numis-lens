import 'package:flutter/material.dart';

import '../models/coin_grade.dart';
import '../theme/app_theme.dart';

class GradeSelector extends StatelessWidget {
  const GradeSelector({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final CoinGrade selected;
  final ValueChanged<CoinGrade> onChanged;

  @override
  Widget build(BuildContext context) {
    final multiplier = selected.multiplier;
    final adjustment = multiplier >= 1
        ? '+${((multiplier - 1) * 100).round()}%'
        : '−${((1 - multiplier) * 100).round()}%';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text(
              'Стан монети',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
            const Spacer(),
            Text(
              selected == CoinGrade.fine
                  ? 'база для оцінки'
                  : '${selected.code} · $adjustment',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontSize: 11,
                  ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final grade in CoinGrade.values)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Tooltip(
                    message: grade.fullLabel,
                    child: ChoiceChip(
                      label: Text(grade.code),
                      selected: grade == selected,
                      onSelected: (_) => onChanged(grade),
                      selectedColor:
                          AppColors.bronze.withValues(alpha: 0.16),
                      labelStyle: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: grade == selected
                            ? AppColors.bronzeDark
                            : Theme.of(context).textTheme.bodyMedium?.color,
                      ),
                      side: BorderSide(
                        color: grade == selected
                            ? AppColors.bronze.withValues(alpha: 0.5)
                            : AppColors.sand,
                      ),
                      showCheckmark: false,
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
