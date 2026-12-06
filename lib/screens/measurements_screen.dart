import 'dart:io';

import 'package:flutter/material.dart';

import '../models/coin_metal.dart';
import '../models/scan_subject.dart';
import '../services/metal_detector.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/demo_banner.dart';
import 'artifact_result_screen.dart';
import 'result_screen.dart';

class MeasurementsScreen extends StatefulWidget {
  const MeasurementsScreen({
    super.key,
    this.subject = ScanSubject.coin,
    this.obversePath,
    this.reversePath,
  });

  final ScanSubject subject;
  final String? obversePath;
  final String? reversePath;

  @override
  State<MeasurementsScreen> createState() => _MeasurementsScreenState();
}

class _MeasurementsScreenState extends State<MeasurementsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _weightController = TextEditingController();
  final _diameterController = TextEditingController();
  final _legendController = TextEditingController();

  CoinMetal _metal = CoinMetal.silver;
  PieceForm? _pieceForm;
  bool _identifying = false;
  bool _detectingMetal = false;
  bool _metalReady = false;

  bool get _artifact => widget.subject.isArtifact;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_metalReady || _artifact) return;
    _metalReady = true;
    final saved = AppScope.of(context).lastMetal;
    if (saved != null) _metal = saved;
  }

  @override
  void dispose() {
    _weightController.dispose();
    _diameterController.dispose();
    _legendController.dispose();
    super.dispose();
  }

  double? _optional(String value) {
    final text = value.trim();
    if (text.isEmpty) return null;
    return double.tryParse(text.replaceAll(',', '.'));
  }

  String? _optionalRange(String? value, double min, double max, String range) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return null;
    final parsed = double.tryParse(text.replaceAll(',', '.'));
    if (parsed == null) return 'Введіть число';
    if (parsed < min || parsed > max) return range;
    return null;
  }

  Future<void> _detectMetal() async {
    final path = widget.obversePath ?? widget.reversePath;
    if (path == null) return;

    setState(() => _detectingMetal = true);
    final detection = await MetalDetector().detectFromFile(path);
    if (!mounted) return;
    setState(() {
      _detectingMetal = false;
      if (detection != null) _metal = detection.metal;
    });

    final messenger = ScaffoldMessenger.of(context);
    if (detection == null) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Не вдалося проаналізувати фото. Виберіть метал вручну.',
          ),
        ),
      );
      return;
    }
    messenger.showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 4),
        content: Text(
          '${detection.metal.label}: ${detection.note} '
          'Впевненість ${(detection.confidence * 100).round()}%.',
        ),
      ),
    );
  }

  Future<void> _identify() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final weight = _optional(_weightController.text) ?? 0;
    final size = _optional(_diameterController.text) ?? 0;
    final legend = _legendController.text.trim();

    if (!_artifact) {
      final state = AppScope.of(context);
      await state.setLastMetal(_metal);
    }

    setState(() => _identifying = true);
    await Future<void>.delayed(const Duration(milliseconds: 450));

    if (!mounted) return;
    setState(() => _identifying = false);

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _artifact
            ? ArtifactResultScreen(
                weightG: weight,
                lengthMm: size,
                pieceForm: _pieceForm?.name,
                legend: legend,
                overviewPath: widget.obversePath,
                detailPath: widget.reversePath,
              )
            : ResultScreen(
                weightG: weight,
                diameterMm: size,
                metal: _metal,
                legend: legend,
                obversePath: widget.obversePath,
                reversePath: widget.reversePath,
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_artifact ? 'Метрики предмета' : 'Метрики монети'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            Row(
              children: [
                _Thumb(
                  path: widget.obversePath,
                  label: _artifact ? 'Вигляд' : 'Аверс',
                ),
                const SizedBox(width: 12),
                _Thumb(
                  path: widget.reversePath,
                  label: _artifact ? 'Деталь' : 'Реверс',
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    _artifact
                        ? 'Вага й довжина необов’язкові. Порожнє поле лишається невідомим і не стає нулем.'
                        : 'Вага й діаметр необов’язкові. З ними звірка точніша, без них скан усе одно йде далі.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            const Text(
              'Основні метрики',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _weightController,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Вага, г (необов’язково)',
                      hintText: '3.8',
                    ),
                    validator: (value) => _artifact
                        ? _optionalRange(value, 0.2, 2000, 'Від 0.2 до 2000 г')
                        : _optionalRange(value, 0.5, 30, 'Від 0.5 до 30 г'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _diameterController,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: _artifact
                          ? 'Довжина, мм (необов’язково)'
                          : 'Діаметр, мм (необов’язково)',
                      hintText: _artifact ? '120' : '18',
                    ),
                    validator: (value) => _artifact
                        ? _optionalRange(value, 5, 800, 'Від 5 до 800 мм')
                        : _optionalRange(value, 5, 60, 'Від 5 до 60 мм'),
                  ),
                ),
              ],
            ),
            if (_artifact) ...[
              const SizedBox(height: 20),
              const Text(
                'Цілісність',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('Не сказано'),
                    selected: _pieceForm == null,
                    onSelected: (_) => setState(() => _pieceForm = null),
                    showCheckmark: false,
                  ),
                  for (final form in PieceForm.values)
                    ChoiceChip(
                      label: Text(form.label),
                      selected: _pieceForm == form,
                      onSelected: (_) => setState(() => _pieceForm = form),
                      showCheckmark: false,
                    ),
                ],
              ),
            ],
            if (!_artifact) ...[
            const SizedBox(height: 20),
            const Text(
              'Метал',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: CoinMetal.values.map((metal) {
                final selected = metal == _metal;
                return ChoiceChip(
                  label: Text('${metal.label} · ${metal.shortLabel}'),
                  selected: selected,
                  onSelected: (_) => setState(() => _metal = metal),
                  selectedColor: AppColors.bronze.withValues(alpha: 0.16),
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: selected
                        ? AppColors.bronzeDark
                        : Theme.of(context).textTheme.bodyMedium?.color,
                  ),
                  side: BorderSide(
                    color: selected
                        ? AppColors.bronze.withValues(alpha: 0.5)
                        : AppColors.sand,
                  ),
                  showCheckmark: false,
                );
              }).toList(),
            ),
            if (widget.obversePath != null || widget.reversePath != null) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _detectingMetal ? null : _detectMetal,
                icon: _detectingMetal
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.palette_outlined, size: 18),
                label: const Text('Визначити метал за фото'),
              ),
              const SizedBox(height: 4),
              Text(
                'Евристика за кольором центру фото. Світло, фон і патина впливають на результат.',
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(fontSize: 10.5),
              ),
            ],
            ],
            const SizedBox(height: 20),
            TextFormField(
              controller: _legendController,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: _artifact
                    ? 'Клеймо, проба, напис (опційно)'
                    : 'Легенда або опис (опційно)',
                hintText: _artifact
                    ? 'Наприклад: 585, клеймо майстра'
                    : 'Наприклад: CAESAR, сова, орел',
              ),
            ),
            const SizedBox(height: 18),
            const DemoBanner(
              text:
                  'Далі фото надсилається AI-провайдеру для розпізнавання. Потрібен безкоштовний ключ у налаштуваннях.',
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        child: SizedBox(
          height: 52,
          child: FilledButton(
            onPressed: _identifying ? null : _identify,
            style: FilledButton.styleFrom(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            child: _identifying
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Text(
                    _artifact ? 'Описати предмет' : 'Ідентифікувати',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
          ),
        ),
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({required this.path, required this.label});

  final String? path;
  final String label;

  @override
  Widget build(BuildContext context) {
    final file = path != null && File(path!).existsSync() ? File(path!) : null;
    return Column(
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.sand.withValues(alpha: 0.5),
            border: Border.all(color: AppColors.sand),
          ),
          child: ClipOval(
            child: file != null
                ? Image.file(file, fit: BoxFit.cover)
                : Icon(
                    Icons.center_focus_weak,
                    color: AppColors.bronze.withValues(alpha: 0.7),
                  ),
          ),
        ),
        const SizedBox(height: 4),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
