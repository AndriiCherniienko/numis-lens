import 'package:flutter/material.dart';

import '../models/collection_item.dart';
import '../models/coin_grade.dart';
import '../models/coin_metal.dart';
import '../models/coin_type.dart';
import '../state/app_state.dart';
import '../utils/formatters.dart';
import '../widgets/app_card.dart';
import '../widgets/coin_avatar.dart';
import '../widgets/comps_block.dart';
import '../widgets/demo_banner.dart';
import '../widgets/grade_selector.dart';
import '../widgets/price_history_chart.dart';
import '../widgets/value_card.dart';

class CoinDetailScreen extends StatefulWidget {
  const CoinDetailScreen({super.key, required this.coin});

  final CoinType coin;

  @override
  State<CoinDetailScreen> createState() => _CoinDetailScreenState();
}

class _CoinDetailScreenState extends State<CoinDetailScreen> {
  CoinGrade _grade = CoinGrade.fine;
  bool _viewed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_viewed) return;
    _viewed = true;
    final state = AppScope.of(context);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      state.markViewed(widget.coin.id);
    });
  }

  Future<void> _addToCollection() async {
    final appState = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final coin = widget.coin;

    await appState.add(
      CollectionItem(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        coinTypeId: coin.id,
        weightG: coin.weightG,
        diameterMm: coin.diameterMm,
        addedAt: DateTime.now(),
        grade: _grade,
      ),
    );
    messenger.showSnackBar(
      SnackBar(content: Text('${coin.name} додано в колекцію')),
    );
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final coin = state.effectiveCoin(widget.coin);
    final favorite = state.isFavorite(coin.id);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Картка монети'),
        actions: [
          IconButton(
            tooltip: favorite ? 'Прибрати з обраного' : 'Додати в обране',
            onPressed: () => state.toggleFavorite(coin.id),
            icon: Icon(
              favorite ? Icons.favorite : Icons.favorite_border,
              color: favorite ? const Color(0xFFB54708) : null,
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        children: [
          Center(child: CoinAvatar(coin: coin, size: 120)),
          const SizedBox(height: 16),
          Text(
            coin.name,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 4),
          Text(
            '${coin.ruler} · ${coin.dateLabel}',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 18),
          AppCard(
            child: GradeSelector(
              selected: _grade,
              onChanged: (grade) => setState(() => _grade = grade),
            ),
          ),
          const SizedBox(height: 12),
          ValueCard(coin: coin, grade: _grade),
          const SizedBox(height: 14),
          PriceHistoryChart(coin: coin),
          const SizedBox(height: 14),
          CompsBlock(coin: coin),
          const SizedBox(height: 14),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Деталі каталогу',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                _DetailRow(label: 'Номінал', value: coin.denomination),
                _DetailRow(label: 'Монетний двір', value: coin.mint),
                _DetailRow(label: 'Метал', value: coin.metal.label),
                _DetailRow(
                  label: 'Еталон',
                  value:
                      '${formatWeight(coin.weightG)} · ${formatDiameter(coin.diameterMm)}',
                ),
                _DetailRow(label: 'Reference', value: coin.reference),
                const Divider(height: 22),
                _DetailRow(label: 'Аверс', value: coin.obverse),
                _DetailRow(label: 'Реверс', value: coin.reverse),
              ],
            ),
          ),
          const SizedBox(height: 14),
          const DemoBanner(
            text: 'Демо-каталог. Ціни змодельовані для MVP і не є реальними котируваннями.',
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        child: SizedBox(
          height: 52,
          child: FilledButton.icon(
            onPressed: _addToCollection,
            style: FilledButton.styleFrom(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            icon: const Icon(Icons.bookmark_add_outlined, size: 19),
            label: const Text(
              'Додати без фото',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 112,
            child: Text(label, style: Theme.of(context).textTheme.bodySmall),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 12.5, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}
