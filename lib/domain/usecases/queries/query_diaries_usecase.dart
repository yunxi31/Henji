import 'package:henji/domain/entities/diary_entity.dart';
import 'package:henji/domain/repositories/i_diary_repository.dart';

/// 组合筛选查询用例（全文 / 日期区间 / 多级标签任意组合）。
class QueryDiariesUseCase {
  QueryDiariesUseCase(this._repository);

  final IDiaryRepository _repository;

  Future<List<DiaryEntity>> call(DiaryQuery query) =>
      _repository.queryDiaries(query);

  /// 「历史上的今天」回顾卡片。
  Future<List<DiaryEntity>> onThisDay(DateTime today) =>
      _repository.queryOnThisDay(today);
}
