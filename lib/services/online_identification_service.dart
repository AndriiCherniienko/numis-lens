import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import '../ai/ai_chat_client.dart';
import '../ai/ai_provider_exception.dart';
import '../ai/coin_image_encoder.dart';
import '../ai/model_json.dart';
import '../ai/online_ai_config.dart';
import '../ai/prompts.dart';
import '../utils/json_readers.dart';

export '../ai/ai_provider_exception.dart';
export '../ai/online_ai_config.dart';

class OnlineCoinGuess {
  const OnlineCoinGuess({
    required this.name,
    required this.country,
    required this.denomination,
    required this.year,
    required this.confidence,
    required this.notes,
    this.mint = '',
    this.metal = '',
    this.catalogRef = '',
    this.obverse = '',
    this.reverse = '',
  });

  final String name;
  final String country;
  final String denomination;
  final String year;
  final double confidence;
  final String notes;
  final String mint;
  final String metal;
  final String catalogRef;
  final String obverse;
  final String reverse;

  String get subtitle {
    final parts = [country, denomination, year]
        .where((part) => part.trim().isNotEmpty)
        .toList();
    return parts.join(' · ');
  }
}

class OnlineIdentificationResult {
  const OnlineIdentificationResult({
    required this.candidates,
    required this.uncertain,
  });

  final List<OnlineCoinGuess> candidates;
  final bool uncertain;
}

class OnlineIdentificationService {
  OnlineIdentificationService(this._chat);

  final AiChatClient _chat;

  Future<OnlineIdentificationResult> identify({
    required OnlineAiConfig config,
    required List<String> imagePaths,
    double? weightG,
    double? diameterMm,
    String? metalLabel,
    String? legend,
  }) async {
    final existing =
        imagePaths.where((path) => File(path).existsSync()).toList();
    if (existing.isEmpty) {
      throw const OnlineIdentificationException(
        'Немає фото монети для онлайн-розпізнавання',
      );
    }

    final List<String> imageUrls;
    try {
      imageUrls = await Isolate.run(
        () => encodeCoinImages(existing),
      ).timeout(const Duration(seconds: 30));
    } on TimeoutException {
      throw const OnlineIdentificationException(
        'Підготовка фото тривала занадто довго. Спробуйте ще раз.',
      );
    }

    final metrics = <String>[];
    if (weightG != null) metrics.add('вага ${weightG.toStringAsFixed(2)} г');
    if (diameterMm != null) {
      metrics.add('діаметр ${diameterMm.toStringAsFixed(1)} мм');
    }
    if (metalLabel != null && metalLabel.trim().isNotEmpty) {
      metrics.add('метал: $metalLabel');
    }
    if (legend != null && legend.trim().isNotEmpty) {
      metrics.add('легенда з фото: ${legend.trim()}');
    }
    final userText = metrics.isEmpty
        ? 'Визнач монету на фото.'
        : 'Визнач монету на фото. Виміри користувача (підказка): ${metrics.join(', ')}.';

    final content = await _chat.complete(
      config: config,
      systemPrompt: identificationSystemPrompt,
      userContent: [
        {'type': 'text', 'text': userText},
        for (final url in imageUrls)
          {
            'type': 'image_url',
            'image_url': {'url': url},
          },
      ],
    );
    return parseOnlineIdentification(content);
  }
}

/// Parses the model's textual reply. Exposed for tests.
OnlineIdentificationResult parseOnlineIdentification(String raw) {
  final decoded = decodeModelPayload(raw);
  Map<String, dynamic>? payload;
  if (decoded is Map) {
    payload = Map<String, dynamic>.from(decoded);
  } else if (decoded is List && decoded.isNotEmpty) {
    payload = {'candidates': decoded};
  }
  if (payload == null) {
    throw const OnlineIdentificationException(
      'Неочікуваний формат відповіді моделі',
    );
  }

  final rawCandidates = payload['candidates'];
  final list = rawCandidates is List
      ? rawCandidates
      : payload.containsKey('name')
          ? [payload]
          : const <dynamic>[];

  final candidates = <OnlineCoinGuess>[];
  for (final entry in list.take(3)) {
    if (entry is! Map) continue;
    final json = Map<String, dynamic>.from(entry);
    final name = readText(json['name']);
    if (name.isEmpty) continue;
    candidates.add(
      OnlineCoinGuess(
        name: name,
        country: readText(json['country']),
        denomination: readText(json['denomination']),
        year: readText(json['year']),
        confidence: readUnitInterval(json['confidence']),
        notes: readText(json['notes']),
        mint: readText(json['mint']),
        metal: readText(json['metal']),
        catalogRef: readText(json['catalogRef']),
        obverse: readText(json['obverse']),
        reverse: readText(json['reverse']),
      ),
    );
  }

  if (candidates.isEmpty) {
    throw const OnlineIdentificationException(
      'Модель не знайшла схожих монет',
    );
  }

  return OnlineIdentificationResult(
    candidates: candidates,
    uncertain: payload['uncertain'] == true ||
        candidates.every((candidate) => candidate.confidence < 0.35),
  );
}
