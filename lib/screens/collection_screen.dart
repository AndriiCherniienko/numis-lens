import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/artifact_dossier.dart';
import '../models/coin_metal.dart';
import '../models/scan_subject.dart';
import '../models/collection_item.dart';
import '../services/coin_lookup.dart';
import '../services/collection_reappraisal.dart';
import '../services/collection_search.dart';
import '../services/collection_summary.dart';
import '../services/online_identification_service.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/app_card.dart';
import '../widgets/coin_avatar.dart';
import '../widgets/empty_state.dart';
import 'scan_home_screen.dart';
import 'coin_gallery_screen.dart';
import 'collection_item_screen.dart';
import 'want_list_screen.dart';

enum _CollectionSort { recent, valueHigh, name }

class CollectionScreen extends StatefulWidget {
  const CollectionScreen({super.key});

  @override
  State<CollectionScreen> createState() => _CollectionScreenState();
}

class _CollectionScreenState extends State<CollectionScreen> {
  _CollectionSort _sort = _CollectionSort.recent;
  final _searchController = TextEditingController();
  String _query = '';
  String? _setName;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<CollectionItem> _sorted(AppState state) {
    final items = [...state.items];
    switch (_sort) {
      case _CollectionSort.recent:
        items.sort((a, b) => b.addedAt.compareTo(a.addedAt));
      case _CollectionSort.valueHigh:
        items.sort(
          (a, b) => (state.coinFor(b)?.estimateMid ?? 0)
              .compareTo(state.coinFor(a)?.estimateMid ?? 0),
        );
      case _CollectionSort.name:
        items.sort(
          (a, b) => (state.coinFor(a)?.name ?? '')
              .compareTo(state.coinFor(b)?.name ?? ''),
        );
    }
    return items;
  }

  List<CollectionItem> _visible(AppState state) {
    return _sorted(state)
        .where((item) {
          if (_setName != null && (item.setName?.trim() ?? '') != _setName) {
            return false;
          }
          return collectionItemMatches(
            item: item,
            coin: state.coinFor(item),
            query: _query,
          );
        })
        .toList(growable: false);
  }

  List<String> _setNames(AppState state) {
    final names = <String>{};
    for (final item in state.items) {
      final name = item.setName?.trim() ?? '';
      if (name.isNotEmpty) names.add(name);
    }
    final sorted = names.toList()..sort();
    return sorted;
  }

