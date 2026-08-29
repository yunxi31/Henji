/// 日记版本快照实体（PRD 2.3.5：手动保存/大版本修改/退出编辑时写入）。
class DiaryVersionEntity {
  const DiaryVersionEntity({
    required this.id,
    required this.diaryId,
    this.bookId = 'default',
    required this.deltaJson,
    this.plainText = '',
    this.wordCount = 0,
    required this.createdAt,
    this.extraData = const {},
  });

  final String id;
  final String diaryId;

  /// 预留多账本扩展位（与 diaries.book_id 同语义）。
  final String bookId;
  final String deltaJson;
  final String plainText;
  final int wordCount;
  final DateTime createdAt;
  final Map<String, dynamic> extraData;

  DiaryVersionEntity copyWith({
    String? id,
    String? diaryId,
    String? bookId,
    String? deltaJson,
    String? plainText,
    int? wordCount,
    DateTime? createdAt,
    Map<String, dynamic>? extraData,
  }) {
    return DiaryVersionEntity(
      id: id ?? this.id,
      diaryId: diaryId ?? this.diaryId,
      bookId: bookId ?? this.bookId,
      deltaJson: deltaJson ?? this.deltaJson,
      plainText: plainText ?? this.plainText,
      wordCount: wordCount ?? this.wordCount,
      createdAt: createdAt ?? this.createdAt,
      extraData: extraData ?? this.extraData,
    );
  }

  @override
  bool operator ==(Object other) => other is DiaryVersionEntity && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
