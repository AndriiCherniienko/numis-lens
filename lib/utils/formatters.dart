import 'package:intl/intl.dart';

final NumberFormat _usd = NumberFormat.currency(
  locale: 'en_US',
  symbol: r'$',
  decimalDigits: 0,
);

final NumberFormat _oneDecimal = NumberFormat('0.0');
final NumberFormat _count = NumberFormat.decimalPattern('uk');
final NumberFormat _uah = NumberFormat.currency(
  locale: 'uk',
  symbol: 'грн',
  decimalDigits: 0,
);

String formatUsd(num value) => _usd.format(value);

String formatRange(num low, num high) =>
    '${formatUsd(low)} – ${formatUsd(high)}';

String formatDate(DateTime date) => DateFormat('dd.MM.yy').format(date);

String formatCount(int value) => _count.format(value);

String formatUah(num value) => _uah.format(value);

/// Second line under a dollar amount. Null when the user has not set a rate.
String? uahFor(num usd, double? uahPerUsd) {
  if (uahPerUsd == null || uahPerUsd <= 0) return null;
  return formatUah(usd * uahPerUsd);
}

String? uahRangeFor(num low, num high, double? uahPerUsd) {
  if (uahPerUsd == null || uahPerUsd <= 0) return null;
  return '${formatUah(low * uahPerUsd)} – ${formatUah(high * uahPerUsd)}';
}

String formatWeight(num value) =>
    value <= 0 ? 'не виміряно' : '${_oneDecimal.format(value)} г';

String formatDiameter(num value) =>
    value <= 0 ? 'не виміряно' : '${_oneDecimal.format(value)} мм';
