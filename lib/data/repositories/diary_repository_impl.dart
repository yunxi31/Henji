import 'package:uuid/uuid.dart';

import 'package:henji/data/datasources/local/database_helper.dart';
import 'package:henji/domain/entities/diary_entity.dart';
import 'package:henji/domain/entities/diary_version_entity.dart';
import 'package:henji/domain/entities/tag_entity.dart';
import 'package:henji/domain/repositories/i_diary_repository.dart';

/// 日记仓库实现：薄封装 DatabaseHelper，保持领域接口稳定。
/// 未来更换存储引擎（如 Realm/Hive）只改本类与 Helper，领域层零感知。
class DiaryRepositoryImpl implements IDiaryRepository {
  DiaryRepositoryImpl({required DatabaseHelper databaseHelper})
      : _db = databaseHelper;

  final DatabaseHelper _db;
  static const Uuid _uuid = Uuid();

  @override
  Future<DiaryEntity> saveDiary(DiaryEntity diary,
          {bool createVersion = true}) =>
      _db.saveDiary(diary, createVersion: createVersion);

  @override
  Future<DiaryEntity?> getDiary(String id, {String? bookId}) =>
      _db.getDiary(id, bookId: bookId);

  @override
  Future<List<DiaryEntity>> queryDiaries(DiaryQuery query) =>
      _db.queryDiaries(query);

  @override
  Future<List<DiaryEntity>> queryOnThisDay(DateTime today, {String? bookId}) =>
      _db.queryOnThisDay(today, bookId: bookId);

  @override
  Future<void> softDelete(String id) => _db.softDelete(id);

  @override
  Future<void> restore(String id) => _db.restore(id);

  @override
  Future<List<TagEntity>> listTags() => _db.listTags();

  @override
  Future<TagEntity> createTag(String name,
          {String? parentId, String? colorHex}) =>
      _db.createTag(name, parentId: parentId, colorHex: colorHex);

  @override
  Future<List<DiaryVersionEntity>> listVersions(String diaryId) =>
      _db.listVersions(diaryId);

  @override
  Future<DiaryVersionEntity> getVersion(String versionId) =>
      _db.getVersion(versionId);

  @override
  Future<DiaryEntity> rollbackToVersion(String versionId) =>
      _db.rollbackToVersion(versionId);

  @override
  String? extractFirstImageDataUrl(DiaryEntity diary) =>
      _db.extractFirstImageDataUrl(diary);

  /// 新建日记的领域工厂（uuid v4）。
  DiaryEntity newDraft({
    String bookId = DiaryEntity.defaultBookId,
    String paperThemeId = 'soft_paper',
  }) {
    final now = DateTime.now();
    return DiaryEntity(
      id: _uuid.v4(),
      bookId: bookId,
      title: '',
      deltaJson: '[]',
      paperThemeId: paperThemeId,
      createdAt: now,
      updatedAt: now,
    );
  }
}
