import 'package:henji/domain/entities/diary_entity.dart';
import 'package:henji/domain/entities/diary_version_entity.dart';
import 'package:henji/domain/repositories/i_diary_repository.dart';

/// 版本回滚用例（PRD 2.3.5：历史版本预览 + 一键恢复）。
class RollbackVersionUseCase {
  RollbackVersionUseCase(this._repository);

  final IDiaryRepository _repository;

  Future<DiaryEntity> call(String versionId) =>
      _repository.rollbackToVersion(versionId);

  Future<List<DiaryVersionEntity>> versions(String diaryId) =>
      _repository.listVersions(diaryId);
}
