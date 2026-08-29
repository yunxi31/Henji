import 'dart:convert';

import 'package:henji/domain/entities/diary_entity.dart';

/// diaries 表行 ↔ 领域实体映射模型。
///
/// 序列化只存在于 data 层；extra_data 以 JSON TEXT 存储，
/// 新增元数据（录音/地理/AI 评分）零迁移成本。
class DiaryModel {
  const DiaryModel({
    required this.id,
    required this.bookId,
    required this.title,
    required this.deltaJson,
    required this.plainText,
    required this.summary,
    this.weather,
    this.mood,
    required this.paperThemeId,
    required this.wordCount,
    required this.isFavorite,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    required this.extraData,
  });

  final String id;
  final String bookId;
  final String title;
  final String deltaJson;
  final String plainText;
  final String summary;
  final String? weather;
  final String? mood;
  final String paperThemeId;
  final int wordCount;
  final bool isFavorite;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final Map<String, dynamic> extraData;

  // ---- Entity ⇄ Model ----

  factory DiaryModel.fromEntity(DiaryEntity e) => DiaryModel(
        id: e.id,
        bookId: e.bookId,
        title: e.title,
        deltaJson: e.deltaJson,
        plainText: e.plainText,
        summary: e.summary,
        weather: e.weather,
        mood: e.mood,
        paperThemeId: e.paperThemeId,
        wordCount: e.wordCount,
        isFavorite: e.isFavorite,
        createdAt: e.createdAt ?? DateTime.now(),
        updatedAt: e.updatedAt ?? DateTime.now(),
        deletedAt: e.deletedAt,
        extraData: e.extraData,
      );

  factory DiaryModel.fromRow(Map<String, Object?> row) => DiaryModel(
        id: row['id'] as String,
        bookId: (row['book_id'] as String?) ?? DiaryEntity.defaultBookId,
        title: (row['title'] as String?) ?? '',
        deltaJson: row['delta_json'] as String? ?? '[]',
        plainText: (row['plain_text'] as String?) ?? '',
        summary: (row['summary'] as String?) ?? '',
        weather: row['weather'] as String?,
        mood: row['mood'] as String?,
        paperThemeId: (row['paper_theme_id'] as String?) ?? 'soft_paper',
        wordCount: (row['word_count'] as int?) ?? 0,
        isFavorite: (row['is_favorite'] as int? ?? 0) == 1,
        createdAt: DateTime.fromMillisecondsSinceEpoch(
          row['created_at'] as int? ?? 0,
        ),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(
          row['updated_at'] as int? ?? 0,
        ),
        deletedAt: row['deleted_at'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(row['deleted_at'] as int),
        extraData: _decodeExtra(row['extra_data']),
      );

  DiaryEntity toEntity() => DiaryEntity(
        id: id,
        bookId: bookId,
        title: title,
        deltaJson: deltaJson,
        plainText: plainText,
        summary: summary,
        weather: weather,
        mood: mood,
        paperThemeId: paperThemeId,
        wordCount: wordCount,
        isFavorite: isFavorite,
        createdAt: createdAt,
        updatedAt: updatedAt,
        deletedAt: deletedAt,
        extraData: extraData,
      );

  // ---- SQLite 行 ----

  Map<String, Object?> toRow() => {
        'id': id,
        'book_id': bookId,
        'title': title,
        'delta_json': deltaJson,
        'plain_text': plainText,
        'summary': summary,
        'weather': weather,
        'mood': mood,
        'paper_theme_id': paperThemeId,
        'word_count': wordCount,
        'is_favorite': isFavorite ? 1 : 0,
        'created_at': createdAt.millisecondsSinceEpoch,
        'updated_at': updatedAt.millisecondsSinceEpoch,
        'deleted_at': deletedAt?.millisecondsSinceEpoch,
        'extra_data': jsonEncode(extraData),
      };

  static Map<String, dynamic> _decodeExtra(Object? raw) {
    if (raw is String && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) return decoded;
      } on FormatException {
        // 脏数据防御：extra_data 损坏不影响主数据读取
      }
    }
    return <String, dynamic>{};
  }
}
