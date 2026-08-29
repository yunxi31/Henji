import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:henji/core/sync/cloud_sync_provider.dart';
import 'package:henji/domain/usecases/encrypt_and_backup_usecase.dart';
import 'package:henji/domain/usecases/restore_backup_usecase.dart';

/// 云同步 Bloc：Drive 授权、立即备份、节点历史、恢复。
class SyncBloc extends Bloc<SyncEvent, SyncState> {
  SyncBloc({
    required EncryptAndBackupUseCase backupUseCase,
    required RestoreBackupUseCase restoreUseCase,
  })  : _backup = backupUseCase,
        _restore = restoreUseCase,
        super(const SyncState.idle()) {
    on<SyncBackupRequested>(_onBackup);
    on<SyncNodesRefreshed>(_onRefresh);
    on<SyncRestoreRequested>(_onRestore);
    on<SyncNodeDeleted>(_onDelete);
  }

  final EncryptAndBackupUseCase _backup;
  final RestoreBackupUseCase _restore;

  Future<void> _onBackup(
    SyncBackupRequested event,
    Emitter<SyncState> emit,
  ) async {
    emit(const SyncState.busy('正在打包并加密备份…'));
    try {
      final node = await _backup();
      emit(SyncState.succeeded('备份完成：${node.name}'));
      add(const SyncNodesRefreshed());
    } catch (e) {
      emit(SyncState.failed('备份失败：$e'));
    }
  }

  Future<void> _onRefresh(
    SyncNodesRefreshed event,
    Emitter<SyncState> emit,
  ) async {
    try {
      final nodes = await _restore.listNodes();
      emit(SyncState.listing(nodes));
    } catch (e) {
      emit(SyncState.failed('获取备份历史失败：$e'));
    }
  }

  Future<void> _onRestore(
    SyncRestoreRequested event,
    Emitter<SyncState> emit,
  ) async {
    emit(const SyncState.busy('正在下载并解密恢复…'));
    try {
      await _restore(event.nodeId);
      emit(const SyncState.succeeded('恢复完成，重启应用后生效'));
    } catch (e) {
      emit(SyncState.failed('恢复失败：$e'));
    }
  }

  Future<void> _onDelete(
    SyncNodeDeleted event,
    Emitter<SyncState> emit,
  ) async {
    try {
      await _restore.deleteNode(event.nodeId);
      add(const SyncNodesRefreshed());
    } catch (e) {
      emit(SyncState.failed('删除失败：$e'));
    }
  }
}

// ===========================================================================
// 事件
// ===========================================================================

sealed class SyncEvent extends Equatable {
  const SyncEvent();

  @override
  List<Object?> get props => [];
}

class SyncBackupRequested extends SyncEvent {
  const SyncBackupRequested();
}

class SyncNodesRefreshed extends SyncEvent {
  const SyncNodesRefreshed();
}

class SyncRestoreRequested extends SyncEvent {
  const SyncRestoreRequested(this.nodeId);

  final String nodeId;

  @override
  List<Object?> get props => [nodeId];
}

class SyncNodeDeleted extends SyncEvent {
  const SyncNodeDeleted(this.nodeId);

  final String nodeId;

  @override
  List<Object?> get props => [nodeId];
}

// ===========================================================================
// 状态
// ===========================================================================

class SyncState extends Equatable {
  const SyncState._({
    required this.status,
    this.message,
    this.nodes = const [],
  });

  const SyncState.idle() : this._(status: SyncStatus.idle);
  const SyncState.busy(String message)
      : this._(status: SyncStatus.busy, message: message);
  const SyncState.succeeded(String message)
      : this._(status: SyncStatus.succeeded, message: message);
  const SyncState.failed(String message)
      : this._(status: SyncStatus.failure, message: message);
  const SyncState.listing(List<BackupNode> nodes)
      : this._(status: SyncStatus.listing, nodes: nodes);

  final SyncStatus status;
  final String? message;
  final List<BackupNode> nodes;

  @override
  List<Object?> get props => [status, message, nodes];
}

enum SyncStatus { idle, busy, listing, succeeded, failure }
