import 'package:flutter/material.dart';

import '../services/online_identification_service.dart';
import '../theme/app_theme.dart';

Future<OnlineAiConfig?> showOnlineAiConfigDialog(
  BuildContext context,
  OnlineAiConfig initial,
) {
  return showDialog<OnlineAiConfig>(
    context: context,
    builder: (_) => OnlineAiConfigDialog(initial: initial),
  );
}

class OnlineAiConfigDialog extends StatefulWidget {
  const OnlineAiConfigDialog({super.key, required this.initial});

  final OnlineAiConfig initial;

  @override
  State<OnlineAiConfigDialog> createState() => _OnlineAiConfigDialogState();
}

class _OnlineAiConfigDialogState extends State<OnlineAiConfigDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _baseUrlController;
  late final TextEditingController _modelController;
  late final TextEditingController _apiKeyController;
  late bool _enabled;
  bool _obscureKey = true;

  @override
  void initState() {
    super.initState();
    _baseUrlController = TextEditingController(text: widget.initial.baseUrl);
    _modelController = TextEditingController(text: widget.initial.model);
    _apiKeyController = TextEditingController(text: widget.initial.apiKey);
    _enabled = widget.initial.enabled;
  }

  @override
  void dispose() {
    _baseUrlController.dispose();
    _modelController.dispose();
    _apiKeyController.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(
      OnlineAiConfig(
        enabled: _enabled,
        baseUrl: _baseUrlController.text.trim(),
        model: _modelController.text.trim(),
        apiKey: _apiKeyController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bodySmall = Theme.of(context).textTheme.bodySmall;
    return AlertDialog(
      title: const Text('Онлайн-розпізнавання'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _enabled,
                onChanged: (value) => setState(() => _enabled = value),
                title: const Text(
                  'Увімкнути',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  'Мережа — лише за вашим запуском розпізнавання (або коли локальний каталог не знайшов збігу).',
                  style: bodySmall,
                ),
                activeThumbColor: AppColors.bronze,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _baseUrlController,
                keyboardType: TextInputType.url,
                autocorrect: false,
                decoration: const InputDecoration(
                  labelText: 'Base URL',
                  hintText: 'https://api.openai.com/v1',
                  helperText: 'OpenAI-сумісний API: Gemini, OpenAI, OpenRouter, свій сервер',
                  helperMaxLines: 2,
                ),
                validator: (value) {
                  final text = (value ?? '').trim();
                  if (!_enabled) return null;
                  if (text.isEmpty) return 'Вкажіть Base URL';
                  final uri = Uri.tryParse(text);
                  if (uri == null ||
                      !uri.hasScheme ||
                      !(uri.scheme == 'https' || uri.scheme == 'http') ||
                      uri.host.isEmpty) {
                    return 'Потрібен повний http(s)-URL';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _modelController,
                autocorrect: false,
                decoration: const InputDecoration(
                  labelText: 'Модель',
                  hintText: 'gemini-3.5-flash-lite',
                  helperText: 'Наприклад: gemini-3.5-flash-lite, gpt-4o-mini',
                ),
                validator: (value) {
                  if (!_enabled) return null;
                  return (value ?? '').trim().isEmpty
                      ? 'Вкажіть назву моделі'
                      : null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _apiKeyController,
                autocorrect: false,
                enableSuggestions: false,
                obscureText: _obscureKey,
                decoration: InputDecoration(
                  labelText: 'API-ключ',
                  helperText:
                      'Безкоштовно: Google AI Studio → aistudio.google.com/apikey (Gemini, без картки) або OpenRouter',
                  helperMaxLines: 3,
                  suffixIcon: IconButton(
                    onPressed: () =>
                        setState(() => _obscureKey = !_obscureKey),
                    icon: Icon(
                      _obscureKey
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 19,
                    ),
                  ),
                ),
                validator: (value) {
                  if (!_enabled) return null;
                  return (value ?? '').trim().isEmpty
                      ? 'Вкажіть API-ключ'
                      : null;
                },
              ),
              const SizedBox(height: 12),
              Text(
                'Ключ зберігається лише на цьому пристрої. Під час розпізнавання фото монети надсилається обраному AI-провайдеру. Для тестів створіть окремий ключ із лімітом витрат.',
                style: bodySmall?.copyWith(fontSize: 10.5),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Скасувати'),
        ),
        FilledButton(
          onPressed: _save,
          child: const Text('Зберегти'),
        ),
      ],
    );
  }
}
