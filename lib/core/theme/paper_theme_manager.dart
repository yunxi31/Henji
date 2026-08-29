import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// 时钟方框样式（PRD：右侧拟物矩形线框内展示时间与中文星期）。
class ClockStampStyle {
  const ClockStampStyle({
    this.borderColor = const Color(0xFF3A3733),
    this.fillColor,
    this.borderWidth = 1.4,
    this.useDoubleFrame = false,
  });

  final Color borderColor;
  final Color? fillColor;
  final double borderWidth;

  /// 双线框（传统日历排版中的外粗内细效果）。
  final bool useDoubleFrame;
}

/// 纸张底纹策略（Strategy Pattern）。
///
/// 每一种纸质材质都是一个 [PaperTheme] 实例，编辑器/详情页/首页
/// 全部面向该抽象渲染，新增材质只需 [PaperThemeManager.register]。
class PaperTheme {
  const PaperTheme({
    required this.id,
    required this.name,
    required this.description,
    required this.assetPath,
    required this.backgroundColor,
    required this.primaryTextColor,
    required this.secondaryTextColor,
    required this.accentColor,
    required this.clockStampStyle,
    this.cardColor,
    this.isDark = false,
    this.darkVariantId,
    this.lightVariantId,
  });

  /// 唯一标识，如 `soft_paper`。
  final String id;

  /// 中文名（底纹选择面板展示）。
  final String name;

  final String description;

  /// 材质纹理 Asset 路径（assets/papers/ 下，可替换为真实扫描纹理）。
  final String assetPath;

  /// 底纹加载失败时的兜底纯色（同时用于色板预览）。
  final Color backgroundColor;

  /// 正文主字色（墨色）。
  final Color primaryTextColor;

  /// 次要文字色（批注、时间元数据）。
  final Color secondaryTextColor;

  /// 强调色（分组标头 ◆、链接、选中态）。
  final Color accentColor;

  /// 卡片底色（时间轴卡片、弹出面板）。
  final Color? cardColor;

  /// 深色纸标记。
  final bool isDark;

  /// 深浅色模式映射：当前浅色纸对应的深色纸 id（反之亦然）。
  /// PRD：暗黑模式支持“跟随系统”，切系统深色时自动映射到深色纸。
  final String? darkVariantId;
  final String? lightVariantId;

  /// 按当前系统亮度解析实际应使用的纸（支持未来动态扩充映射规则）。
  PaperTheme resolveForBrightness(Brightness brightness, PaperTheme lookup(String id)) {
    if (brightness == Brightness.dark && !isDark && darkVariantId != null) {
      return lookup(darkVariantId);
    }
    if (brightness == Brightness.light && isDark && lightVariantId != null) {
      return lookup(lightVariantId);
    }
    return this;
  }

  @override
  bool operator ==(Object other) => other is PaperTheme && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// 纸张主题管理器：全局唯一，经 get_it 注入。
/// extends ChangeNotifier：换纸时通知 MaterialApp 重建全局主题。
class PaperThemeManager extends ChangeNotifier {
  PaperThemeManager({List<PaperTheme>? builtinThemes})
      : _themes = {} {
    for (final theme in builtinThemes ?? builtinPaperThemes) {
      _themes[theme.id] = theme;
    }
    _current = _themes[builtinPaperThemes.first.id]!;
  }

  final Map<String, PaperTheme> _themes;
  late PaperTheme _current;

  /// 全部已注册纸（内置 + 运行时注册）。
  List<PaperTheme> get themes => _themes.values.toList(growable: false);

  PaperTheme get current => _current;

  String get currentId => _current.id;

  /// 按 id 取纸；未知 id 回落到默认柔纸（防御脏数据）。
  PaperTheme byId(String id) => _themes[id] ?? _themes['soft_paper']!;

  /// 注册新纸（未来：远程下发的付费材质、用户自定义纹理）。
  void register(PaperTheme theme) {
    _themes[theme.id] = theme;
    notifyListeners();
  }

  /// 切换当前纸。
  void setTheme(String id) {
    _current = byId(id);
    notifyListeners();
  }

  /// 深浅色模式映射解析。
  PaperTheme resolveForBrightness(Brightness brightness) =>
      _current.resolveForBrightness(brightness, byId);
}

// ===========================================================================
// 内置四款纸（PRD 2.3.2）
// ===========================================================================
const List<PaperTheme> builtinPaperThemes = [
  PaperTheme(
    id: 'soft_paper',
    name: '柔纸',
    description: '极简微糙白纸',
    assetPath: 'assets/papers/soft_paper.png',
    backgroundColor: Color(0xFFFAF7F0),
    primaryTextColor: Color(0xFF2B2926),
    secondaryTextColor: Color(0xFF8A8378),
    accentColor: Color(0xFF9C3F2E),
    cardColor: Color(0xFFFFFDF8),
    clockStampStyle: ClockStampStyle(borderColor: Color(0xFF3A3733)),
    isDark: false,
    darkVariantId: 'dark_paper',
    lightVariantId: 'soft_paper',
  ),
  PaperTheme(
    id: 'wood_paper',
    name: '木纸',
    description: '护眼微黄木质纤维',
    assetPath: 'assets/papers/wood_paper.png',
    backgroundColor: Color(0xFFF5EDD8),
    primaryTextColor: Color(0xFF3D3527),
    secondaryTextColor: Color(0xFF96876B),
    accentColor: Color(0xFF8C6A3F),
    cardColor: Color(0xFFFAF3E2),
    clockStampStyle: ClockStampStyle(borderColor: Color(0xFF5C4F38)),
    isDark: false,
    darkVariantId: 'dark_paper',
    lightVariantId: 'wood_paper',
  ),
  PaperTheme(
    id: 'linen_paper',
    name: '棉麻格纹',
    description: '素雅编织纹理',
    assetPath: 'assets/papers/linen_paper.png',
    backgroundColor: Color(0xFFEFEAE0),
    primaryTextColor: Color(0xFF33302B),
    secondaryTextColor: Color(0xFF847E70),
    accentColor: Color(0xFF5B6650),
    cardColor: Color(0xFFF6F2EA),
    clockStampStyle: ClockStampStyle(
      borderColor: Color(0xFF4A463E),
      useDoubleFrame: true,
    ),
    isDark: false,
    darkVariantId: 'dark_paper',
    lightVariantId: 'linen_paper',
  ),
  PaperTheme(
    id: 'dark_paper',
    name: '深色纸',
    description: '暗夜书写，护眼低光',
    assetPath: 'assets/papers/dark_paper.png',
    backgroundColor: Color(0xFF232220),
    primaryTextColor: Color(0xFFD8D3C8),
    secondaryTextColor: Color(0xFF7D786D),
    accentColor: Color(0xFFC29A6B),
    cardColor: Color(0xFF2B2A27),
    clockStampStyle: ClockStampStyle(
      borderColor: Color(0xFFB8B2A4),
      fillColor: Color(0xFF2B2A27),
    ),
    isDark: true,
    darkVariantId: 'dark_paper',
    lightVariantId: 'soft_paper',
  ),
];
