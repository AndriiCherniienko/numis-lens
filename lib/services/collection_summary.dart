class CollectionGroup {
  const CollectionGroup({
    required this.label,
    required this.count,
    required this.estimateUsd,
  });

  final String label;
  final int count;
  final int estimateUsd;
}

class CollectionSummary {
  const CollectionSummary({required this.countries, required this.metals});

  final List<CollectionGroup> countries;
  final List<CollectionGroup> metals;
}

class CollectionSummaryRow {
  const CollectionSummaryRow({
    required this.country,
    required this.metal,
    required this.estimateUsd,
  });

  final String country;
  final String metal;
  final double estimateUsd;
}

/// Groups a collection by issuer and metal. Estimates are rounded per group.
CollectionSummary summarizeCollection(Iterable<CollectionSummaryRow> rows) {
  return CollectionSummary(
    countries: _groups(rows, (row) {
      final country = row.country.trim();
      return country.isEmpty || country == '—' ? 'Без країни' : country;
    }),
    metals: _groups(rows, (row) {
      final metal = row.metal.trim();
      return metal.isEmpty ? 'Без металу' : metal;
    }),
  );
}

List<CollectionGroup> _groups(
  Iterable<CollectionSummaryRow> rows,
  String Function(CollectionSummaryRow row) labelOf,
) {
  final counts = <String, int>{};
  final estimates = <String, double>{};
  for (final row in rows) {
    final label = labelOf(row);
    counts[label] = (counts[label] ?? 0) + 1;
    estimates[label] = (estimates[label] ?? 0) + row.estimateUsd;
  }
  final groups = [
    for (final label in counts.keys)
      CollectionGroup(
        label: label,
        count: counts[label]!,
        estimateUsd: (estimates[label] ?? 0).round(),
      ),
  ]..sort((a, b) {
      final byValue = b.estimateUsd.compareTo(a.estimateUsd);
      if (byValue != 0) return byValue;
      final byCount = b.count.compareTo(a.count);
      if (byCount != 0) return byCount;
      return a.label.compareTo(b.label);
    });
  return groups;
}
