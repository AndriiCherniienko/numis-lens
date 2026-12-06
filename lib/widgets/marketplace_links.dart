import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/marketplace_links.dart';
import 'app_card.dart';

class MarketplaceLinks extends StatelessWidget {
  const MarketplaceLinks({
    super.key,
    required this.name,
    this.year = '',
    this.country = '',
    this.compact = false,
    this.coins = true,
  });

  final String name;
  final String year;
  final String country;
  final bool compact;
  final bool coins;

  @override
  Widget build(BuildContext context) {
    final query = marketplaceQuery(name: name, year: year, country: country);
    final links = marketplaceLinks(query, coins: coins);
    if (links.isEmpty) return const SizedBox.shrink();

    final chips = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final link in links)
          ActionChip(
            avatar: const Icon(Icons.open_in_new, size: 16),
            label: Text(link.label),
            onPressed: () => _open(context, link.url),
          ),
      ],
    );
    if (compact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Перевірити живі лоти',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          chips,
        ],
      );
    }

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Живі лоти',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            'Пошук «$query» на майданчику. Це поточні сторінки сайтів, не ціна з цього застосунку.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 10),
          chips,
        ],
      ),
    );
  }

  Future<void> _open(BuildContext context, Uri url) async {
    try {
      final opened = await launchUrl(url, mode: LaunchMode.externalApplication);
      if (!opened && context.mounted) {
        _failed(context);
      }
    } catch (_) {
      if (context.mounted) _failed(context);
    }
  }

  void _failed(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Не вдалося відкрити майданчик')),
    );
  }
}
