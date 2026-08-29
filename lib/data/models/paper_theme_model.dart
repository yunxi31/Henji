/// 纸张主题持久化模型。
///
/// PaperTheme 本体为 core/theme 的策略类（含完整视觉参数）；
/// 本模型仅承载「持久化 + 传输」需要的可序列化子集，
/// 用于备份包 paper_config.json 与用户设置存储。
class PaperThemeModel {
  const PaperThemeModel({
    required this.currentPaperId,
    this.fontScale = 1.0,
    this.bodyFontSize = 17,
    this.lineHeight = 1.9,
  });

  /// 当前选中的纸张 id。
  final String currentPaperId;

  /// 排版微调（PRD 2.6：字号 14-22px、行距 1.2-2.0）。
  final double fontScale;
  final double bodyFontSize;
  final double lineHeight;

  factory PaperThemeModel.fromJson(Map<String, dynamic> json) =>
      PaperThemeModel(
        currentPaperId: json['currentPaperId'] as String? ?? 'soft_paper',
        fontScale: (json['fontScale'] as num?)?.toDouble() ?? 1.0,
        bodyFontSize: (json['bodyFontSize'] as num?)?.toDouble() ?? 17,
        lineHeight: (json['lineHeight'] as num?)?.toDouble() ?? 1.9,
      );

  Map<String, dynamic> toJson() => {
        'currentPaperId': currentPaperId,
        'fontScale': fontScale,
        'bodyFontSize': bodyFontSize,
        'lineHeight': lineHeight,
      };
}
