import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class DemoBanner extends StatelessWidget {
  const DemoBanner({super.key, this.text});

  final String? text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.bronze.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.bronze.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, size: 16, color: AppColors.bronzeDark),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text ??
                  'MVP: ціни базуються лише на ваших лотах. AI може помилятися — це не експертиза.',
              style: const TextStyle(
                fontSize: 11.5,
                height: 1.35,
                color: AppColors.bronzeDark,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
