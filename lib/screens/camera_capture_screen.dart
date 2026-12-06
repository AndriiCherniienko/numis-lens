import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:camera_platform_interface/camera_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/photo_processor.dart';
import '../theme/app_theme.dart';

class CameraCaptureResult {
  const CameraCaptureResult.captured(this.path) : useSystemCamera = false;

  const CameraCaptureResult.useSystemCamera()
      : path = null,
        useSystemCamera = true;

  final String? path;
  final bool useSystemCamera;
}

class CameraCaptureScreen extends StatefulWidget {
  const CameraCaptureScreen({
    super.key,
    required this.side,
    this.cropCoin = true,
  });

  final String side;

  /// Coins are cropped to the oval guide. Other objects keep the full frame.
  final bool cropCoin;

  @override
  State<CameraCaptureScreen> createState() => _CameraCaptureScreenState();
}

class _CameraCaptureScreenState extends State<CameraCaptureScreen>
    with WidgetsBindingObserver {
  CameraController? _controller;
  List<CameraDescription> _cameras = const [];
  int _cameraIndex = 0;

  bool _settingUp = false;
  bool _capturing = false;
  bool _processing = false;
  String? _error;
  int _captureId = 0;

  FlashMode _flash = FlashMode.off;
  bool _autoFocus = true;
  bool _showParams = false;

  double _minZoom = 1;
  double _maxZoom = 1;
  double _zoom = 1;
  double _minExposure = 0;
  double _maxExposure = 0;
  double _exposure = 0;

  Offset? _focusPoint;
  Timer? _focusTimer;

  String get _sideLabel {
    if (!widget.cropCoin) {
      return widget.side == 'reverse' ? 'Деталь' : 'Вигляд';
    }
    return widget.side == 'reverse' ? 'Реверс' : 'Аверс';
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _setup();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _focusTimer?.cancel();
    _controller?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      _controller?.dispose();
      _controller = null;
    } else if (state == AppLifecycleState.resumed &&
        _controller == null &&
        _error == null) {
      _setup();
    }
  }

  Future<void> _setup() async {
    if (_settingUp) return;
    setState(() {
      _settingUp = true;
      _error = null;
    });
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        throw CameraException('noCamera', 'Камеру не знайдено');
      }
      _cameras = cameras;
      final back =
          cameras.indexWhere((c) => c.lensDirection == CameraLensDirection.back);
      _cameraIndex = back >= 0 ? back : 0;
      await _startCamera(cameras[_cameraIndex]);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = _describeError(error));
    } finally {
      if (mounted) setState(() => _settingUp = false);
    }
  }

  Future<void> _startCamera(CameraDescription description) async {
    final previous = _controller;
    _controller = null;
    if (previous != null) {
      await previous.dispose();
    }

    // 4K keeps texture detail while staying light enough for on-device
    // decoding; full sensor resolution (12–48 MP) makes processing crawl.
    final controller = CameraController(
      description,
      ResolutionPreset.ultraHigh,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.jpeg,
    );
    await controller.initialize();
    try {
      await controller.setJpegImageQuality(96);
    } catch (_) {
      // Not every platform exposes JPEG quality; capture still works.
    }
    try {
      await controller.setFlashMode(_flash);
    } catch (_) {
      // Torch may be unsupported on some lenses.
    }

    var minZoom = 1.0;
    var maxZoom = 1.0;
    var minExposure = 0.0;
    var maxExposure = 0.0;
    try {
      minZoom = await CameraPlatform.instance
          .getMinZoomLevel(controller.cameraId);
      maxZoom = await CameraPlatform.instance
          .getMaxZoomLevel(controller.cameraId);
    } catch (_) {}
    try {
      minExposure = await controller.getMinExposureOffset();
      maxExposure = await controller.getMaxExposureOffset();
    } catch (_) {}

    if (!mounted) {
      await controller.dispose();
      return;
    }
    if (!minZoom.isFinite || minZoom <= 0) minZoom = 1;
    if (!maxZoom.isFinite || maxZoom < minZoom) maxZoom = minZoom;
    if (!minExposure.isFinite) minExposure = 0;
    if (!maxExposure.isFinite || maxExposure < minExposure) {
      maxExposure = minExposure;
    }

    setState(() {
      _controller = controller;
      _minZoom = minZoom;
      _maxZoom = maxZoom;
      _zoom = minZoom;
      _minExposure = minExposure;
      _maxExposure = maxExposure;
      _exposure = 0;
      _autoFocus = true;
    });
  }

  String _describeError(Object error) {
    if (error is CameraException) {
      switch (error.code) {
        case 'CameraAccessDenied':
        case 'CameraAccessDeniedWithoutPrompt':
        case 'CameraAccessRestricted':
          return 'Немає доступу до камери. Дозвольте його в налаштуваннях системи.';
        default:
          return 'Камера недоступна: ${error.description ?? error.code}';
      }
    }
    return 'Камера недоступна на цьому пристрої.';
  }

  Future<void> _toggleTorch() async {
    final controller = _controller;
    if (controller == null) return;
    final next =
        _flash == FlashMode.torch ? FlashMode.off : FlashMode.torch;
    try {
      await controller.setFlashMode(next);
      if (!mounted) return;
      setState(() => _flash = next);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Спалах недоступний на цій камері')),
      );
    }
  }

  Future<void> _toggleAutoFocus(bool enabled) async {
    final controller = _controller;
    if (controller == null) return;
    try {
      await controller.setFocusMode(
        enabled ? FocusMode.auto : FocusMode.locked,
      );
      if (!mounted) return;
      setState(() => _autoFocus = enabled);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Керування фокусом недоступне')),
      );
    }
  }

  Future<void> _focusAt(Offset local, Size previewSize) async {
    final controller = _controller;
    if (controller == null || previewSize.width == 0) return;
    setState(() => _focusPoint = local);
    _focusTimer?.cancel();
    _focusTimer = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) setState(() => _focusPoint = null);
    });

    final dx = (local.dx / previewSize.width).clamp(0.0, 1.0);
    final dy = (local.dy / previewSize.height).clamp(0.0, 1.0);
    try {
      if (controller.value.focusPointSupported) {
        await controller.setFocusPoint(Offset(dx, dy));
      }
      if (controller.value.exposurePointSupported) {
        await controller.setExposurePoint(Offset(dx, dy));
      }
      await controller.setFocusMode(FocusMode.auto);
    } catch (_) {
      // Focus points are best-effort; capture still works.
    }
  }

  Future<void> _applyZoom(double value) async {
    setState(() => _zoom = value);
    try {
      await _controller?.setZoomLevel(value);
    } catch (_) {}
  }

  Future<void> _applyExposure(double value) async {
    setState(() => _exposure = value);
    try {
      await _controller?.setExposureOffset(value);
    } catch (_) {}
  }

  Future<void> _switchCamera() async {
    if (_cameras.length < 2 || _capturing || _processing) return;
    final next = (_cameraIndex + 1) % _cameras.length;
    setState(() {
      _cameraIndex = next;
      _controller = null;
    });
    try {
      await _startCamera(_cameras[next]);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = _describeError(error));
    }
  }

  Future<void> _capture() async {
    final controller = _controller;
    if (controller == null || _capturing || _processing) return;
    final id = ++_captureId;
    setState(() => _capturing = true);
    try {
      if (_autoFocus) {
        try {
          if (controller.value.focusPointSupported) {
            await controller.setFocusPoint(const Offset(0.5, 0.5));
          }
          await controller.setFocusMode(FocusMode.auto);
        } catch (_) {}
        await Future<void>.delayed(const Duration(milliseconds: 450));
      }
      if (!mounted || id != _captureId) return;

      final file = await controller
          .takePicture()
          .timeout(const Duration(seconds: 12));
      if (!mounted || id != _captureId) return;
      setState(() => _processing = true);

      final result = await CoinPhotoProcessor().process(
        file.path,
        side: widget.side,
        cropCoin: widget.cropCoin,
      );
      if (!mounted || id != _captureId) return;
      setState(() => _processing = false);

      final use = await _reviewResult(result);
      if (!mounted || id != _captureId) return;
      if (use) {
        Navigator.of(context).pop(CameraCaptureResult.captured(result.path));
      } else {
        try {
          await File(result.path).delete();
        } catch (_) {}
      }
    } on TimeoutException {
      if (!mounted || id != _captureId) return;
      setState(() {
        _capturing = false;
        _processing = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Камера не відповідає. Перезапускаю — спробуйте ще раз.',
          ),
        ),
      );
      await _restartCamera();
    } catch (error) {
      if (!mounted || id != _captureId) return;
      setState(() {
        _capturing = false;
        _processing = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не вдалося зробити знімок: $error')),
      );
    } finally {
      if (mounted && id == _captureId) {
        setState(() => _capturing = false);
      }
    }
  }

  void _cancelProcessing() {
    _captureId++;
    setState(() {
      _capturing = false;
      _processing = false;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Обробку скасовано. Можна перезняти.')),
    );
  }

  Future<void> _restartCamera() async {
    if (_cameras.isEmpty) {
      await _setup();
      return;
    }
    try {
      await _startCamera(_cameras[_cameraIndex]);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = _describeError(error));
    }
  }

  Future<bool> _reviewResult(CoinPhotoResult result) async {
    final sharpness = result.sharpness;
    final color = switch (sharpness) {
      PhotoSharpness.low => AppColors.alert,
      PhotoSharpness.medium => AppColors.bronze,
      PhotoSharpness.high => AppColors.patina,
    };
    final hint = !result.processed
        ? 'Не вдалося обробити знімок вчасно — використано оригінал без кадрування. Можна перезняти.'
        : switch (sharpness) {
            PhotoSharpness.low =>
              'Фото виглядає розмитим. Перезніміть: опора для телефону, більше світла збоку і дочекайтеся автофокусу.',
            PhotoSharpness.medium =>
              'Прийнятна різкість. Для кращого розпізнавання деталей варто перезняти з опорою.',
            PhotoSharpness.high =>
              'Деталі чіткі — знімок можна використовувати.',
          };
    final blurry = result.processed && sharpness == PhotoSharpness.low;

    final use = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        final dark = Theme.of(context).brightness == Brightness.dark;
        return AlertDialog(
          title: const Text('Знімок готовий'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.file(
                  File(result.path),
                  height: 210,
                  width: double.infinity,
                  fit: BoxFit.contain,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: dark ? 0.22 : 0.13),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      result.processed ? sharpness.label : 'без обробки',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: color,
                      ),
                    ),
                  ),
                  if (result.processed) ...[
                    Text(
                      '${result.width}×${result.height} px',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    Text(
                      widget.cropCoin
                          ? 'обрізано по овалу'
                          : 'повний кадр, без овалу',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              Text(
                hint,
                style: const TextStyle(fontSize: 12.5, height: 1.4),
              ),
            ],
          ),
          actions: [
            if (blurry)
              FilledButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Перезняти'),
              )
            else
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Перезняти'),
              ),
            if (blurry)
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Все одно використати'),
              )
            else
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Використати'),
              ),
          ],
        );
      },
    );
    return use ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            _buildBody(context),
            if (_processing)
              _ProcessingOverlay(
                onCancel: _cancelProcessing,
                cropCoin: widget.cropCoin,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    final controller = _controller;
    if (_error != null) {
      return _CameraMessage(
        icon: Icons.no_photography_outlined,
        title: 'Камера недоступна',
        message: _error!,
        actions: [
          FilledButton.icon(
            onPressed: () => Navigator.of(context).pop(
              const CameraCaptureResult.useSystemCamera(),
            ),
            icon: const Icon(Icons.photo_camera_outlined, size: 18),
            label: const Text('Системна камера'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Назад'),
          ),
        ],
      );
    }
    if (controller == null || !controller.value.isInitialized) {
      return const ColoredBox(
        color: Colors.black,
        child: Center(
          child: CircularProgressIndicator(color: AppColors.bronze),
        ),
      );
    }

    final isLandscape = [
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ].contains(controller.value.deviceOrientation);
    final displayAspect = isLandscape
        ? controller.value.aspectRatio
        : 1 / controller.value.aspectRatio;

    return LayoutBuilder(
      builder: (context, constraints) {
        final box = constraints.biggest;
        final previewRect = _fitPreview(box, displayAspect);
        final focus = _focusPoint;
        final focusRadius = math.min(previewRect.width, previewRect.height) *
            0.14;

        return Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fromRect(
              rect: previewRect,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (details) =>
                    _focusAt(details.localPosition, previewRect.size),
                child: CameraPreview(controller),
              ),
            ),
            IgnorePointer(
              child: CustomPaint(
                painter: _CoinGuidePainter(
                  previewRect,
                  round: widget.cropCoin,
                ),
              ),
            ),
            if (focus != null)
              Positioned(
                left: previewRect.left + focus.dx - focusRadius,
                top: previewRect.top + focus.dy - focusRadius,
                width: focusRadius * 2,
                height: focusRadius * 2,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.85),
                        width: 1.6,
                      ),
                    ),
                  ),
                ),
              ),
            Positioned(
              left: previewRect.left + 12,
              top: previewRect.top + 10,
              child: Row(
                children: [
                  _TopBadge(
                    icon: Icons.high_quality_outlined,
                    label: '4K · JPEG 96%',
                  ),
                  const SizedBox(width: 8),
                  _TopBadge(
                    icon: _flash == FlashMode.torch
                        ? Icons.flash_on
                        : Icons.flash_off,
                    label: _flash == FlashMode.torch ? 'Спалах' : 'Без спалаху',
                  ),
                ],
              ),
            ),
            Positioned(
              left: 8,
              top: 4,
              child: IconButton(
                style: IconButton.styleFrom(
                  backgroundColor: Colors.black.withValues(alpha: 0.45),
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close, size: 21),
              ),
            ),
            Positioned(
              right: 8,
              top: 4,
              child: Row(
                children: [
                  IconButton(
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.black.withValues(alpha: 0.45),
                      foregroundColor: Colors.white,
                    ),
                    onPressed: _toggleTorch,
                    icon: Icon(
                      _flash == FlashMode.torch
                          ? Icons.flash_on
                          : Icons.flash_off,
                      size: 21,
                    ),
                  ),
                  if (_cameras.length > 1)
                    IconButton(
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.black.withValues(alpha: 0.45),
                        foregroundColor: Colors.white,
                      ),
                      onPressed: _switchCamera,
                      icon: const Icon(Icons.flip_camera_android, size: 21),
                    ),
                ],
              ),
            ),
            Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  '$_sideLabel · камера',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    shadows: [Shadow(blurRadius: 8, color: Colors.black54)],
                  ),
                ),
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: _buildControls(context, previewRect),
            ),
          ],
        );
      },
    );
  }

  Rect _fitPreview(Size box, double displayAspect) {
    var width = box.width;
    var height = width / displayAspect;
    if (height > box.height) {
      height = box.height;
      width = height * displayAspect;
    }
    return Rect.fromLTWH(
      (box.width - width) / 2,
      (box.height - height) / 2,
      width,
      height,
    );
  }

  Widget _buildControls(BuildContext context, Rect previewRect) {
    final compact = MediaQuery.orientationOf(context) == Orientation.landscape;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!compact)
            Text(
              widget.cropCoin
                  ? 'Тримайте монету в овалі · тапніть для фокусу'
                  : 'Зніміть предмет цілком · тапніть для фокусу',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.72),
                fontSize: 11.5,
              ),
            ),
          if (!compact) const SizedBox(height: 6),
          if (_showParams && !compact) _buildParamsPanel(context),
          if (_maxZoom > _minZoom && !compact) ...[
            const SizedBox(height: 2),
            Row(
              children: [
                Text(
                  '${_minZoom.toStringAsFixed(1)}×',
                  style: const TextStyle(color: Colors.white70, fontSize: 11),
                ),
                Expanded(
                  child: SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 2,
                      thumbShape: const RoundSliderThumbShape(
                        enabledThumbRadius: 7,
                      ),
                      overlayShape: const RoundSliderOverlayShape(
                        overlayRadius: 14,
                      ),
                      activeTrackColor: AppColors.bronze,
                      inactiveTrackColor: Colors.white24,
                      thumbColor: Colors.white,
                    ),
                    child: Slider(
                      min: _minZoom,
                      max: _maxZoom,
                      value: _zoom.clamp(_minZoom, _maxZoom),
                      onChanged: _applyZoom,
                    ),
                  ),
                ),
                Text(
                  '${_maxZoom.toStringAsFixed(1)}×',
                  style: const TextStyle(color: Colors.white70, fontSize: 11),
                ),
              ],
            ),
          ],
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _RoundAction(
                icon: Icons.center_focus_strong,
                label: 'Фокус',
                onTap: () {
                  final center = Offset(
                    previewRect.width / 2,
                    previewRect.height / 2,
                  );
                  _focusAt(center, previewRect.size);
                },
              ),
              _ShutterButton(
                busy: _capturing || _processing,
                onTap: _capture,
              ),
              _RoundAction(
                icon: _showParams ? Icons.tune : Icons.tune_outlined,
                label: 'Ще',
                active: _showParams,
                onTap: () => setState(() => _showParams = !_showParams),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildParamsPanel(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_maxExposure > _minExposure)
            Row(
              children: [
                const Icon(
                  Icons.exposure_outlined,
                  size: 17,
                  color: Colors.white70,
                ),
                const SizedBox(width: 8),
                const Text(
                  'Експозиція',
                  style: TextStyle(color: Colors.white, fontSize: 12.5),
                ),
                const Spacer(),
                Text(
                  '${_exposure >= 0 ? '+' : ''}${_exposure.toStringAsFixed(1)} EV',
                  style: const TextStyle(color: Colors.white70, fontSize: 11.5),
                ),
              ],
            ),
          if (_maxExposure > _minExposure)
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 2,
                thumbShape:
                    const RoundSliderThumbShape(enabledThumbRadius: 7),
                overlayShape:
                    const RoundSliderOverlayShape(overlayRadius: 14),
                activeTrackColor: AppColors.bronze,
                inactiveTrackColor: Colors.white24,
                thumbColor: Colors.white,
              ),
              child: Slider(
                min: _minExposure,
                max: _maxExposure,
                value: _exposure.clamp(_minExposure, _maxExposure),
                onChanged: _applyExposure,
              ),
            ),
          Row(
            children: [
              const Icon(
                Icons.center_focus_weak,
                size: 17,
                color: Colors.white70,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Автофокус (постійний)',
                  style: TextStyle(color: Colors.white, fontSize: 12.5),
                ),
              ),
              Switch(
                value: _autoFocus,
                onChanged: _toggleAutoFocus,
                activeThumbColor: AppColors.bronze,
              ),
            ],
          ),
          const SizedBox(height: 2),
        ],
      ),
    );
  }
}

