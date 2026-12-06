import '../models/collection_item.dart';

/// Owned specimens with the same name and year. A second piece can still be saved.
List<CollectionItem> matchingSpecimens({
  required Iterable<CollectionItem> items,
  required String name,
  required String year,
}) {
  final wantedName = _key(name);
  final wantedYear = _key(year);
  if (wantedName.isEmpty || wantedYear.isEmpty) return const [];
  return items
      .where(
        (item) =>
            _key(item.customName) == wantedName &&
            _key(item.customYear) == wantedYear,
      )
      .toList(growable: false);
}

String _key(String? value) {
  return (value ?? '').trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
}
