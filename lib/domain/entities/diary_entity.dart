/// 日记领域实体（Domain Layer 核心）。
///
/// 设计要点：
/// - **bookId**：预留多账本/隐私空间（默认 'default'），未来按账本隔离
///   数据与加解密作用域，无需改表结构。
/// - **extraData**：JSON 扩展位（录音路径、经纬度、AI 润色评分等），
///   低成本演进，禁止为每个新元数据字段迁移表结构。
/// - **deltaJson**：flutter_quill 的 Delta JSON（富文本唯一事实源）；
///   plainText 为其派生缓存，供摘要、检索与字数统计使用。
/// - 领域实体不携带任何序列化实现（序列化在 data/models 层完成）。
class DiaryEntity {
  const DiaryEntity({
    required this.id,
    this.bookId = defaultBookId,
    required this.title,
    required this.deltaJson,
    this.plainText = '',
    this.summary = '',
    this.weather,
    this.mood,
    this.paperThemeId = 'soft_paper',
    this.wordCount = 0,
    this.isFavorite = false,
    this.tagIds = const [],
    this.createdAt,
    this.updatedAt,
    this.deletedAt,
    this.extraData = const {},
  });

  /// 未来多账本的默认账本标识。
  static const String defaultBookId = 'default';

  final String id;

  /// 所属账本（预留扩展）。
  final String bookId;

  final String title;

  /// Quill Delta 文档流 JSON 字符串（含 Base64 内嵌图片）。
  final String deltaJson;

  /// 纯文本缓存（Delta 派生），用于检索与摘要。
  final String plainText;

  /// 卡片流摘要（保存时自动截取前若干字）。
  final String summary;

  /// 天气标记（晴/雨/雪...，可扩展为枚举或图标 id）。
  final String? weather;

  /// 心情标记。
  final String? mood;

  /// 该篇使用的纸张主题 id（篇级换纸，全局默认由 PaperThemeManager 管理）。
  final String paperThemeId;

  /// 纯文本字数（实时字数胶囊与保存统计共用口径）。
  final int wordCount;

  final bool isFavorite;

  /// 关联标签 id（多级标签由 TagEntity.parentId 表达层级）。
  final List<String> tagIds;

  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// 软删除时间（回收站能力预留）。
  final DateTime? deletedAt;

  /// 低成本扩展元数据：录音路径、经纬度、AI 润色评分等。
  final Map<String, dynamic> extraData;

  // ---- extraData 类型安全读写助手（约定 key，避免魔法字符串散落） ----

  static const String _kAudioPath = 'audio_path';
  static const String _kGeo = 'geo_location';
  static const String _kAiScore = 'ai_polish_score';

  /// 录音附件路径（未来「插入录音」按钮写入）。
  String? get audioPath => extraData[_kAudioPath] as String?;

  /// 地理位置（未来「插入位置」按钮写入）。
  Map<String, dynamic>? get geoLocation =>
      extraData[_kGeo] == null ? null : Map<String, dynamic>.from(extraData[_kGeo] as Map);

  /// AI 润色评分（未来 AI 助手写入）。
  num? get aiPolishScore => extraData[_kAiScore] as num?;

  DiaryEntity withAudioPath(String? path) =>
      _copyWithExtra(path == null, {_kAudioPath: path});

  DiaryEntity withGeoLocation(double latitude, double longitude) =>
      _copyWithExtra(false, {
        _kGeo: {'latitude': latitude, 'longitude': longitude},
      });

  DiaryEntity withAiPolishScore(num score) =>
      _copyWithExtra(false, {_kAiScore: score});

  // ---- 行为 ----

  /// 由纯文本截取卡片摘要（含中文按 rune 计数）。
  static String buildSummary(String plainText, {int maxChars = 60}) {
    final clean = plainText.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (clean.length <= maxChars) return clean;
    return clean.substring(0, maxChars);
  }

  /// 字数统计口径：Unicode rune 数（中文一字即一字）。
  static int countWords(String plainText) =>
      plainText.replaceAll(RegExp(r'\s'), '').runes.length;

  DiaryEntity _copyWithExtra(bool removeExtraKey, Map<String, dynamic> patch) {
    final merged = Map<String, dynamic>.from(extraData);
    for (final entry in patch.entries) {
      if (removeExtraKey || entry.value == null) {
        merged.remove(entry.key);
      } else {
        merged[entry.key] = entry.value;
      }
    }
    return copyWith(extraData: merged);
  }

  DiaryEntity copyWith({
    String? id,
    String? bookId,
    String? title,
    String? deltaJson,
    String? plainText,
    String? summary,
    String? weather,
    String? mood,
    String? paperThemeId,
    int? wordCount,
    bool? isFavorite,
    List<String>? tagIds,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? deletedAt,
    Map<String, dynamic>? extraData,
  }) {
    return DiaryEntity(
      id: id ?? this.id,
      bookId: bookId ?? this.bookId,
      title: title ?? this.title,
      deltaJson: deltaJson ?? this.deltaJson,
      plainText: plainText ?? this.plainText,
      summary: summary ?? this.summary,
      weather: weather ?? this.weather,
      mood: mood ?? this.mood,
      paperThemeId: paperThemeId ?? this.paperThemeId,
      wordCount: wordCount ?? this.wordCount,
      isFavorite: isFavorite ?? this.isFavorite,
      tagIds: tagIds ?? this.tagIds,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      extraData: extraData ?? this.extraData,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DiaryEntity &&
      other.id == id &&
      other.updatedAt == updatedAt &&
      other.bookId == bookId;

  @override
  int get hashCode => Object.hash(id, updatedAt, bookId);

  @override
  String toString() => 'DiaryEntity($id, book=$bookId, "$title", '
      '${wordCount}字, updated=${updatedAt?.toIso8601String()})';
}
