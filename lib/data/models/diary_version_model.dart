import 'dart:convert';

import 'package:henji/domain/entities/diary_version_entity.dart';

/// diary_versions 表行 ↔ 领域实体映射模型（版本快照）。
class DiaryVersionModel {
  const DiaryVersionModel({
    required this.id,
    required this.diaryId,
    required this.bookId,
    required this.deltaJson,
    required this.plainText,
    required this.wordCount,
    required this.createdAt,
    required this.extraData,
  });

  final String id;
  final String diaryId;
  final String bookId;
  final String deltaJson;
  final String plainText;
  final int wordCount;
  final DateTime createdAt;
  final Map<String, dynamic> extraData;

  factory DiaryVersionModel.fromEntity(DiaryVersionEntity e) => DiaryVersionModel(
        id: e.id,
        diaryId: e.diaryId,
        bookId: e.bookId,
        deltaJson: e.deltaJson,
        plainText: e.plainText,
        wordCount: e.wordCount,
        createdAt: e.createdAt,
        extraData: e.extraData,
      );

  factory DiaryVersionModel.fromRow(Map<String, Object?> row) =>
      DiaryVersionModel(
        id: row['id'] as String,
        diaryId: row['diary_id'] as String? ?? '',
        bookId: row['book_id'] as String? ?? 'default',
        deltaJson: row['delta_json'] as String? ?? '[]',
        plainText: row['plain_text'] as String? ?? '',
        wordCount: (row['word_count'] as int?) ?? 0,
        createdAt: DateTime.fromMillisecondsSinceEpoch(
          row['created_at'] as int? ?? 0,
        ),
        extraData: _decodeExtra(row['extra_data']),
      );

  DiaryVersionEntity toEntity() => DiaryVersionEntity(
        id: id,
        diaryId: diaryId,
        bookId: bookId,
        deltaJson: deltaJson,
        plainText: plainText,
        wordCount: wordCount,
        createdAt: createdAt,
        extraData: extraData,
      );

  Map<String, Object?> toRow() => {
        'id': id,
        'diary_id': diaryId,
        'book_id': bookId,
        'delta_json': deltaJson,
        'plain_text': plainText,
        'word_count': wordCount,
        'created_at': createdAt.millisecondsSinceEpoch,
        'extra_data': jsonEncode(extraData),
      };

  static Map<String, dynamic> _decodeExtra(Object? raw) {
    if (raw is String && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) return decoded;
      } on FormatException {
        return <String, dynamic>{};
      }
    }
    return <String, dynamic>{};
  }
}
