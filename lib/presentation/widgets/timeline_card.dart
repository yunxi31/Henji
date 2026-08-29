import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'package:henji/core/theme/app_typography.dart';
import 'package:henji/core/utils/chinese_date_utils.dart';
import 'package:henji/domain/entities/diary_entity.dart';

/// 时间轴卡片（PRD 2.2.2）：
/// 左侧时间元数据列（大号日期 / 中文星期 / 具体时间）+ 右侧内容卡片
/// （2-3 行摘要 + 首图方块缩略图）。
class TimelineCard extends StatelessWidget {
  const TimelineCard({
    super.key,
    required this.diary,
    required this.metaColor,
    required this.cardColor,
    required this.primaryTextColor,
    required this.secondaryTextColor,
    this.onTap,
  });

  final DiaryEntity diary;

  final Color metaColor;
  final Color cardColor;
  final Color primaryTextColor;
  final Color secondaryTextColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final date = diary.updatedAt ?? DateTime.now();
    final thumbnail = _decodeFirstImage(diary);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ---- 左：时间元数据列 ----
            SizedBox(
              width: 64,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    ChineseDateUtils.dayNumber(date),
                    style:
                        AppTypography.timelineDate.copyWith(color: metaColor),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    ChineseDateUtils.weekday(date),
                    style: AppTypography.caption.copyWith(color: metaColor),
                  ),
                  Text(
                    ChineseDateUtils.shortTime(date),
                    style: AppTypography.caption.copyWith(
                      color: metaColor.withValues(alpha: 0.7),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            // ---- 右：内容卡片 ----
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: secondaryTextColor.withValues(alpha: 0.15),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (diary.title.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Text(
                                diary.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.chineseLabel.copyWith(
                                  fontSize: 15,
                                  letterSpacing: 1,
                                  color: primaryTextColor,
                                ),
                              ),
                            ),
                          Text(
                            diary.summary.isEmpty ? '（无内容）' : diary.summary,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.body.copyWith(
                              fontSize: 14,
                              height: 1.6,
                              color: primaryTextColor.withValues(alpha: 0.85),
                            ),
                          ),
                          if (diary.tagIds.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                diary.tagIds.map((t) => '#$t').take(3).join('  '),
                                style: AppTypography.caption.copyWith(
                                  fontSize: 11,
                                  color: secondaryTextColor,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (thumbnail != null) ...[
                      const SizedBox(width: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: Image.memory(
                          thumbnail,
                          width: 64,
                          height: 64,
                          fit: BoxFit.cover,
                          gaplessPlayback: true,
                          errorBuilder: (_, __, ___) =>
                              const SizedBox(width: 64, height: 64),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 首图 dataURL → 字节（Base64 内嵌图直接解码，无 IO 开销）。
  /// 与 DatabaseHelper.extractFirstImageDataUrl 同口径。
  static Uint8List? _decodeFirstImage(DiaryEntity diary) {
    try {
      final delta = jsonDecode(diary.deltaJson);
      if (delta is! List) return null;
      for (final op in delta) {
        if (op is Map && op['insert'] is Map) {
          final image = (op['insert'] as Map)['image'];
          if (image is String && image.startsWith('data:image')) {
            const marker = 'base64,';
            final i = image.indexOf(marker);
            if (i > 0) return base64Decode(image.substring(i + marker.length));
          }
        }
      }
    } on FormatException {
      return null;
    }
    return null;
  }
}
