import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/collection_item.dart';

class CollectionRepository {
  static const _storageKey = 'numis_lens_collection_v1';

  Future<List<CollectionItem>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .map((item) =>
              CollectionItem.fromJson(item as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> save(List<CollectionItem> items) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = jsonEncode(items.map((item) => item.toJson()).toList());
    await prefs.setString(_storageKey, raw);
  }
}
