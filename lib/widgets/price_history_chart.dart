import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/coin_type.dart';
import '../models/market_comp.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import 'app_card.dart';

class PriceHistoryChart extends StatelessWidget {
  const PriceHistoryChart({super.key, required this.coin});

  final CoinType coin;

  @override
  Widget build(BuildContext context) {
    final sold = [...coin.soldComps]
      ..sort((a, b) => a.date.compareTo(b.date));
    final demo = sold.any((comp) => !comp.isUser);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                'Динаміка продажів',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const Spacer(),
              if (demo)
                Text(
                  '12 міс · демо',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontSize: 10.5,
                      ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Ціни завершених лотів у часі. Ваші додані лоти теж враховано.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontSize: 11,
                ),
          ),
          const SizedBox(height: 12),
          if (sold.length < 2)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: Text(
                'Замало продажів для графіка. Додайте свій лот нижче.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            )
          else ...[
            SizedBox(
              height: 126,
              width: double.infinity,
              child: CustomPaint(
                painter: _SparkPainter(
                  comps: sold,
                  color: Theme.of(context).brightness == Brightness.dark
                      ? const Color(0xFFD2A46A)
                      : AppColors.bronze,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Text(
                  formatDate(sold.first.date),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontSize: 10.5,
                      ),
                ),
                const Spacer(),
                Text(
                  formatRange(
                    sold.map((comp) => comp.price).reduce(math.min),
                    sold.map((comp) => comp.price).reduce(math.max),
                  ),
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                Text(
                  formatDate(sold.last.date),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontSize: 10.5,
                      ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _SparkPainter extends CustomPainter {
  _SparkPainter({required this.comps, required this.color});

  final List<MarketComp> comps;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (comps.isEmpty) return;

    const padding = 6.0;
    final rect = Rect.fromLTWH(
      padding,
      padding,
      size.width - padding * 2,
      size.height - padding * 2,
    );

    final minPrice = comps.map((c) => c.price).reduce(math.min);
    final maxPrice = comps.map((c) => c.price).reduce(math.max);
    final priceSpan = math.max(1.0, maxPrice - minPrice);
    final firstDate = comps.first.date.millisecondsSinceEpoch;
    final lastDate = comps.last.date.millisecondsSinceEpoch;
    final dateSpan = math.max(1, lastDate - firstDate);

    final points = <Offset>[];
    for (var i = 0; i < comps.length; i++) {
      final comp = comps[i];
      final dx = comps.length == 1
          ? rect.center.dx
          : rect.left +
              (comp.date.millisecondsSinceEpoch - firstDate) /
                  dateSpan *
                  rect.width;
      final normalized = (comp.price - minPrice) / priceSpan;
      final dy = rect.bottom - normalized * rect.height;
      points.add(Offset(dx, dy));
    }

    final gridPaint = Paint()
      ..color = color.withValues(alpha: 0.12)
      ..strokeWidth = 1;
    for (var i = 0; i <= 3; i++) {
      final y = rect.top + rect.height / 3 * i;
      canvas.drawLine(Offset(rect.left, y), Offset(rect.right, y), gridPaint);
    }

    final line = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      line.lineTo(points[i].dx, points[i].dy);
    }

    final area = Path.from(line)
      ..lineTo(points.last.dx, rect.bottom)
      ..lineTo(points.first.dx, rect.bottom)
      ..close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          color.withValues(alpha: 0.32),
          color.withValues(alpha: 0.02),
        ],
      ).createShader(rect);
    canvas.drawPath(area, fillPaint);

    final linePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(line, linePaint);

    final dotPaint = Paint()..color = color;
    final dotBorder = Paint()..color = Colors.white;
    for (final point in points) {
      canvas.drawCircle(point, 3.6, dotBorder);
      canvas.drawCircle(point, 2.6, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _SparkPainter oldDelegate) =>
      oldDelegate.comps != comps || oldDelegate.color != color;
}
