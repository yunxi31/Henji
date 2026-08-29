import 'package:uuid/uuid.dart';

import 'package:henji/domain/entities/tag_entity.dart';

/// tags 表行 ↔ 领域实体映射模型（parent_id 表达多级层级）。
class TagModel {
  const TagModel({
    required this.id,
    required this.name,
    this.parentId,
    this.colorHex,
    required this.sortOrder,
    required this.createdAt,
  });

  final String id;
  final String name;
  final String? parentId;
  final String? colorHex;
  final int sortOrder;
  final DateTime createdAt;

  static const Uuid _uuid = Uuid();

  factory TagModel.newTag(String name, {String? parentId, String? colorHex}) {
    return TagModel(
      id: _uuid.v4(),
      name: name,
      parentId: parentId,
      colorHex: colorHex,
      sortOrder: 0,
      createdAt: DateTime.now(),
    );
  }

  factory TagModel.fromRow(Map<String, Object?> row) => TagModel(
        id: row['id'] as String,
        name: row['name'] as String? ?? '',
        parentId: row['parent_id'] as String?,
        colorHex: row['color_hex'] as String?,
        sortOrder: (row['sort_order'] as int?) ?? 0,
        createdAt: DateTime.fromMillisecondsSinceEpoch(
          row['created_at'] as int? ?? 0,
        ),
      );

  TagEntity toEntity() => TagEntity(
        id: id,
        name: name,
        parentId: parentId,
        colorHex: colorHex,
        sortOrder: sortOrder,
        createdAt: createdAt,
      );

  Map<String, Object?> toRow() => {
        'id': id,
        'name': name,
        'parent_id': parentId,
        'color_hex': colorHex,
        'sort_order': sortOrder,
        'created_at': createdAt.millisecondsSinceEpoch,
      };
}
