import 'package:flutter/material.dart';

import '../models/coin_type.dart';
import '../models/market_comp.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import 'app_card.dart';
import 'source_badge.dart';

class CompsBlock extends StatefulWidget {
  const CompsBlock({super.key, required this.coin});

  final CoinType coin;

  @override
  State<CompsBlock> createState() => _CompsBlockState();
}

class _CompsBlockState extends State<CompsBlock> {
  bool _sold = true;
  String _gradeFilter = 'all';

  List<MarketComp> get _filtered {
    final list = (_sold ? widget.coin.soldComps : widget.coin.activeComps)
        .where((comp) {
      if (_gradeFilter == 'all') return true;
      if (_gradeFilter == 'graded') return comp.grade != 'raw';
      return comp.grade == 'raw';
    }).toList();
    list.sort((a, b) => b.date.compareTo(a.date));
    return list;
  }

  double _percentile(List<double> values, double p) {
    if (values.isEmpty) return 0;
    final sorted = [...values]..sort();
    final index = (sorted.length - 1) * p;
    final lower = sorted[index.floor()];
    final upper = sorted[index.ceil()];
    return lower + (upper - lower) * (index - index.floor());
  }

  Future<void> _addComp() async {
    final state = AppScope.of(context);
    final comp = await showModalBottomSheet<MarketComp>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _AddCompSheet(),
    );
    if (comp == null || !mounted) return;
    await state.addUserComp(widget.coin.id, comp);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Ваш лот додано до порівняння')),
    );
  }

  Future<void> _deleteComp(MarketComp comp) async {
    final state = AppScope.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Видалити ваш лот?'),
        content: Text(
          '${formatUsd(comp.price)} · ${comp.grade}. Лот зникне з розрахунку оцінки.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Скасувати'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Видалити'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await state.removeUserComp(widget.coin.id, comp.id);
  }

  @override
  Widget build(BuildContext context) {
    final comps = _filtered;
    final prices = comps.map((comp) => comp.price).toList();
    final median = _percentile(prices, 0.5);
    final low = _percentile(prices, 0.25);
    final high = _percentile(prices, 0.75);
    final userCount =
        widget.coin.comps.where((comp) => comp.isUser).length;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Порівняння цін',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ),
              TextButton.icon(
                onPressed: _addComp,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  visualDensity: VisualDensity.compact,
                ),
                icon: const Icon(Icons.add, size: 16),
                label: const Text(
                  'Свій лот',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: AppColors.sand.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              children: [
                _ModeTab(
                  label: 'Продані',
                  selected: _sold,
                  onTap: () => setState(() => _sold = true),
                ),
                _ModeTab(
                  label: 'Активні',
                  selected: !_sold,
                  onTap: () => setState(() => _sold = false),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _Metric(
                  label: _sold ? 'МЕДІАНА' : 'МІН. ЦІНА',
                  value: comps.isEmpty
                      ? '—'
                      : formatUsd(_sold ? median : low),
                ),
              ),
              Expanded(
                child: _Metric(
                  label: _sold ? 'ДІАПАЗОН' : 'МАКС. ЦІНА',
                  value: comps.isEmpty
                      ? '—'
                      : _sold
                          ? '${formatUsd(low)}–${formatUsd(high)}'
                          : formatUsd(high),
                ),
              ),
              _Metric(label: 'ЛОТІВ', value: '${comps.length}'),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _FilterChip(
                label: 'Усі',
                selected: _gradeFilter == 'all',
                onTap: () => setState(() => _gradeFilter = 'all'),
              ),
              _FilterChip(
                label: 'Оцінені',
                selected: _gradeFilter == 'graded',
                onTap: () => setState(() => _gradeFilter = 'graded'),
              ),
              _FilterChip(
                label: 'Raw',
                selected: _gradeFilter == 'raw',
                onTap: () => setState(() => _gradeFilter = 'raw'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (comps.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: Text(
                _sold
                    ? 'Продажів за цим фільтром не знайдено. Спробуйте «Активні» або скиньте фільтр.'
                    : 'Активних лотів за цим фільтром немає.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            )
          else
            ...comps.map(
              (comp) => Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      children: [
                        SourceBadge(code: comp.sourceCode),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                comp.source,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                comp.isUser
                                    ? 'Ваш лот · ${comp.grade} · ${comp.status == CompStatus.sold ? formatDate(comp.date) : 'активний'}'
                                    : '${comp.grade} · ${comp.status == CompStatus.sold ? formatDate(comp.date) : 'активний'}',
                                style:
                                    Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        Text(
                          formatUsd(comp.price),
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(width: 6),
                        if (comp.isUser)
                          IconButton(
                            tooltip: 'Видалити ваш лот',
                            visualDensity: VisualDensity.compact,
                            onPressed: () => _deleteComp(comp),
                            icon: const Icon(
                              Icons.close,
                              size: 16,
                              color: AppColors.alert,
                            ),
                          )
                        else
                          const Icon(
                            Icons.north_east,
                            size: 14,
                            color: AppColors.bronze,
                          ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                ],
              ),
            ),
          const SizedBox(height: 10),
          if (userCount > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                'Враховано ваших лотів: $userCount. Вони впливають на медіану та діапазон.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontSize: 10.5,
                      color: AppColors.patina,
                    ),
              ),
            ),
          Text(
            widget.coin.comps.any((comp) => !comp.isUser)
                ? 'Демо-дані. Оцінка орієнтовна, не є сертифікованою експертизою.'
                : 'Лише ваші лоти. Вони, а не орієнтири AI, входять у медіану.',
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(fontSize: 10),
          ),
        ],
      ),
    );
  }
}

class _ModeTab extends StatelessWidget {
  const _ModeTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              color: selected
                  ? AppColors.ink
                  : Theme.of(context).textTheme.bodySmall?.color,
            ),
          ),
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 9,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.4,
            color: Theme.of(context).textTheme.bodySmall?.color,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
      ],
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.bronze.withValues(alpha: 0.14)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? AppColors.bronze.withValues(alpha: 0.5)
                : AppColors.sand,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: selected
                ? AppColors.bronzeDark
                : Theme.of(context).textTheme.bodySmall?.color,
          ),
        ),
      ),
    );
  }
}

