import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';

import 'package:henji/domain/usecases/encrypt_and_backup_usecase.dart';
import 'package:henji/domain/usecases/restore_backup_usecase.dart';
import 'package:henji/presentation/blocs/sync_bloc.dart';

/// 云端备份页（PRD 2.4）：
/// Google Drive 授权、手动立即备份、云端节点历史列表、恢复与删除。
class BackupPage extends StatelessWidget {
  const BackupPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => SyncBloc(
        backupUseCase: GetIt.instance<EncryptAndBackupUseCase>(),
        restoreUseCase: GetIt.instance<RestoreBackupUseCase>(),
      )..add(const SyncNodesRefreshed()),
      child: const _BackupView(),
    );
  }
}

class _BackupView extends StatelessWidget {
  const _BackupView();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('云端备份 · Google Drive')),
      body: BlocConsumer<SyncBloc, SyncState>(
        listener: (context, state) {
          final message = state.message;
          if (message != null &&
              (state.status == SyncStatus.succeeded ||
                  state.status == SyncStatus.failure)) {
            ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text(message)));
          }
        },
        builder: (context, state) {
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              FilledButton.icon(
                icon: const Icon(Icons.backup_outlined),
                label: const Text('立即备份（打包 + 加密 + 上传）'),
                onPressed: state.status == SyncStatus.busy
                    ? null
                    : () => context
                        .read<SyncBloc>()
                        .add(const SyncBackupRequested()),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                icon: const Icon(Icons.refresh),
                label: const Text('刷新备份历史'),
                onPressed: () => context
                    .read<SyncBloc>()
                    .add(const SyncNodesRefreshed()),
              ),
              const Divider(height: 32),
              if (state.status == SyncStatus.busy)
                const Center(child: CircularProgressIndicator())
              else if (state.nodes.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: Text('云端暂无备份节点')),
                )
              else
                for (final node in state.nodes)
                  ListTile(
                    leading: const Icon(Icons.description_outlined),
                    title: Text(node.name),
                    subtitle: Text(
                      '${(node.sizeBytes / 1024).toStringAsFixed(1)} KB · '
                      '${node.modifiedAt.toLocal()} · '
                      '${node.deviceId ?? '未知设备'}',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: '恢复此备份',
                          icon: const Icon(Icons.restore),
                          onPressed: () => _confirmRestore(context, node.id),
                        ),
                        IconButton(
                          tooltip: '删除云端节点',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => context
                              .read<SyncBloc>()
                              .add(SyncNodeDeleted(node.id)),
                        ),
                      ],
                    ),
                  ),
            ],
          );
        },
      ),
    );
  }

  /// 恢复是覆盖性操作，需二次确认（PRD：异常处理 + 手动重试由 Toast 承担）。
  Future<void> _confirmRestore(BuildContext context, String nodeId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('确认恢复'),
        content: const Text('将下载该备份并解密覆盖本地全部数据，确定继续？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('恢复'),
          ),
        ],
      ),
    );
    if (confirmed ?? false) {
      context.read<SyncBloc>().add(SyncRestoreRequested(nodeId));
    }
  }
}
