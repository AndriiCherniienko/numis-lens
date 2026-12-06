import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/scan_subject.dart';
import '../services/image_store.dart';
import '../theme/app_theme.dart';
import '../widgets/demo_banner.dart';
import 'camera_capture_screen.dart';
import 'measurements_screen.dart';

class CaptureScreen extends StatefulWidget {
  const CaptureScreen({super.key, this.subject = ScanSubject.coin});

  final ScanSubject subject;

  @override
  State<CaptureScreen> createState() => _CaptureScreenState();
}

class _CaptureScreenState extends State<CaptureScreen> {
  final ImagePicker _picker = ImagePicker();
  final ImageStore _store = ImageStore();

  String? _obverse;
  String? _reverse;
  String? _busySide;

  Future<void> _pick(String side, ImageSource source) async {
    try {
      final file = await _picker.pickImage(
        source: source,
        imageQuality: 90,
        maxWidth: 1800,
      );
      if (file == null) return;
      setState(() => _busySide = side);
      final path = await _store.persist(file, side);
      if (!mounted) return;
      setState(() {
        if (side == 'obverse') {
          _obverse = path;
        } else {
          _reverse = path;
        }
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Не вдалося отримати фото: $error'),
        ),
      );
    } finally {
      if (mounted) setState(() => _busySide = null);
    }
  }

  Future<void> _openCamera(String side) async {
    final result = await Navigator.of(context).push<CameraCaptureResult>(
      MaterialPageRoute(
        builder: (_) => CameraCaptureScreen(
          side: side,
          cropCoin: !widget.subject.isArtifact,
        ),
      ),
    );
    if (!mounted || result == null) return;
    final path = result.path;
    if (path != null) {
      setState(() {
        if (side == 'obverse') {
          _obverse = path;
        } else {
          _reverse = path;
        }
      });
    } else if (result.useSystemCamera) {
      await _pick(side, ImageSource.camera);
    }
  }

  void _next() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MeasurementsScreen(
          subject: widget.subject,
          obversePath: _obverse,
          reversePath: _reverse,
        ),
      ),
    );
  }

  bool get _artifact => widget.subject.isArtifact;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_artifact ? 'Фото предмета' : 'Фото монети'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          Text(
            _artifact
                ? 'Сфотографуйте предмет і деталь'
                : 'Сфотографуйте обидва боки',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 6),
          Text(
            _artifact
                ? 'Загальний вигляд обов’язковий. Друге фото — клеймо, проба або злам, якщо вони є. Світло збоку, фон однорідний.'
                : 'Аверс обов’язковий, реверс бажаний. Світло — збоку, фон — темний і однорідний.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 6),
          Text(
            _artifact
                ? 'Своя камера лишає повний кадр: предмет не обрізається в овал. Перевіряється лише різкість.'
                : 'Своя камера: максимальна роздільність, тап-фокус, зум та експозиція. Кадр автоматично обрізається по овалу й перевіряється на різкість.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 18),
          _PhotoCard(
            title: _artifact ? 'Вигляд' : 'Аверс',
            subtitle: _artifact ? 'Предмет цілком' : 'Портрет або головний бік',
            imagePath: _obverse,
            busy: _busySide == 'obverse',
            onCamera: () => _openCamera('obverse'),
            onGallery: () => _pick('obverse', ImageSource.gallery),
          ),
          const SizedBox(height: 14),
          _PhotoCard(
            title: _artifact ? 'Деталь' : 'Реверс',
            subtitle: _artifact
                ? 'Клеймо, проба або злам'
                : 'Опційно, але покращує точність',
            imagePath: _reverse,
            busy: _busySide == 'reverse',
            onCamera: () => _openCamera('reverse'),
            onGallery: () => _pick('reverse', ImageSource.gallery),
          ),
          const SizedBox(height: 18),
          const DemoBanner(
            text: 'Фото зберігаються локально на пристрої. Завантаження на сервер ще не підключене.',
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        child: SizedBox(
          height: 52,
          child: FilledButton(
            onPressed: _obverse == null ? null : _next,
            style: FilledButton.styleFrom(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            child: const Text(
              'Далі: метрики',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ),
      ),
    );
  }
}

class _PhotoCard extends StatelessWidget {
  const _PhotoCard({
    required this.title,
    required this.subtitle,
    required this.imagePath,
    required this.busy,
    required this.onCamera,
    required this.onGallery,
  });

  final String title;
  final String subtitle;
  final String? imagePath;
  final bool busy;
  final VoidCallback onCamera;
  final VoidCallback onGallery;

  @override
  Widget build(BuildContext context) {
    final path = imagePath;
    final file = path != null && File(path).existsSync() ? File(path) : null;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.dark
            ? AppColors.darkSurface
            : AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: file != null ? AppColors.bronze : AppColors.sand,
          width: file != null ? 1.4 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(width: 8),
              Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Container(
              height: 178,
              width: double.infinity,
              color: AppColors.sand.withValues(alpha: 0.45),
              child: busy
                  ? const Center(child: CircularProgressIndicator())
                  : file != null
                      ? Image.file(file, fit: BoxFit.cover)
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.add_a_photo_outlined,
                              size: 34,
                              color: AppColors.bronze.withValues(alpha: 0.8),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Фото ще не додано',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: busy ? null : onCamera,
                  icon: const Icon(Icons.photo_camera_outlined, size: 18),
                  label: const Text('Камера'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: busy ? null : onGallery,
                  icon: const Icon(Icons.photo_library_outlined, size: 18),
                  label: const Text('Галерея'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
