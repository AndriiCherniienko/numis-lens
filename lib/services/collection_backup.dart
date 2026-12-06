import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/collection_item.dart';
import '../models/market_comp.dart';
import '../models/wanted_coin.dart';
import 'image_store.dart';

class CollectionBackupException implements Exception {
  const CollectionBackupException(this.message);

  final String message;

  @override
  String toString() => message;
}

class DecodedCollectionBackup {
  const DecodedCollectionBackup({
    required this.items,
    required this.obverseFiles,
    required this.reverseFiles,
    required this.userComps,
    required this.files,
    this.wants,
  });

  final List<CollectionItem> items;
  final Map<String, String> obverseFiles;
  final Map<String, String> reverseFiles;
  final Map<String, List<MarketComp>> userComps;
  final Map<String, Uint8List> files;

  /// Null when the copy was made before the want list existed.
  final List<WantedCoin>? wants;
}

/// Zip of the collection, notes, dossier and coin photos. Paths inside the
/// archive are relative so the copy can move to another phone.
List<int> encodeCollectionBackup({
  required List<CollectionItem> items,
  required Map<String, List<MarketComp>> userComps,
  List<WantedCoin> wants = const [],
  Map<String, List<int>> imageBytes = const {},
}) {
  final archive = Archive();
  final payloadItems = <Map<String, dynamic>>[];
  for (final item in items) {
    final json = item.toJson();
    json.remove('obversePath');
    json.remove('reversePath');
    json['obverseFile'] = _addImage(
      archive: archive,
      itemId: item.id,
      side: 'obverse',
      sourcePath: item.obversePath,
      imageBytes: imageBytes,
    );
    json['reverseFile'] = _addImage(
      archive: archive,
      itemId: item.id,
      side: 'reverse',
      sourcePath: item.reversePath,
      imageBytes: imageBytes,
    );
    payloadItems.add(json);
  }

  final payload = jsonEncode({
    'version': 1,
    'items': payloadItems,
    'userComps': userComps.map(
      (coinId, list) => MapEntry(
        coinId,
        list.map((comp) => comp.toJson()).toList(),
      ),
    ),
    'wants': wants.map((want) => want.toJson()).toList(),
  });
  final payloadBytes = utf8.encode(payload);
  archive.addFile(ArchiveFile('collection.json', payloadBytes.length, payloadBytes));
  return ZipEncoder().encode(archive);
}

DecodedCollectionBackup decodeCollectionBackup(List<int> bytes) {
  Archive archive;
  try {
    archive = ZipDecoder().decodeBytes(bytes);
  } catch (_) {
    throw const CollectionBackupException('Файл не є копією колекції');
  }

  ArchiveFile? manifest;
  final files = <String, Uint8List>{};
  for (final file in archive.files) {
    if (!file.isFile) continue;
    final name = file.name.replaceAll('\\', '/');
    if (name.contains('..') || name.startsWith('/')) {
      throw const CollectionBackupException('Архів містить небезпечний шлях');
    }
    if (name == 'collection.json') {
      manifest = file;
    } else if (name.startsWith('images/')) {
      files[name] = file.content;
    } else {
      throw const CollectionBackupException('Архів містить невідомий файл');
    }
  }
  if (manifest == null) {
    throw const CollectionBackupException('У копії немає опису колекції');
  }

  Object? decoded;
  try {
    decoded = jsonDecode(utf8.decode(manifest.content));
  } catch (_) {
    throw const CollectionBackupException('Опис колекції пошкоджено');
  }
  if (decoded is! Map) {
    throw const CollectionBackupException('Опис колекції пошкоджено');
  }
  final json = Map<String, dynamic>.from(decoded);
  if (json['version'] != 1) {
    throw const CollectionBackupException(
      'Цю копію зроблено новішою версією застосунку',
    );
  }

  final rawItems = json['items'];
  if (rawItems is! List) {
    throw const CollectionBackupException('Опис колекції пошкоджено');
  }

  final items = <CollectionItem>[];
  final obverseFiles = <String, String>{};
  final reverseFiles = <String, String>{};
  for (final entry in rawItems) {
    if (entry is! Map) continue;
    final row = Map<String, dynamic>.from(entry);
    final obverseFile = _fileRef(row.remove('obverseFile'));
    final reverseFile = _fileRef(row.remove('reverseFile'));
    row['obversePath'] = null;
    row['reversePath'] = null;
    final item = CollectionItem.fromJson(row);
    items.add(item);
    if (obverseFile != null) obverseFiles[item.id] = obverseFile;
    if (reverseFile != null) reverseFiles[item.id] = reverseFile;
  }

  final userComps = <String, List<MarketComp>>{};
  final rawComps = json['userComps'];
  if (rawComps is Map) {
    for (final entry in rawComps.entries) {
      final list = entry.value;
      if (list is! List) continue;
      userComps['${entry.key}'] = list
          .whereType<Map>()
          .map((comp) => MarketComp.fromJson(Map<String, dynamic>.from(comp)))
          .toList(growable: false);
    }
  }

  List<WantedCoin>? wants;
  final rawWants = json['wants'];
  if (rawWants is List) {
    wants = rawWants
        .whereType<Map>()
        .map((row) => WantedCoin.fromJson(Map<String, dynamic>.from(row)))
        .where((want) => want.id.isNotEmpty && want.name.isNotEmpty)
        .toList(growable: false);
  }

  return DecodedCollectionBackup(
    items: items,
    obverseFiles: obverseFiles,
    reverseFiles: reverseFiles,
    userComps: userComps,
    files: files,
    wants: wants,
  );
}

