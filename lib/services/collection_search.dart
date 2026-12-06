import '../models/artifact_dossier.dart';
import '../models/coin_metal.dart';
import '../models/scan_subject.dart';
import '../models/coin_type.dart';
import '../models/collection_item.dart';

/// Every word of [query] must appear in the coin name, date, metal or notes.
bool collectionItemMatches({
  required CollectionItem item,
  required CoinType? coin,
  required String query,
}) {
  final words = query
      .toLowerCase()
      .trim()
      .split(RegExp(r'\s+'))
      .where((word) => word.isNotEmpty);
  if (words.isEmpty) return true;
  final haystack = [
    coin?.searchText ?? '',
    coin?.metal.label.toLowerCase() ?? '',
    item.note?.toLowerCase() ?? '',
    item.legend?.toLowerCase() ?? '',
    item.customName?.toLowerCase() ?? '',
    item.customCountry?.toLowerCase() ?? '',
    item.customYear?.toLowerCase() ?? '',
    item.setName?.toLowerCase() ?? '',
    item.seller?.toLowerCase() ?? '',
    if (item.subject == ScanSubject.artifact) 'предмет',
    PieceForm.fromStorage(item.pieceForm)?.label.toLowerCase() ?? '',
    ArtifactDossier.tryDecode(item.dossierJson)?.material.toLowerCase() ?? '',
  ].join(' ');
  return words.every(haystack.contains);
}
