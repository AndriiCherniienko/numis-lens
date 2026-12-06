import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import '../ai/ai_chat_client.dart';
import '../ai/coin_image_encoder.dart';
import '../ai/model_json.dart';
import '../ai/prompts.dart';
import '../models/coin_dossier.dart';
import 'online_identification_service.dart';

/// Second pass: full portrait, fact check, rarity and market bands.
class CoinDossierService {
  CoinDossierService(this._chat);

  final AiChatClient _chat;

  Future<CoinDossier> research({
    required OnlineAiConfig config,
    required OnlineCoinGuess guess,
    required double weightG,
    required double diameterMm,
    required String metalLabel,
    String? legend,
    List<String> imagePaths = const [],
  }) async {
    final existing =
        imagePaths.where((path) => File(path).existsSync()).toList();
    final List<String> imageUrls;
    if (existing.isEmpty) {
      imageUrls = const [];
    } else {
      try {
        imageUrls = await Isolate.run(
          () => encodeCoinImages(existing),
        ).timeout(const Duration(seconds: 30));
      } on TimeoutException {
        throw const OnlineIdentificationException(
          'Підготовка фото тривала занадто довго. Спробуйте ще раз.',
        );
      }
    }

    final brief = _brief(
      guess: guess,
      weightG: weightG,
      diameterMm: diameterMm,
      metalLabel: metalLabel,
      legend: legend,
    );
    final userContent = imageUrls.isEmpty
        ? brief
        : [
            {'type': 'text', 'text': brief},
            for (final url in imageUrls)
              {
                'type': 'image_url',
                'image_url': {'url': url},
              },
          ];

    final content = await _chat.complete(
      config: config,
      systemPrompt: dossierSystemPrompt,
      userContent: userContent,
      temperature: 0.2,
      timeout: const Duration(seconds: 90),
    );
    return parseCoinDossier(content);
  }

  String _brief({
    required OnlineCoinGuess guess,
    required double weightG,
    required double diameterMm,
    required String metalLabel,
    String? legend,
  }) {
    final buffer = StringBuffer()
      ..writeln('Кандидат першого проходу (його треба перевірити, не повторювати):')
      ..writeln('назва: ${guess.name}')
      ..writeln('країна/емітент: ${guess.country}')
      ..writeln('номінал: ${guess.denomination}')
      ..writeln('дата: ${guess.year}')
      ..writeln('двір: ${guess.mint}')
      ..writeln('метал з першого проходу: ${guess.metal}')
      ..writeln('каталог: ${guess.catalogRef}')
      ..writeln('аверс: ${guess.obverse}')
      ..writeln('реверс: ${guess.reverse}')
      ..writeln('нотатки: ${guess.notes}');
    final parts = <String>[
      if (weightG > 0) 'вага ${weightG.toStringAsFixed(2)} г',
      if (diameterMm > 0) 'діаметр ${diameterMm.toStringAsFixed(1)} мм',
      if (metalLabel.trim().isNotEmpty) 'метал: $metalLabel',
    ];
    if (parts.isEmpty) {
      buffer.writeln(
        'Вимірів і фото екземпляра немає. Не підставляй нульову вагу. '
        'Дай типовий ціновий діапазон типу, а не оцінку конкретного примірника.',
      );
    } else {
      buffer.writeln('Виміри користувача: ${parts.join(', ')}.');
      if (weightG <= 0 || diameterMm <= 0) {
        buffer.writeln('Пропущений вимір невідомий. Не підставляй нуль.');
      }
    }
    final legendText = legend?.trim() ?? '';
    if (legendText.isNotEmpty) {
      buffer.writeln('Легенда, яку прочитав користувач: $legendText');
    }
    buffer.writeln(
      'Звір фото з кандидатом. Збери паспорт, рідкісність, унікальність '
      'і орієнтири ринків збуту.',
    );
    return buffer.toString();
  }
}

/// Parses a research reply. Exposed for tests.
CoinDossier parseCoinDossier(String raw) {
  final decoded = decodeModelPayload(raw);
  if (decoded is! Map) {
    throw const OnlineIdentificationException('Неочікуваний формат досьє');
  }
  final dossier = CoinDossier.fromJson(Map<String, dynamic>.from(decoded));
  if (dossier.summary.isEmpty) {
    throw const OnlineIdentificationException('Модель не зібрала досьє монети');
  }
  return dossier;
}
