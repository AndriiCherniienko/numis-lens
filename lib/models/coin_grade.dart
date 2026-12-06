enum CoinGrade {
  poor('P', 'Поганий', 0.35),
  fair('FR', 'Задовільний', 0.5),
  good('G', 'Добрий', 0.65),
  veryGood('VG', 'Дуже добрий', 0.8),
  fine('F', 'Хороший', 1.0),
  veryFine('VF', 'Дуже хороший', 1.2),
  extremelyFine('XF', 'Відмінний', 1.55),
  uncirculated('UNC', 'Нециркульований', 2.0);

  const CoinGrade(this.code, this.label, this.multiplier);

  final String code;
  final String label;
  final double multiplier;

  String get fullLabel => '$code · $label';

  static CoinGrade? fromCode(String? code) {
    if (code == null) return null;
    for (final grade in CoinGrade.values) {
      if (grade.code == code) return grade;
    }
    return null;
  }
}