class _TopBadge extends StatelessWidget {
  const _TopBadge({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: Colors.white70),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(color: Colors.white, fontSize: 10.5),
          ),
        ],
      ),
    );
  }
}

class _RoundAction extends StatelessWidget {
  const _RoundAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        InkResponse(
          onTap: onTap,
          radius: 28,
          child: Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: active
                  ? AppColors.bronze.withValues(alpha: 0.9)
                  : Colors.white.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: Colors.white, size: 21),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 10.5),
        ),
      ],
    );
  }
}

class _ShutterButton extends StatelessWidget {
  const _ShutterButton({required this.busy, required this.onTap});

  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: busy ? null : onTap,
      child: Container(
        width: 72,
        height: 72,
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: busy ? Colors.white38 : Colors.white,
            width: 3,
          ),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: busy ? Colors.white38 : Colors.white,
          ),
          child: busy
              ? const Padding(
                  padding: EdgeInsets.all(16),
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    color: Colors.black54,
                  ),
                )
              : const Icon(
                  Icons.camera_alt,
                  color: Colors.black45,
                  size: 26,
                ),
        ),
      ),
    );
  }
}

class _ProcessingOverlay extends StatefulWidget {
  const _ProcessingOverlay({
    required this.onCancel,
    required this.cropCoin,
  });

