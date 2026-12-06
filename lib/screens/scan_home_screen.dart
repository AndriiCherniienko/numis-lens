import 'package:flutter/material.dart';

import '../models/scan_subject.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/app_card.dart';
import '../widgets/demo_banner.dart';
import 'capture_screen.dart';

class ScanHomeScreen extends StatelessWidget {
  const ScanHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final items = state.items;

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
        children: [
          const Text(
            'NUMIS LENS',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 2.4,
              color: AppColors.bronzeDark,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Сканер монет',
            style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            'AI-розпізнавання, ваші лоти й локальна колекція.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 20),
          _HeroCard(onStart: () => startScan(context)),
          const SizedBox(height: 16),
          const DemoBanner(),
          const SizedBox(height: 16),
          AppCard(
            child: Column(
              children: [
                Row(
                  children: [
                    _Stat(
                      icon: Icons.collections_bookmark_outlined,
                      value: '${items.length}',
                      label: 'у колекції',
                    ),
                    _Stat(
                      icon: Icons.add_chart,
                      value: '${state.userCompCount}',
                      label: 'ваших лотів',
                    ),
                    _Stat(
                      icon: Icons.auto_awesome_outlined,
                      value: state.onlineConfigured ? 'AI' : '—',
                      label: 'розпізнавання',
                    ),
                  ],
                ),
                if (items.isNotEmpty) ...[
                  const Divider(height: 22),
                  Row(
                    children: [
                      Text(
                        'Орієнтовна оцінка колекції',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const Spacer(),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            formatUsd(state.totalEstimate),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: AppColors.bronzeDark,
                            ),
                          ),
                          if (uahFor(state.totalEstimate, state.uahPerUsd) !=
                              null)
                            Text(
                              uahFor(state.totalEstimate, state.uahPerUsd)!,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.bronzeDark,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'Як це працює',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _Step(
                  number: '1',
                  title: 'Фото',
                  text: 'Аверс і реверс',
                ),
              ),
              SizedBox(width: 10),
              Expanded(
                child: _Step(
                  number: '2',
                  title: 'Метрики',
                  text: 'Вага й діаметр',
                ),
              ),
              SizedBox(width: 10),
              Expanded(
                child: _Step(
                  number: '3',
                  title: 'AI і ціна',
                  text: 'Варіант і лоти',
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Що вже працює',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                _FeatureRow(
                  icon: Icons.camera_alt_outlined,
                  text: 'Камера з тап-фокусом, зумом і кадруванням монети',
                ),
                _FeatureRow(
                  icon: Icons.auto_awesome_outlined,
                  text: 'AI-розпізнавання монет будь-якої країни',
                ),
                _FeatureRow(
                  icon: Icons.category_outlined,
                  text: 'Окремий опис для ланцюжка, фрагмента й інших предметів',
                ),
                _FeatureRow(
                  icon: Icons.add_chart,
                  text: 'Власні лоти як джерело цін і медіани',
                ),
                _FeatureRow(
                  icon: Icons.savings_outlined,
                  text: 'Колекція з обліком витрат і потенціалу',
                ),
                _FeatureRow(
                  icon: Icons.lock_outline,
                  text: 'Дані зберігаються локально, без реєстрації',
                ),
                _FeatureRow(
                  icon: Icons.menu_book_outlined,
                  text: 'Довідник колекціонера з вимірюваннями й станом',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> startScan(BuildContext context) async {
  final subject = await showModalBottomSheet<ScanSubject>(
    context: context,
    showDragHandle: true,
    builder: (context) => const _SubjectSheet(),
  );
  if (subject == null || !context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => CaptureScreen(subject: subject)),
  );
}

class _SubjectSheet extends StatelessWidget {
  const _SubjectSheet();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Що фотографуємо?',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              'Монета лишається звичним сканом. Предмет іде іншим кадром і іншим описом.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            _SubjectTile(
              icon: Icons.monetization_on_outlined,
              title: 'Монета',
              text: 'Аверс і реверс, овал, вага й діаметр, стан і тираж.',
              onTap: () => Navigator.pop(context, ScanSubject.coin),
            ),
            _SubjectTile(
              icon: Icons.diamond_outlined,
              title: 'Предмет',
              text: 'Ланцюжок, фрагмент, пряжка. Повний кадр, клеймо, довжина. Без стану монети і без лотів.',
              onTap: () => Navigator.pop(context, ScanSubject.artifact),
            ),
          ],
        ),
      ),
    );
  }
}

class _SubjectTile extends StatelessWidget {
  const _SubjectTile({
    required this.icon,
    required this.title,
    required this.text,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Theme.of(context).brightness == Brightness.dark
            ? AppColors.darkSurface
            : AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Icon(icon, color: AppColors.bronzeDark),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(text, style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.onStart});

  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFC08A48), Color(0xFF8A5A24), Color(0xFF5F3B14)],
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.bronze.withValues(alpha: 0.28),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.center_focus_strong,
                  color: Colors.white,
                  size: 23,
                ),
              ),
              const Spacer(),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Text(
                  'MVP',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          const Text(
            'Скануйте монету.\nДізнайтеся, що це.',
            style: TextStyle(
              color: Colors.white,
              fontSize: 27,
              height: 1.15,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Фото, вага й діаметр — і AI запропонує варіанти. Ціни збираєте ви своїми лотами.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.82),
              fontSize: 13,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 48,
            child: FilledButton.icon(
              onPressed: onStart,
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: AppColors.bronzeDark,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.camera_alt, size: 19),
              label: const Text(
                'Почати скан',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({
    required this.number,
    required this.title,
    required this.text,
  });

  final String number;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.dark
            ? AppColors.darkSurface
            : AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.sand),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.bronze.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Text(
              number,
              style: const TextStyle(
                color: AppColors.bronzeDark,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            title,
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Text(text, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _FeatureRow extends StatelessWidget {
  const _FeatureRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.bronzeDark),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: const TextStyle(fontSize: 13)),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.icon,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, size: 19, color: AppColors.patina),
          const SizedBox(height: 5),
          Text(
            value,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          Text(
            label,
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(fontSize: 10.5),
          ),
        ],
      ),
    );
  }
}
