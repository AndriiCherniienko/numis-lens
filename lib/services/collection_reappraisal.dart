import '../models/collection_item.dart';
import '../models/coin_dossier.dart';
import '../models/coin_metal.dart';
import '../models/coin_type.dart';
import '../models/scan_subject.dart';
import 'coin_lookup.dart';
import 'online_identification_service.dart';

/// A saved coin can be appraised again when it has a name the model can check.
bool collectionItemCanReappraise(CollectionItem item) {
  if (item.subject == ScanSubject.artifact) return false;
  return collectionItemAppraisalName(item).isNotEmpty;
}

String collectionItemAppraisalName(CollectionItem item) {
  return item.customName?.trim() ?? '';
}

/// Sends the saved identification, measurements and photos through the
/// research pass again and returns a fresh dossier.
Future<CoinDossier> reappraiseCollectionItem({
  required CoinLookup lookup,
  required OnlineAiConfig config,
  required CollectionItem item,
  required CoinType coin,
}) {
  return lookup.research(
    config: config,
    guess: collectionAppraisalGuess(item, coin),
    weightG: item.weightG,
    diameterMm: item.diameterMm,
    metalLabel: coin.metal.label,
    legend: item.legend,
    imagePaths: [
      if (item.obversePath != null) item.obversePath!,
      if (item.reversePath != null) item.reversePath!,
    ],
  );
}

OnlineCoinGuess collectionAppraisalGuess(CollectionItem item, CoinType coin) {
  final notes = [
    if (item.legend != null && item.legend!.trim().isNotEmpty)
      item.legend!.trim(),
    if (item.note != null && item.note!.trim().isNotEmpty) item.note!.trim(),
  ].join('\n');
  return OnlineCoinGuess(
    name: collectionItemAppraisalName(item),
    country: _plain(item.customCountry ?? coin.ruler),
    denomination: _plain(coin.denomination),
    year: _plain(item.customYear ?? coin.dateLabel),
    confidence: 0,
    notes: notes,
    mint: _plain(coin.mint),
    metal: coin.metal.label,
    catalogRef: _plain(coin.reference),
    obverse: _plain(coin.obverse),
    reverse: _plain(coin.reverse),
  );
}

String _plain(String? value) {
  final text = value?.trim() ?? '';
  return text == '—' ? '' : text;
}
