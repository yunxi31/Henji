import 'package:henji/domain/entities/diary_entity.dart';
import 'package:henji/domain/entities/diary_version_entity.dart';
import 'package:henji/domain/entities/tag_entity.dart';

/// 多维筛选查询参数（PRD 2.2.4：全文 + 日期区间 + 多级标签组合）。
class DiaryQuery {
  const DiaryQuery({
    this.bookId = DiaryEntity.defaultBookId,
    this.keyword,
    this.startDate,
    this.endDate,
    this.tagIds = const [],
    this.includeDeleted = false,
    this.limit = 200,
    this.offset = 0,
  });

  /// 账本隔离（预留多账本）。
  final String bookId;

  /// 全文关键词（标题 + 纯文本模糊匹配）。
  final String? keyword;

  /// 日期区间（含边界，按 updated_at 过滤）。
  final DateTime? startDate;
  final DateTime? endDate;

  /// 标签筛选：实现方须级联匹配全部子孙标签（#工作 ⊃ #工作/周报）。
  final List<String> tagIds;

  final bool includeDeleted;
  final int limit;
  final int offset;

  /// 组合筛选是否为空（首页默认流判断用）。
  bool get isUnfiltered =>
      (keyword == null || keyword!.isEmpty) &&
      startDate == null &&
      endDate == null &&
      tagIds.isEmpty;
}

/// 日记领域仓库契约（data 层实现）。
abstract class IDiaryRepository {
  /// 保存日记：主表 upsert + 标签关联重建，[createVersion] 时同事务写
  /// 版本快照（PRD 2.3.5）。返回写库后的实体。
  Future<DiaryEntity> saveDiary(DiaryEntity diary,
      {bool createVersion = true});

  /// 主键查询。
  Future<DiaryEntity?> getDiary(String id, {String? bookId});

  /// 组合筛选查询（首页日历流 / 检索页共用）。
  Future<List<DiaryEntity>> queryDiaries(DiaryQuery query);

  /// 「历史上的今天」：往年同月同日的日记。
  Future<List<DiaryEntity>> queryOnThisDay(DateTime today, {String? bookId});

  /// 软删除 / 恢复。
  Future<void> softDelete(String id);
  Future<void> restore(String id);

  // ---- 标签 ----
  Future<List<TagEntity>> listTags();
  Future<TagEntity> createTag(String name, {String? parentId, String? colorHex});

  // ---- 版本历史 ----
  Future<List<DiaryVersionEntity>> listVersions(String diaryId);
  Future<DiaryVersionEntity> getVersion(String versionId);

  /// 一键回滚至历史版本（写入新快照后覆盖主表，回滚本身可再撤销）。
  Future<DiaryEntity> rollbackToVersion(String versionId);

  /// 首图 Base64 提取（卡片缩略图用；无图返回 null）。
  String? extractFirstImageDataUrl(DiaryEntity diary);
}
