class MarketplaceLink {
  const MarketplaceLink({required this.label, required this.url});

  final String label;
  final Uri url;
}

/// Search text for live marketplace pages. Skips empty placeholders.
String marketplaceQuery({
  required String name,
  String year = '',
  String country = '',
}) {
  final parts = <String>[];
  for (final raw in [name, year, country]) {
    final text = raw.trim();
    if (text.isEmpty ||
        text == '—' ||
        text == 'Монета без назви' ||
        text == 'Предмет без назви') {
      continue;
    }
    final already = parts.join(' ').toLowerCase();
    if (already.contains(text.toLowerCase())) continue;
    parts.add(text);
  }
  return parts.join(' ');
}

/// Opens a prefilled search. These are the sites themselves, not app prices.
List<MarketplaceLink> marketplaceLinks(String query, {bool coins = true}) {
  final text = query.trim();
  if (text.isEmpty) return const [];
  final violity = MarketplaceLink(
    label: 'Violity',
    url: Uri.https('violity.com', '/ua/search/result', {'query': text}),
  );
  if (!coins) {
    return [
      violity,
      MarketplaceLink(
        label: 'eBay',
        url: Uri.https('www.ebay.com', '/sch/i.html', {'_nkw': text}),
      ),
    ];
  }
  return [
    violity,
    MarketplaceLink(
      label: 'eBay',
      url: Uri.https('www.ebay.com', '/sch/i.html', {
        '_nkw': text,
        '_sacat': '11116',
      }),
    ),
    MarketplaceLink(
      label: 'NumisBids',
      url: Uri.https('www.numisbids.com', '/n.php', {
        'p': 'search',
        'search': text,
      }),
    ),
  ];
}
