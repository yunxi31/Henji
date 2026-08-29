import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:get_it/get_it.dart';
import 'package:image_picker/image_picker.dart';

import 'package:henji/core/theme/app_typography.dart';
import 'package:henji/core/theme/paper_theme_manager.dart';
import 'package:henji/core/utils/chinese_date_utils.dart';
import 'package:henji/core/utils/image_encoder.dart';
import 'package:henji/data/repositories/diary_repository_impl.dart';
import 'package:henji/domain/entities/diary_entity.dart';
import 'package:henji/presentation/blocs/editor_bloc.dart';
import 'package:henji/presentation/shared/editor_action_registry.dart';
import 'package:henji/presentation/widgets/floating_word_count_pill.dart';
import 'package:henji/presentation/widgets/paper_selector_sheet.dart';
import 'package:henji/presentation/widgets/rectangular_clock_stamp.dart';
import 'package:henji/presentation/widgets/toolbar_registry_widget.dart';

/// 沉浸式富文本编辑页（PRD 2.3）：
/// 经典日历排版头（超大日期 + 中文年月 + 时钟方框）、Quill 富文本、
/// Action Registry 底栏、纸张切换面板、实时字数胶囊、1.5s 自动保存。
class EditorPage extends StatefulWidget {
  const EditorPage({super.key, this.diaryId});

  /// null = 新建草稿；否则载入既有日记。
  final String? diaryId;

  @override
  State<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends State<EditorPage> {
  DiaryEntity? _draft;
  QuillController? _controller;
  EditorBloc? _bloc;
  EditorActionRegistry? _registry;
  final _focusNode = FocusNode();
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    final repository = GetIt.instance<DiaryRepositoryImpl>();
    final manager = GetIt.instance<PaperThemeManager>();

    final draft = widget.diaryId == null
        ? repository.newDraft(paperThemeId: manager.currentId)
        : await repository.getDiary(widget.diaryId!);

    if (!mounted) return;

    Document document;
    try {
      document = Document.fromJson(
        jsonDecode(draft.deltaJson) as List<dynamic>,
      );
    } on FormatException {
      document = Document();
    }

    final controller = QuillController(
      document: document,
      selection: const TextSelection.collapsed(offset: 0),
    );

    setState(() {
      _draft = draft;
      _controller = controller;
      _registry = EditorActionRegistry.defaultRegistry();
    });

    final bloc = EditorBloc(saveUseCase: GetIt.instance());
    bloc.add(EditorStarted(draft: draft, controller: controller));
    setState(() => _bloc = bloc);
    controller.addListener(_onDocumentChanged);
  }

  void _onDocumentChanged() {
    final controller = _controller;
    if (controller != null) {
      _bloc?.add(EditorTextChanged(controller));
    }
  }

