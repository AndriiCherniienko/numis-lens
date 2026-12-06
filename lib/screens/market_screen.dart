import 'package:flutter/material.dart';

import '../data/seed_data.dart';
import '../models/coin_metal.dart';
import '../models/coin_type.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/app_card.dart';
import '../widgets/coin_avatar.dart';
import 'coin_detail_screen.dart';

enum _SortMode { name, priceLow, priceHigh }

class MarketScreen extends StatefulWidget {
  const MarketScreen({super.key});

  @override
  State<MarketScreen> createState() => _MarketScreenState();
}

class _MarketScreenState extends State<MarketScreen> {
  final _searchController = TextEditingController();
  String _query = '';
  String _metal = 'all';
  bool _favoritesOnly = false;
  _SortMode _sort = _SortMode.name;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<CoinType> _filtered(AppState state) {
    final query = _query.trim().toLowerCase();
    var coins = catalog.where((coin) {
      if (query.isNotEmpty && !coin.searchText.contains(query)) return false;
      if (_metal != 'all' && coin.metal.name != _metal) return false;
      if (_favoritesOnly && !state.isFavorite(coin.id)) return false;
      return true;
    }).toList();

    switch (_sort) {
      case _SortMode.name:
        coins.sort((a, b) => a.name.compareTo(b.name));
      case _SortMode.priceLow:
        coins.sort((a, b) => a.estimateMid.compareTo(b.estimateMid));
      case _SortMode.priceHigh:
        coins.sort((a, b) => b.estimateMid.compareTo(a.estimateMid));
    }
    return coins;
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final coins = _filtered(state);

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 10, 0),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Ринок',
                    style:
                        TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: AppColors.bronze.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${catalog.length} типів',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.bronzeDark,
                    ),
                  ),
                ),
                PopupMenuButton<_SortMode>(
                  initialValue: _sort,
                  tooltip: 'Сортування',
                  icon: const Icon(Icons.sort, size: 20),
                  onSelected: (value) => setState(() => _sort = value),
                  itemBuilder: (context) => const [
                    PopupMenuItem(
                      value: _SortMode.name,
                      child: Text('За назвою'),
                    ),
                    PopupMenuItem(
                      value: _SortMode.priceLow,
                      child: Text('Спочатку дешевші'),
                    ),
                    PopupMenuItem(
                      value: _SortMode.priceHigh,
                      child: Text('Спочатку дорожчі'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
            child: TextField(
              controller: _searchController,
              onChanged: (value) => setState(() => _query = value),
              decoration: InputDecoration(
                hintText: 'Пошук: Caesar, сова, Рим, denarius…',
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
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
            child: Row(
              children: [
                _Pill(
                  label: 'Усі',
                  selected: _metal == 'all' && !_favoritesOnly,
                  onTap: () => setState(() {
                    _metal = 'all';
                    _favoritesOnly = false;
                  }),
                ),
                for (final metal in CoinMetal.values)
                  _Pill(
                    label: '${metal.shortLabel} · ${metal.label}',
                    selected: _metal == metal.name,
                    onTap: () => setState(() {
                      _metal = metal.name;
                      _favoritesOnly = false;
                    }),
                  ),
                _Pill(
                  label: 'Обране',
                  icon: Icons.favorite,
                  selected: _favoritesOnly,
                  onTap: () => setState(() => _favoritesOnly = !_favoritesOnly),
                ),
              ],
            ),
          ),
          Expanded(
            child: coins.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _favoritesOnly
                                ? Icons.favorite_border
                                : Icons.search_off,
                            size: 34,
                            color: AppColors.bronze.withValues(alpha: 0.7),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            _favoritesOnly
                                ? 'В обраному поки нічого немає. Натисніть ♥ на картці монети.'
                                : 'Нічого не знайдено',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
                    itemCount: coins.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final coin = coins[index];
                      return _CatalogTile(coin: coin);
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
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
          child: Row(
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 13,
                  color: selected ? AppColors.bronzeDark : AppColors.muted,
                ),
                const SizedBox(width: 5),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: selected
                      ? AppColors.bronzeDark
                      : Theme.of(context).textTheme.bodySmall?.color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CatalogTile extends StatelessWidget {
  const _CatalogTile({required this.coin});

  final CoinType coin;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final favorite = state.isFavorite(coin.id);

    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => CoinDetailScreen(coin: coin)),
      ),
      child: AppCard(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            CoinAvatar(coin: coin, size: 52),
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
                    '${coin.dateLabel} · ${coin.mint}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    formatRange(coin.p25Sold, coin.p75Sold),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.bronzeDark,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip:
                  favorite ? 'Прибрати з обраного' : 'Додати в обране',
              visualDensity: VisualDensity.compact,
              onPressed: () => state.toggleFavorite(coin.id),
              icon: Icon(
                favorite ? Icons.favorite : Icons.favorite_border,
                size: 20,
                color: favorite ? AppColors.alert : AppColors.muted,
              ),
            ),
            const Icon(Icons.chevron_right, size: 20),
          ],
        ),
      ),
    );
  }
}