class CollectionBackupService {
  CollectionBackupService({ImageStore? images}) : _images = images ?? ImageStore();

  final ImageStore _images;

  Future<File> exportToFile({
    required List<CollectionItem> items,
    required Map<String, List<MarketComp>> userComps,
    List<WantedCoin> wants = const [],
  }) async {
    final imageBytes = <String, List<int>>{};
    for (final item in items) {
      await _readInto(item.obversePath, imageBytes);
      await _readInto(item.reversePath, imageBytes);
    }
    final bytes = encodeCollectionBackup(
      items: items,
      userComps: userComps,
      wants: wants,
      imageBytes: imageBytes,
    );
    final temp = await getTemporaryDirectory();
    final stamp = DateTime.now().toIso8601String().replaceAll(':', '-');
    final file = File(p.join(temp.path, 'numis_lens_$stamp.zip'));
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  Future<
      ({
        List<CollectionItem> items,
        Map<String, List<MarketComp>> userComps,
        List<WantedCoin>? wants,
      })> importFile(File zip) async {
    final decoded = decodeCollectionBackup(await zip.readAsBytes());
    final written = <String, String>{};
    for (final entry in decoded.files.entries) {
      written[entry.key] = await _images.writeBytes(
        p.basename(entry.key),
        entry.value,
      );
    }
    final items = [
      for (final item in decoded.items)
        item.copyWithImages(
          obversePath: written[decoded.obverseFiles[item.id]],
          reversePath: written[decoded.reverseFiles[item.id]],
        ),
    ];
    return (items: items, userComps: decoded.userComps, wants: decoded.wants);
  }

  Future<void> _readInto(String? path, Map<String, List<int>> target) async {
    if (path == null || path.isEmpty || target.containsKey(path)) return;
    final file = File(path);
    if (!await file.exists()) return;
    target[path] = await file.readAsBytes();
  }
}

String? _addImage({
  required Archive archive,
  required String itemId,
  required String side,
  required String? sourcePath,
  required Map<String, List<int>> imageBytes,
}) {
  if (sourcePath == null || sourcePath.isEmpty) return null;
  final bytes = imageBytes[sourcePath];
  if (bytes == null || bytes.isEmpty) return null;
  final extension = p.extension(sourcePath);
  final safeExtension = extension.isEmpty ? '.jpg' : extension.toLowerCase();
  final name = 'images/${itemId}_$side$safeExtension';
  archive.addFile(ArchiveFile(name, bytes.length, bytes));
  return name;
}

String? _fileRef(Object? value) {
  if (value is! String) return null;
  final text = value.trim().replaceAll('\\', '/');
  if (!text.startsWith('images/') || text.contains('..')) return null;
  return text;
}