  @override
  void dispose() {
    _controller?.removeListener(_onDocumentChanged);
    _controller?.dispose();
    _focusNode.dispose();
    _bloc
      ?..add(const EditorClosed())
      ..close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bloc = _bloc;
    final registry = _registry;
    if (bloc == null || registry == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final manager = GetIt.instance<PaperThemeManager>();
    final theme = manager.current;

    return BlocProvider.value(
      value: bloc,
      child: BlocConsumer<EditorBloc, EditorState>(
        listener: (context, state) {
          if (state.phase == EditorPhase.saved && !_closing) {
            _closing = true;
            Navigator.of(context).pop(true); // 通知首页刷新
          }
          if (state.error != null) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(state.error!)),
            );
          }
        },
        builder: (context, state) {
          final draft = state.draft;
          if (draft == null) {
            return const Scaffold(
                body: Center(child: CircularProgressIndicator()));
          }

          final date = draft.updatedAt ?? DateTime.now();

          return Scaffold(
            backgroundColor: theme.backgroundColor,
            appBar: AppBar(
              leading: BackButton(onPressed: () => _onComplete(context)),
              actions: [
                IconButton(
                  icon: const Icon(Icons.undo),
                  onPressed: _controller!.hasUndo ? _controller!.undo : null,
                ),
                IconButton(
                  icon: const Icon(Icons.redo),
                  onPressed: _controller!.hasRedo ? _controller!.redo : null,
                ),
              ],
            ),
            body: Stack(
              children: [
                // ---- 纸张纹理背景（材质纹理 Asset 铺底）----
                Positioned.fill(
                  child: Image.asset(
                    theme.assetPath,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) =>
                        ColoredBox(color: theme.backgroundColor),
                  ),
                ),
                SafeArea(
                  bottom: false,
                  child: Column(
                    children: [
                      _buildCalendarHead(date, theme),
                      Expanded(
                        child: QuillEditor.basic(
                          controller: _controller!,
                          config: const QuillEditorConfig(
                            padding: EdgeInsets.symmetric(
                                horizontal: 20, vertical: 8),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                // ---- 实时字数胶囊（右下角常驻）----
                Positioned(
                  right: 16,
                  bottom: 16,
                  child: FloatingWordCountPill(wordCount: state.wordCount),
                ),
              ],
            ),
            bottomNavigationBar: ToolbarRegistryWidget(
              registry: registry,
              color: theme.primaryTextColor,
              contextBuilder: (context) => EditorActionContext(
                context: context,
                focusNode: _focusNode,
                onInsertImage: () => _pickAndInsertImage(),
                onOpenPaperSheet: () => _openPaperSheet(context),
                onOpenStyleSheet: () => _openStyleSheet(context),
                onComplete: () => _onComplete(context),
              ),
            ),
          );
        },
      ),
    );
  }

  /// 经典日历排版头（PRD 2.3.1）：
  /// 左侧超大日期 + 中文月份 + 横线下中文年份；右侧拟物时钟方框。
  Widget _buildCalendarHead(DateTime date, PaperTheme theme) {
    return Padding(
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
                  ChineseDateUtils.month(date).split('').join(' '),
                  style: AppTypography.chineseLabel
                      .copyWith(color: theme.primaryTextColor),
                ),
                Container(
                  margin: const EdgeInsets.symmetric(vertical: 6),
                  width: 120,
                  height: 0.8,
                  color: theme.secondaryTextColor.withValues(alpha: 0.4),
                ),
                Text(
                  ChineseDateUtils.spacedYearInChinese(date),
                  style: AppTypography.chineseYear
                      .copyWith(color: theme.secondaryTextColor),
                ),
              ],
            ),
          ),
          RectangularClockStamp(time: date, style: theme.clockStampStyle),
        ],
      ),
    );
  }

  // =========================================================================
  // 工具栏动作实现
  // =========================================================================

  /// PRD 2.3.4：相册选图 → 长边 ≤1080 / 质量 80 压缩 → Base64 插入 Delta。
  Future<void> _pickAndInsertImage() async {
    final picked =
        await ImagePicker().pickImage(source: ImageSource.gallery);
    if (picked == null) return;

    try {
      final encoder = GetIt.instance<ImageEncoder>();
      final dataUrl = await encoder.compressFileToBase64(picked.path);
      final controller = _controller!;
      final index = controller.selection.baseOffset
          .clamp(0, controller.document.length)
          .toInt();
      controller.document.insert(index, '\n');
      controller.document.insert(
        index + 1,
        BlockEmbed.image(dataUrl),
      );
      controller.document.insert(index + 2, '\n');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('插图失败：$e')),
        );
      }
    }
  }

  Future<void> _openPaperSheet(BuildContext context) async {
    final manager = GetIt.instance<PaperThemeManager>();
    final selected = await PaperSelectorSheet.show(context, manager);
    if (selected != null) {
      manager.setTheme(selected);
      if (mounted) setState(() {}); // 触发整页换纸
    }
  }

  void _openStyleSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (_) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.format_bold),
              title: const Text('加粗'),
              onTap: () {
                _controller!.formatSelection(Attribute.bold);
                Navigator.pop(context);
              },
            ),
            ListTile(
              leading: const Icon(Icons.format_italic),
              title: const Text('斜体'),
              onTap: () {
                _controller!.formatSelection(Attribute.italic);
                Navigator.pop(context);
              },
            ),
            ListTile(
              leading: const Icon(Icons.format_list_bulleted),
              title: const Text('无序列表'),
              onTap: () {
                _controller!.formatSelection(Attribute.ul);
                Navigator.pop(context);
              },
            ),
            ListTile(
              leading: const Icon(Icons.format_align_center),
              title: const Text('居中对齐'),
              onTap: () {
                _controller!.formatSelection(Attribute.centerAlignment);
                Navigator.pop(context);
              },
            ),
          ],
        ),
      ),
    );
  }

  /// 完成：保存（含版本快照）→ Bloc saved 状态触发 pop。
  void _onComplete(BuildContext context) {
    context.read<EditorBloc>().add(const EditorSaveRequested());
  }
}
