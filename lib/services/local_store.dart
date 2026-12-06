import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/coin_metal.dart';
import '../models/market_comp.dart';
import '../models/wanted_coin.dart';
import 'online_identification_service.dart';

class LocalStore {
  static const _userCompsKey = 'numis_lens_user_comps_v1';
  static const _themeKey = 'numis_lens_theme_v1';
  static const _onlineEnabledKey = 'numis_lens_online_enabled_v1';
  static const _onlineBaseUrlKey = 'numis_lens_online_base_url_v1';
  static const _onlineModelKey = 'numis_lens_online_model_v1';
  static const _onlineApiKeyKey = 'numis_lens_online_api_key_v1';
  static const _favoritesKey = 'numis_lens_favorites_v1';
  static const _recentKey = 'numis_lens_recent_v1';
  static const _wantsKey = 'numis_lens_wants_v1';
  static const _uahPerUsdKey = 'numis_lens_uah_per_usd_v1';
  static const _lastMetalKey = 'numis_lens_last_metal_v1';

  /// Optional build-time defaults: pass with
  /// `flutter build apk --dart-define=NUMIS_AI_KEY=...`.
  /// Google AI Studio keys are free (no card) and work out of the box;
  /// they are only used until the user saves a config in settings.
  static const _buildApiKey = String.fromEnvironment('NUMIS_AI_KEY');
  static const _buildBaseUrl = String.fromEnvironment(
    'NUMIS_AI_BASE_URL',
    defaultValue: 'https://generativelanguage.googleapis.com/v1beta/openai',
  );
  static const _buildModel = String.fromEnvironment(
    'NUMIS_AI_MODEL',
    defaultValue: 'gemini-3.5-flash-lite',
  );

  Future<Map<String, List<MarketComp>>> loadUserComps() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_userCompsKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map(
        (coinId, value) => MapEntry(
          coinId,
          (value as List<dynamic>)
              .map((item) => MarketComp.fromJson(item as Map<String, dynamic>))
              .toList(),
        ),
      );
    } catch (_) {
      return {};
    }
  }

  Future<void> saveUserComps(Map<String, List<MarketComp>> comps) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = jsonEncode(
      comps.map(
        (coinId, list) => MapEntry(
          coinId,
          list.map((comp) => comp.toJson()).toList(),
        ),
      ),
    );
    await prefs.setString(_userCompsKey, raw);
  }

  Future<ThemeMode> loadThemeMode() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_themeKey);
    return switch (raw) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  Future<void> saveThemeMode(ThemeMode mode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_themeKey, mode.name);
  }

  Future<OnlineAiConfig> loadOnlineConfig() async {
    final prefs = await SharedPreferences.getInstance();
    final enabled = prefs.getBool(_onlineEnabledKey) ?? false;
    final baseUrl = prefs.getString(_onlineBaseUrlKey);
    final model = prefs.getString(_onlineModelKey);
    final savedKey = prefs.getString(_onlineApiKeyKey);

    if (savedKey == null || savedKey.isEmpty) {
      // Preconfigured provider: only the free key is missing.
      return OnlineAiConfig(
        enabled: true,
        baseUrl:
            baseUrl == null || baseUrl.isEmpty ? _buildBaseUrl : baseUrl,
        model: model == null || model.isEmpty ? _buildModel : model,
        apiKey: _buildApiKey,
      );
    }
    return OnlineAiConfig(
      enabled: enabled,
      baseUrl: baseUrl == null || baseUrl.isEmpty
          ? OnlineAiConfig.defaultBaseUrl
          : baseUrl,
      model: model == null || model.isEmpty
          ? OnlineAiConfig.defaultModel
          : model,
      apiKey: savedKey,
    );
  }

  Future<Set<String>> loadFavoriteIds() async {
    final prefs = await SharedPreferences.getInstance();
    return _readStringSet(prefs.getString(_favoritesKey));
  }

  Future<void> saveFavoriteIds(Set<String> ids) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_favoritesKey, jsonEncode(ids.toList()));
  }

  Future<List<String>> loadRecentIds() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_recentKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded.map((item) => item.toString()).toList(growable: false);
    } catch (_) {
      return [];
    }
  }

  Future<void> saveRecentIds(List<String> ids) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_recentKey, jsonEncode(ids));
  }

  Future<List<WantedCoin>> loadWants() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_wantsKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map>()
          .map((item) => WantedCoin.fromJson(Map<String, dynamic>.from(item)))
          .where((want) => want.id.isNotEmpty && want.name.isNotEmpty)
          .toList(growable: false);
    } catch (_) {
      return [];
    }
  }

  Future<double?> loadUahPerUsd() async {
    final prefs = await SharedPreferences.getInstance();
    final rate = prefs.getDouble(_uahPerUsdKey);
    if (rate == null || rate <= 0 || rate > 1000) return null;
    return rate;
  }

  Future<void> saveUahPerUsd(double? rate) async {
    final prefs = await SharedPreferences.getInstance();
    if (rate == null || rate <= 0) {
      await prefs.remove(_uahPerUsdKey);
      return;
    }
    await prefs.setDouble(_uahPerUsdKey, rate);
  }

  Future<CoinMetal?> loadLastMetal() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_lastMetalKey);
    if (raw == null) return null;
    for (final metal in CoinMetal.values) {
      if (metal.name == raw) return metal;
    }
    return null;
  }

  Future<void> saveLastMetal(CoinMetal metal) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lastMetalKey, metal.name);
  }

  Future<void> saveWants(List<WantedCoin> wants) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _wantsKey,
      jsonEncode(wants.map((want) => want.toJson()).toList()),
    );
  }

  Set<String> _readStringSet(String? raw) {
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded.map((item) => item.toString()).toSet();
    } catch (_) {
      return {};
    }
  }

  Future<void> saveOnlineConfig(OnlineAiConfig config) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_onlineEnabledKey, config.enabled);
    await prefs.setString(_onlineBaseUrlKey, config.baseUrl);
    await prefs.setString(_onlineModelKey, config.model);
    await prefs.setString(_onlineApiKeyKey, config.apiKey);
  }
}
