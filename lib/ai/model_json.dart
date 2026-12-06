import 'dart:convert';

import 'ai_provider_exception.dart';

/// Pulls the first JSON object or array out of a model reply, including
/// replies wrapped in markdown fences.
Object decodeModelPayload(String raw) {
  var text = raw.trim();
  if (text.isEmpty) {
    throw const OnlineIdentificationException('Порожня відповідь моделі');
  }
  if (text.startsWith('```')) {
    final lineBreak = text.indexOf('\n');
    if (lineBreak != -1) text = text.substring(lineBreak + 1);
    if (text.endsWith('```')) text = text.substring(0, text.length - 3);
    text = text.trim();
  }

  final objectAt = text.indexOf('{');
  final arrayAt = text.indexOf('[');
  final start = objectAt == -1
      ? arrayAt
      : arrayAt == -1
          ? objectAt
          : (objectAt < arrayAt ? objectAt : arrayAt);
  if (start == -1) {
    throw const OnlineIdentificationException(
      'Модель не повернула JSON',
    );
  }
  final end = text.lastIndexOf(text[start] == '[' ? ']' : '}');
  if (end <= start) {
    throw const OnlineIdentificationException(
      'Модель не повернула JSON',
    );
  }

  try {
    return jsonDecode(text.substring(start, end + 1));
  } catch (_) {
    throw const OnlineIdentificationException(
      'Не вдалося розібрати відповідь моделі',
    );
  }
}
