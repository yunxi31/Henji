import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';

import 'package:henji/core/theme/app_typography.dart';
import 'package:henji/core/theme/paper_theme_manager.dart';
import 'package:henji/core/utils/chinese_date_utils.dart';
import 'package:henji/data/repositories/diary_repository_impl.dart';
import 'package:henji/domain/entities/diary_entity.dart';
import 'package:henji/domain/entities/diary_version_entity.dart';
import 'package:henji/domain/usecases/queries/rollback_version_usecase.dart';
import 'package:henji/presentation/pages/editor/editor_page.dart';

/// 日记详情/阅读页（PRD 2.3.1 / 2.3.5）：
/// 日历排版头 + 只读渲染 + 版本历史列表与一键回滚。
class DetailPage extends StatefulWidget {
  const DetailPage({super.key, required this.diaryId});

  final String diaryId;

  @override
  State<DetailPage> createState() => _DetailPageState();
}

class _DetailPageState extends State<DetailPage> {
  DiaryEntity? _diary;
  List<DiaryVersionEntity> _versions = const [];

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final repository = GetIt.instance<DiaryRepositoryImpl>();
    final diary = await repository.getDiary(widget.diaryId);
    final versions = await repository.listVersions(widget.diaryId);
    if (mounted) {
      setState(() {
        _diary = diary;
        _versions = versions;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final diary = _diary;
    if (diary == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final manager = GetIt.instance<PaperThemeManager>();
    final theme = manager.byId(diary.paperThemeId);
    final date = diary.updatedAt ?? DateTime.now();

    return Scaffold(
      backgroundColor: theme.backgroundColor,
      appBar: AppBar(
        actions: [
          IconButton(
            icon: const Icon(Icons.history),
            tooltip: '版本历史',
            onPressed: _showVersionsSheet,
          ),
        ],
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              theme.assetPath,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) =>
                  ColoredBox(color: theme.backgroundColor),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                // ---- 经典日历排版头 ----
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              ChineseDateUtils.dayNumber(date),
                              style: AppTypography.hugeDate
                                  .copyWith(color: theme.primaryTextColor),
                            ),
                            Text(
                              ChineseDateUtils.month(date)
                                  .split('')
                                  .join(' '),
                              style: AppTypography.chineseLabel
                                  .copyWith(color: theme.primaryTextColor),
                            ),
                            Text(
                              ChineseDateUtils.spacedYearInChinese(date),
                              style: AppTypography.chineseYear
                                  .copyWith(color: theme.secondaryTextColor),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          border: Border.all(
                              color: theme.clockStampStyle.borderColor),
                          borderRadius: BorderRadius.circular(2),
                        ),
                        child: Column(
                          children: [
                            Text(
                              ChineseDateUtils.clockTime(date),
                              style: AppTypography.clockTime
                                  .copyWith(color: theme.primaryTextColor),
                            ),
                            Text(
                              ChineseDateUtils.weekday(date),
                              style: AppTypography.chineseLabel.copyWith(
                                fontSize: 12,
                                color: theme.secondaryTextColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                // ---- 只读正文（纯文本渲染；富文本预览由编辑页 Quill 承担）----
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (diary.title.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Text(
                              diary.title,
                              style: AppTypography.chineseLabel.copyWith(
                                fontSize: 18,
                                letterSpacing: 2,
                                color: theme.primaryTextColor,
                              ),
                            ),
                          ),
                        Text(
                          diary.plainText.isEmpty ? '（空日记）' : diary.plainText,
                          style: AppTypography.body
                              .copyWith(color: theme.primaryTextColor),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.edit_outlined),
        label: const Text('编辑'),
        onPressed: () async {
          await Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => EditorPage(diaryId: diary.id),
            ),
          );
          if (mounted) _reload();
        },
      ),
    );
  }

  /// 版本历史底部弹层：列表预览 + 「恢复至此版本」。
  Future<void> _showVersionsSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: ListView.builder(
          shrinkWrap: true,
          itemCount: _versions.length,
          itemBuilder: (context, index) {
            final version = _versions[index];
            return ListTile(
              leading: Text(
                ChineseDateUtils.clockTime(version.createdAt),
                style: AppTypography.caption,
              ),
              title: Text(
                version.plainText.isEmpty
                    ? '（空版本）'
                    : version.plainText,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text('${version.wordCount} 字'),
              trailing: TextButton(
                child: const Text('恢复'),
                onPressed: () async {
                  final useCase = GetIt.instance<RollbackVersionUseCase>();
                  await useCase(version.id);
                  if (sheetContext.mounted) Navigator.pop(sheetContext);
                  await _reload();
                },
              ),
            );
          },
        ),
      ),
    );
  }
}
