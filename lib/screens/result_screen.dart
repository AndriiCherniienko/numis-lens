import 'package:flutter/material.dart';

import '../models/collection_item.dart';
import '../models/coin_dossier.dart';
import '../models/coin_grade.dart';
import '../models/coin_metal.dart';
import '../models/coin_type.dart';
import '../services/coin_lookup.dart';
import '../services/collection_duplicates.dart';
import '../services/measurement_cross_check.dart';
import '../services/online_coin_factory.dart';
import '../services/online_identification_service.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/app_card.dart';
import '../widgets/coin_avatar.dart';
import '../widgets/coin_dossier_panel.dart';
import '../widgets/comps_block.dart';
import '../widgets/confidence_chip.dart';
import '../widgets/demo_banner.dart';
import '../widgets/grade_selector.dart';
import '../widgets/marketplace_links.dart';
import '../widgets/online_ai_config_dialog.dart';
import '../widgets/price_history_chart.dart';
import '../widgets/value_card.dart';

class ResultScreen extends StatefulWidget {
  const ResultScreen({
    super.key,
    required this.weightG,
    required this.diameterMm,
    required this.metal,
    required this.legend,
    this.obversePath,
    this.reversePath,
  });

  final double weightG;
  final double diameterMm;
  final CoinMetal metal;
  final String legend;
  final String? obversePath;
  final String? reversePath;

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  CoinGrade _grade = CoinGrade.fine;
  bool _saving = false;

  bool _onlineLoading = false;
  String? _onlineError;
  OnlineIdentificationResult? _onlineResult;
  bool _autoOnlineTried = false;
  int? _pickedGuessIndex;

  CoinDossier? _dossier;
  bool _dossierLoading = false;
  String? _dossierError;
  int _dossierToken = 0;
  late final CoinLookup _lookup;

  bool get _hasPhotos =>
      widget.obversePath != null || widget.reversePath != null;

  List<String> get _photoPaths =>
      [widget.obversePath, widget.reversePath].whereType<String>().toList();

  OnlineCoinGuess? get _pickedGuess {
    final result = _onlineResult;
    final index = _pickedGuessIndex;
    if (result == null || index == null || index >= result.candidates.length) {
      return null;
    }
    return result.candidates[index];
  }

  List<FactCheck> get _facts {
    final dossier = _dossier;
    if (dossier == null) return const [];
    return MeasurementCrossCheck.assemble(
      dossier: dossier,
      weightG: widget.weightG,
      diameterMm: widget.diameterMm,
      metalLabel: widget.metal.label,
    );
  }

  CoinType get _coin {
    final guess = _pickedGuess;
    if (guess == null) {
      return CoinType(
        id: 'untitled',
        name: 'Монета без назви',
        ruler: '',
        denomination: '—',
        mint: '—',
        dateLabel: '—',
        metal: widget.metal,
        weightG: widget.weightG,
        diameterMm: widget.diameterMm,
        reference: '',
        obverse: '—',
        reverse: '—',
        estimateLow: 0,
        estimateHigh: 0,
        comps: const [],
      );
    }
    return buildOnlineCoinType(
      guess: guess,
      metal: widget.metal,
      weightG: widget.weightG,
      diameterMm: widget.diameterMm,
      dossier: _dossier,
    );
  }

  @override
  void initState() {
    super.initState();
    _lookup = CoinLookup();
  }

