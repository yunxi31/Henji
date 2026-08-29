import 'package:henji/core/sync/cloud_sync_provider.dart';
import 'package:henji/domain/repositories/i_sync_repository.dart';

/// 立即加密备份用例（PRD 2.4.2：手动立即备份 / 退出应用自动备份共用）。
class EncryptAndBackupUseCase {
  EncryptAndBackupUseCase(this._repository);

  final ISyncRepository _repository;

  Future<BackupNode> call() => _repository.backupNow();
}
