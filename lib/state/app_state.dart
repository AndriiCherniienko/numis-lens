import 'package:flutter/material.dart';

import '../data/seed_data.dart';
import '../models/artifact_dossier.dart';
import '../models/coin_dossier.dart';
import '../models/scan_subject.dart';
import '../models/collection_item.dart';
import '../models/coin_grade.dart';
import '../models/coin_metal.dart';
import '../models/coin_type.dart';
import '../models/market_comp.dart';
import '../models/wanted_coin.dart';
import '../services/collection_repository.dart';
import '../services/local_store.dart';
import '../services/online_identification_service.dart';

class AppState extends ChangeNotifier {
  AppState(this._repository, this._store);

  final CollectionRepository _repository;
  final LocalStore _store;

  bool _loading = true;
  List<CollectionItem> _items = [];
  Map<String, List<MarketComp>> _userComps = {};
  Set<String> _favoriteIds = {};
  List<String> _recentIds = [];
  List<WantedCoin> _wants = [];
  double? _uahPerUsd;
  CoinMetal? _lastMetal;
  ThemeMode _themeMode = ThemeMode.system;
  OnlineAiConfig _onlineConfig = OnlineAiConfig.empty;

  bool get loading => _loading;
  List<CollectionItem> get items => List.unmodifiable(_items);
  ThemeMode get themeMode => _themeMode;
  OnlineAiConfig get onlineConfig => _onlineConfig;
  bool get onlineConfigured => _onlineConfig.isReady;
  bool isFavorite(String coinId) => _favoriteIds.contains(coinId);
  List<String> get recentIds => List.unmodifiable(_recentIds);
  List<WantedCoin> get wants => List.unmodifiable(_wants);

  /// Hryvnia per one US dollar. Null hides the grivna line.
  double? get uahPerUsd => _uahPerUsd;
  CoinMetal? get lastMetal => _lastMetal;
  int get userCompCount =>
      _userComps.values.fold(0, (sum, list) => sum + list.length);

  List<CoinType> get recentCoins {
    final coins = <CoinType>[];
    for (final id in _recentIds) {
      final coin = catalogById[id];
      if (coin != null) coins.add(coin);
    }
    return coins;
  }

