import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../services/collection_backup.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/app_card.dart';
import '../widgets/demo_banner.dart';
import '../widgets/online_ai_config_dialog.dart';
import 'guide_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _clearCollection(BuildContext context, AppState state) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Очистити колекцію?'),
        content: const Text('Усі збережені монети буде видалено.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Скасувати'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Очистити'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await state.clear();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Колекцію очищено')),
    );
  }

  Future<void> _editOnlineAi(BuildContext context, AppState state) async {
    final config = await showOnlineAiConfigDialog(context, state.onlineConfig);
    if (config == null || !context.mounted) return;
    await state.saveOnlineConfig(config);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          config.isReady
              ? 'Онлайн-розпізнавання увімкнено'
              : 'Налаштування AI збережено',
        ),
      ),
    );
  }

  Future<void> _editUahRate(BuildContext context, AppState state) async {
    final saved = await showDialog<double>(
      context: context,
      builder: (context) => _UahRateDialog(initial: state.uahPerUsd),
    );
    if (saved == null) return;
    await state.setUahPerUsd(saved < 0 ? null : saved);
  }

  Future<void> _exportBackup(BuildContext context, AppState state) async {
    if (state.items.isEmpty && state.userCompCount == 0 && state.wants.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Немає даних для копії')),
      );
      return;
    }
    var dialogOpen = true;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );
    try {
      final file = await CollectionBackupService().exportToFile(
        items: state.items,
        userComps: state.userCompsByCoin,
        wants: state.wants,
      );
      if (context.mounted) {
        Navigator.of(context).pop();
        dialogOpen = false;
      }
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile(
              file.path,
              mimeType: 'application/zip',
              name: file.uri.pathSegments.last,
            ),
          ],
          subject: 'Копія колекції Numis Lens',
          text: 'Резервна копія колекції Numis Lens',
        ),
      );
    } catch (error) {
      if (context.mounted && dialogOpen) {
        Navigator.of(context).pop();
      }
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Не вдалося зберегти копію: $error')),
        );
      }
    }
  }

  Future<void> _importBackup(BuildContext context, AppState state) async {
    final picked = await FilePicker.pickFiles(
      dialogTitle: 'Копія колекції',
      type: FileType.custom,
      allowedExtensions: const ['zip'],
    );
    if (picked.isEmpty || !context.mounted) return;
    if (state.items.isNotEmpty || state.userCompCount > 0) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Замінити колекцію?'),
          content: const Text(
            'Поточні монети, фото, нотатки й ваші лоти буде замінено вмістом копії. Список бажаного замінюється, лише якщо він є у файлі.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Скасувати'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Замінити'),
            ),
          ],
        ),
      );
      if (confirmed != true || !context.mounted) return;
    }
    try {
      final path = picked.first.path;
      if (path == null) {
        throw const CollectionBackupException('Файл копії недоступний');
      }
      final restored = await CollectionBackupService().importFile(File(path));
      await state.replaceCollection(
        items: restored.items,
        userComps: restored.userComps,
      );
      final wants = restored.wants;
      if (wants != null) await state.replaceWants(wants);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Відновлено монет: ${restored.items.length}'),
        ),
      );
    } on CollectionBackupException catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message)),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не вдалося відновити копію: $error')),
      );
    }
  }

  void _showAbout(BuildContext context) {    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Numis Lens · offline MVP'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'AI-сканер монет із локальною колекцією та вашими лотами.',
              style: TextStyle(height: 1.4),
            ),
            const SizedBox(height: 12),
            const Text(
              'Без авторизації та серверів. Розпізнавання — через AI-провайдера, '
              'ціни й історія продажів — з лотів, які ви додаєте самі. '
              'Усі дані зберігаються на пристрої.',
              style: TextStyle(fontSize: 13, height: 1.4),
            ),
            const SizedBox(height: 12),
            const Text(
              'AI може помилятися. Реальні API маркетплейсів і синхронізація — наступні етапи.',
              style: TextStyle(fontSize: 12, height: 1.4),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Закрити'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
        children: [
          const Text(
            'Ще',
            style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            'MVP без авторизації: усі дані зберігаються на пристрої.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 18),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Оформлення',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  'Тема застосунку. Зміна застосовується одразу.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                SegmentedButton<ThemeMode>(
                  showSelectedIcon: false,
                  style: const ButtonStyle(
                    visualDensity: VisualDensity.compact,
                    padding: WidgetStatePropertyAll(
                      EdgeInsets.symmetric(horizontal: 8),
                    ),
                  ),
                  segments: const [
                    ButtonSegment(
                      value: ThemeMode.system,
                      icon: Icon(Icons.brightness_auto, size: 15),
                      label: Text('Авто'),
                    ),
                    ButtonSegment(
                      value: ThemeMode.light,
                      icon: Icon(Icons.light_mode, size: 15),
                      label: Text('Світла'),
                    ),
                    ButtonSegment(
                      value: ThemeMode.dark,
                      icon: Icon(Icons.dark_mode, size: 15),
                      label: Text('Темна'),
                    ),
                  ],
                  selected: {state.themeMode},
                  onSelectionChanged: (selection) =>
                      state.setThemeMode(selection.first),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          AppCard(
            padding: EdgeInsets.zero,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Material(
                type: MaterialType.transparency,
                child: ListTile(
                  leading: const Icon(Icons.auto_awesome_outlined),
                  title: const Text('Онлайн-розпізнавання'),
                  subtitle: Text(
                    state.onlineConfigured
                        ? 'Увімкнено · ${state.onlineConfig.model}'
                        : state.onlineConfig.enabled
                            ? 'Потрібен безкоштовний API-ключ · ${state.onlineConfig.model}'
                            : 'Вимкнено · розпізнавання недоступне',
                  ),
                  trailing: const Icon(Icons.chevron_right, size: 20),
                  onTap: () => _editOnlineAi(context, state),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          AppCard(
            padding: EdgeInsets.zero,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Material(
                type: MaterialType.transparency,
                child: Column(
                  children: [
                    _InfoRow(
                      icon: Icons.lock_outline,
                      title: 'Авторизація',
                      value: 'пізніше',
                    ),
                    const Divider(height: 1),
                    _InfoRow(
                      icon: Icons.phone_iphone,
                      title: 'Дані',
                      value: 'локально',
                    ),
                    const Divider(height: 1),
                    InkWell(
                      onTap: () => _editUahRate(context, state),
                      child: _InfoRow(
                        icon: Icons.payments_outlined,
                        title: 'Гривня',
                        value: state.uahPerUsd == null
                            ? 'не показувати'
                            : '1 USD = ${state.uahPerUsd!.toStringAsFixed(2)} грн',
                      ),
                    ),
                    const Divider(height: 1),
                    _InfoRow(
                      icon: Icons.language,
                      title: 'Мова',
                      value: 'Українська',
                    ),
                    const Divider(height: 1),
                    _InfoRow(
                      icon: Icons.collections_bookmark_outlined,
                      title: 'Монет у колекції',
                      value: '${state.items.length}',
                    ),
                    const Divider(height: 1),
                    _InfoRow(
                      icon: Icons.add_chart,
                      title: 'Ваших лотів',
                      value: '${state.userCompCount}',
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const DemoBanner(
            text: 'Орієнтири AI — не виписка з аукціону. Живі лоти відкриваються кнопками Violity, eBay і NumisBids.',
          ),
          const SizedBox(height: 16),
          AppCard(
            padding: EdgeInsets.zero,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Material(
                type: MaterialType.transparency,
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.menu_book_outlined),
                      title: const Text('Довідник колекціонера'),
                      subtitle: const Text(
                        'Вимірювання, стан, підробки, ринок',
                      ),
                      trailing: const Icon(Icons.chevron_right, size: 20),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const GuideScreen(),
                        ),
                      ),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.ios_share),
                      title: const Text('Зберегти копію'),
                      subtitle: const Text(
                        'Монети, фото, нотатки й ваші лоти',
                      ),
                      onTap: () => _exportBackup(context, state),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.file_open_outlined),
                      title: const Text('Відновити з файлу'),
                      subtitle: const Text('Замінює поточну колекцію'),
                      onTap: () => _importBackup(context, state),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.info_outline),
                      title: const Text('Про додаток'),
                      trailing: const Icon(Icons.chevron_right, size: 20),
                      onTap: () => _showAbout(context),
                    ),
                    if (state.items.isNotEmpty) ...[
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(
                          Icons.delete_outline,
                          color: AppColors.alert,
                        ),
                        title: const Text(
                          'Очистити колекцію',
                          style: TextStyle(color: AppColors.alert),
                        ),
                        onTap: () => _clearCollection(context, state),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),
          Center(
            child: Text(
              'Numis Lens 0.3.0 · AI MVP',
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }
}

class _UahRateDialog extends StatefulWidget {
  const _UahRateDialog({required this.initial});

  final double? initial;

  @override
  State<_UahRateDialog> createState() => _UahRateDialogState();
}

class _UahRateDialogState extends State<_UahRateDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: widget.initial?.toStringAsFixed(2) ?? '',
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final raw = _controller.text.trim().replaceAll(',', '.');
    if (raw.isEmpty) {
      Navigator.pop(context, -1.0);
      return;
    }
    final rate = double.tryParse(raw);
    if (rate == null || rate <= 0 || rate > 1000) return;
    Navigator.pop(context, rate);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Курс гривні'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: const InputDecoration(
          labelText: 'Гривень за 1 USD',
          hintText: 'Наприклад 41.50. Порожнє прибирає гривню.',
        ),
        onSubmitted: (_) => _save(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Скасувати'),
        ),
        FilledButton(onPressed: _save, child: const Text('Зберегти')),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.title,
    required this.value,
  });

  final IconData icon;
  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Icon(icon, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
            ),
          ),
          Text(value, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}
