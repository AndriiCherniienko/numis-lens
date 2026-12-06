/// Lenient readers for model JSON, where numbers often arrive as strings.
String readText(Object? value) {
  if (value == null) return '';
  if (value is String) return value.trim();
  if (value is num || value is bool) return value.toString();
  if (value is List) {
    return value.map(readText).where((part) => part.isNotEmpty).join(', ');
  }
  return value.toString().trim();
}

String readFirst(Map<String, dynamic> json, List<String> keys) {
  for (final key in keys) {
    final text = readText(json[key]);
    if (text.isNotEmpty) return text;
  }
  return '';
}

String clipText(String value, int max) {
  final text = value.trim();
  if (text.length <= max) return text;
  return '${text.substring(0, max).trim()}…';
}

double readUnitInterval(Object? value) {
  if (value is num) {
    final parsed = value.toDouble();
    if (parsed.isNaN) return 0;
    return parsed.clamp(0.0, 1.0);
  }
  if (value is String) {
    final text = value.trim();
    final hasPercent = text.contains('%');
    final normalized = text.replaceAll('%', '').replaceAll(',', '.').trim();
    final parsed = double.tryParse(normalized);
    if (parsed == null || parsed.isNaN) return 0;
    final result = hasPercent ? parsed / 100 : parsed;
    return result.clamp(0.0, 1.0);
  }
  return 0;
}

double? readMoney(Object? value) {
  if (value == null) return null;
  if (value is num) return _positive(value.toDouble());
  if (value is! String) return null;

  var text = value.trim().replaceAll(' ', '').replaceAll("'", '');
  text = text.replaceAll(RegExp(r'[^0-9,.\-]'), '');
  if (text.isEmpty) return null;
  if (text.contains(',') && text.contains('.')) {
    if (text.indexOf(',') < text.indexOf('.')) {
      text = text.replaceAll(',', '');
    } else {
      text = text.replaceAll('.', '').replaceAll(',', '.');
    }
  } else if (text.contains(',')) {
    text = text.replaceAll(',', '.');
  }
  return _positive(double.tryParse(text) ?? double.nan);
}

double? readDecimal(Object? value) {
  final money = readMoney(value);
  if (money != null) return money;
  if (value is num) {
    final parsed = value.toDouble();
    if (parsed.isNaN || parsed <= 0) return null;
    return parsed;
  }
  return null;
}

bool readBool(Object? value, {required bool fallback}) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value is String) {
    final text = value.trim().toLowerCase();
    if (text == 'true' || text == 'yes' || text == 'так' || text == '1') {
      return true;
    }
    if (text == 'false' || text == 'no' || text == 'ні' || text == '0') {
      return false;
    }
  }
  return fallback;
}

double? _positive(double value) {
  if (value.isNaN || value <= 0 || value > 10000000) return null;
  return value;
}
