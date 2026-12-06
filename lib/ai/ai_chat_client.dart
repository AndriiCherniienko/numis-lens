import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'ai_provider_exception.dart';
import 'online_ai_config.dart';

/// OpenAI-compatible chat completion. Knows nothing about coins.
class AiChatClient {
  AiChatClient(this._client);

  final http.Client _client;

  Future<String> complete({
    required OnlineAiConfig config,
    required String systemPrompt,
    required Object userContent,
    double temperature = 0.1,
    Duration timeout = const Duration(seconds: 75),
  }) async {
    if (!config.isReady) {
      throw const OnlineIdentificationException(
        'Онлайн-розпізнавання не налаштоване',
      );
    }

    final uri = Uri.parse(
      '${config.baseUrl.trim().replaceAll(RegExp(r'/+$'), '')}/chat/completions',
    );
    final body = jsonEncode({
      'model': config.model.trim(),
      'temperature': temperature,
      'max_tokens': 4096,
      'messages': [
        {'role': 'system', 'content': systemPrompt},
        {'role': 'user', 'content': userContent},
      ],
    });

    http.Response response;
    try {
      response = await _client
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer ${config.apiKey.trim()}',
            },
            body: body,
          )
          .timeout(timeout);
    } on TimeoutException {
      throw const OnlineIdentificationException(
        'Час очікування вичерпано. Перевірте інтернет і повторіть.',
      );
    } on SocketException {
      throw const OnlineIdentificationException(
        'Немає з’єднання з AI-провайдером. Перевірте інтернет.',
      );
    } on http.ClientException {
      throw const OnlineIdentificationException(
        'Не вдалося з’єднатися з AI-провайдером.',
      );
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw OnlineIdentificationException(
        _httpErrorMessage(response.statusCode, response.body),
      );
    }

    Map<String, dynamic> decoded;
    try {
      decoded = jsonDecode(utf8.decode(response.bodyBytes))
          as Map<String, dynamic>;
    } catch (_) {
      throw const OnlineIdentificationException(
        'Провайдер повернув неочікувану відповідь.',
      );
    }

    final content = _extractContent(decoded);
    if (content == null || content.trim().isEmpty) {
      throw const OnlineIdentificationException(
        'Відповідь не містить результату.',
      );
    }
    return content;
  }

  String _httpErrorMessage(int status, String body) {
    String? detail;
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        final error = decoded['error'];
        if (error is Map<String, dynamic>) {
          detail = error['message']?.toString();
        } else if (error is String) {
          detail = error;
        }
      }
    } catch (_) {}
    if (detail != null && detail.length > 180) {
      detail = '${detail.substring(0, 180)}…';
    }
    final suffix = detail == null || detail.isEmpty ? '' : ' — $detail';
    return switch (status) {
      401 => 'Невірний API-ключ (401)$suffix',
      403 => 'Доступ заборонено (403). Перевірте ключ і права.$suffix',
      404 => 'Base URL або модель не знайдені (404)$suffix',
      429 => 'Перевищено ліміт запитів (429). Спробуйте пізніше.$suffix',
      _ => 'Помилка провайдера (HTTP $status)$suffix',
    };
  }

  String? _extractContent(Map<String, dynamic> decoded) {
    final choices = decoded['choices'];
    if (choices is! List || choices.isEmpty) return null;
    final first = choices.first;
    if (first is! Map<String, dynamic>) return null;
    final message = first['message'];
    if (message is! Map<String, dynamic>) return null;
    final parsed = message['parsed'];
    if (parsed is Map<String, dynamic>) return jsonEncode(parsed);
    final content = message['content'];
    if (content is String) return content;
    if (content is List) {
      final buffer = StringBuffer();
      for (final part in content) {
        if (part is String) {
          buffer.write(part);
        } else if (part is Map<String, dynamic>) {
          final text = part['text'];
          if (text is String) buffer.write(text);
        }
      }
      return buffer.isEmpty ? null : buffer.toString();
    }
    return null;
  }
}
