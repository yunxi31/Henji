import 'package:flutter/material.dart';

/// 中式日历排版规范（PRD 2.2.1 / 2.3.1）：
/// 超大日期数字、中文年月、时钟方框统一走此排版常量。
class AppTypography {
  AppTypography._();

  /// 超大日期数字（首页看板 `29`、详情页头 `12`）。
  static const TextStyle hugeDate = TextStyle(
    fontSize: 64,
    fontWeight: FontWeight.w700,
    height: 1.05,
    letterSpacing: -1.5,
    fontFamily: kSerifFont,
  );

  /// 时间轴卡片日期数字（`26`）。
  static const TextStyle timelineDate = TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.w700,
    fontFamily: kSerifFont,
  );

  /// 中文月份 / 星期（`八 月`、`周三`）。
  static const TextStyle chineseLabel = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w500,
    letterSpacing: 4,
    fontFamily: kSerifFont,
  );

  /// 中文年份（`二 零 二 六 年`）。
  static const TextStyle chineseYear = TextStyle(
    fontSize: 14,
    letterSpacing: 6,
    fontWeight: FontWeight.w400,
    fontFamily: kSerifFont,
  );

  /// 时钟方框时间（`23:53`）。
  static const TextStyle clockTime = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w600,
    letterSpacing: 2,
    fontFeatures: [FontFeature.tabularFigures()],
    fontFamily: kSerifFont,
  );

  /// 正文（日记内容）。
  static const TextStyle body = TextStyle(
    fontSize: 17,
    height: 1.9,
    fontFamily: kSerifFont,
  );

  /// 次要说明文字。
  static const TextStyle caption = TextStyle(
    fontSize: 13,
    height: 1.5,
    fontFamily: kSansFont,
  );

  /// 一言卡片引文。
  static const TextStyle quote = TextStyle(
    fontSize: 15,
    height: 1.8,
    fontStyle: FontStyle.italic,
    fontFamily: kSerifFont,
  );

  /// 衬线主字体（正文/标题，回归纸笔质感）。
  /// 未内置字体文件时回落到系统衬线（Android: Noto Serif CJK）。
  static const String kSerifFont = 'NotoSerifSC';

  /// 无衬线字体（UI 控件）。
  static const String kSansFont = 'NotoSansSC';
}
