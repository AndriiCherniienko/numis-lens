import 'dart:io';

import 'package:flutter/material.dart';

import '../models/coin_metal.dart';
import '../models/coin_type.dart';

class CoinAvatar extends StatelessWidget {
  const CoinAvatar({
    super.key,
    required this.coin,
    this.size = 56,
    this.imagePath,
  });

  final CoinType coin;
  final double size;
  final String? imagePath;

  @override
  Widget build(BuildContext context) {
    final path = imagePath;
    final file = path != null && File(path).existsSync() ? File(path) : null;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.14),
            blurRadius: size * 0.18,
            offset: Offset(0, size * 0.06),
          ),
        ],
        gradient: file == null
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: _metalColors(coin.metal),
              )
            : null,
      ),
      child: ClipOval(
        child: file != null
            ? Image.file(file, fit: BoxFit.cover)
            : Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    margin: EdgeInsets.all(size * 0.09),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.35),
                        width: 1,
                      ),
                    ),
                  ),
                  Text(
                    _initials(coin.ruler),
                    style: TextStyle(
                      color: const Color(0xFFF8E7C8),
                      fontSize: size * 0.25,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  List<Color> _metalColors(CoinMetal metal) => switch (metal) {
        CoinMetal.silver => const [
            Color(0xFFE9EBEE),
            Color(0xFF9DA6B0),
            Color(0xFF5A6572),
          ],
        CoinMetal.gold => const [
            Color(0xFFF3DCA6),
            Color(0xFFC9973F),
            Color(0xFF7A5017),
          ],
        CoinMetal.bronze => const [
            Color(0xFFD9B070),
            Color(0xFFB07A3A),
            Color(0xFF6E451B),
          ],
        CoinMetal.billon => const [
            Color(0xFFD5C6A8),
            Color(0xFF93805F),
            Color(0xFF4F412C),
          ],
      };

  String _initials(String ruler) {
    final words = ruler
        .split(RegExp(r'[\s/]+'))
        .where((word) => word.isNotEmpty)
        .take(2)
        .toList();
    if (words.isEmpty) return 'N';
    return words.map((word) => word.substring(0, 1).toUpperCase()).join();
  }
}
