import 'package:flutter/material.dart';

import 'package:henji/core/theme/app_typography.dart';

/// 实时字数悬浮胶囊（PRD 2.3.3：编辑区右下角半透明常驻）。
class FloatingWordCountPill extends StatelessWidget {
  const FloatingWordCountPill({
    super.key,
    required this.wordCount,
    this.color = Colors.white,
    this.background = Colors.black54,
  });

  final int wordCount;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: background.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          '$wordCount',
          style: AppTypography.caption.copyWith(
            color: color,
            fontSize: 12,
            fontFeatures: const [], // 数字直接呈现，保证半透明下可读
          ),
        ),
      ),
    );
  }
}
