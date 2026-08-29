import 'package:flutter/material.dart';

import 'package:henji/core/theme/paper_theme_manager.dart';

/// 纸张底纹切换面板（PRD 2.3.2：点击底栏「纸张」图标上滑弹出）。
class PaperSelectorSheet extends StatelessWidget {
  const PaperSelectorSheet({
    super.key,
    required this.manager,
    required this.onSelected,
  });

  final PaperThemeManager manager;
  final ValueChanged<String> onSelected;

  /// 便捷唤起：返回用户选中的纸张 id（未选返回 null）。
  static Future<String?> show(BuildContext context,
      PaperThemeManager manager) {
    return showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => PaperSelectorSheet(
        manager: manager,
        onSelected: (id) => Navigator.of(context).pop(id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: Theme.of(context).dividerColor,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text('选择纸张', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final theme in manager.themes)
                _PaperChip(
                  theme: theme,
                  selected: theme.id == manager.currentId,
                  onTap: () => onSelected(theme.id),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PaperChip extends StatelessWidget {
  const _PaperChip({
    required this.theme,
    required this.selected,
    required this.onTap,
  });

  final PaperTheme theme;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 72,
            height: 92,
            decoration: BoxDecoration(
              // 真实纹理：Image.asset(theme.assetPath, fit: BoxFit.cover)
              // 骨架阶段以底色 + 纹理路径标注呈现。
              color: theme.backgroundColor,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: selected
                    ? theme.accentColor
                    : theme.secondaryTextColor.withValues(alpha: 0.4),
                width: selected ? 2.2 : 1,
              ),
            ),
            child: Center(
              child: Text(
                '文',
                style: TextStyle(
                  fontSize: 28,
                  color: theme.primaryTextColor,
                  fontFamily: 'NotoSerifSC',
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            theme.name,
            style: TextStyle(
              fontSize: 12,
              color: selected
                  ? theme.accentColor
                  : Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
        ],
      ),
    );
  }
}
