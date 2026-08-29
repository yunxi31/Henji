import 'package:flutter/material.dart';

import 'package:henji/core/theme/app_typography.dart';
import 'package:henji/core/utils/chinese_date_utils.dart';

/// 今日大日历看板（PRD 2.2.1）：
/// 超大公历日期 + 居中「中文月份 ｜ 中文星期」。
class CalendarHeader extends StatelessWidget {
  const CalendarHeader({super.key, required this.date, this.color});

  final DateTime date;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final effectiveColor = color ?? Theme.of(context).colorScheme.onSurface;
    return Column(
      children: [
        Text(
          ChineseDateUtils.dayNumber(date),
          style: AppTypography.hugeDate.copyWith(color: effectiveColor),
        ),
        const SizedBox(height: 6),
        Text(
          ChineseDateUtils.monthAndWeekday(date),
          style: AppTypography.chineseLabel.copyWith(
            color: effectiveColor.withValues(alpha: 0.75),
          ),
        ),
      ],
    );
  }
}
