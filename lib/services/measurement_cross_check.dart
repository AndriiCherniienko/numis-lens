import 'dart:math' as math;

import '../models/coin_dossier.dart';

/// Compares the user's measurements with catalog norms from the dossier.
/// The model does not do this arithmetic.
class MeasurementCrossCheck {
  static List<FactCheck> assemble({
    required CoinDossier dossier,
    required double weightG,
    required double diameterMm,
    required String metalLabel,
  }) {
    final local = [
      _measure(
        aspect: 'Вага',
        actual: weightG,
        expected: dossier.expectedWeightG,
        unit: 'г',
        toleranceFor: (expected) => math.max(0.45, expected * 0.15),
        digits: 2,
      ),
      _measure(
        aspect: 'Діаметр',
        actual: diameterMm,
        expected: dossier.expectedDiameterMm,
        unit: 'мм',
        toleranceFor: (expected) => math.max(1.2, expected * 0.10),
        digits: 1,
      ),
      _metal(metalLabel, dossier.expectedMetal),
    ];
    final rest = dossier.facts.where((fact) {
      final aspect = fact.aspect.toLowerCase();
      return aspect != 'вага' &&
          aspect != 'діаметр' &&
          aspect != 'метал' &&
          aspect != 'weight' &&
          aspect != 'diameter' &&
          aspect != 'metal';
    });
    return [...local, ...rest];
  }

  static String? valueCaution(
    List<FactCheck> facts, {
    bool supportsIdentification = true,
  }) {
    if (!supportsIdentification) {
      return 'Після звірки цей варіант не підтверджується. Оцінку вартості не використовуйте.';
    }
    if (facts.any((fact) => fact.verdict == FactVerdict.conflicts)) {
      return 'Частина фактів суперечить типу. Ціну й унікальність вважайте ненадійними.';
    }
    return null;
  }

  static FactCheck _measure({
    required String aspect,
    required double actual,
    required double? expected,
    required String unit,
    required double Function(double expected) toleranceFor,
    required int digits,
  }) {
    if (actual <= 0) {
      return FactCheck(
        aspect: aspect,
        claim: 'Не виміряно',
        verdict: FactVerdict.unknown,
        detail: expected == null
            ? 'Без виміру звірка з еталоном не робиться.'
            : 'Еталон ${expected.toStringAsFixed(digits)} $unit. Вимір не вказано.',
      );
    }
    if (expected == null) {
      return FactCheck(
        aspect: aspect,
        claim: 'Еталон для цього типу невідомий',
        verdict: FactVerdict.unknown,
        detail:
            'На монеті ${actual.toStringAsFixed(digits)} $unit. Порівняти ні з чим.',
      );
    }
    final tolerance = toleranceFor(expected);
    final delta = (actual - expected).abs();
    final agrees = delta <= tolerance;
    return FactCheck(
      aspect: aspect,
      claim: agrees
          ? 'Збігається з еталоном типу'
          : 'Не збігається з еталоном типу',
      verdict: agrees ? FactVerdict.agrees : FactVerdict.conflicts,
      detail:
          'На монеті ${actual.toStringAsFixed(digits)} $unit, еталон ${expected.toStringAsFixed(digits)} $unit '
          '(допуск ±${tolerance.toStringAsFixed(digits)} $unit).',
    );
  }

  static FactCheck _metal(String actualLabel, String expected) {
    final actualFamily = _family(actualLabel);
    final expectedFamily = _family(expected);
    if (expected.trim().isEmpty || expectedFamily.isEmpty) {
      return FactCheck(
        aspect: 'Метал',
        claim: 'Норма металу для типу невідома',
        verdict: FactVerdict.unknown,
        detail: 'Користувач вказав $actualLabel.',
      );
    }
    final agrees = actualFamily.isNotEmpty && actualFamily == expectedFamily;
    return FactCheck(
      aspect: 'Метал',
      claim: agrees
          ? 'Збігається з металом типу'
          : 'Не збігається з металом типу',
      verdict: agrees ? FactVerdict.agrees : FactVerdict.conflicts,
      detail: 'Вказано $actualLabel, для типу очікується ${expected.trim()}.',
    );
  }

  static String _family(String raw) {
    final text = raw.toLowerCase();
    if (text.contains('білон') || text.contains('billon')) return 'billon';
    if (text.contains('золот') || text.contains('gold') || text.contains('au')) {
      return 'gold';
    }
    if (text.contains('срібл') ||
        text.contains('silver') ||
        text.contains('аргент')) {
      return 'silver';
    }
    if (text.contains('бронз') ||
        text.contains('мід') ||
        text.contains('copper') ||
        text.contains('bronze') ||
        text.contains('ae')) {
      return 'bronze';
    }
    return '';
  }
}
