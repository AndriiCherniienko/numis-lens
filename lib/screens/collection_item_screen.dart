import 'dart:io';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../models/artifact_dossier.dart';
import '../models/collection_item.dart';
import '../models/coin_dossier.dart';
import '../models/coin_grade.dart';
import '../models/coin_metal.dart';
import '../models/scan_subject.dart';
import '../services/coin_lookup.dart';
import '../services/collection_reappraisal.dart';
import '../services/measurement_cross_check.dart';
import '../services/online_identification_service.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/app_card.dart';
import '../widgets/artifact_dossier_panel.dart';
import '../widgets/coin_avatar.dart';
import '../widgets/coin_dossier_panel.dart';
import '../widgets/comps_block.dart';
import '../widgets/marketplace_links.dart';
import '../widgets/value_card.dart';
import 'coin_gallery_screen.dart';

class CollectionItemScreen extends StatefulWidget {
  const CollectionItemScreen({super.key, required this.itemId});

  final String itemId;

  @override
  State<CollectionItemScreen> createState() => _CollectionItemScreenState();
}

class _CollectionItemScreenState extends State<CollectionItemScreen> {
  final CoinLookup _lookup = CoinLookup();
  bool _researching = false;
  String? _researchError;
  bool _autoResearchStarted = false;
  int _researchToken = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeResearch());
  }

  @override
  void dispose() {
    _researchToken++;
    _lookup.close();
    super.dispose();
  }

  CollectionItem? _find(AppState state) {
    for (final entry in state.items) {
      if (entry.id == widget.itemId) return entry;
    }
    return null;
  }

  Future<void> _maybeResearch() async {
    if (!mounted || _autoResearchStarted) return;
    final state = AppScope.of(context);
    final item = _find(state);
    if (item == null) return;
    final saved = item.dossierJson?.trim() ?? '';
    final name = item.customName?.trim() ?? '';
    final hasPhoto = item.obversePath != null || item.reversePath != null;
    if (saved.isNotEmpty ||
        name.isEmpty ||
        !hasPhoto ||
        !state.onlineConfigured) {
      return;
    }
    _autoResearchStarted = true;
    await _research();
  }

  Future<void> _research({bool manual = false}) async {
    if (!mounted || _researching) return;
    final state = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final item = _find(state);
    final coin = item == null ? null : state.coinFor(item);
    if (item == null || coin == null) return;
    if (item.isArtifact) {
      await _researchArtifact(state, item, manual: manual);
      return;
    }
    if (!collectionItemCanReappraise(item)) {
      if (manual) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Для повторної оцінки потрібна назва монети.'),
          ),
        );
      }
      return;
    }
    if (!state.onlineConfigured) {
      if (manual) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Додайте ключ AI у розділі «Ще», щоб оновити оцінку.'),
          ),
        );
      }
      return;
    }
    if (manual) _autoResearchStarted = true;

    final token = ++_researchToken;
    setState(() {
      _researching = true;
      _researchError = null;
    });
    try {
      final dossier = await reappraiseCollectionItem(
        lookup: _lookup,
        config: state.onlineConfig,
        item: item,
        coin: coin,
      );
      if (token != _researchToken) return;
      final latest = _find(state);
      if (latest != null) {
        await state.update(latest.copyWith(dossierJson: dossier.encode()));
      }
      if (!mounted || token != _researchToken) return;
      setState(() => _researching = false);
      if (manual) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Оцінку й аналітику оновлено')),
        );
      }
    } on OnlineIdentificationException catch (error) {
      if (!mounted || token != _researchToken) return;
      setState(() {
        _researching = false;
        _researchError = error.message;
      });
    } catch (error) {
      if (!mounted || token != _researchToken) return;
      setState(() {
        _researching = false;
        _researchError = 'Не вдалося зібрати досьє: $error';
      });
    }
  }

  Future<void> _researchArtifact(
    AppState state,
    CollectionItem item, {
    required bool manual,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    final name = item.customName?.trim() ?? '';
    if (name.isEmpty) {
      if (manual) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Для повторного опису потрібна назва предмета.'),
          ),
        );
      }
      return;
    }
    if (!state.onlineConfigured) {
      if (manual) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Додайте ключ AI у розділі «Ще», щоб оновити опис.'),
          ),
        );
      }
      return;
    }
    if (manual) _autoResearchStarted = true;
    final saved = ArtifactDossier.tryDecode(item.dossierJson);
    final token = ++_researchToken;
    setState(() {
      _researching = true;
      _researchError = null;
    });
    try {
      final dossier = await _lookup.artifacts.research(
        config: state.onlineConfig,
        guess: ArtifactGuess(
          name: name,
          category: item.customCountry?.trim() ?? saved?.category ?? '',
          material: saved?.material ?? '',
          period: item.customYear?.trim() ?? saved?.period ?? '',
          condition: item.pieceForm ?? saved?.condition ?? 'unknown',
          confidence: 0,
          notes: item.legend?.trim() ?? '',
        ),
        weightG: item.weightG,
        lengthMm: item.lengthMm,
        pieceForm: item.pieceForm,
        legend: item.legend,
        imagePaths: [
          if (item.obversePath != null) item.obversePath!,
          if (item.reversePath != null) item.reversePath!,
        ],
      );
      if (token != _researchToken) return;
      final latest = _find(state);
      if (latest != null) {
        await state.update(latest.copyWith(dossierJson: dossier.encode()));
      }
      if (!mounted || token != _researchToken) return;
      setState(() => _researching = false);
      if (manual) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Опис предмета оновлено')),
        );
      }
    } on OnlineIdentificationException catch (error) {
      if (!mounted || token != _researchToken) return;
      setState(() {
        _researching = false;
        _researchError = error.message;
      });
    } catch (error) {
      if (!mounted || token != _researchToken) return;
      setState(() {
        _researching = false;
        _researchError = 'Не вдалося зібрати опис: $error';
      });
    }
  }

  Future<void> _share(AppState state, CollectionItem item) async {
    final coin = state.coinFor(item);
    if (coin == null) return;
    final grade = item.grade;
    final purchase = item.purchasePriceUsd;
    final estimate = state.estimateOf(item).round();
    final artifact = item.isArtifact
        ? ArtifactDossier.tryDecode(item.dossierJson)
        : null;
    final lines = item.isArtifact
        ? <String>[
            coin.name,
            if (coin.ruler != '—' || coin.dateLabel != '—')
              '${coin.ruler} · ${coin.dateLabel}',
            if (artifact != null && artifact.material.isNotEmpty)
              'Матеріал: ${artifact.material}',
            'Вага: ${formatWeight(item.weightG)}',
            'Довжина: ${formatDiameter(item.lengthMm)}',
            'Цілісність: ${PieceForm.fromStorage(item.pieceForm)?.label ?? artifact?.conditionLabel ?? 'не сказано'}',
          ]
        : <String>[
            coin.name,
            '${coin.ruler} · ${coin.dateLabel}',
            'Метал: ${coin.metal.label}',
            'Вага: ${formatWeight(item.weightG)}',
            'Діаметр: ${formatDiameter(item.diameterMm)}',
            'Стан: ${grade == null ? 'не вказано' : grade.fullLabel}',
          ];
    if (item.seller != null && item.seller!.trim().isNotEmpty) {
      lines.add('Продавець: ${item.seller!.trim()}');
    }
    if (item.acquiredAt != null) {
      lines.add('Куплено: ${formatDate(item.acquiredAt!)}');
    }
    if (item.setName != null && item.setName!.trim().isNotEmpty) {
      lines.add('Набір: ${item.setName!.trim()}');
    }
    if (purchase != null) {
      lines.add('Ціна покупки: ${formatUsd(purchase)}');
      final uah = uahFor(purchase, state.uahPerUsd);
      if (uah != null) lines.add(uah);
    }
    if (estimate > 0) {
      lines.add('Орієнтир: ${formatUsd(estimate)}');
      final uah = uahFor(estimate, state.uahPerUsd);
      if (uah != null) lines.add(uah);
    }
    if (item.note != null && item.note!.trim().isNotEmpty) {
      lines.add(item.note!.trim());
    }
    lines.add('Орієнтир Numis Lens, не ціна з аукціону.');
    final files = <XFile>[
      for (final path in [item.obversePath, item.reversePath])
        if (path != null && File(path).existsSync()) XFile(path),
    ];
    await SharePlus.instance.share(
      ShareParams(
        text: lines.join('\n'),
        files: files.isEmpty ? null : files,
        subject: coin.name,
      ),
    );
  }

  Future<void> _delete(AppState state) async {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_find(AppScope.of(context))?.isArtifact == true
            ? 'Видалити предмет?'
            : 'Видалити монету?'),
        content: const Text('Запис буде видалено з локальної колекції.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Скасувати'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Видалити'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await state.remove(widget.itemId);
    messenger.showSnackBar(const SnackBar(content: Text('Монету видалено')));
    navigator.pop();
  }

  Future<void> _edit(AppState state, CollectionItem item) async {
    final result = await showModalBottomSheet<_ItemEditResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _EditItemSheet(item: item),
    );
    if (result == null) return;
    await state.update(
      item.copyWith(
        purchasePriceUsd: result.price,
        note: result.note,
        grade: result.grade,
        seller: result.seller,
        acquiredAt: result.acquiredAt,
        setName: result.setName,
        clearPurchasePrice: result.price == null,
        clearNote: result.note == null || result.note!.isEmpty,
        clearGrade: result.grade == null,
        clearSeller: result.seller == null || result.seller!.isEmpty,
        clearAcquiredAt: result.acquiredAt == null,
        clearSetName: result.setName == null || result.setName!.isEmpty,
      ),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Запис оновлено')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    CollectionItem? item;
    for (final entry in state.items) {
      if (entry.id == widget.itemId) {
        item = entry;
        break;
      }
    }
    if (item == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Монета')),
        body: const Center(child: Text('Запис не знайдено')),
      );
    }
    final found = item;
    final coin = state.coinFor(found);
    if (coin == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Монета')),
        body: const Center(child: Text('Тип монети відсутній у каталозі')),
      );
    }
    final artifactMode = found.isArtifact;
    final artifactDossier =
        artifactMode ? ArtifactDossier.tryDecode(found.dossierJson) : null;
    final grade = found.grade ?? CoinGrade.fine;
    final effective = state.effectiveCoin(coin);
    final dossier = artifactMode ? null : CoinDossier.tryDecode(found.dossierJson);
    final facts = dossier == null
        ? const <FactCheck>[]
        : MeasurementCrossCheck.assemble(
            dossier: dossier,
            weightG: found.weightG,
            diameterMm: found.diameterMm,
            metalLabel: coin.metal.label,
          );
    final selectedBand = dossier != null && dossier.supportsIdentification
        ? dossier.gradeBandFor(grade)
        : null;
    final hasEstimate = effective.soldComps.isNotEmpty ||
        effective.estimateMid > 0 ||
        selectedBand != null;
    final adjustedMid = artifactMode
        ? effective.estimateMid.round()
        : selectedBand?.midUsd ??
            (effective.estimateMid * grade.multiplier).round();
    final purchase = found.purchasePriceUsd;
    final difference = purchase == null ? null : adjustedMid - purchase;

    return Scaffold(
      appBar: AppBar(
        title: Text(coin.name),
        actions: [
          IconButton(
            tooltip: 'Редагувати запис',
            onPressed: () => _edit(state, found),
            icon: const Icon(Icons.edit_outlined),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        children: [
          Builder(
            builder: (context) {
              final photos = collectionPhotos(found);
              int indexOf(String? path) {
                if (path == null) return 0;
                final index = photos.indexWhere((photo) => photo.path == path);
                return index < 0 ? 0 : index;
              }

              Widget shot(String? path) {
                final avatar = CoinAvatar(
                  coin: coin,
                  size: 118,
                  imagePath: path,
                );
                if (photos.isEmpty || path == null) return avatar;
                return GestureDetector(
                  onTap: () => openCoinGallery(
                    context,
                    photos: photos,
                    initialIndex: indexOf(path),
                  ),
                  child: avatar,
                );
              }

              return Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      shot(found.obversePath),
                      const SizedBox(width: 16),
                      shot(found.reversePath),
                    ],
                  ),
                  if (photos.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Натисніть фото, щоб збільшити',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          Text(
            coin.name,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 4),
          Text(
            artifactMode &&
                    (coin.ruler == '—' && coin.dateLabel == '—')
                ? 'Предмет'
                : '${coin.ruler} · ${coin.dateLabel}',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 14),
          MarketplaceLinks(
            name: coin.name,
            year: artifactMode || coin.dateLabel == '—' ? '' : coin.dateLabel,
            country: artifactMode || coin.ruler == '—' ? '' : coin.ruler,
            coins: !artifactMode,
          ),
          const SizedBox(height: 18),
          if (artifactMode)
            artifactDossier == null
                ? const AppCard(
                    child: Text(
                      'Опису ще немає. Кнопка нижче збере матеріал, період і ціновий орієнтир, якщо він чесний.',
                    ),
                  )
                : ArtifactDossierPanel(
                    dossier: artifactDossier,
                    uahPerUsd: state.uahPerUsd,
                  )
          else
            ValueCard(
              coin: effective,
              grade: grade,
              gradeBands: dossier != null && dossier.supportsIdentification
                  ? dossier.gradeBands
                  : const [],
              uahPerUsd: state.uahPerUsd,
              note: dossier?.valueReason,
              caution: dossier == null
                  ? null
                  : MeasurementCrossCheck.valueCaution(
                      facts,
                      supportsIdentification: dossier.supportsIdentification,
                    ),
            ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: _researching ? null : () => _research(manual: true),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
            icon: _researching
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh, size: 19),
            label: Text(
              _researching
                  ? (artifactMode ? 'Оновлюємо опис…' : 'Оновлюємо оцінку…')
                  : artifactMode
                      ? (artifactDossier == null
                          ? 'Зібрати опис'
                          : 'Оновити опис')
                      : dossier == null
                          ? 'Зібрати оцінку й аналітику'
                          : 'Оновити оцінку й аналітику',
            ),
          ),
          if (_researching) ...[
            const SizedBox(height: 14),
            _AppraisalStatus(
              message: artifactMode
                  ? 'Описуємо предмет за фото: матеріал, період і чи є чесний ціновий орієнтир…'
                  : 'Звіряємо тип із вимірами, оцінюємо рідкісність і збираємо орієнтири ринків…',
              loading: true,
            ),
          ],
          if (_researchError != null) ...[
            const SizedBox(height: 14),
            _AppraisalStatus(
              message: _researchError!,
              onRetry: () => _research(manual: true),
            ),
          ],
          if (!artifactMode && dossier != null) ...[
            const SizedBox(height: 14),
            CoinDossierPanel(dossier: dossier, facts: facts),
          ],
          if (!artifactMode) ...[
            const SizedBox(height: 14),
            CompsBlock(coin: effective),
          ],
          if (purchase != null) ...[
            const SizedBox(height: 14),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'ВАША ПОКУПКА',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _MoneyStat(
                        label: 'Сплачено',
                        value: formatUsd(purchase),
                      ),
                      if (hasEstimate) ...[
                        _MoneyStat(
                          label: artifactMode ? 'Орієнтир' : 'Оцінка за станом',
                          value: formatUsd(adjustedMid),
                        ),
                        _MoneyStat(
                          label: 'Різниця',
                          value: difference! >= 0
                              ? '+${formatUsd(difference)}'
                              : '−${formatUsd(-difference)}',
                          color: difference >= 0
                              ? AppColors.patina
                              : AppColors.alert,
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    hasEstimate
                        ? 'Різниця — це орієнтовний потенціал, а не гарантований прибуток. Враховуйте комісії та стан.'
                        : 'Немає ні ваших продажів, ні орієнтира за типом. Додайте свої лоти — з’явиться медіана.',
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(fontSize: 10),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Ваші метрики',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                _DetailRow(label: 'Вага', value: formatWeight(found.weightG)),
                if (artifactMode)
                  _DetailRow(
                    label: 'Довжина',
                    value: formatDiameter(found.lengthMm),
                  )
                else
                  _DetailRow(
                    label: 'Діаметр',
                    value: formatDiameter(found.diameterMm),
                  ),
                if (artifactMode)
                  _DetailRow(
                    label: 'Матеріал',
                    value: artifactDossier?.material.isNotEmpty == true
                        ? artifactDossier!.material
                        : 'не сказано',
                  )
                else
                  _DetailRow(label: 'Метал', value: coin.metal.label),
                if (artifactMode)
                  _DetailRow(
                    label: 'Цілісність',
                    value: PieceForm.fromStorage(found.pieceForm)?.label ??
                        artifactDossier?.conditionLabel ??
                        'не сказано',
                  )
                else
                  _DetailRow(
                    label: 'Стан',
                    value: found.grade == null
                        ? 'не вказано'
                        : found.grade!.fullLabel,
                  ),
                if (found.legend != null && found.legend!.isNotEmpty)
                  _DetailRow(
                    label: artifactMode ? 'Позначки' : 'Легенда',
                    value: found.legend!,
                  ),
                if (found.seller != null && found.seller!.isNotEmpty)
                  _DetailRow(label: 'Продавець', value: found.seller!),
                if (found.acquiredAt != null)
                  _DetailRow(
                    label: 'Куплено',
                    value: formatDate(found.acquiredAt!),
                  ),
                if (found.setName != null && found.setName!.isNotEmpty)
                  _DetailRow(label: 'Набір', value: found.setName!),
                _DetailRow(
                  label: 'Додано',
                  value: formatDate(found.addedAt),
                ),
                if (!artifactMode && coin.reference.isNotEmpty)
                  _DetailRow(label: 'Reference', value: coin.reference),
              ],
            ),
          ),
          if (found.note != null && found.note!.isNotEmpty) ...[
            const SizedBox(height: 14),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Нотатка',
                    style:
                        TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    found.note!,
                    style: const TextStyle(fontSize: 13, height: 1.4),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 18),
          OutlinedButton.icon(
            onPressed: () => _share(state, found),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
            icon: const Icon(Icons.ios_share, size: 19),
            label: const Text('Поділитися карткою'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => _edit(state, found),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
            icon: const Icon(Icons.edit_outlined, size: 19),
            label: const Text('Редагувати запис'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => _delete(state),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.alert,
              side: BorderSide(
                color: AppColors.alert.withValues(alpha: 0.4),
              ),
              minimumSize: const Size.fromHeight(48),
            ),
            icon: const Icon(Icons.delete_outline, size: 19),
            label: const Text('Видалити з колекції'),
          ),
        ],
      ),
    );
  }
}

