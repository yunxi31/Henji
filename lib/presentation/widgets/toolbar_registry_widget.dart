import 'package:flutter/material.dart';

import 'package:henji/presentation/shared/editor_action_registry.dart';

/// 编辑器底部工具栏渲染器：消费 [EditorActionRegistry] 注册表，
/// 与具体动作完全解耦 —— 新增/移除按钮无需改动本组件。
class ToolbarRegistryWidget extends StatelessWidget {
  const ToolbarRegistryWidget({
    super.key,
    required this.registry,
    required this.contextBuilder,
    this.color = Colors.white70,
  });

  final EditorActionRegistry registry;

  /// 每次构建时注入最新上下文（QuillController 等由编辑页持有）。
  final EditorActionContext Function(BuildContext context) contextBuilder;

  final Color color;

  @override
  Widget build(BuildContext context) {
    final actions = registry.actions;
    return Container(
      height: 52,
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.04),
        border: Border(
          top: BorderSide(color: Theme.of(context).dividerColor),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          for (final action in actions)
            IconButton(
              tooltip: action.label,
              icon: Icon(action.icon, size: 22, color: color),
              onPressed: () =>
                  action.onInvoke(contextBuilder(context)),
            ),
        ],
      ),
    );
  }
}
