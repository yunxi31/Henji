import 'package:henji/domain/entities/backup_node_entity.dart';

/// 云同步领域仓库契约。
///
/// 实现位于 data/repositories/sync_repository_impl.dart，
/// 底层编排 core/sync/sync_manager.dart + CloudSyncProvider 抽象。
abstract class ISyncRepository {
  /// 触发云盘授权（OAuth / 账密）。
  Future<bool> authenticate();

  /// 立即全量备份（打包 + AES-256-GCM + 上传）。
  Future<BackupNodeEntity> backupNow();

  /// 云端备份节点历史列表。
  Future<List<BackupNodeEntity>> listBackups();

  /// 下载并解密恢复指定备份（覆盖本地数据库）。
  Future<void> restoreBackup(String nodeId);

  /// 删除云端节点。
  Future<void> deleteBackup(String nodeId);
}