  @override
  void dispose() {
    _lookup.close();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_autoOnlineTried) return;
    _autoOnlineTried = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeOnline());
  }

  /// AI is the primary identification, so run it right away when the user
  /// already has a key and at least one photo.
  Future<void> _maybeOnline() async {
    if (!mounted) return;
    final appState = AppScope.of(context);
    if (!_hasPhotos || !appState.onlineConfigured) return;
    await _recognizeOnline();
  }

  Future<void> _configureOnline() async {
    final appState = AppScope.of(context);
    final config = await showOnlineAiConfigDialog(
      context,
      appState.onlineConfig,
    );
    if (config == null) return;
    await appState.saveOnlineConfig(config);
  }

  Future<void> _recognizeOnline() async {
    final appState = AppScope.of(context);
    if (!appState.onlineConfigured) {
      await _configureOnline();
      if (!mounted || !appState.onlineConfigured) return;
    }
    final paths = _photoPaths;

    setState(() {
      _onlineLoading = true;
      _onlineError = null;
      _pickedGuessIndex = null;
      _dossier = null;
      _dossierError = null;
      _dossierLoading = false;
      _dossierToken++;
    });
    try {
      final result = await _lookup.identify(
        config: appState.onlineConfig,
        imagePaths: paths,
        weightG: widget.weightG,
        diameterMm: widget.diameterMm,
        metalLabel: widget.metal.label,
        legend: widget.legend,
      );
      if (!mounted) return;
      final autoIndex =
          !result.uncertain && result.candidates.isNotEmpty ? 0 : null;
      setState(() {
        _onlineResult = result;
        _pickedGuessIndex = autoIndex;
      });
      if (autoIndex != null) {
        await _loadDossier(result.candidates[autoIndex]);
      }
    } on OnlineIdentificationException catch (error) {
      if (!mounted) return;
      setState(() => _onlineError = error.message);
    } catch (error) {
      if (!mounted) return;
      setState(() => _onlineError = 'Помилка онлайн-розпізнавання: $error');
    } finally {
      if (mounted) setState(() => _onlineLoading = false);
    }
  }

  Future<void> _loadDossier(OnlineCoinGuess guess) async {
    final appState = AppScope.of(context);
    final token = ++_dossierToken;
    setState(() {
      _dossierLoading = true;
      _dossierError = null;
      _dossier = null;
    });
    try {
      final dossier = await _lookup.research(
        config: appState.onlineConfig,
        guess: guess,
        weightG: widget.weightG,
        diameterMm: widget.diameterMm,
        metalLabel: widget.metal.label,
        legend: widget.legend,
        imagePaths: _photoPaths,
      );
      if (!mounted || token != _dossierToken) return;
      setState(() => _dossier = dossier);
    } on OnlineIdentificationException catch (error) {
      if (!mounted || token != _dossierToken) return;
      setState(() => _dossierError = error.message);
    } catch (error) {
      if (!mounted || token != _dossierToken) return;
      setState(() => _dossierError = 'Не вдалося зібрати досьє: $error');
    } finally {
      if (mounted && token == _dossierToken) {
        setState(() => _dossierLoading = false);
      }
    }
  }

  void _selectGuess(int index) {
    final result = _onlineResult;
    if (result == null) return;
    if (_pickedGuessIndex == index) {
      _dossierToken++;
      setState(() {
        _pickedGuessIndex = null;
        _dossier = null;
        _dossierError = null;
        _dossierLoading = false;
      });
      return;
    }
    setState(() => _pickedGuessIndex = index);
    _loadDossier(result.candidates[index]);
  }

  Future<void> _save() async {
    final guess = _pickedGuess;
    if (guess == null) return;
    final appState = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final coin = _coin;
    final dossier = _dossier;
    final country = _textOrNull(dossier?.ruler) ?? _textOrNull(guess.country);
    final year = _textOrNull(dossier?.dateLabel) ?? _textOrNull(guess.year);
    final matches = matchingSpecimens(
      items: appState.items,
      name: guess.name,
      year: year ?? '',
    );
    if (matches.isNotEmpty) {
      final preview = matches
          .take(3)
          .map((item) {
            final savedYear = item.customYear?.trim() ?? '';
            final savedName = item.customName?.trim() ?? 'Монета';
            return savedYear.isEmpty ? savedName : '$savedName · $savedYear';
          })
          .join('\n');
      final extra = matches.length > 3 ? '\nі ще ${matches.length - 3}' : '';
      final keep = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Схожа монета вже є'),
          content: Text(
            'У колекції вже є запис із цією назвою і роком. '
            'Можна зберегти ще один екземпляр.\n\n$preview$extra',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Скасувати'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Зберегти ще одну'),
            ),
          ],
        ),
      );
      if (keep != true || !mounted) return;
    }

    setState(() => _saving = true);
    await appState.add(
      CollectionItem(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        coinTypeId: coin.id,
        weightG: widget.weightG,
        diameterMm: widget.diameterMm,
        addedAt: DateTime.now(),
        obversePath: widget.obversePath,
        reversePath: widget.reversePath,
        legend: widget.legend.isEmpty ? null : widget.legend,
        grade: _grade,
        customName: guess.name,
        customCountry: country,
        customYear: year,
        customMetal: widget.metal.name,
        dossierJson: dossier?.encode(),
      ),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    messenger.showSnackBar(
      SnackBar(content: Text('${coin.name} додано в колекцію')),
    );
    navigator.popUntil((route) => route.isFirst);
  }

  String _guessConfidenceLabel(double value) {
    if (value >= 0.8) return 'Висока';
    if (value >= 0.6) return 'Середня';
    return 'Низька';
  }

  String? _textOrNull(String? value) {
    final text = value?.trim() ?? '';
    return text.isEmpty ? null : text;
  }

  Widget _buildOnlineCard(BuildContext context, AppState appState) {
    final theme = Theme.of(context);
    final result = _onlineResult;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.auto_awesome,
                size: 18,
                color: AppColors.bronzeDark,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Розпізнавання за фото',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.patina.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Text(
                  'AI',
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                    color: AppColors.patina,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Фото надсилається двічі: спершу щоб назвати монету, потім щоб '
            'звірити факти, рідкісність і орієнтири ринків.',
            style: theme.textTheme.bodySmall,
          ),
          if (result != null) ...[
            const SizedBox(height: 10),
            for (var i = 0; i < result.candidates.length; i++)
              _OnlineGuessTile(
                guess: result.candidates[i],
                selected: _pickedGuessIndex == i,
                onTap: () => _selectGuess(i),
              ),
            if (result.uncertain)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Модель не впевнена — перевірте фото, вагу й діаметр.',
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.4,
                    color: AppColors.alert,
                  ),
                ),
              ),
          ],
          if (_onlineError != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.alert.withValues(alpha: 0.09),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _onlineError!,
                style: const TextStyle(
                  fontSize: 11.5,
                  height: 1.4,
                  color: AppColors.alert,
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          if (!appState.onlineConfigured)
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Потрібен безкоштовний ключ: Google AI Studio або OpenRouter.',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
                TextButton(
                  onPressed: _onlineLoading ? null : _configureOnline,
                  child: const Text('Налаштувати'),
                ),
              ],
            )
          else
            SizedBox(
              width: double.infinity,
              child: FilledButton.tonalIcon(
                onPressed: (_onlineLoading || !_hasPhotos)
                    ? null
                    : _recognizeOnline,
                icon: _onlineLoading
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.auto_awesome, size: 18),
                label: Text(
                  result == null ? 'Розпізнати за фото' : 'Розпізнати ще раз',
                ),
              ),
            ),
          if (!_hasPhotos)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Спочатку додайте фото монети.',
                style: theme.textTheme.bodySmall?.copyWith(fontSize: 10.5),
              ),
            ),
          if (result != null) ...[
            const SizedBox(height: 8),
            Text(
              'AI може помилятися; це не експертиза. Звірте вагу, діаметр і метал.',
              style: theme.textTheme.bodySmall?.copyWith(fontSize: 10),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppScope.of(context);
    final guess = _pickedGuess;
    final coin = appState.effectiveCoin(_coin);
    final subtitleParts = [coin.ruler, coin.dateLabel]
        .where((part) => part.trim().isNotEmpty && part.trim() != '—')
        .toList();
    final subtitle = subtitleParts.isNotEmpty
        ? subtitleParts.join(' · ')
        : '${formatWeight(coin.weightG)} · ${formatDiameter(coin.diameterMm)} · ${coin.metal.label}';

    return Scaffold(
      appBar: AppBar(title: const Text('Результат')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        children: [
          if (!_hasPhotos) ...[
            const _NoPhotosNotice(),
            const SizedBox(height: 14),
          ],
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CoinAvatar(
                coin: coin,
                size: 118,
                imagePath: widget.obversePath,
              ),
              const SizedBox(width: 18),
              CoinAvatar(
                coin: coin,
                size: 118,
                imagePath: widget.reversePath,
              ),
            ],
          ),
          const SizedBox(height: 16),
          _HeaderLabel(
            text: guess == null ? 'МОНЕТА ЩЕ НЕ ВИЗНАЧЕНА' : 'ВАРІАНТ ВІД AI',
            color: guess == null ? AppColors.muted : AppColors.patina,
          ),
          Text(
            guess?.name ?? 'Оберіть варіант',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (guess != null) ...[
            const SizedBox(height: 10),
            Center(
              child: ConfidenceChip(
                label: _guessConfidenceLabel(guess.confidence),
                score: guess.confidence,
              ),
            ),
            const SizedBox(height: 4),
            Center(
              child: Text(
                'AI · ${(guess.confidence * 100).round()}% впевненості · не експертиза',
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(fontSize: 10),
              ),
            ),
          ],
          const SizedBox(height: 18),
          _buildOnlineCard(context, appState),
          const SizedBox(height: 14),
          if (guess == null)
            const _NoVariantNote()
          else ...[
            _AiVariantNote(),
            const SizedBox(height: 12),
            AppCard(
              child: GradeSelector(
                selected: _grade,
                onChanged: (grade) => setState(() => _grade = grade),
              ),
            ),
            const SizedBox(height: 12),
            ValueCard(
              coin: coin,
              grade: _grade,
              gradeBands: _dossier != null && _dossier!.supportsIdentification
                  ? _dossier!.gradeBands
                  : const [],
              uahPerUsd: appState.uahPerUsd,
              note: _dossier?.valueReason,
              caution: MeasurementCrossCheck.valueCaution(
                _facts,
                supportsIdentification:
                    _dossier?.supportsIdentification ?? true,
              ),
            ),
            const SizedBox(height: 14),
            MarketplaceLinks(
              name: guess.name,
              year: guess.year,
              country: guess.country,
            ),
            const SizedBox(height: 14),
            _LookupSteps(
              marketReady: _dossier != null,
              marketLoading: _dossierLoading,
              marketFailed: _dossierError != null,
            ),
            const SizedBox(height: 14),
            CoinDossierPanel(
              dossier: _dossier,
              facts: _facts,
              loading: _dossierLoading,
              error: _dossierError,
              onRetry: () {
                final selected = _pickedGuess;
                if (selected != null) _loadDossier(selected);
              },
            ),
            const SizedBox(height: 14),
            PriceHistoryChart(coin: coin),
            const SizedBox(height: 14),
            CompsBlock(coin: coin),
          ],
          const SizedBox(height: 14),
          const DemoBanner(
            text: 'AI може помилятися. Орієнтири ринку — це типові діапазони '
                'або згадки моделі, а не підтверджені лоти. Перед покупкою '
                'звірте ціну на самому майданчику.',
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        child: SizedBox(
          height: 52,
          child: FilledButton.icon(
            onPressed: (_saving || guess == null) ? null : _save,
            style: FilledButton.styleFrom(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            icon: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.bookmark_add_outlined, size: 19),
            label: const Text(
              'Додати в колекцію',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ),
      ),
    );
  }
}

class _LookupSteps extends StatelessWidget {
  const _LookupSteps({
    required this.marketReady,
    required this.marketLoading,
    required this.marketFailed,
  });

  final bool marketReady;
  final bool marketLoading;
  final bool marketFailed;

  @override
  Widget build(BuildContext context) {
    final marketLabel = marketReady
        ? 'Паспорт і ринок готові'
        : marketFailed
            ? 'Паспорт не зібрався'
            : marketLoading
                ? 'Збираємо паспорт і ринок'
                : 'Паспорт і ринок';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const _StepPill(label: '1 · Назва', done: true, failed: false),
            const SizedBox(width: 8),
            Expanded(
              child: _StepPill(
                label: '2 · $marketLabel',
                done: marketReady,
                failed: marketFailed,
              ),
            ),
          ],
        ),
        if (marketLoading) ...[
          const SizedBox(height: 8),
          Text(
            'Монету можна зберегти зараз. Паспорт і ринок довантажаться в її картці.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 11),
          ),
        ],
      ],
    );
  }
}

