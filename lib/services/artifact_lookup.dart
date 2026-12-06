import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import '../ai/ai_chat_client.dart';
import '../ai/coin_image_encoder.dart';
import '../ai/model_json.dart';
import '../ai/prompts.dart';
import '../models/artifact_dossier.dart';
import '../models/scan_subject.dart';
import '../utils/json_readers.dart';
import 'online_identification_service.dart';

/// Two AI passes for a non-coin object. Shares the chat client with coin lookup.
class ArtifactLookup {
  ArtifactLookup(this._chat);

  final AiChatClient _chat;

  Future<ArtifactIdentificationResult> identify({
    required OnlineAiConfig config,
    required List<String> imagePaths,
    double weightG = 0,
    double lengthMm = 0,
    String? pieceForm,
    String? legend,
  }) async {
    final existing =
        imagePaths.where((path) => File(path).existsSync()).toList();
    if (existing.isEmpty) {
      throw const OnlineIdentificationException(
        'Немає фото предмета для розпізнавання',
      );
    }
    final imageUrls = await _encode(existing);
    final content = await _chat.complete(
      config: config,
      systemPrompt: artifactIdentificationSystemPrompt,
      userContent: [
        {
          'type': 'text',
          'text': _identifyBrief(
            weightG: weightG,
            lengthMm: lengthMm,
            pieceForm: pieceForm,
            legend: legend,
          ),
        },
        for (final url in imageUrls)
          {
            'type': 'image_url',
            'image_url': {'url': url},
          },
      ],
    );
    return parseArtifactIdentification(content);
  }

  Future<ArtifactDossier> research({
    required OnlineAiConfig config,
    required ArtifactGuess guess,
    required double weightG,
    required double lengthMm,
    String? pieceForm,
    String? legend,
    List<String> imagePaths = const [],
  }) async {
    final existing =
        imagePaths.where((path) => File(path).existsSync()).toList();
    final imageUrls = existing.isEmpty ? const <String>[] : await _encode(existing);
    final brief = _researchBrief(
      guess: guess,
      weightG: weightG,
      lengthMm: lengthMm,
      pieceForm: pieceForm,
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
      systemPrompt: artifactDossierSystemPrompt,
      userContent: userContent,
      temperature: 0.2,
      timeout: const Duration(seconds: 90),
    );
    return parseArtifactDossier(content);
  }

  Future<List<String>> _encode(List<String> paths) async {
    try {
      return await Isolate.run(
        () => encodeCoinImages(paths),
      ).timeout(const Duration(seconds: 30));
    } on TimeoutException {
      throw const OnlineIdentificationException(
        'Підготовка фото тривала занадто довго. Спробуйте ще раз.',
      );
    }
  }
}

String _identifyBrief({
  required double weightG,
  required double lengthMm,
  String? pieceForm,
  String? legend,
}) {
  final buffer = StringBuffer()
    ..writeln(
      'Перше фото — загальний вигляд. Друге, якщо є, — деталь або клеймо. '
      'Не вважай предмет монетою, поки фото явно не показує монету.',
    );
  final parts = _measures(
    weightG: weightG,
    lengthMm: lengthMm,
    pieceForm: pieceForm,
    legend: legend,
  );
  if (parts.isEmpty) {
    buffer.writeln('Вимірів немає. Не підставляй нуль.');
  } else {
    buffer.writeln('Нотатки користувача: ${parts.join(', ')}.');
  }
  return buffer.toString();
}

String _researchBrief({
  required ArtifactGuess guess,
  required double weightG,
  required double lengthMm,
  String? pieceForm,
  String? legend,
}) {
  final buffer = StringBuffer()
    ..writeln('Кандидат першого проходу (його треба перевірити, не повторювати):')
    ..writeln('назва: ${guess.name}')
    ..writeln('категорія: ${guess.category}')
    ..writeln('матеріал: ${guess.material}')
    ..writeln('період: ${guess.period}')
    ..writeln('цілісність з першого проходу: ${guess.condition}')
    ..writeln('нотатки: ${guess.notes}');
  final parts = _measures(
    weightG: weightG,
    lengthMm: lengthMm,
    pieceForm: pieceForm,
    legend: legend,
  );
  if (parts.isEmpty) {
    buffer.writeln('Вимірів немає. Не підставляй нульову вагу чи довжину.');
  } else {
    buffer.writeln('Нотатки користувача: ${parts.join(', ')}.');
  }
  final form = PieceForm.fromStorage(pieceForm);
  if (form != null) {
    buffer.writeln(
      'Користувач уже позначив форму: ${form.label}. Залиш її.',
    );
  }
  buffer.writeln(
    'Опиши предмет. Ціновий орієнтир давай лише якщо він чесний і широкий. '
    'Інакше reliableValue=false і обидві ціни 0.',
  );
  return buffer.toString();
}

List<String> _measures({
  required double weightG,
  required double lengthMm,
  String? pieceForm,
  String? legend,
}) {
  final form = PieceForm.fromStorage(pieceForm);
  return [
    if (weightG > 0) 'вага ${weightG.toStringAsFixed(2)} г',
    if (lengthMm > 0) 'довжина ${lengthMm.toStringAsFixed(1)} мм',
    if (form != null) 'форма: ${form.label}',
    if (legend != null && legend.trim().isNotEmpty)
      'позначки: ${legend.trim()}',
  ];
}

/// Parses the first pass. Exposed for tests.
ArtifactIdentificationResult parseArtifactIdentification(String raw) {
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
  final candidates = <ArtifactGuess>[];
  for (final entry in list.take(3)) {
    if (entry is! Map) continue;
    final json = Map<String, dynamic>.from(entry);
    final name = readText(json['name']);
    if (name.isEmpty) continue;
    candidates.add(
      ArtifactGuess(
        name: clipText(name, 80),
        category: clipText(readText(json['category']), 60),
        material: clipText(readText(json['material']), 80),
        period: clipText(readText(json['period']), 60),
        condition: PieceForm.fromStorage(json['condition'])?.name ?? 'unknown',
        confidence: readUnitInterval(json['confidence']),
        notes: clipText(readText(json['notes']), 200),
      ),
    );
  }
  if (candidates.isEmpty) {
    throw const OnlineIdentificationException(
      'Модель не описала предмет на фото',
    );
  }
  return ArtifactIdentificationResult(
    candidates: candidates,
    uncertain: payload['uncertain'] == true ||
        candidates.every((candidate) => candidate.confidence < 0.35),
  );
}

/// Parses the second pass. Exposed for tests.
ArtifactDossier parseArtifactDossier(String raw) {
  final decoded = decodeModelPayload(raw);
  if (decoded is! Map) {
    throw const OnlineIdentificationException('Неочікуваний формат опису');
  }
  final dossier = ArtifactDossier.fromJson(Map<String, dynamic>.from(decoded));
  if (dossier.summary.isEmpty && dossier.name.isEmpty) {
    throw const OnlineIdentificationException('Модель не зібрала опис предмета');
  }
  return dossier;
}
