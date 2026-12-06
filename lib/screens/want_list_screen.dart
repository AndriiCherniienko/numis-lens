import 'package:flutter/material.dart';

import '../models/coin_grade.dart';
import '../models/wanted_coin.dart';
import '../services/coin_lookup.dart';
import '../services/online_identification_service.dart';
import '../services/want_price.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/app_card.dart';
import '../widgets/empty_state.dart';
import '../widgets/marketplace_links.dart';

class WantListScreen extends StatefulWidget {
  const WantListScreen({super.key});

  @override
  State<WantListScreen> createState() => _WantListScreenState();
}

class _WantListScreenState extends State<WantListScreen> {
  final CoinLookup _lookup = CoinLookup();
  final Set<String> _quoting = {};
  String? _quoteErrorId;
  String? _quoteError;

  @override
  void dispose() {
    _lookup.close();
    super.dispose();
  }

  Future<void> _edit(BuildContext context, WantedCoin? current) async {
    final state = AppScope.of(context);
    final result = await showModalBottomSheet<_WantDraft>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _WantSheet(current: current),
    );
    if (result == null) return;
    if (current == null) {
      await state.addWant(
        WantedCoin(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          name: result.name,
          addedAt: DateTime.now(),
          year: result.year,
          country: result.country,
          grade: result.grade,
          maxPriceUsd: result.maxPriceUsd,
          note: result.note,
        ),
      );
      return;
    }
    final changed = result.name != current.name ||
        result.year != current.year ||
        result.country != current.country ||
        result.grade != current.grade;
    await state.updateWant(
      current.copyWith(
        name: result.name,
        year: result.year,
        country: result.country,
        grade: result.grade,
        maxPriceUsd: result.maxPriceUsd,
        note: result.note,
        clearGrade: result.grade == null,
        clearMaxPrice: result.maxPriceUsd == null,
        clearEstimate: changed,
      ),
    );
  }

  Future<void> _quote(WantedCoin want) async {
    if (_quoting.contains(want.id)) return;
    final state = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    if (!state.onlineConfigured) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Додайте ключ AI у розділі «Ще», щоб отримати орієнтир.'),
        ),
      );
      return;
    }
    setState(() {
      _quoting.add(want.id);
      _quoteErrorId = null;
      _quoteError = null;
    });
    try {
      final dossier = await quoteWantedCoin(
        lookup: _lookup,
        config: state.onlineConfig,
        want: want,
      );
      if (!mounted) return;
      final band = wantedPriceBand(want, dossier);
      if (band == null) {
        setState(() {
          _quoting.remove(want.id);
          _quoteErrorId = want.id;
          _quoteError = 'Для цієї назви немає надійного цінового орієнтира.';
        });
        return;
      }
      WantedCoin? latest;
      for (final entry in state.wants) {
        if (entry.id == want.id) latest = entry;
      }
      if (latest == null) {
        setState(() => _quoting.remove(want.id));
        return;
      }
      await state.updateWant(
        latest.copyWith(
          estimateLowUsd: band.low,
          estimateHighUsd: band.high,
          estimateNote: dossier.valueReason,
        ),
      );
      if (!mounted) return;
      setState(() => _quoting.remove(want.id));
    } on OnlineIdentificationException catch (error) {
      if (!mounted) return;
      setState(() {
        _quoting.remove(want.id);
        _quoteErrorId = want.id;
        _quoteError = error.message;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _quoting.remove(want.id);
        _quoteErrorId = want.id;
        _quoteError = 'Не вдалося зібрати орієнтир: $error';
      });
    }
  }

  String _ceilingNote(WantedCoin want) {
    final low = want.estimateLowUsd ?? want.estimateHighUsd ?? 0;
    final high = want.estimateHighUsd ?? low;
    final grade = want.grade == null ? '' : ' для ${want.grade!.code}';
    final base = 'Типовий діапазон$grade, без фото екземпляра.';
    final ceiling = want.maxPriceUsd;
    if (ceiling == null) return base;
    final compared = ceiling < low
        ? 'Стеля нижча за цей діапазон.'
        : ceiling <= high
            ? 'Стеля всередині діапазону.'
            : 'Стеля вища за цей діапазон.';
    return '$base $compared';
  }

  Future<void> _delete(BuildContext context, WantedCoin want) async {
    final state = AppScope.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Прибрати з бажаного?'),
        content: Text('«${want.name}» зникне зі списку пошуку.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Скасувати'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Прибрати'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await state.removeWant(want.id);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final wants = state.wants;

    return Scaffold(
      appBar: AppBar(title: const Text('Список бажаного')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(context, null),
        icon: const Icon(Icons.add),
        label: const Text('Додати'),
      ),
      body: wants.isEmpty
          ? EmptyState(
              icon: Icons.bookmark_border,
              title: 'Список порожній',
              message:
                  'Запишіть монету, яку шукаєте: стан і стелю ціни. Орієнтир ціни можна запитати пізніше. Це не змішується з колекцією.',
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 96),
              itemCount: wants.length,
              separatorBuilder: (context, index) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final want = wants[index];
                final meta = [
                  if (want.year.isNotEmpty) want.year,
                  if (want.country.isNotEmpty) want.country,
                  if (want.grade != null) want.grade!.code,
                ].join(' · ');
                return AppCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              want.name,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Змінити',
                            onPressed: () => _edit(context, want),
                            icon: const Icon(Icons.edit_outlined, size: 18),
                          ),
                          IconButton(
                            tooltip: 'Прибрати',
                            onPressed: () => _delete(context, want),
                            icon: Icon(
                              Icons.delete_outline,
                              size: 18,
                              color: AppColors.alert.withValues(alpha: 0.9),
                            ),
                          ),
                        ],
                      ),
                      if (meta.isNotEmpty)
                        Text(meta, style: Theme.of(context).textTheme.bodySmall),
                      if (want.estimateHighUsd != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Орієнтир ${formatRange(want.estimateLowUsd ?? want.estimateHighUsd!, want.estimateHighUsd!)}',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _ceilingNote(want),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        if (uahRangeFor(
                              want.estimateLowUsd ?? want.estimateHighUsd!,
                              want.estimateHighUsd!,
                              state.uahPerUsd,
                            ) !=
                            null) ...[
                          const SizedBox(height: 2),
                          Text(
                            uahRangeFor(
                              want.estimateLowUsd ?? want.estimateHighUsd!,
                              want.estimateHighUsd!,
                              state.uahPerUsd,
                            )!,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.bronzeDark,
                            ),
                          ),
                        ],
                        if (want.estimateNote.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            want.estimateNote,
                            style: const TextStyle(fontSize: 12, height: 1.35),
                          ),
                        ],
                      ],
                      if (_quoteErrorId == want.id && _quoteError != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          _quoteError!,
                          style: const TextStyle(
                            fontSize: 12,
                            height: 1.35,
                            color: AppColors.alert,
                          ),
                        ),
                      ],
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: _quoting.contains(want.id)
                              ? null
                              : () => _quote(want),
                          icon: _quoting.contains(want.id)
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.payments_outlined, size: 18),
                          label: Text(
                            want.estimateHighUsd == null
                                ? 'Орієнтир ціни'
                                : 'Оновити орієнтир',
                          ),
                        ),
                      ),
                      if (want.maxPriceUsd != null) ...[
                        Text(
                          'Стеля ${formatUsd(want.maxPriceUsd!)}'
                          '${uahFor(want.maxPriceUsd!, state.uahPerUsd) == null ? '' : ' · ${uahFor(want.maxPriceUsd!, state.uahPerUsd)}'}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: AppColors.bronzeDark,
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      MarketplaceLinks(
                        compact: true,
                        name: want.name,
                        year: want.year,
                        country: want.country,
                      ),
                      if (want.note.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          want.note,
                          style: const TextStyle(fontSize: 12.5, height: 1.35),
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
    );
  }
}

