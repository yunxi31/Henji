import 'package:flutter/material.dart';

import 'package:henji/core/theme/app_typography.dart';
import 'package:henji/core/theme/paper_theme_manager.dart';
import 'package:henji/core/utils/chinese_date_utils.dart';

/// 拟物矩形时钟框（PRD 2.3.1）：
/// 线框内展示 `23:53`，横线分隔下方中文星期 `周三`。
/// 样式由 [PaperTheme.clockStampStyle] 策略决定（随纸张联动）。
class RectangularClockStamp extends StatelessWidget {
  const RectangularClockStamp({
    super.key,
    required this.time,
    required this.style,
    this.color,
  });

  final DateTime time;
  final ClockStampStyle style;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final effectiveColor = color ?? style.borderColor;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: style.fillColor,
        border: Border.all(color: effectiveColor, width: style.borderWidth),
        borderRadius: BorderRadius.circular(2),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            ChineseDateUtils.clockTime(time),
            style: AppTypography.clockTime.copyWith(color: effectiveColor),
          ),
          Container(
            margin: const EdgeInsets.symmetric(vertical: 4),
            width: 56,
            height: 0.8,
            color: effectiveColor.withValues(alpha: 0.5),
          ),
          Text(
            ChineseDateUtils.weekday(time),
            style: AppTypography.chineseLabel.copyWith(
              fontSize: 12,
              letterSpacing: 2,
              color: effectiveColor.withValues(alpha: 0.8),
            ),
          ),
        ],
      ),
    );
  }
}
