import 'package:flutter/material.dart';

class SourceBadge extends StatelessWidget {
  const SourceBadge({super.key, required this.code});

  final String code;

  @override
  Widget build(BuildContext context) {
    final colors = switch (code) {
      'HA' => (const Color(0xFFF3E6D2), const Color(0xFF8A5A24)),
      'CA' => (const Color(0xFFE7E3F2), const Color(0xFF5A4B8A)),
      'EB' => (const Color(0xFFE6EEF7), const Color(0xFF2B5C8A)),
      'VC' => (const Color(0xFFE3F1EC), const Color(0xFF2F6F62)),
      _ => (const Color(0xFFFDF0E6), const Color(0xFFB54708)),
    };

    return Container(
      width: 34,
      height: 24,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.$1,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        code,
        style: TextStyle(
          color: colors.$2,
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
