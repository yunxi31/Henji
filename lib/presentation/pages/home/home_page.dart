import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';

import 'package:henji/core/theme/app_colors.dart';
import 'package:henji/core/theme/app_typography.dart';
import 'package:henji/core/theme/paper_theme_manager.dart';
import 'package:henji/domain/entities/diary_entity.dart';
import 'package:henji/domain/entities/tag_entity.dart';
import 'package:henji/presentation/blocs/home_bloc.dart';
import 'package:henji/presentation/pages/editor/editor_page.dart';
import 'package:henji/presentation/pages/detail/detail_page.dart';
import 'package:henji/presentation/pages/backup/backup_page.dart';
import 'package:henji/presentation/widgets/calendar_header.dart';
import 'package:henji/presentation/widgets/timeline_card.dart';

/// 首页（PRD 2.2）：今日大日历看板 + 每日一言 + 月份分组日记流 + 多维筛选。
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    context.read<HomeBloc>().add(const HomeLoaded());
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final manager = GetIt.instance<PaperThemeManager>();
    final theme = manager.current;

    return Scaffold(
      backgroundColor: theme.backgroundColor,
      body: BlocBuilder<HomeBloc, HomeState>(
        builder: (context, state) {
          final today = state.today ?? DateTime.now();
          return CustomScrollView(
            slivers: [
              // ---- 顶部导航：汉堡菜单 + 新建按钮（PRD 2.2.1）----
              SliverAppBar(
                floating: true,
                leading: IconButton(
                  icon: const Icon(Icons.menu),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                        builder: (_) => const BackupPage()),
                  ),
                ),
                actions: [
                  IconButton(
                    icon: const Icon(Icons.edit_outlined),
                    tooltip: '新建日记',
                    onPressed: () => _openEditor(context, null),
                  ),
                ],
              ),

              // ---- 今日大日历看板 ----
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  child: CalendarHeader(
                    date: today,
                    color: theme.primaryTextColor,
                  ),
                ),
              ),

              // ---- 「历史上的今天」回顾卡片（PRD 2.2.3）----
              if (state.onThisDay.isNotEmpty)
                SliverToBoxAdapter(
                  child: _OnThisDayCard(
                    count: state.onThisDay.length,
                    color: theme.accentColor,
                    onTap: () => _openDetail(context, state.onThisDay.first),
                  ),
                ),

              // ---- 每日一言卡片 ----
              if (state.quote != null)
                SliverToBoxAdapter(
                  child: _QuoteCard(
                    quote: state.quote!,
                    textColor: theme.secondaryTextColor,
                  ),
                ),

              // ---- 检索与多维筛选（全文 + 标签；日期区间经日期选择器）----
              SliverToBoxAdapter(
                child: _FilterBar(
                  controller: _searchController,
                  tags: state.tags,
                  selectedTagIds: state.selectedTagIds,
                  onKeyword: (kw) => context.read<HomeBloc>().add(
                        HomeFilterChanged(keyword: kw, clearKeyword: kw.isEmpty),
                      ),
                  onTags: (ids) => context.read<HomeBloc>().add(
                        HomeFilterChanged(
                            selectedTagIds: ids, clearTags: ids.isEmpty),
                      ),
                  accentColor: theme.accentColor,
                ),
              ),

              // ---- 月份分组日记流 ----
              ...state.monthGroups.expand(
                (group) => [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Center(
                        child: Text(
                          group.header,
                          style: AppTypography.chineseLabel.copyWith(
                            fontSize: 13,
                            letterSpacing: 3,
                            color: theme.accentColor,
                          ),
                        ),
                      ),
                    ),
                  ),
                  SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final diary = group.items[index];
                        return TimelineCard(
                          diary: diary,
                          metaColor: theme.secondaryTextColor,
                          cardColor:
                              theme.cardColor ?? AppColors.paperLight,
                          primaryTextColor: theme.primaryTextColor,
                          secondaryTextColor: theme.secondaryTextColor,
                          onTap: () => _openDetail(context, diary),
                        );
                      },
                      childCount: group.items.length,
                    ),
                  ),
                ],
              ),

              const SliverToBoxAdapter(child: SizedBox(height: 90)),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: theme.accentColor,
        foregroundColor: Colors.white,
        child: const Icon(Icons.edit_outlined),
        onPressed: () => _openEditor(context, null),
      ),
    );
  }

  Future<void> _openEditor(BuildContext context, DiaryEntity? diary) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => EditorPage(diaryId: diary?.id)),
    );
    if (!context.mounted) return;
    if (changed ?? false) {
      context.read<HomeBloc>().add(const HomeLoaded());
    }
  }

  void _openDetail(BuildContext context, DiaryEntity diary) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DetailPage(diaryId: diary.id),
      ),
    );
  }
}

class _OnThisDayCard extends StatelessWidget {
  const _OnThisDayCard({
    required this.count,
    required this.color,
    required this.onTap,
  });

  final int count;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: ListTile(
        leading: Icon(Icons.history_edu, color: color),
        title: Text('历史上的今天 · 有 $count 篇日记'),
        subtitle: const Text('点击回顾往年今日'),
        onTap: onTap,
      ),
    );
  }
}

class _QuoteCard extends StatelessWidget {
  const _QuoteCard({required this.quote, required this.textColor});

  final ({String text, String source}) quote;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            '「${quote.text}」',
            style: AppTypography.quote.copyWith(color: textColor),
          ),
          const SizedBox(height: 4),
          Text(
            '—— ${quote.source}',
            style: AppTypography.caption.copyWith(color: textColor),
          ),
        ],
      ),
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({
    required this.controller,
    required this.tags,
    required this.selectedTagIds,
    required this.onKeyword,
    required this.onTags,
    required this.accentColor,
  });

  final TextEditingController controller;
  final List<TagEntity> tags;
  final List<String> selectedTagIds;
  final ValueChanged<String> onKeyword;
  final ValueChanged<List<String>> onTags;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(
        children: [
          TextField(
            controller: controller,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: '搜索标题与正文…',
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(24),
              ),
            ),
            onSubmitted: onKeyword,
          ),
          if (tags.isNotEmpty)
            SizedBox(
              height: 42,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (final tag in tags)
                    Padding(
                      padding: const EdgeInsets.only(right: 8, top: 8),
                      child: FilterChip(
                        label: Text(tag.name),
                        selected: selectedTagIds.contains(tag.id),
                        onSelected: (selected) {
                          final next = [...selectedTagIds];
                          selected ? next.add(tag.id) : next.remove(tag.id);
                          onTags(next);
                        },
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