  final VoidCallback onCancel;
  final bool cropCoin;

  @override
  State<_ProcessingOverlay> createState() => _ProcessingOverlayState();
}

class _ProcessingOverlayState extends State<_ProcessingOverlay> {
  Timer? _timer;
  int _seconds = 0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _seconds++);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.black.withValues(alpha: 0.72),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(color: AppColors.bronze),
            const SizedBox(height: 14),
            const Text(
              'Обробка знімка…',
              style: TextStyle(color: Colors.white, fontSize: 13),
            ),
            const SizedBox(height: 4),
            Text(
              widget.cropCoin
                  ? '$_seconds с · обрізання по овалу та перевірка різкості'
                  : '$_seconds с · повний кадр і перевірка різкості',
              style: const TextStyle(color: Colors.white54, fontSize: 11),
            ),
            if (_seconds >= 8) ...[
              const SizedBox(height: 10),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 36),
                child: Text(
                  'Знімок великий — обробка може тривати довше. '
                  'Можна скасувати й перезняти.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 11.5,
                    height: 1.35,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 6),
            TextButton(
              onPressed: widget.onCancel,
              style: TextButton.styleFrom(foregroundColor: Colors.white70),
              child: const Text('Скасувати'),
            ),
          ],
        ),
      ),
    );
  }
}

