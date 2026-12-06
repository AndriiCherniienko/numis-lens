import 'dart:io';

import 'package:flutter/material.dart';

import '../models/collection_item.dart';
import '../models/scan_subject.dart';

class CoinGalleryPhoto {
  const CoinGalleryPhoto({required this.label, required this.path});

  final String label;
  final String path;
}

List<CoinGalleryPhoto> collectionPhotos(CollectionItem item) {
  final photos = <CoinGalleryPhoto>[];
  final obverse = item.obversePath;
  final reverse = item.reversePath;
  final artifact = item.subject == ScanSubject.artifact;
  if (obverse != null && File(obverse).existsSync()) {
    photos.add(
      CoinGalleryPhoto(label: artifact ? 'Вигляд' : 'Аверс', path: obverse),
    );
  }
  if (reverse != null && File(reverse).existsSync()) {
    photos.add(
      CoinGalleryPhoto(label: artifact ? 'Деталь' : 'Реверс', path: reverse),
    );
  }
  return photos;
}

Future<void> openCoinGallery(
  BuildContext context, {
  required List<CoinGalleryPhoto> photos,
  int initialIndex = 0,
}) {
  if (photos.isEmpty) return Future.value();
  final index = initialIndex.clamp(0, photos.length - 1);
  return Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => CoinGalleryScreen(photos: photos, initialIndex: index),
    ),
  );
}

class CoinGalleryScreen extends StatefulWidget {
  const CoinGalleryScreen({
    super.key,
    required this.photos,
    required this.initialIndex,
  });

  final List<CoinGalleryPhoto> photos;
  final int initialIndex;

  @override
  State<CoinGalleryScreen> createState() => _CoinGalleryScreenState();
}

class _CoinGalleryScreenState extends State<CoinGalleryScreen> {
  late final PageController _pages;
  late final List<TransformationController> _transforms;
  late int _index;
  bool _zoomed = false;

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex;
    _pages = PageController(initialPage: widget.initialIndex);
    _transforms = [
      for (var i = 0; i < widget.photos.length; i++) TransformationController(),
    ];
  }

  @override
  void dispose() {
    _pages.dispose();
    for (final transform in _transforms) {
      transform.dispose();
    }
    super.dispose();
  }

  void _setZoomed(bool zoomed) {
    if (_zoomed == zoomed) return;
    setState(() => _zoomed = zoomed);
  }

  void _toggleZoom(int index, Size size) {
    final transform = _transforms[index];
    final scale = transform.value.getMaxScaleOnAxis();
    if (scale > 1.05) {
      transform.value = Matrix4.identity();
      _setZoomed(false);
      return;
    }
    const factor = 2.5;
    transform.value = Matrix4.identity()
      ..translateByDouble(size.width / 2, size.height / 2, 0, 1)
      ..scaleByDouble(factor, factor, 1, 1)
      ..translateByDouble(-size.width / 2, -size.height / 2, 0, 1);
    _setZoomed(true);
  }

  @override
  Widget build(BuildContext context) {
    final photo = widget.photos[_index];
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(photo.label),
      ),
      body: Column(
        children: [
          Expanded(
            child: PageView.builder(
              controller: _pages,
              physics: _zoomed
                  ? const NeverScrollableScrollPhysics()
                  : const PageScrollPhysics(),
              itemCount: widget.photos.length,
              onPageChanged: (index) {
                for (final transform in _transforms) {
                  transform.value = Matrix4.identity();
                }
                setState(() {
                  _index = index;
                  _zoomed = false;
                });
              },
              itemBuilder: (context, index) {
                final item = widget.photos[index];
                return LayoutBuilder(
                  builder: (context, constraints) {
                    final size = Size(constraints.maxWidth, constraints.maxHeight);
                    return GestureDetector(
                      onDoubleTap: () => _toggleZoom(index, size),
                      child: InteractiveViewer(
                        transformationController: _transforms[index],
                        minScale: 1,
                        maxScale: 5,
                        onInteractionUpdate: (_) {
                          final scale =
                              _transforms[index].value.getMaxScaleOnAxis();
                          _setZoomed(scale > 1.02);
                        },
                        child: Center(
                          child: Image.file(
                            File(item.path),
                            fit: BoxFit.contain,
                            errorBuilder: (_, _, _) => const Text(
                              'Фото не відкрилося',
                              style: TextStyle(color: Colors.white),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: Text(
                widget.photos.length > 1
                    ? '${_index + 1} з ${widget.photos.length} · щипок або подвійний дотик збільшує'
                    : 'Щипок або подвійний дотик збільшує',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70, fontSize: 12.5),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