  Future<void> init() async {
    try {
      final itemsFuture = _repository.load();
      final compsFuture = _store.loadUserComps();
      final themeFuture = _store.loadThemeMode();
      final onlineFuture = _store.loadOnlineConfig();
      final favoritesFuture = _store.loadFavoriteIds();
      final recentFuture = _store.loadRecentIds();
      final wantsFuture = _store.loadWants();
      final uahFuture = _store.loadUahPerUsd();
      final metalFuture = _store.loadLastMetal();

      _items = await itemsFuture;
      _userComps = await compsFuture;
      _themeMode = await themeFuture;
      _onlineConfig = await onlineFuture;
      _favoriteIds = await favoritesFuture;
      _recentIds = await recentFuture;
      _wants = await wantsFuture;
      _uahPerUsd = await uahFuture;
      _lastMetal = await metalFuture;
    } catch (error, stack) {
      debugPrint('Numis Lens init failed: $error\n$stack');
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  /// Resolves any saved item to a coin. The app has no built-in catalog, so
  /// coins come from AI results stored with the item; legacy items without
  /// custom fields still render with a neutral label.
  CoinType? coinFor(CollectionItem item) {
    final metal = CoinMetal.values.firstWhere(
      (value) => value.name == item.customMetal,
      orElse: () => CoinMetal.bronze,
    );
    final name = item.customName?.trim();
    if (item.subject == ScanSubject.artifact) {
      final artifact = ArtifactDossier.tryDecode(item.dossierJson);
      final low = artifact != null && artifact.hasPrice ? artifact.valueLowUsd : 0;
      final high =
          artifact != null && artifact.hasPrice ? artifact.valueHighUsd : 0;
      final label = name == null || name.isEmpty ? 'Предмет без назви' : name;
      return CoinType(
        id: item.coinTypeId,
        name: label,
        ruler: _dash(item.customCountry, artifact?.category),
        denomination: 'Предмет',
        mint: '—',
        dateLabel: _dash(item.customYear, artifact?.period),
        metal: metal,
        weightG: item.weightG,
        diameterMm: item.diameterMm,
        reference: '',
        obverse: '—',
        reverse: '—',
        estimateLow: low,
        estimateHigh: high,
        comps: const [],
      );
    }
    final dossier = CoinDossier.tryDecode(item.dossierJson);
    return CoinType(
      id: item.coinTypeId,
      name: name == null || name.isEmpty ? 'Монета без назви' : name,
      ruler: _filled(dossier?.ruler, item.customCountry),
      denomination: _dash(dossier?.denomination, null),
      mint: _dash(dossier?.mint, null),
      dateLabel: _dash(item.customYear, dossier?.dateLabel),
      metal: metal,
      weightG: item.weightG,
      diameterMm: item.diameterMm,
      reference: _filled(dossier?.catalogRef, null),
      obverse: _dash(dossier?.obverse, null),
      reverse: _dash(dossier?.reverse, null),
      estimateLow: dossier != null && dossier.supportsIdentification
          ? dossier.valueLowUsd
          : 0,
      estimateHigh: dossier != null && dossier.supportsIdentification
          ? dossier.valueHighUsd
          : 0,
      comps: const [],
    );
  }

  Future<void> toggleFavorite(String coinId) async {
    final next = {..._favoriteIds};
    if (!next.add(coinId)) next.remove(coinId);
    _favoriteIds = next;
    await _store.saveFavoriteIds(_favoriteIds);
    notifyListeners();
  }

  Future<void> markViewed(String coinId) async {
    _recentIds = [
      coinId,
      ..._recentIds.where((id) => id != coinId),
    ].take(12).toList(growable: false);
    await _store.saveRecentIds(_recentIds);
    notifyListeners();
  }

  int get totalEstimate {
    var total = 0.0;
    for (final item in _items) {
      total += estimateOf(item);
    }
    return total.round();
  }

  /// Midpoint used in the collection total. Zero when the coin has no figure.
  double estimateOf(CollectionItem item) {
    if (item.subject == ScanSubject.artifact) {
      final mid = coinFor(item)?.estimateMid.toDouble() ?? 0;
      return mid <= 0 ? 0 : mid;
    }
    final coin = coinFor(item);
    if (coin == null) return 0;
    final effective = effectiveCoin(coin);
    final dossier = CoinDossier.tryDecode(item.dossierJson);
    final grade = item.grade ?? CoinGrade.fine;
    final band = dossier != null && dossier.supportsIdentification
        ? dossier.gradeBandFor(grade)
        : null;
    final base = effective.soldComps.isNotEmpty
        ? effective.medianSold
        : effective.estimateMid.toDouble();
    final mid = effective.soldComps.isEmpty && band != null
        ? band.midUsd.toDouble()
        : base * grade.multiplier;
    return mid <= 0 ? 0 : mid;
  }

  double get totalInvested {
    var total = 0.0;
    for (final item in _items) {
      total += item.purchasePriceUsd ?? 0;
    }
    return total;
  }

  int get purchasedCount =>
      _items.where((item) => item.purchasePriceUsd != null).length;

  List<MarketComp> compsFor(CoinType coin) => [
        ...coin.comps,
        ...?_userComps[coin.id],
      ];

  List<MarketComp> userCompsFor(String coinId) =>
      List.unmodifiable(_userComps[coinId] ?? const <MarketComp>[]);

  Map<String, List<MarketComp>> get userCompsByCoin => {
        for (final entry in _userComps.entries)
          entry.key: List<MarketComp>.unmodifiable(entry.value),
      };

  Future<void> replaceCollection({
    required List<CollectionItem> items,
    required Map<String, List<MarketComp>> userComps,
  }) async {
    _items = List<CollectionItem>.from(items);
    _userComps = {
      for (final entry in userComps.entries)
        entry.key: List<MarketComp>.from(entry.value),
    };
    await _repository.save(_items);
    await _store.saveUserComps(_userComps);
    notifyListeners();
  }

  CoinType effectiveCoin(CoinType coin) => coin.withComps(compsFor(coin));

  Future<void> addUserComp(String coinId, MarketComp comp) async {
    _userComps = {
      ..._userComps,
      coinId: [...?_userComps[coinId], comp],
    };
    await _store.saveUserComps(_userComps);
    notifyListeners();
  }

  Future<void> removeUserComp(String coinId, String compId) async {
    final list = [...?_userComps[coinId]]
      ..removeWhere((comp) => comp.id == compId);
    final next = {..._userComps};
    if (list.isEmpty) {
      next.remove(coinId);
    } else {
      next[coinId] = list;
    }
    _userComps = next;
    await _store.saveUserComps(_userComps);
    notifyListeners();
  }

  Future<void> setLastMetal(CoinMetal metal) async {
    if (_lastMetal == metal) return;
    _lastMetal = metal;
    await _store.saveLastMetal(metal);
    notifyListeners();
  }

  Future<void> setUahPerUsd(double? rate) async {
    if (rate != null && (rate <= 0 || rate > 1000)) return;
    _uahPerUsd = rate;
    await _store.saveUahPerUsd(rate);
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (_themeMode == mode) return;
    _themeMode = mode;
    await _store.saveThemeMode(mode);
    notifyListeners();
  }

  Future<void> saveOnlineConfig(OnlineAiConfig config) async {
    _onlineConfig = config;
    await _store.saveOnlineConfig(config);
    notifyListeners();
  }

  Future<void> add(CollectionItem item) async {
    _items = [item, ..._items];
    await _repository.save(_items);
    notifyListeners();
  }

  Future<void> update(CollectionItem item) async {
    _items = _items
        .map((entry) => entry.id == item.id ? item : entry)
        .toList(growable: false);
    await _repository.save(_items);
    notifyListeners();
  }

  Future<void> remove(String id) async {
    _items = _items.where((item) => item.id != id).toList();
    await _repository.save(_items);
    notifyListeners();
  }

  Future<void> addWant(WantedCoin want) async {
    _wants = [want, ..._wants];
    await _store.saveWants(_wants);
    notifyListeners();
  }

  Future<void> updateWant(WantedCoin want) async {
    _wants = _wants
        .map((entry) => entry.id == want.id ? want : entry)
        .toList(growable: false);
    await _store.saveWants(_wants);
    notifyListeners();
  }

  Future<void> removeWant(String id) async {
    _wants = _wants.where((want) => want.id != id).toList(growable: false);
    await _store.saveWants(_wants);
    notifyListeners();
  }

  Future<void> replaceWants(List<WantedCoin> wants) async {
    _wants = List<WantedCoin>.from(wants);
    await _store.saveWants(_wants);
    notifyListeners();
  }

  Future<void> clear() async {
    _items = [];
    await _repository.save(_items);
    notifyListeners();
  }
}

String _filled(String? primary, String? fallback) {
  final first = primary?.trim() ?? '';
  if (first.isNotEmpty) return first;
  return fallback?.trim() ?? '';
}

String _dash(String? primary, String? fallback) {
  final value = _filled(primary, fallback);
  return value.isEmpty ? '—' : value;
}

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({
    super.key,
    required AppState notifier,
    required super.child,
  }) : super(notifier: notifier);

  static AppState of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope is missing above this context');
    return scope!.notifier!;
  }
}
