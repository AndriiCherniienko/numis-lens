enum CoinMetal { silver, gold, bronze, billon }

extension CoinMetalX on CoinMetal {
  String get label => switch (this) {
        CoinMetal.silver => 'Срібло',
        CoinMetal.gold => 'Золото',
        CoinMetal.bronze => 'Бронза',
        CoinMetal.billon => 'Білон',
      };

  String get shortLabel => switch (this) {
        CoinMetal.silver => 'Ag',
        CoinMetal.gold => 'Au',
        CoinMetal.bronze => 'AE',
        CoinMetal.billon => 'Bi',
      };
}