class _WantDraft {
  const _WantDraft({
    required this.name,
    required this.year,
    required this.country,
    required this.note,
    this.grade,
    this.maxPriceUsd,
  });

  final String name;
  final String year;
  final String country;
  final String note;
  final CoinGrade? grade;
  final double? maxPriceUsd;
}

class _WantSheet extends StatefulWidget {
  const _WantSheet({this.current});

  final WantedCoin? current;

  @override
  State<_WantSheet> createState() => _WantSheetState();
}

class _WantSheetState extends State<_WantSheet> {
  late final TextEditingController _name;
  late final TextEditingController _year;
  late final TextEditingController _country;
  late final TextEditingController _price;
  late final TextEditingController _note;
  late CoinGrade? _grade;

  @override
  void initState() {
    super.initState();
    final current = widget.current;
    _name = TextEditingController(text: current?.name ?? '');
    _year = TextEditingController(text: current?.year ?? '');
    _country = TextEditingController(text: current?.country ?? '');
    _price = TextEditingController(
      text: current?.maxPriceUsd?.toStringAsFixed(0) ?? '',
    );
    _note = TextEditingController(text: current?.note ?? '');
    _grade = current?.grade;
  }

  @override
  void dispose() {
    _name.dispose();
    _year.dispose();
    _country.dispose();
    _price.dispose();
    _note.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    final rawPrice = _price.text.trim().replaceAll(',', '.');
    final price = rawPrice.isEmpty ? null : double.tryParse(rawPrice);
    Navigator.pop(
      context,
      _WantDraft(
        name: name,
        year: _year.text.trim(),
        country: _country.text.trim(),
        note: _note.text.trim(),
        grade: _grade,
        maxPriceUsd: price,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 10, 20, 20 + keyboard),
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
          Text(
            widget.current == null ? 'Шукаю монету' : 'Змінити запис',
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Назва'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _year,
            decoration: const InputDecoration(labelText: 'Рік'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _country,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Країна'),
          ),
          const SizedBox(height: 14),
          const Text(
            'Бажаний стан',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              ChoiceChip(
                label: const Text('Будь-який'),
                selected: _grade == null,
                onSelected: (_) => setState(() => _grade = null),
                showCheckmark: false,
                visualDensity: VisualDensity.compact,
              ),
              for (final grade in CoinGrade.values)
                ChoiceChip(
                  label: Text(grade.code),
                  selected: _grade == grade,
                  onSelected: (_) => setState(() => _grade = grade),
                  showCheckmark: false,
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _price,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Стеля ціни, USD',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _note,
            minLines: 2,
            maxLines: 4,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Нотатка'),
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 50,
            width: double.infinity,
            child: FilledButton(
              onPressed: _save,
              child: const Text(
                'Зберегти',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
