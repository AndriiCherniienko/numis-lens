import '../models/coin_dossier.dart';
import '../models/coin_metal.dart';
import '../models/coin_type.dart';
import 'online_identification_service.dart';

/// Stable local id for a coin that exists only in the AI result. Keeping it
/// deterministic lets the user's own lots stick to the same coin across scans.
String onlineCoinId(OnlineCoinGuess guess) {
  final key = '${guess.name}|${guess.denomination}|${guess.year}'
      .toLowerCase()
      .replaceAll('ё', 'е')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  var hash = 0x811c9dc5;
  for (final code in key.codeUnits) {
    hash ^= code;
    hash = (hash * 0x01000193) & 0xFFFFFFFF;
  }
  return 'ai-${hash.toRadixString(16).padLeft(8, '0')}';
}

/// Builds a local coin from an AI result. Market quotes stay on the dossier
/// and are not mixed into the user's sale median.
CoinType buildOnlineCoinType({
  required OnlineCoinGuess guess,
  required CoinMetal metal,
  required double weightG,
  required double diameterMm,
  CoinDossier? dossier,
}) {
  final trusted = dossier == null || dossier.supportsIdentification;
  final low = trusted ? dossier?.valueLowUsd ?? 0 : 0;
  final high = trusted ? dossier?.valueHighUsd ?? 0 : 0;
  return CoinType(
    id: onlineCoinId(guess),
    name: guess.name,
    ruler: _text(dossier?.ruler, guess.country),
    denomination: _dash(dossier?.denomination, guess.denomination),
    mint: _dash(dossier?.mint, guess.mint),
    dateLabel: _dash(dossier?.dateLabel, guess.year),
    metal: metal,
    weightG: weightG,
    diameterMm: diameterMm,
    reference: _text(dossier?.catalogRef, guess.catalogRef),
    obverse: _dash(
      dossier?.obverse,
      guess.obverse.isNotEmpty ? guess.obverse : guess.notes,
    ),
    reverse: _dash(dossier?.reverse, guess.reverse),
    estimateLow: low,
    estimateHigh: high < low ? low : high,
    comps: const [],
  );
}

String _text(String? primary, String fallback) {
  final first = primary?.trim() ?? '';
  if (first.isNotEmpty) return first;
  return fallback.trim();
}

String _dash(String? primary, String fallback) {
  final value = _text(primary, fallback);
  return value.isEmpty ? '—' : value;
}