class _AppraisalStatus extends StatelessWidget {
  const _AppraisalStatus({
    required this.message,
    this.loading = false,
    this.onRetry,
  });

  final String message;
  final bool loading;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (loading) ...[
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Text(
                  loading ? 'Повторна оцінка' : 'Оцінку не оновлено',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(message, style: const TextStyle(fontSize: 12.5, height: 1.4)),
          if (onRetry != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: onRetry,
                child: const Text('Ще раз'),
              ),
            ),
        ],
      ),
    );
  }
}

class _MoneyStat extends StatelessWidget {
  const _MoneyStat({
    required this.label,
    required this.value,
    this.color,
  });

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(fontSize: 9.5),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(label, style: Theme.of(context).textTheme.bodySmall),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 12.5, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

class _ItemEditResult {
  const _ItemEditResult({
    this.price,
    this.note,
    this.grade,
    this.seller,
    this.acquiredAt,
    this.setName,
  });

  final double? price;
  final String? note;
  final CoinGrade? grade;
  final String? seller;
  final DateTime? acquiredAt;
  final String? setName;
}

class _EditItemSheet extends StatefulWidget {
  const _EditItemSheet({required this.item});

  final CollectionItem item;

  @override
  State<_EditItemSheet> createState() => _EditItemSheetState();
}

class _EditItemSheetState extends State<_EditItemSheet> {
  late final TextEditingController _priceController;
  late final TextEditingController _noteController;
  late final TextEditingController _sellerController;
  late final TextEditingController _setController;
  late CoinGrade? _grade;
  DateTime? _acquiredAt;

