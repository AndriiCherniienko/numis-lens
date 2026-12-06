import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:numis_lens/models/collection_item.dart';
import 'package:numis_lens/models/market_comp.dart';
import 'package:numis_lens/services/collection_backup.dart';
import 'package:numis_lens/services/collection_search.dart';
import 'package:numis_lens/services/marketplace_links.dart';
import 'package:numis_lens/state/app_state.dart';

import 'package:numis_lens/services/collection_repository.dart';
import 'package:numis_lens/services/local_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('marketplace links carry the coin name', () {
    final query = marketplaceQuery(
      name: 'Денарій Траяна',
      year: '103',
      country: 'Рим',
    );
    final links = marketplaceLinks(query);

    expect(query, 'Денарій Траяна 103 Рим');
    expect(links.map((link) => link.label), ['Violity', 'eBay', 'NumisBids']);
    expect(links.first.url.host, 'violity.com');
    expect(links.first.url.queryParameters['query'], query);
    expect(links[1].url.queryParameters['_nkw'], query);
    expect(marketplaceLinks('  '), isEmpty);
  });

  test('collection search matches name, year and metal together', () async {
    SharedPreferences.setMockInitialValues({});
    final state = AppState(CollectionRepository(), LocalStore());
    await state.init();
    await state.add(
      CollectionItem(
        id: 'c1',
        coinTypeId: 'ai-1',
        weightG: 3.2,
        diameterMm: 18,
        addedAt: DateTime.utc(2026, 1, 1),
        customName: 'Денарій Траяна',
        customYear: '103',
        customMetal: 'silver',
        note: 'з базару',
      ),
    );
    final item = state.items.single;
    final coin = state.coinFor(item);

    expect(
      collectionItemMatches(item: item, coin: coin, query: 'траян 103 срібло'),
      isTrue,
    );
    expect(
      collectionItemMatches(item: item, coin: coin, query: 'базару'),
      isTrue,
    );
    expect(
      collectionItemMatches(item: item, coin: coin, query: 'ауреус'),
      isFalse,
    );
  });

  test('backup keeps the dossier, price, note and photo', () {
    final item = CollectionItem(
      id: 'c1',
      coinTypeId: 'ai-1',
      weightG: 3.2,
      diameterMm: 18,
      addedAt: DateTime.utc(2026, 1, 2),
      obversePath: r'C:\photos\a.jpg',
      purchasePriceUsd: 40,
      note: 'з базару',
      customName: 'Денарій',
      dossierJson: '{"summary":"ok"}',
    );
    final bytes = encodeCollectionBackup(
      items: [item],
      userComps: {
        'ai-1': [
          MarketComp(
            id: 'user-1',
            source: 'eBay',
            sourceCode: 'EB',
            status: CompStatus.sold,
            price: 55,
            grade: 'VF',
            date: DateTime.utc(2026, 3, 1),
            url: '',
          ),
        ],
      },
      imageBytes: {
        r'C:\photos\a.jpg': [1, 2, 3, 4],
      },
    );

    final decoded = decodeCollectionBackup(bytes);

    expect(decoded.items.single.customName, 'Денарій');
    expect(decoded.items.single.purchasePriceUsd, 40);
    expect(decoded.items.single.note, 'з базару');
    expect(decoded.items.single.dossierJson, contains('ok'));
    expect(decoded.items.single.obversePath, isNull);
    final photo = decoded.obverseFiles['c1'];
    expect(photo, 'images/c1_obverse.jpg');
    expect(decoded.files[photo], [1, 2, 3, 4]);
    expect(decoded.userComps['ai-1']!.single.price, 55);
  });

  test('backup rejects an archive that tries to escape its folder', () {
    expect(
      () => decodeCollectionBackup(_hostileZip()),
      throwsA(isA<CollectionBackupException>()),
    );
  });
}

List<int> _hostileZip() {
  final archive = Archive();
  archive.addFile(ArchiveFile('../evil.txt', 1, [1]));
  return ZipEncoder().encode(archive);
}
