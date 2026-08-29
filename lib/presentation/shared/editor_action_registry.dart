import 'package:flutter/material.dart';

/// 编辑器工具栏「动作注册表」模式（PRD UI 扩展性要求）。
///
/// 底部工具栏按钮不是硬编码列表，而是向 [EditorActionRegistry] 注册的
/// [EditorAction]。后续低成本追加「插入录音」「AI 润色助手」「插入位置」
/// 等按钮时，只需 register 一条，不动 ToolbarRegistryWidget。
class EditorAction {
  const EditorAction({
    required this.id,
    required this.icon,
    required this.label,
    required this.onInvoke,
    this.order = 100,
    this.visible = true,
  });

  /// 稳定标识（埋点/长按提示用）。
  final String id;

  final IconData icon;
  final String label;

  /// 执行回调：由编辑页注入 QuillController、字数回调等上下文。
  final Future<void> Function(EditorActionContext context) onInvoke;

  /// 展示排序（小者靠前）。
  final int order;

  /// 特性开关（灰度/按配置显隐）。
  final bool visible;
}

/// 动作执行上下文：编辑页在构建注册表时注入。
class EditorActionContext {
  const EditorActionContext({
    required this.context,
    required this.focusNode,
    required this.onInsertImage,
    required this.onOpenPaperSheet,
    required this.onOpenStyleSheet,
    required this.onComplete,
  });

  final BuildContext context;

  /// 收起/唤起软键盘。
  final FocusNode focusNode;

  /// 选择图片 → 压缩 → Base64 插入 Delta。
  final Future<void> Function() onInsertImage;

  /// 上滑弹出纸张底纹选择面板。
  final VoidCallback onOpenPaperSheet;

  /// 展开 T_T 排版样式工具。
  final VoidCallback onOpenStyleSheet;

  /// 完成保存并退出编辑态。
  final VoidCallback onComplete;
}

/// 动作注册表（单例由 get_it 提供，或页面级 new 亦可）。
class EditorActionRegistry {
  final Map<String, EditorAction> _actions = {};

  /// 注册/覆盖一个动作（扩展点）。
  void register(EditorAction action) => _actions[action.id] = action;

  /// 取消注册（如按配置下线「插入位置」）。
  void unregister(String actionId) => _actions.remove(actionId);

  /// 按注册顺序排序后的可见动作列表。
  List<EditorAction> get actions {
    final visible = _actions.values.where((a) => a.visible).toList()
      ..sort((a, b) => a.order.compareTo(b.order));
    return visible;
  }

  /// v1.0 默认五键（PRD 2.3.3）：键盘 / T_T 排版 / 插图 / 纸张 / 完成。
  static EditorActionRegistry defaultRegistry() {
    final registry = EditorActionRegistry()
      ..register(EditorAction(
        id: 'toggle_keyboard',
        icon: Icons.keyboard_hide_outlined,
        label: '键盘',
        order: 10,
        onInvoke: (ctx) async {
          if (ctx.focusNode.hasFocus) {
            ctx.focusNode.unfocus();
          } else {
            ctx.focusNode.requestFocus();
          }
        },
      ))
      ..register(EditorAction(
        id: 'typography',
        icon: Icons.text_format_outlined,
        label: '排版',
        order: 20,
        onInvoke: (ctx) async => ctx.onOpenStyleSheet(),
      ))
      ..register(EditorAction(
        id: 'insert_image',
        icon: Icons.image_outlined,
        label: '插图',
        order: 30,
        onInvoke: (ctx) async => ctx.onInsertImage(),
      ))
      ..register(EditorAction(
        id: 'paper',
        icon: Icons.layers_outlined,
        label: '纸张',
        order: 40,
        onInvoke: (ctx) async => ctx.onOpenPaperSheet(),
      ))
      ..register(EditorAction(
        id: 'done',
        icon: Icons.check_outlined,
        label: '完成',
        order: 50,
        onInvoke: (ctx) async => ctx.onComplete(),
      ));

    // ---- 未来扩展示例（ uncomment 即生效，零 UI 改动）----
    // registry.register(EditorAction(
    //   id: 'insert_audio',
    //   icon: Icons.mic_none_outlined,
    //   label: '录音',
    //   order: 35,
    //   onInvoke: (ctx) async => /* 录音并写入 extraData.audio_path */ {},
    // ));
    // registry.register(EditorAction(
    //   id: 'ai_polish',
    //   icon: Icons.auto_awesome_outlined,
    //   label: '润色',
    //   order: 36,
    //   onInvoke: (ctx) async => /* AI 润色，评分写 extraData.ai_polish_score */ {},
    // ));
    // registry.register(EditorAction(
    //   id: 'insert_location',
    //   icon: Icons.location_on_outlined,
    //   label: '位置',
    //   order: 37,
    //   onInvoke: (ctx) async => /* 定位写 extraData.geo_location */ {},
    // ));

    return registry;
  }
}
