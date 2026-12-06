import '../models/coin_dossier.dart';
import '../models/wanted_coin.dart';
import 'coin_lookup.dart';
import 'online_identification_service.dart';

/// Typical price band for a wanted type. There is no specimen photo.
Future<CoinDossier> quoteWantedCoin({
  required CoinLookup lookup,
  required OnlineAiConfig config,
  required WantedCoin want,
}) {
  final notes = [
    if (want.grade != null) 'Бажаний стан: ${want.grade!.fullLabel}',
    if (want.note.trim().isNotEmpty) want.note.trim(),
    'Це пошук типу, не огляд монети в руках.',
  ].join('\n');
  return lookup.research(
    config: config,
    guess: OnlineCoinGuess(
      name: want.name,
      country: want.country,
      denomination: '',
      year: want.year,
      confidence: 0,
      notes: notes,
    ),
    weightG: 0,
    diameterMm: 0,
    metalLabel: '',
    imagePaths: const [],
  );
}

/// Band for the wanted grade when the dossier has one, otherwise the overall band.
({int low, int high})? wantedPriceBand(WantedCoin want, CoinDossier dossier) {
  if (!dossier.supportsIdentification) return null;
  final grade = want.grade;
  final band = grade == null ? null : dossier.gradeBandFor(grade);
  final low = band?.lowUsd ?? dossier.valueLowUsd;
  final high = band?.highUsd ?? dossier.valueHighUsd;
  if (high <= 0) return null;
  return (low: low, high: high < low ? low : high);
}