class _StepPill extends StatelessWidget {
  const _StepPill({
    required this.label,
    required this.done,
    required this.failed,
  });

  final String label;
  final bool done;
  final bool failed;

  @override
  Widget build(BuildContext context) {
    final color = failed
        ? AppColors.alert
        : done
            ? AppColors.patina
            : AppColors.bronzeDark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        maxLines: 2,
        style: TextStyle(
          fontSize: 11,
          height: 1.25,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class _NoPhotosNotice extends StatelessWidget {
  const _NoPhotosNotice();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.alert.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.alert.withValues(alpha: 0.28)),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.no_photography_outlined,
                  size: 18, color: AppColors.alert),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Немає фото монети',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          SizedBox(height: 8),
          Text(
            'AI-розпізнавання працює за зображенням. Поверніться й додайте хоча б аверс — без фото визначити монету неможливо.',
            style: TextStyle(fontSize: 12.5, height: 1.4),
          ),
        ],
      ),
    );
  }
}

class _NoVariantNote extends StatelessWidget {
  const _NoVariantNote();

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.touch_app_outlined, size: 18, color: AppColors.muted),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Оберіть правильний варіант вище — і зможете додати свої лоти, '
              'побачити медіану та зберегти монету в колекцію.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

class _HeaderLabel extends StatelessWidget {
  const _HeaderLabel({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.1,
              color: color,
            ),
      ),
    );
  }
}

