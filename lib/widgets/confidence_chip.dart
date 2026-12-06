import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class ConfidenceChip extends StatelessWidget {
  const ConfidenceChip({
    super.key,
    required this.label,
    required this.score,
  });

  final String label;
  final double score;

  Color get _color {
    if (score >= 0.8) return AppColors.patina;
    if (score >= 0.6) return AppColors.bronze;
    return AppColors.alert;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: _color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: _color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            'Впевненість: $label',
            style: TextStyle(
              color: _color,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
