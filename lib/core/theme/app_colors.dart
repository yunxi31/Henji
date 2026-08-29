import 'package:flutter/material.dart';

/// 墨色 / 宣纸全局色板（中式文雅视觉基线，随纸张主题叠加使用）。
class AppColors {
  AppColors._();

  // ---- 墨色 ----
  static const Color inkPrimary = Color(0xFF2B2926);
  static const Color inkSecondary = Color(0xFF6E6A61);
  static const Color inkTertiary = Color(0xFF9C968A);

  // ---- 宣纸底色 ----
  static const Color paperLight = Color(0xFFFAF7F0);
  static const Color paperWarm = Color(0xFFF5EDD8);
  static const Color paperDark = Color(0xFF232220);

  // ---- 印章朱红（强调 / 选中 / 分组标头 ◆）----
  static const Color sealRed = Color(0xFF9C3F2E);

  // ---- 分隔线（横线、时钟框内分隔）----
  static const Color hairline = Color(0x332B2926);
  static const Color hairlineDark = Color(0x33D8D3C8);

  // ---- 功能色 ----
  static const Color success = Color(0xFF5B6650);
  static const Color danger = Color(0xFFB04A3A);

  // ---- 主题快捷构建 ----
  static ThemeData lightTheme(Color paperColor, Color inkColor) {
    final base = ThemeData.light(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: paperColor,
      colorScheme: base.colorScheme.copyWith(
        primary: sealRed,
        secondary: sealRed,
        surface: paperColor,
        onSurface: inkColor,
      ),
      textTheme: base.textTheme.apply(
        bodyColor: inkColor,
        displayColor: inkColor,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
      ),
      dividerColor: hairline,
    );
  }

  static ThemeData darkTheme(Color paperColor, Color inkColor) {
    final base = ThemeData.dark(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: paperColor,
      colorScheme: base.colorScheme.copyWith(
        primary: const Color(0xFFC29A6B),
        secondary: const Color(0xFFC29A6B),
        surface: paperColor,
        onSurface: inkColor,
      ),
      textTheme: base.textTheme.apply(
        bodyColor: inkColor,
        displayColor: inkColor,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
      ),
      dividerColor: hairlineDark,
    );
  }
}