class _CameraMessage extends StatelessWidget {
  const _CameraMessage({
    required this.icon,
    required this.title,
    required this.message,
    required this.actions,
  });

  final IconData icon;
  final String title;
  final String message;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 46, color: Colors.white54),
          const SizedBox(height: 16),
          Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            message,
            style: const TextStyle(color: Colors.white70, fontSize: 13),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          ...actions,
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

class _CoinGuidePainter extends CustomPainter {
  _CoinGuidePainter(this.previewRect, {required this.round});

  final Rect previewRect;
  final bool round;

  @override
  void paint(Canvas canvas, Size size) {
    if (!round) {
      _paintFrame(canvas, size, _objectFrame());
      return;
    }
    final diameter =
        math.min(previewRect.width, previewRect.height) * 0.78;
    final oval = Rect.fromCenter(
      center: previewRect.center,
      width: diameter,
      height: diameter,
    );

    final full = Path()..addRect(Offset.zero & size);
    final hole = Path()..addOval(oval);
    final dim = Path.combine(PathOperation.difference, full, hole);
    canvas.drawPath(
      dim,
      Paint()..color = Colors.black.withValues(alpha: 0.5),
    );

    canvas.drawOval(
      oval,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = Colors.black.withValues(alpha: 0.35),
    );
    canvas.drawOval(
      oval,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = Colors.white.withValues(alpha: 0.85),
    );

    final tickPaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    const tickLength = 17.0;
    final r = diameter / 2;
    for (final angle in [0.785, 2.356, 3.927, 5.498]) {
      final inner = Offset(
        oval.center.dx + math.cos(angle) * (r - tickLength),
        oval.center.dy + math.sin(angle) * (r - tickLength),
      );
      final outer = Offset(
        oval.center.dx + math.cos(angle) * r,
        oval.center.dy + math.sin(angle) * r,
      );
      canvas.drawLine(inner, outer, tickPaint);
    }
  }

  Rect _objectFrame() {
    return Rect.fromCenter(
      center: previewRect.center,
      width: previewRect.width * 0.86,
      height: previewRect.height * 0.72,
    );
  }

  void _paintFrame(Canvas canvas, Size size, Rect frame) {
    final radius = RRect.fromRectAndRadius(frame, const Radius.circular(18));
    final full = Path()..addRect(Offset.zero & size);
    final hole = Path()..addRRect(radius);
    final dim = Path.combine(PathOperation.difference, full, hole);
    canvas.drawPath(
      dim,
      Paint()..color = Colors.black.withValues(alpha: 0.5),
    );
    canvas.drawRRect(
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = Colors.white.withValues(alpha: 0.85),
    );
  }

  @override
  bool shouldRepaint(_CoinGuidePainter oldDelegate) =>
      oldDelegate.previewRect != previewRect || oldDelegate.round != round;
}
