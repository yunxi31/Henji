import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:henji/core/utils/quote_repository.dart';
import 'package:henji/domain/entities/diary_entity.dart';
import 'package:henji/domain/entities/tag_entity.dart';
import 'package:henji/domain/repositories/i_diary_repository.dart';
import 'package:henji/domain/usecases/queries/query_diaries_usecase.dart';

/// 首页 Bloc：日历看板数据、每日一言、月份分组日记流、多维筛选。
class HomeBloc extends Bloc<HomeEvent, HomeState> {
  HomeBloc({
    required QueryDiariesUseCase queryUseCase,
    required IDiaryRepository repository,
  })  : _query = queryUseCase,
        _repository = repository,
        super(const HomeState.initial()) {
    on<HomeLoaded>(_onLoaded);
    on<HomeFilterChanged>(_onFilterChanged);
  }

  final QueryDiariesUseCase _query;
  final IDiaryRepository _repository;

  Future<void> _onLoaded(
    HomeLoaded event,
    Emitter<HomeState> emit,
  ) async {
    emit(state.copyWith(status: HomeStatus.loading));
    final today = DateTime.now();
    final diaries = await _query(
      DiaryQuery(
        keyword: state.keyword,
        startDate: state.startDate,
        endDate: state.endDate,
        tagIds: state.selectedTagIds,
      ),
    );
    final onThisDay = await _query.onThisDay(today);
    final tags = await _repository.listTags();
    emit(state.copyWith(
      status: HomeStatus.ready,
      today: today,
      diaries: diaries,
      onThisDay: onThisDay,
      tags: tags,
      quote: QuoteRepository.dailyQuote(today),
    ));
  }

  Future<void> _onFilterChanged(
    HomeFilterChanged event,
    Emitter<HomeState> emit,
  ) async {
    final next = state.copyWith(
      keyword: event.keyword ?? state.keyword,
      startDate: event.startDate ?? state.startDate,
      endDate: event.endDate ?? state.endDate,
      selectedTagIds: event.selectedTagIds ?? state.selectedTagIds,
      status: HomeStatus.loading,
      clearKeyword: event.clearKeyword,
      clearDates: event.clearDates,
      clearTags: event.clearTags,
    );
    emit(next);

    final diaries = await _query(DiaryQuery(
      keyword: next.keyword,
      startDate: next.startDate,
      endDate: next.endDate,
      tagIds: next.selectedTagIds,
    ));
    emit(next.copyWith(status: HomeStatus.ready, diaries: diaries));
  }
}

// ===========================================================================
// 事件
// ===========================================================================

sealed class HomeEvent extends Equatable {
  const HomeEvent();

  @override
  List<Object?> get props => [];
}

class HomeLoaded extends HomeEvent {
  const HomeLoaded();
}

/// 多维筛选变更：全文关键词 / 日期区间 / 多级标签。
class HomeFilterChanged extends HomeEvent {
  const HomeFilterChanged({
    this.keyword,
    this.startDate,
    this.endDate,
    this.selectedTagIds,
    this.clearKeyword = false,
    this.clearDates = false,
    this.clearTags = false,
  });

  final String? keyword;
  final DateTime? startDate;
  final DateTime? endDate;
  final List<String>? selectedTagIds;
  final bool clearKeyword;
  final bool clearDates;
  final bool clearTags;

  @override
  List<Object?> get props => [
        keyword, startDate, endDate, selectedTagIds,
        clearKeyword, clearDates, clearTags,
      ];
}

// ===========================================================================
// 状态
// ===========================================================================

enum HomeStatus { initial, loading, ready, failure }

class HomeState extends Equatable {
  const HomeState({
    required this.status,
    this.today,
    this.diaries = const [],
    this.onThisDay = const [],
    this.tags = const [],
    this.keyword,
    this.startDate,
    this.endDate,
    this.selectedTagIds = const [],
    this.quote,
  });

  const HomeState.initial() : this(status: HomeStatus.initial);

  final HomeStatus status;
  final DateTime? today;
  final List<DiaryEntity> diaries;
  final List<DiaryEntity> onThisDay;
  final List<TagEntity> tags;

  // 当前筛选条件
  final String? keyword;
  final DateTime? startDate;
  final DateTime? endDate;
  final List<String> selectedTagIds;

  final ({String text, String source})? quote;

  /// 月份分组（`◆ 二零二六年 八月 ◆` 标头与卡片配对）。
  /// 使用 List 而非 Map，保证「按月分组且月内倒序」的稳定渲染。
  List<({String header, List<DiaryEntity> items})> get monthGroups {
    final groups = <String, List<DiaryEntity>>{};
    final order = <String>[];
    for (final diary in diaries) {
      final date = diary.updatedAt;
      if (date == null) continue;
      final key = '${date.year}-${date.month.toString().padLeft(2, '0')}';
      if (!groups.containsKey(key)) order.add(key);
      groups.putIfAbsent(key, () => []).add(diary);
    }
    return [
      for (final key in order)
        (
          header: '◆ ${_chineseGroupLabel(groups[key]!.first)} ◆',
          items: groups[key]!,
        )
    ];
  }

  String _chineseGroupLabel(DiaryEntity diary) {
    final date = diary.updatedAt!;
    const digits = ['零', '一', '二', '三', '四', '五', '六', '七', '八', '九'];
    const months = [
      '一月', '二月', '三月', '四月', '五月', '六月',
      '七月', '八月', '九月', '十月', '十一月', '十二月',
    ];
    final year = date.year
        .toString()
        .split('')
        .map((c) => digits[int.parse(c)])
        .join();
    return '$year年 ${months[date.month - 1]}';
  }

  HomeState copyWith({
    HomeStatus? status,
    DateTime? today,
    List<DiaryEntity>? diaries,
    List<DiaryEntity>? onThisDay,
    List<TagEntity>? tags,
    String? keyword,
    DateTime? startDate,
    DateTime? endDate,
    List<String>? selectedTagIds,
    bool clearKeyword = false,
    bool clearDates = false,
    bool clearTags = false,
    ({String text, String source})? quote,
  }) {
    return HomeState(
      status: status ?? this.status,
      today: today ?? this.today,
      diaries: diaries ?? this.diaries,
      onThisDay: onThisDay ?? this.onThisDay,
      tags: tags ?? this.tags,
      keyword: clearKeyword ? null : (keyword ?? this.keyword),
      startDate: clearDates ? null : (startDate ?? this.startDate),
      endDate: clearDates ? null : (endDate ?? this.endDate),
      selectedTagIds: clearTags ? const [] : (selectedTagIds ?? this.selectedTagIds),
      quote: quote ?? this.quote,
    );
  }

  @override
  List<Object?> get props => [
        status, today, diaries, onThisDay, tags,
        keyword, startDate, endDate, selectedTagIds, quote,
      ];
}
