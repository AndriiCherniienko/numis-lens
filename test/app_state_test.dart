import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:numis_lens/data/seed_data.dart';
import 'package:numis_lens/models/collection_item.dart';
import 'package:numis_lens/models/market_comp.dart';
import 'package:numis_lens/services/collection_repository.dart';
import 'package:numis_lens/services/local_store.dart';
import 'package:numis_lens/services/online_identification_service.dart';
import 'package:numis_lens/state/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('favorites, user comps and recent views persist', () async {
    SharedPreferences.setMockInitialValues({});
    final coin = catalog.first;
    final state = AppState(CollectionRepository(), LocalStore());
    await state.init();

    await state.toggleFavorite(coin.id);
    await state.addUserComp(
      coin.id,
      MarketComp(
        id: 'user-1',
        source: 'Власне джерело',
        sourceCode: 'USR',
        status: CompStatus.sold,
        price: 500,
        grade: 'VF',
        date: DateTime(2026, 11, 15),
        url: '',
      ),
    );
    await state.markViewed(coin.id);

    expect(state.isFavorite(coin.id), isTrue);
    expect(state.userCompCount, 1);
    expect(state.compsFor(coin).length, coin.comps.length + 1);
    expect(state.effectiveCoin(coin).soldComps.length,
        coin.soldComps.length + 1);
    expect(state.recentCoins.first.id, coin.id);

    final reloaded = AppState(CollectionRepository(), LocalStore());
    await reloaded.init();
    expect(reloaded.isFavorite(coin.id), isTrue);
    expect(reloaded.userCompCount, 1);
    expect(reloaded.recentIds.first, coin.id);

    await reloaded.removeUserComp(coin.id, 'user-1');
    expect(reloaded.userCompCount, 0);
    expect(reloaded.compsFor(coin).length, coin.comps.length);
  });

  test('collection stores purchase price, grade and note', () async {
    SharedPreferences.setMockInitialValues({});
    final coin = catalog.first;
    final state = AppState(CollectionRepository(), LocalStore());
    await state.init();

    final item = CollectionItem(
      id: 'item-1',
      coinTypeId: coin.id,
      weightG: 3.8,
      diameterMm: 18,
      addedAt: DateTime(2026, 11, 1),
    );
    await state.add(item);
    expect(state.purchasedCount, 0);

    await state.update(
      item.copyWith(
        purchasePriceUsd: 250,
        note: 'Придбано на аукціоні',
      ),
    );

    expect(state.totalInvested, 250);
    expect(state.purchasedCount, 1);

    final reloaded = AppState(CollectionRepository(), LocalStore());
    await reloaded.init();
    expect(reloaded.items.single.purchasePriceUsd, 250);
    expect(reloaded.items.single.note, 'Придбано на аукціоні');
  });

  test('theme mode persists', () async {
    SharedPreferences.setMockInitialValues({});
    final state = AppState(CollectionRepository(), LocalStore());
    await state.init();
    await state.setThemeMode(ThemeMode.dark);

    final reloaded = AppState(CollectionRepository(), LocalStore());
    await reloaded.init();
    expect(reloaded.themeMode, ThemeMode.dark);
  });

  test('online AI config persists and toggles readiness', () async {
    SharedPreferences.setMockInitialValues({});
    final state = AppState(CollectionRepository(), LocalStore());
    await state.init();
    expect(state.onlineConfigured, isFalse);

    await state.saveOnlineConfig(
      const OnlineAiConfig(
        enabled: true,
        baseUrl: 'https://api.openai.com/v1',
        model: 'gpt-4o-mini',
        apiKey: 'sk-test',
      ),
    );
    expect(state.onlineConfigured, isTrue);

    final reloaded = AppState(CollectionRepository(), LocalStore());
    await reloaded.init();
    expect(reloaded.onlineConfig.enabled, isTrue);
    expect(reloaded.onlineConfig.model, 'gpt-4o-mini');
    expect(reloaded.onlineConfigured, isTrue);

    await reloaded.saveOnlineConfig(
      reloaded.onlineConfig.copyWith(enabled: false),
    );
    expect(reloaded.onlineConfigured, isFalse);
  });
}