class _AiVariantNote extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.patina.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.patina.withValues(alpha: 0.35)),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.link, size: 18, color: AppColors.patina),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Нижче — паспорт від AI: звірка з вашими вимірами, рідкісність '
              'і орієнтири майданчиків. Це не виписка з аукціону. Свої реальні '
              'лоти додавайте в «Порівняння цін» — саме вони входять у медіану.',
              style: TextStyle(fontSize: 12, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

class _OnlineGuessTile extends StatelessWidget {
  const _OnlineGuessTile({
    required this.guess,
    required this.selected,
    required this.onTap,
  });

  final OnlineCoinGuess guess;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = guess.confidence >= 0.7
        ? AppColors.patina
        : guess.confidence >= 0.45
            ? AppColors.bronzeDark
            : AppColors.alert;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.bronze.withValues(alpha: 0.10)
              : AppColors.sand.withValues(alpha: 0.28),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected
                ? AppColors.bronze.withValues(alpha: 0.55)
                : Colors.transparent,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  selected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  size: 18,
                  color: selected ? AppColors.bronzeDark : AppColors.muted,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    guess.name,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight:
                          selected ? FontWeight.w800 : FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${(guess.confidence * 100).round()}%',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
              ],
            ),
            if (guess.subtitle.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2, left: 26),
                child: Text(
                  guess.subtitle,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            if (guess.notes.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4, left: 26),
                child: Text(
                  guess.notes,
                  style: const TextStyle(fontSize: 11.5, height: 1.35),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
