import 'dart:async';
import 'dart:convert';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_quill/flutter_quill.dart';

import 'package:henji/domain/entities/diary_entity.dart';
import 'package:henji/domain/usecases/queries/save_diary_usecase.dart';

/// 编辑器 Bloc：草稿装载、Delta/纯文本同步、1.5s 防抖自动保存、
/// 完成保存（含版本快照）。
class EditorBloc extends Bloc<EditorEvent, EditorState> {
  EditorBloc({required SaveDiaryUseCase saveUseCase})
      : _save = saveUseCase,
        super(const EditorState.closed()) {
    on<EditorStarted>(_onStarted);
    on<EditorTextChanged>(_onTextChanged);
    on<EditorAutoSaveTick>(_onAutoSaveTick);
    on<EditorSaveRequested>(_onSaveRequested);
    on<EditorClosed>(_onClosed);
  }

  final SaveDiaryUseCase _save;
  Timer? _debounce;

  Future<void> _onStarted(
    EditorStarted event,
    Emitter<EditorState> emit,
  ) async {
    _debounce?.cancel();
    emit(EditorState.editing(
      draft: event.draft,
      controller: event.controller,
    ));
  }

  Future<void> _onTextChanged(
    EditorTextChanged event,
    Emitter<EditorState> emit,
  ) async {
    if (state.phase != EditorPhase.editing) return;
    final plain = event.controller.document.toPlainText();
    emit(state.copyWith(
      plainText: plain,
      wordCount: DiaryEntity.countWords(plain),
      dirty: true,
    ));

    // PRD 2.3.3：停止输入 1.5s 后自动后台静默写入
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 1500), () {
      add(const EditorAutoSaveTick());
    });
  }

  Future<void> _onAutoSaveTick(
    EditorAutoSaveTick event,
    Emitter<EditorState> emit,
  ) async {
    // 自动保存不产生新版本快照（PRD：版本由手动保存/退出编辑触发）
    await _persist(emit, createVersion: false, markSaved: true);
  }

  Future<void> _onSaveRequested(
    EditorSaveRequested event,
    Emitter<EditorState> emit,
  ) async {
    _debounce?.cancel();
    // 完成保存：写版本快照（PRD 2.3.5）
    final saved = await _persist(emit, createVersion: true, markSaved: true);
    if (saved != null) {
      emit(state.copyWith(phase: EditorPhase.saved, saved: saved));
    }
  }

  Future<DiaryEntity?> _persist(
    Emitter<EditorState> emit, {
    required bool createVersion,
    required bool markSaved,
  }) async {
    if (state.phase != EditorPhase.editing) return null;
    final controller = state.controller;
    if (controller == null) return null;

    final deltaJson = jsonEncode(controller.document.toDelta().toJson());
    final draft = state.draft.copyWith(
      deltaJson: deltaJson,
      plainText: state.plainText,
      wordCount: state.wordCount,
    );
    emit(state.copyWith(saving: true));
    try {
      final saved = await _save(draft, createVersion: createVersion);
      emit(state.copyWith(saving: false, dirty: !markSaved));
      return saved;
    } catch (e) {
      emit(state.copyWith(
        saving: false,
        error: '保存失败：$e',
      ));
      return null;
    }
  }

  Future<void> _onClosed(
    EditorClosed event,
    Emitter<EditorState> emit,
  ) async {
    _debounce?.cancel();
    emit(const EditorState.closed());
  }

  @override
  Future<void> close() async {
    _debounce?.cancel();
    return super.close();
  }
}

// ===========================================================================
// 事件
// ===========================================================================

sealed class EditorEvent extends Equatable {
  const EditorEvent();

  @override
  List<Object?> get props => [];
}

/// 进入编辑器：新草稿或打开既有日记。
class EditorStarted extends EditorEvent {
  const EditorStarted({required this.draft, required this.controller});

  final DiaryEntity draft;

  /// QuillController 由编辑页持有（承载 Document 与撤销栈），
  /// Bloc 只保存引用做 Delta 提取，避免状态拷贝大文档。
  final QuillController controller;

  @override
  List<Object?> get props => [draft.id, controller];
}

/// 正文变化（Delta → 纯文本 + 字数）。
class EditorTextChanged extends EditorEvent {
  const EditorTextChanged(this.controller);

  final QuillController controller;

  @override
  List<Object?> get props => [controller];
}

/// 1.5s 防抖自动保存（内部事件）。
class EditorAutoSaveTick extends EditorEvent {
  const EditorAutoSaveTick();
}

/// 完成 / 手动保存（生成版本快照）。
class EditorSaveRequested extends EditorEvent {
  const EditorSaveRequested();
}

/// 退出编辑器。
class EditorClosed extends EditorEvent {
  const EditorClosed();
}

// ===========================================================================
// 状态
// ===========================================================================

enum EditorPhase { closed, editing, saved }

class EditorState extends Equatable {
  const EditorState({
    required this.phase,
    this.draft,
    this.controller,
    this.plainText = '',
    this.wordCount = 0,
    this.saving = false,
    this.dirty = false,
    this.saved,
    this.error,
  });

  const EditorState.closed() : this(phase: EditorPhase.closed);

  const EditorState.editing({
    required DiaryEntity draft,
    required QuillController controller,
  }) : this(
          phase: EditorPhase.editing,
          draft: draft,
          controller: controller,
          plainText: draft.plainText,
          wordCount: draft.wordCount,
        );

  final EditorPhase phase;
  final DiaryEntity? draft;
  final QuillController? controller;
  final String plainText;
  final int wordCount;
  final bool saving;
  final bool dirty;
  final DiaryEntity? saved;
  final String? error;

  EditorState copyWith({
    EditorPhase? phase,
    DiaryEntity? draft,
    String? plainText,
    int? wordCount,
    bool? saving,
    bool? dirty,
    DiaryEntity? saved,
    String? error,
  }) {
    return EditorState(
      phase: phase ?? this.phase,
      draft: draft ?? this.draft,
      controller: this.controller,
      plainText: plainText ?? this.plainText,
      wordCount: wordCount ?? this.wordCount,
      saving: saving ?? this.saving,
      dirty: dirty ?? this.dirty,
      saved: saved ?? this.saved,
      error: error,
    );
  }

  @override
  List<Object?> get props => [
        phase, draft, controller, plainText, wordCount,
        saving, dirty, saved, error,
      ];
}