  Future<void> _confirmClear(AppState state) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Очистити колекцію?'),
        content: const Text(
          'Усі збережені монети буде видалено з цього пристрою.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Скасувати'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Очистити'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await state.clear();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Колекцію очищено')),
    );
  }

  Future<void> _copyCsv(AppState state) async {
    final buffer = StringBuffer()
      ..writeln(
        'id;coin;ruler;date;metal;weight_g;diameter_mm;grade;'
        'purchase_usd;estimate_usd;note;added_at',
      );
    for (final item in state.items) {
      final coin = state.coinFor(item);
      buffer.writeln(
        [
          item.id,
          coin?.name ?? item.coinTypeId,
          coin?.ruler ?? '',
          coin?.dateLabel ?? '',
          coin?.metal.name ?? '',
          item.weightG,
          item.diameterMm,
          item.grade?.code ?? '',
          item.purchasePriceUsd ?? '',
          coin?.estimateMid ?? '',
          item.note ?? '',
          item.addedAt.toIso8601String(),
        ].map(_csvCell).join(';'),
      );
    }
    await Clipboard.setData(ClipboardData(text: buffer.toString()));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'CSV скопійовано в буфер обміну: ${state.items.length} рядків',
        ),
      ),
    );
  }

  String _csvCell(Object? value) {
    final text = '$value'.replaceAll('"', '""');
    return '"$text"';
  }

  Future<void> _refreshAppraisals(AppState state) async {
    final messenger = ScaffoldMessenger.of(context);
    if (!state.onlineConfigured) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Додайте ключ AI у розділі «Ще», щоб оновити оцінки.'),
        ),
      );
      return;
    }
    final targets = state.items
        .where(collectionItemCanReappraise)
        .toList(growable: false);
    final skipped = state.items.length - targets.length;
    if (targets.isEmpty) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Немає монет із назвою для повторної оцінки.'),
        ),
      );
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Оновити оцінки колекції?'),
        content: Text(
          'Буде переглянуто ${targets.length} '
          '${_coinsLabel(targets.length)}: назва, виміри й фото. '
          'Попередня аналітика заміниться новими орієнтирами AI.'
          '${skipped == 0 ? '' : ' Записи без назви і предмети в цьому проході буде пропущено.'}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Скасувати'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Оновити'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final progress = ValueNotifier(
      _AppraisalProgress(done: 0, total: targets.length, currentName: ''),
    );
    var cancelled = false;
    var dialogOpen = true;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => PopScope(
        canPop: false,
        child: AlertDialog(
          title: const Text('Оновлення оцінок'),
          content: ValueListenableBuilder(
            valueListenable: progress,
            builder: (context, value, _) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${value.done} з ${value.total}'),
                if (value.currentName.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    value.currentName,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
                const SizedBox(height: 14),
                const LinearProgressIndicator(),
                if (value.stopping) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Поточний запит ще завершується.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                cancelled = true;
                progress.value = _AppraisalProgress(
                  done: progress.value.done,
                  total: progress.value.total,
                  currentName: 'Зупиняємо після поточної монети…',
                  stopping: true,
                );
              },
              child: const Text('Зупинити'),
            ),
          ],
        ),
      ),
    ).then((_) => dialogOpen = false);

    final lookup = CoinLookup();
    var updated = 0;
    var failed = 0;
    try {
      for (final item in targets) {
        if (cancelled || !mounted) break;
        final coin = state.coinFor(item);
        if (!cancelled) {
          progress.value = _AppraisalProgress(
            done: updated + failed,
            total: targets.length,
            currentName: collectionItemAppraisalName(item),
          );
        }
        if (coin == null) {
          failed++;
          continue;
        }
        try {
          final dossier = await reappraiseCollectionItem(
            lookup: lookup,
            config: state.onlineConfig,
            item: item,
            coin: coin,
          );
          if (!mounted) break;
          final latest = _itemById(state, item.id);
          if (latest != null) {
            await state.update(latest.copyWith(dossierJson: dossier.encode()));
            updated++;
          }
          if (cancelled) break;
        } on OnlineIdentificationException {
          failed++;
        } catch (_) {
          failed++;
        }
        if (cancelled) break;
      }
    } finally {
      lookup.close();
      if (mounted && dialogOpen) Navigator.of(context).pop();
    }
    if (!mounted) return;
    final summary = cancelled
        ? 'Зупинено. Оновлено $updated.'
        : failed == 0
            ? 'Оновлено оцінки: $updated.'
            : 'Оновлено $updated. Не вдалося: $failed.';
    messenger.showSnackBar(SnackBar(content: Text(summary)));
  }

  CollectionItem? _itemById(AppState state, String id) {
    for (final item in state.items) {
      if (item.id == id) return item;
    }
    return null;
  }

  String _coinsLabel(int count) {
    final mod10 = count % 10;
    final mod100 = count % 100;
    if (mod10 == 1 && mod100 != 11) return 'монету';
    if (mod10 >= 2 && mod10 <= 4 && (mod100 < 12 || mod100 > 14)) {
      return 'монети';
    }
    return 'монет';
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final items = state.items;
    final visible = _visible(state);
    final difference = state.totalEstimate - state.totalInvested;

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 8, 0),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Колекція',
                    style:
                        TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
                  ),
                ),
                PopupMenuButton<_CollectionSort>(
                  initialValue: _sort,
                  tooltip: 'Сортування',
                  icon: const Icon(Icons.sort, size: 21),
                  onSelected: (value) => setState(() => _sort = value),
                  itemBuilder: (context) => const [
                    PopupMenuItem(
                      value: _CollectionSort.recent,
                      child: Text('Спочатку нові'),
                    ),
                    PopupMenuItem(
                      value: _CollectionSort.valueHigh,
                      child: Text('Спочатку дорожчі'),
                    ),
                    PopupMenuItem(
                      value: _CollectionSort.name,
                      child: Text('За назвою'),
                    ),
                  ],
                ),
                PopupMenuButton<String>(
                  tooltip: 'Дії з колекцією',
                  icon: const Icon(Icons.more_vert, size: 21),
                  onSelected: (value) {
                    if (value == 'wants') {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const WantListScreen(),
                        ),
                      );
                    } else if (value == 'csv') {
                      _copyCsv(state);
                    } else if (value == 'refresh') {
                      _refreshAppraisals(state);
                    } else if (value == 'clear') {
                      _confirmClear(state);
                    }
                  },
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      value: 'wants',
                      child: Text(
                        state.wants.isEmpty
                            ? 'Список бажаного'
                            : 'Список бажаного · ${state.wants.length}',
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'csv',
                      child: Text('Копіювати CSV'),
                    ),
                    if (items.isNotEmpty)
                      const PopupMenuItem(
                        value: 'refresh',
                        child: Text('Оновити оцінки'),
                      ),
                    if (items.isNotEmpty)
                      const PopupMenuItem(
                        value: 'clear',
                        child: Text(
                          'Очистити колекцію',
                          style: TextStyle(color: AppColors.alert),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (!state.loading && items.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: TextField(
                controller: _searchController,
                onChanged: (value) => setState(() => _query = value),
                decoration: InputDecoration(
                  hintText: 'Пошук: назва, рік, набір…',
                  prefixIcon: const Icon(Icons.search, size: 20),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _query = '');
                          },
                        ),
                ),
              ),
            ),
          if (!state.loading && _setNames(state).isNotEmpty)
            SizedBox(
              height: 48,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: const Text('Усі'),
                      selected: _setName == null,
                      onSelected: (_) => setState(() => _setName = null),
                      showCheckmark: false,
                    ),
                  ),
                  for (final name in _setNames(state))
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(name),
                        selected: _setName == name,
                        onSelected: (_) => setState(() {
                          _setName = _setName == name ? null : name;
                        }),
                        showCheckmark: false,
                      ),
                    ),
                ],
              ),
            ),
          Expanded(
            child: state.loading
                ? const Center(child: CircularProgressIndicator())
                : items.isEmpty
                    ? EmptyState(
                        icon: Icons.collections_bookmark_outlined,
                        title: 'Колекція порожня',
                        message:
                            'Додайте першу монету або предмет через скан, або картку в розділі «Ринок».',
                        action: FilledButton.icon(
                          onPressed: () => startScan(context),
                          icon: const Icon(Icons.camera_alt, size: 19),
                          label: const Text('Почати скан'),
                        ),
                      )
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
                        children: [
                          AppCard(
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 46,
                                      height: 46,
                                      decoration: BoxDecoration(
                                        color: AppColors.patina.withValues(
                                          alpha: 0.12,
                                        ),
                                        borderRadius:
                                            BorderRadius.circular(13),
                                      ),
                                      child: const Icon(
                                        Icons.account_balance_outlined,
                                        color: AppColors.patina,
                                        size: 22,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Оцінка колекції',
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall,
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            formatUsd(state.totalEstimate),
                                            style: const TextStyle(
                                              fontSize: 24,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                          if (uahFor(
                                                state.totalEstimate,
                                                state.uahPerUsd,
                                              ) !=
                                              null) ...[
                                            const SizedBox(height: 2),
                                            Text(
                                              uahFor(
                                                state.totalEstimate,
                                                state.uahPerUsd,
                                              )!,
                                              style: const TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w700,
                                                color: AppColors.bronzeDark,
                                              ),
                                            ),
                                          ],
                                          const SizedBox(height: 2),
                                          Text(
                                            'Ваші продажі мають пріоритет. Без них — орієнтир AI за типом.',
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall
                                                ?.copyWith(fontSize: 10),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Text(
                                      '${items.length} монет',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall,
                                    ),
                                  ],
                                ),
                                if (state.purchasedCount > 0) ...[
                                  const Divider(height: 22),
                                  Row(
                                    children: [
                                      _MiniStat(
                                        label: 'Вкладено',
                                        value:
                                            formatUsd(state.totalInvested),
                                      ),
                                      _MiniStat(
                                        label: 'Різниця',
                                        value: _signedUsd(difference),
                                        color: difference >= 0
                                            ? AppColors.patina
                                            : AppColors.alert,
                                      ),
                                      _MiniStat(
                                        label: 'З ціною покупки',
                                        value:
                                            '${state.purchasedCount}/${items.length}',
                                      ),
                                    ],
                                  ),
                                ] else ...[
                                  const SizedBox(height: 10),
                                  Text(
                                    'Додайте ціну покупки в картці монети — і побачите вкладення та потенціал.',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(fontSize: 10.5),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          _CollectionMix(state: state, items: items),
                          const SizedBox(height: 16),
                          ...visible.map(
                            (item) => Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Dismissible(
                                key: ValueKey(item.id),
                                direction: DismissDirection.endToStart,
                                background: Container(
                                  alignment: Alignment.centerRight,
                                  padding: const EdgeInsets.only(right: 20),
                                  decoration: BoxDecoration(
                                    color: AppColors.alert.withValues(
                                      alpha: 0.12,
                                    ),
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                  child: const Icon(
                                    Icons.delete_outline,
                                    color: AppColors.alert,
                                  ),
                                ),
                                onDismissed: (_) {
                                  state.remove(item.id);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Монету видалено'),
                                    ),
                                  );
                                },
                                child: _CollectionTile(itemId: item.id),
                              ),
                            ),
                          ),
                          if (visible.isEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 28),
                              child: Center(
                                child: Text(
                                  'За запитом «$_query» нічого немає',
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ),
                            ),
                        ],
                      ),
          ),
        ],
      ),
    );
  }

  String _signedUsd(num value) {
    final rounded = value.round();
    return rounded >= 0
        ? '+${formatUsd(rounded)}'
        : '−${formatUsd(-rounded)}';
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({
    required this.label,
    required this.value,
    this.color,
  });

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(fontSize: 9.5),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

String _artifactMetal(CollectionItem item) {
  final material =
      ArtifactDossier.tryDecode(item.dossierJson)?.material.trim() ?? '';
  return material.isEmpty ? 'Без металу' : material;
}

class _CollectionMix extends StatelessWidget {
  const _CollectionMix({required this.state, required this.items});

  final AppState state;
  final List<CollectionItem> items;

  @override
  Widget build(BuildContext context) {
    final summary = summarizeCollection([
      for (final item in items)
        CollectionSummaryRow(
          country: item.subject == ScanSubject.artifact
              ? 'Предмети'
              : state.coinFor(item)?.ruler ?? '',
          metal: item.subject == ScanSubject.artifact
              ? _artifactMetal(item)
              : state.coinFor(item)?.metal.label ?? '',
          estimateUsd: state.estimateOf(item),
        ),
    ]);
    if (summary.countries.isEmpty && summary.metals.isEmpty) {
      return const SizedBox.shrink();
    }

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Склад колекції',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          _MixBlock(title: 'Країни', groups: summary.countries),
          const SizedBox(height: 10),
          _MixBlock(title: 'Метали', groups: summary.metals),
        ],
      ),
    );
  }
}

