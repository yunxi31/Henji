import 'package:henji/core/sync/cloud_sync_provider.dart';
import 'package:henji/domain/repositories/i_sync_repository.dart';

/// 云端备份恢复用例（PRD 2.4.3：下载 → 客户端解密 → 本地覆盖恢复）。
class RestoreBackupUseCase {
  RestoreBackupUseCase(this._repository);

  final ISyncRepository _repository;

  Future<void> call(String nodeId) => _repository.restoreBackup(nodeId);

  Future<List<BackupNode>> listNodes() => _repository.listBackups();

  Future<void> deleteNode(String nodeId) => _repository.deleteBackup(nodeId);
}