class _AddCompSheet extends StatefulWidget {
  const _AddCompSheet();

  @override
  State<_AddCompSheet> createState() => _AddCompSheetState();
}

class _AddCompSheetState extends State<_AddCompSheet> {
  static const _sources = [
    ('Heritage Auctions', 'HA', 'Heritage'),
    ('CoinArchives', 'CA', 'CoinArchives'),
    ('eBay', 'EB', 'eBay'),
    ('VCoins', 'VC', 'VCoins'),
    ('MA-Shops', 'MS', 'MA-Shops'),
    ('Власне джерело', 'USR', 'Своє'),
  ];

  final _formKey = GlobalKey<FormState>();
  final _priceController = TextEditingController();
  final _gradeController = TextEditingController(text: 'VF');
  bool _sold = true;
  String _sourceCode = 'USR';

  @override
  void dispose() {
    _priceController.dispose();
    _gradeController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final source =
        _sources.firstWhere((entry) => entry.$2 == _sourceCode);
    final price =
        double.parse(_priceController.text.trim().replaceAll(',', '.'));
    final grade = _gradeController.text.trim();

    Navigator.pop(
      context,
      MarketComp(
        id: 'user-${DateTime.now().microsecondsSinceEpoch}',
        source: source.$1,
        sourceCode: source.$2,
        status: _sold ? CompStatus.sold : CompStatus.active,
        price: price,
        grade: grade.isEmpty ? 'raw' : grade.toUpperCase(),
        date: DateTime.now(),
        url: '',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 10, 20, 20 + keyboard),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.sand,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Додати свій лот',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              'Ціна, яку ви бачили на маркетплейсі чи аукціоні. Лот вплине на медіану й діапазон.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _priceController,
              autofocus: true,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Ціна, USD',
                hintText: '450',
              ),
              validator: (value) {
                final parsed = double.tryParse(
                  (value ?? '').trim().replaceAll(',', '.'),
                );
                if (parsed == null || parsed <= 0) {
                  return 'Введіть додатну ціну';
                }
                if (parsed > 1000000) return 'Занадто велика сума';
                return null;
              },
            ),
            const SizedBox(height: 14),
            const Text(
              'Статус',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                _FilterChip(
                  label: 'Продано',
                  selected: _sold,
                  onTap: () => setState(() => _sold = true),
                ),
                const SizedBox(width: 8),
                _FilterChip(
                  label: 'Активний лот',
                  selected: !_sold,
                  onTap: () => setState(() => _sold = false),
                ),
              ],
            ),
            const SizedBox(height: 14),
            const Text(
              'Джерело',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final source in _sources)
                  _FilterChip(
                    label: source.$3,
                    selected: _sourceCode == source.$2,
                    onTap: () => setState(() => _sourceCode = source.$2),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _gradeController,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'Стан',
                hintText: 'VF, EF, AU або raw',
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: 50,
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _submit,
                style: FilledButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.add_chart, size: 19),
                label: const Text(
                  'Додати лот',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Лот зберігається лише на пристрої. Додавайте лише ті ціни, які справді бачили.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontSize: 10.5,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
