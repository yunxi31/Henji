/// 标签实体：通过 [parentId] 表达多级层级（PRD：#工作/周报 级联筛选）。
class TagEntity {
  const TagEntity({
    required this.id,
    required this.name,
    this.parentId,
    this.colorHex,
    this.sortOrder = 0,
    this.createdAt,
  });

  final String id;
  final String name;

  /// 父标签 id；null 表示顶级标签。
  final String? parentId;

  /// 展示色（#RRGGBB）。
  final String? colorHex;

  final int sortOrder;
  final DateTime? createdAt;

  /// 面包屑路径（依赖调用方传入的索引，领域层不做 IO）。
  String pathWith(Map<String, TagEntity> index) {
    final buffer = <String>[name];
    var cursor = parentId;
    while (cursor != null && index.containsKey(cursor)) {
      buffer.insert(0, index[cursor]!.name);
      cursor = index[cursor]!.parentId;
    }
    return buffer.join('/');
  }

  TagEntity copyWith({
    String? id,
    String? name,
    String? parentId,
    String? colorHex,
    int? sortOrder,
    DateTime? createdAt,
  }) {
    return TagEntity(
      id: id ?? this.id,
      name: name ?? this.name,
      parentId: parentId ?? this.parentId,
      colorHex: colorHex ?? this.colorHex,
      sortOrder: sortOrder ?? this.sortOrder,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  bool operator ==(Object other) => other is TagEntity && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