  @override
  void initState() {
    super.initState();
    _priceController = TextEditingController(
      text: widget.item.purchasePriceUsd?.toStringAsFixed(0) ?? '',
    );
    _noteController = TextEditingController(text: widget.item.note ?? '');
    _sellerController = TextEditingController(text: widget.item.seller ?? '');
    _setController = TextEditingController(text: widget.item.setName ?? '');
    _grade = widget.item.grade;
    _acquiredAt = widget.item.acquiredAt;
  }

  @override
  void dispose() {
    _priceController.dispose();
    _noteController.dispose();
    _sellerController.dispose();
    _setController.dispose();
    super.dispose();
  }

  void _save() {
    final rawPrice = _priceController.text.trim().replaceAll(',', '.');
    final price = rawPrice.isEmpty ? null : double.tryParse(rawPrice);
    final note = _noteController.text.trim();
    final seller = _sellerController.text.trim();
    final setName = _setController.text.trim();
    Navigator.pop(
      context,
      _ItemEditResult(
        price: price,
        note: note.isEmpty ? null : note,
        grade: _grade,
        seller: seller.isEmpty ? null : seller,
        acquiredAt: _acquiredAt,
        setName: setName.isEmpty ? null : setName,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 10, 20, 20 + keyboard),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.sand,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Редагувати запис',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            'Дані зберігаються лише на пристрої.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (!widget.item.isArtifact) ...[
          const SizedBox(height: 16),
          const Text(
            'Стан монети',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              ChoiceChip(
                label: const Text('—'),
                selected: _grade == null,
                onSelected: (_) => setState(() => _grade = null),
                showCheckmark: false,
                visualDensity: VisualDensity.compact,
              ),
              for (final grade in CoinGrade.values)
                ChoiceChip(
                  label: Text(grade.code),
                  selected: _grade == grade,
                  onSelected: (_) => setState(() => _grade = grade),
                  showCheckmark: false,
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
          ],
          const SizedBox(height: 16),
          TextField(
            controller: _sellerController,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Продавець (опційно)',
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  _acquiredAt == null
                      ? 'Дата покупки не вказана'
                      : 'Куплено ${formatDate(_acquiredAt!)}',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
              ),
              TextButton(
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _acquiredAt ?? DateTime.now(),
                    firstDate: DateTime(1900),
                    lastDate: DateTime.now(),
                  );
                  if (picked == null) return;
                  setState(() => _acquiredAt = picked);
                },
                child: const Text('Обрати'),
              ),
              if (_acquiredAt != null)
                TextButton(
                  onPressed: () => setState(() => _acquiredAt = null),
                  child: const Text('Прибрати'),
                ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _setController,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Набір (опційно)',
              hintText: 'Наприклад: сестерції',
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _priceController,
            keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Ціна покупки, USD (опційно)',
              hintText: 'Наприклад: 320',
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _noteController,
            minLines: 2,
            maxLines: 4,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Нотатка (опційно)',
              hintText: 'Провенанс, продавець, особливості…',
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 50,
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _save,
              style: FilledButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.check, size: 19),
              label: const Text(
                'Зберегти',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
