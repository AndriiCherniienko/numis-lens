import 'dart:io';

import 'package:flutter/material.dart';

import '../models/artifact_dossier.dart';
import '../models/collection_item.dart';
import '../models/scan_subject.dart';
import '../services/coin_lookup.dart';
import '../services/collection_duplicates.dart';
import '../services/online_identification_service.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/app_card.dart';
import '../widgets/artifact_dossier_panel.dart';
import '../widgets/demo_banner.dart';
import '../widgets/marketplace_links.dart';
import '../widgets/online_ai_config_dialog.dart';

class ArtifactResultScreen extends StatefulWidget {
  const ArtifactResultScreen({
    super.key,
    required this.weightG,
    required this.lengthMm,
    required this.legend,
    this.pieceForm,
    this.overviewPath,
    this.detailPath,
  });

  final double weightG;
  final double lengthMm;
  final String legend;
  final String? pieceForm;
  final String? overviewPath;
  final String? detailPath;

  @override
  State<ArtifactResultScreen> createState() => _ArtifactResultScreenState();
}

class _ArtifactResultScreenState extends State<ArtifactResultScreen> {
  late final CoinLookup _lookup;
  bool _autoTried = false;
  bool _loading = false;
  bool _dossierLoading = false;
  bool _saving = false;
  String? _error;
  ArtifactIdentificationResult? _result;
  int? _picked;
  ArtifactDossier? _dossier;
  int _token = 0;

  bool get _hasPhotos =>
      widget.overviewPath != null || widget.detailPath != null;

  List<String> get _paths =>
      [widget.overviewPath, widget.detailPath].whereType<String>().toList();

  ArtifactGuess? get _guess {
    final result = _result;
    final index = _picked;
    if (result == null || index == null || index >= result.candidates.length) {
      return null;
    }
    return result.candidates[index];
  }

  @override
  void initState() {
    super.initState();
    _lookup = CoinLookup();
  }