class _MixBlock extends StatelessWidget {
  const _MixBlock({required this.title, required this.groups});

  final String title;
  final List<CollectionGroup> groups;

  @override
  Widget build(BuildContext context) {
    final shown = groups.take(3).toList(growable: false);
    final hidden = groups.length - shown.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title.toUpperCase(),
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.6,
            color: Theme.of(context).textTheme.bodySmall?.color,
          ),
        ),
        for (final group in shown)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${group.label} · ${group.count}',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                ),
                Text(
                  group.estimateUsd > 0 ? formatUsd(group.estimateUsd) : '—',
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        if (hidden > 0)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'Ще $hidden',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
      ],
    );
  }
}

class _CollectionTile extends StatelessWidget {
  const _CollectionTile({required this.itemId});

  final String itemId;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    CollectionItem? item;
    for (final entry in state.items) {
      if (entry.id == itemId) {
        item = entry;
        break;
      }
    }
    if (item == null) return const SizedBox.shrink();
    final found = item;
    final coin = state.coinFor(found);
    if (coin == null) return const SizedBox.shrink();

    final meta = found.subject == ScanSubject.artifact
        ? [
            'Предмет',
            if (found.weightG > 0) formatWeight(found.weightG),
            if (found.lengthMm > 0) formatDiameter(found.lengthMm),
            if (PieceForm.fromStorage(found.pieceForm) != null)
              PieceForm.fromStorage(found.pieceForm)!.label,
          ].join(' · ')
        : [
            coin.dateLabel,
            formatWeight(found.weightG),
            if (found.grade != null) found.grade!.code,
          ].join(' · ');

    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => CollectionItemScreen(itemId: found.id),
        ),
      ),
      child: AppCard(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Builder(
              builder: (context) {
                final photos = collectionPhotos(found);
                final avatar = CoinAvatar(
                  coin: coin,
                  size: 52,
                  imagePath: found.obversePath,
                );
                if (photos.isEmpty) return avatar;
                return GestureDetector(
                  onTap: () => openCoinGallery(context, photos: photos),
                  child: avatar,
                );
              },
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    coin.name,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    meta,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    found.purchasePriceUsd != null
                        ? 'Куплено: ${formatUsd(found.purchasePriceUsd!)}'
                        : coin.estimateHigh > 0
                            ? formatRange(coin.estimateLow, coin.estimateHigh)
                            : 'Оцінки немає — додайте свої лоти',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.bronzeDark,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, size: 20),
          ],
        ),
      ),
    );
  }
}

class _AppraisalProgress {
  const _AppraisalProgress({
    required this.done,
    required this.total,
    required this.currentName,
    this.stopping = false,
  });

  final int done;
  final int total;
  final String currentName;
  final bool stopping;
}
