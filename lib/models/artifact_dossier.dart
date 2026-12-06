import 'dart:convert';

import '../utils/json_readers.dart';
import 'scan_subject.dart';

/// First-pass description of a non-coin object.
class ArtifactGuess {
  const ArtifactGuess({
    required this.name,
    required this.category,
    required this.material,
    required this.period,
    required this.condition,
    required this.confidence,
    required this.notes,
  });

  final String name;
  final String category;
  final String material;
  final String period;

  /// intact, fragment, or unknown.
  final String condition;
  final double confidence;
  final String notes;

  String get subtitle {
    final parts = [category, period]
        .where((part) => part.trim().isNotEmpty)
        .toList(growable: false);
    return parts.join(' · ');
  }
}

class ArtifactIdentificationResult {
  const ArtifactIdentificationResult({
    required this.candidates,
    required this.uncertain,
  });

  final List<ArtifactGuess> candidates;
  final bool uncertain;
}

/// Portrait of one non-coin object. Prices stay empty unless the band is honest.
class ArtifactDossier {
  const ArtifactDossier({
    required this.supportsDescription,
    required this.name,
    required this.category,
    required this.material,
    required this.period,
    required this.condition,
    required this.markings,
    required this.summary,
    required this.valueLowUsd,
    required this.valueHighUsd,
    required this.valueConfidence,
    required this.valueReason,
    required this.reliableValue,
    required this.caveats,
  });

  final bool supportsDescription;
  final String name;
  final String category;
  final String material;
  final String period;
  final String condition;
  final String markings;
  final String summary;
  final int valueLowUsd;
  final int valueHighUsd;
  final double valueConfidence;
  final String valueReason;
  final bool reliableValue;
  final List<String> caveats;

  bool get hasPrice =>
      supportsDescription &&
      reliableValue &&
      valueHighUsd > 0 &&
      valueLowUsd >= 0;

  int get valueMidUsd => ((valueLowUsd + valueHighUsd) / 2).round();

  PieceForm? get pieceForm => PieceForm.fromStorage(condition);

  String get conditionLabel => pieceForm?.label ?? 'Невідомо';

  String encode() => jsonEncode(toJson());

  Map<String, dynamic> toJson() => {
        'kind': 'artifact',
        'supportsDescription': supportsDescription,
        'name': name,
        'category': category,
        'material': material,
        'period': period,
        'condition': condition,
        'markings': markings,
        'summary': summary,
        'valueLowUsd': hasPrice ? valueLowUsd : 0,
        'valueHighUsd': hasPrice ? valueHighUsd : 0,
        'valueConfidence': valueConfidence,
        'valueReason': valueReason,
        'reliableValue': hasPrice,
        'caveats': caveats,
      };

  static ArtifactDossier? tryDecode(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final json = Map<String, dynamic>.from(decoded);
      if (json['kind'] != 'artifact') return null;
      final dossier = ArtifactDossier.fromJson(json);
      if (dossier.summary.isEmpty && dossier.name.isEmpty) return null;
      return dossier;
    } catch (_) {
      return null;
    }
  }

  factory ArtifactDossier.fromJson(Map<String, dynamic> json) {
    final supports = readBool(
      json['supportsDescription'] ?? json['supportsIdentification'],
      fallback: true,
    );
    var reliable = readBool(json['reliableValue'], fallback: false);
    var low = (readMoney(json['valueLowUsd'] ?? json['valueLow']) ?? 0).round();
    var high =
        (readMoney(json['valueHighUsd'] ?? json['valueHigh']) ?? 0).round();
    if (high > 0 && low > high) {
      final swap = low;
      low = high;
      high = swap;
    }
    if (!supports || !reliable || high <= 0) {
      reliable = false;
      low = 0;
      high = 0;
    }
    final condition = _condition(readFirst(json, ['condition', 'form']));
    return ArtifactDossier(
      supportsDescription: supports,
      name: clipText(readFirst(json, ['name', 'title']), 80),
      category: clipText(readFirst(json, ['category', 'type']), 60),
      material: clipText(readFirst(json, ['material', 'composition']), 80),
      period: clipText(readFirst(json, ['period', 'dateLabel', 'date']), 60),
      condition: condition,
      markings: clipText(readFirst(json, ['markings', 'hallmark']), 180),
      summary: clipText(readFirst(json, ['summary', 'overview']), 500),
      valueLowUsd: low,
      valueHighUsd: high,
      valueConfidence: readUnitInterval(json['valueConfidence']),
      valueReason: clipText(readFirst(json, ['valueReason']), 280),
      reliableValue: reliable,
      caveats: _caveats(json['caveats'] ?? json['warnings']),
    );
  }
}

String _condition(String raw) {
  final parsed = PieceForm.fromStorage(raw);
  if (parsed != null) return parsed.name;
  return 'unknown';
}

List<String> _caveats(Object? raw) {
  if (raw is! List) return const [];
  return raw
      .map(readText)
      .where((line) => line.isNotEmpty)
      .map((line) => clipText(line, 180))
      .take(4)
      .toList(growable: false);
}