  @override
  void dispose() {
    _token++;
    _lookup.close();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_autoTried) return;
    _autoTried = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeIdentify());
  }

  Future<void> _maybeIdentify() async {
    if (!mounted || !_hasPhotos) return;
    if (!AppScope.of(context).onlineConfigured) return;
    await _identify();
  }

  Future<void> _configure() async {
    final state = AppScope.of(context);
    final config = await showOnlineAiConfigDialog(context, state.onlineConfig);
    if (config == null) return;
    await state.saveOnlineConfig(config);
  }

  Future<void> _identify() async {
    final state = AppScope.of(context);
    if (!state.onlineConfigured) {
      await _configure();
      if (!mounted || !state.onlineConfigured) return;
    }
    final token = ++_token;
    setState(() {
      _loading = true;
      _error = null;
      _result = null;
      _picked = null;
      _dossier = null;
      _dossierLoading = false;
    });
    try {
      final result = await _lookup.artifacts.identify(
        config: state.onlineConfig,
        imagePaths: _paths,
        weightG: widget.weightG,
        lengthMm: widget.lengthMm,
        pieceForm: widget.pieceForm,
        legend: widget.legend,
      );
      if (!mounted || token != _token) return;
      final auto = !result.uncertain && result.candidates.isNotEmpty ? 0 : null;
      setState(() {
        _loading = false;
        _result = result;
        _picked = auto;
      });
      if (auto != null) await _research(result.candidates[auto], token);
    } on OnlineIdentificationException catch (error) {
      if (!mounted || token != _token) return;
      setState(() {
        _loading = false;
        _error = error.message;
      });
    } catch (error) {
      if (!mounted || token != _token) return;
      setState(() {
        _loading = false;
        _error = 'Не вдалося описати предмет: $error';
      });
    }
  }

  Future<void> _research(ArtifactGuess guess, int token) async {
    final state = AppScope.of(context);
    setState(() => _dossierLoading = true);
    try {
      final dossier = await _lookup.artifacts.research(
        config: state.onlineConfig,
        guess: guess,
        weightG: widget.weightG,
        lengthMm: widget.lengthMm,
        pieceForm: widget.pieceForm,
        legend: widget.legend,
        imagePaths: _paths,
      );
      if (!mounted || token != _token) return;
      setState(() {
        _dossier = dossier;
        _dossierLoading = false;
      });
    } on OnlineIdentificationException catch (error) {
      if (!mounted || token != _token) return;
      setState(() {
        _dossierLoading = false;
        _error = error.message;
      });
    } catch (error) {
      if (!mounted || token != _token) return;
      setState(() {
        _dossierLoading = false;
        _error = 'Не вдалося зібрати опис: $error';
      });
    }
  }

  Future<void> _select(int index) async {
    final result = _result;
    if (result == null || index >= result.candidates.length) return;
    final token = ++_token;
    setState(() {
      _picked = index;
      _dossier = null;
      _error = null;
    });
    await _research(result.candidates[index], token);
  }

  Future<void> _save() async {
    final guess = _guess;
    if (guess == null) return;
    final state = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final dossier = _dossier;
    final name = _text(dossier?.name) ?? guess.name;
    final category = _text(dossier?.category) ?? _text(guess.category);
    final period = _text(dossier?.period) ?? _text(guess.period);
    final matches = matchingSpecimens(
      items: state.items,
      name: name,
      year: period ?? '',
    );
    if (matches.isNotEmpty) {
      final keep = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Схожий предмет вже є'),
          content: const Text(
            'У колекції вже є запис із цією назвою і періодом. '
            'Можна зберегти ще один.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Скасувати'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Зберегти ще один'),
            ),
          ],
        ),
      );
      if (keep != true || !mounted) return;
    }

    setState(() => _saving = true);
    await state.add(
      CollectionItem(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        coinTypeId: 'artifact',
        weightG: widget.weightG,
        diameterMm: 0,
        lengthMm: widget.lengthMm,
        addedAt: DateTime.now(),
        obversePath: widget.overviewPath,
        reversePath: widget.detailPath,
        legend: widget.legend.isEmpty ? null : widget.legend,
        customName: name,
        customCountry: category,
        customYear: period,
        pieceForm: widget.pieceForm ??
            (dossier == null || dossier.condition == 'unknown'
                ? null
                : dossier.condition),
        subject: ScanSubject.artifact,
        dossierJson: dossier?.encode(),
      ),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    messenger.showSnackBar(SnackBar(content: Text('$name додано в колекцію')));
    navigator.popUntil((route) => route.isFirst);
  }

  String? _text(String? value) {
    final text = value?.trim() ?? '';
    return text.isEmpty ? null : text;
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final guess = _guess;
    final dossier = _dossier;
    final title = dossier?.name.isNotEmpty == true
        ? dossier!.name
        : guess?.name ?? 'Предмет ще не описано';
    final subtitle = [
      if ((dossier?.category ?? guess?.category ?? '').trim().isNotEmpty)
        (dossier?.category ?? guess?.category ?? '').trim(),
      if ((dossier?.period ?? guess?.period ?? '').trim().isNotEmpty)
        (dossier?.period ?? guess?.period ?? '').trim(),
    ].join(' · ');

    return Scaffold(
      appBar: AppBar(title: const Text('Предмет')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        children: [
          Row(
            children: [
              Expanded(child: _Shot(path: widget.overviewPath, label: 'Вигляд')),
              const SizedBox(width: 12),
              Expanded(child: _Shot(path: widget.detailPath, label: 'Деталь')),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          if (subtitle.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
          const SizedBox(height: 8),
          Text(
            [
              formatWeight(widget.weightG),
              'довжина ${formatDiameter(widget.lengthMm)}',
              if (PieceForm.fromStorage(widget.pieceForm) != null)
                PieceForm.fromStorage(widget.pieceForm)!.label,
            ].join(' · '),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 14),
          MarketplaceLinks(
            name: guess?.name ?? '',
            country: guess?.category ?? '',
            coins: false,
          ),
          const SizedBox(height: 14),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Розпізнавання за фото',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Text(
                  'Фото надсилається двічі: спершу щоб назвати предмет, '
                  'потім щоб зібрати опис. Стан монети, тираж і лоти тут не шукаються.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (_result != null) ...[
                  const SizedBox(height: 10),
                  for (var i = 0; i < _result!.candidates.length; i++)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(_result!.candidates[i].name),
                      subtitle: Text(
                        [
                          _result!.candidates[i].subtitle,
                          _result!.candidates[i].notes,
                        ].where((part) => part.isNotEmpty).join('\n'),
                      ),
                      trailing: _picked == i
                          ? const Icon(Icons.check_circle, color: AppColors.patina)
                          : null,
                      onTap: _loading || _dossierLoading ? null : () => _select(i),
                    ),
                  if (_result!.uncertain)
                    const Text(
                      'Модель не впевнена. Оберіть варіант вручну або перезніміть.',
                      style: TextStyle(fontSize: 12, color: AppColors.alert),
                    ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _error!,
                    style: const TextStyle(fontSize: 12, color: AppColors.alert),
                  ),
                ],
                const SizedBox(height: 10),
                if (!state.onlineConfigured)
                  TextButton(
                    onPressed: _loading ? null : _configure,
                    child: const Text('Налаштувати ключ AI'),
                  )
                else
                  FilledButton.tonalIcon(
                    onPressed: _loading || !_hasPhotos ? null : _identify,
                    icon: _loading
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.auto_awesome, size: 18),
                    label: Text(
                      _result == null ? 'Описати за фото' : 'Описати ще раз',
                    ),
                  ),
                if (_dossierLoading) ...[
                  const SizedBox(height: 10),
                  const LinearProgressIndicator(),
                ],
              ],
            ),
          ),
          if (dossier != null) ...[
            const SizedBox(height: 14),
            ArtifactDossierPanel(
              dossier: dossier,
              uahPerUsd: state.uahPerUsd,
            ),
          ],
          const SizedBox(height: 14),
          const DemoBanner(
            text:
                'Опис не підтверджує справжність і не є дозволом на зберігання знахідки.',
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        child: SizedBox(
          height: 52,
          child: FilledButton(
            onPressed: guess == null || _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Text(
                    'Зберегти в колекцію',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
          ),
        ),
      ),
    );
  }
}

class _Shot extends StatelessWidget {
  const _Shot({required this.path, required this.label});

  final String? path;
  final String label;

  @override
  Widget build(BuildContext context) {
    final file = path != null && File(path!).existsSync() ? File(path!) : null;
    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Container(
            height: 140,
            width: double.infinity,
            color: AppColors.sand.withValues(alpha: 0.45),
            child: file == null
                ? const Icon(Icons.hide_image_outlined)
                : Image.file(file, fit: BoxFit.cover),
          ),
        ),
        const SizedBox(height: 4),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
