import 'package:henji/domain/entities/diary_entity.dart';
import 'package:henji/domain/repositories/i_diary_repository.dart';

/// 保存日记用例。
///
/// 职责：派生纯文本缓存、摘要、字数，刷新 updated_at，
/// 然后交由仓库在单事务内完成「主表 + 版本快照 + 标签关联」写入。
class SaveDiaryUseCase {
  SaveDiaryUseCase(this._repository);

  final IDiaryRepository _repository;

  Future<DiaryEntity> call(DiaryEntity draft, {bool createVersion = true}) {
    final now = DateTime.now();
    final plain = draft.plainText;
    final enriched = draft.copyWith(
      summary: DiaryEntity.buildSummary(plain),
      wordCount: DiaryEntity.countWords(plain),
      updatedAt: now,
      createdAt: draft.createdAt ?? now,
    );
    return _repository.saveDiary(enriched, createVersion: createVersion);
  }
}
