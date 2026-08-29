import 'dart:io';

import 'package:henji/core/security/security_service.dart';
import 'package:henji/core/sync/sync_manager.dart';
import 'package:henji/data/datasources/local/database_helper.dart';
import 'package:henji/domain/entities/backup_node_entity.dart';
import 'package:henji/domain/repositories/i_sync_repository.dart';

/// 云同步仓库实现：编排 SyncManager（打包加密上传）与 DatabaseHelper（恢复落库）。
class SyncRepositoryImpl implements ISyncRepository {
  SyncRepositoryImpl({
    required SyncManager syncManager,
    required SecurityService securityService,
    required DatabaseHelper databaseHelper,
  })  : _sync = syncManager,
        _security = securityService,
        _db = databaseHelper;

  final SyncManager _sync;
  final SecurityService _security;
  final DatabaseHelper _db;

  @override
  Future<bool> authenticate() => _sync.provider.authenticate();

  @override
  Future<BackupNodeEntity> backupNow() async {
    // 二次零知识加密口令：主密码不落盘，这里以根密钥摘要作为
    // 备份口令（凭主密码可解锁根密钥 → 可解备份，满足零知识链路）。
    final rootKey = _security.requireRootKey();
    final masterPassword = _rootKeyHex(rootKey);
    return _sync.performBackup(masterPassword);
  }

  @override
  Future<List<BackupNodeEntity>> listBackups() => _sync.listBackups();

  @override
  Future<void> restoreBackup(String nodeId) async {
    final rootKey = _security.requireRootKey();
    final masterPassword = _rootKeyHex(rootKey);
    final files = await _sync.downloadAndDecrypt(nodeId, masterPassword);

    final dbBytes = files[DatabaseHelper.dbName];
    if (dbBytes == null) {
      throw const SyncException('备份包中缺少数据库文件，无法恢复');
    }

    // 恢复流程：关闭连接 → 覆盖 .db 文件 → 重开（下次访问自动打开新库）
    await _db.close();
    final path = await _db.databaseFilePath();
    final file = File(path);
    final tmp = File('$path.restoring');
    await tmp.writeAsBytes(dbBytes, flush: true);
    if (file.existsSync()) await file.delete();
    await tmp.rename(path);
  }

  @override
  Future<void> deleteBackup(String nodeId) => _sync.deleteBackup(nodeId);

  String _rootKeyHex(List<int> rootKey) {
    const digits = '0123456789abcdef';
    final buffer = StringBuffer();
    for (final b in rootKey) {
      buffer.write(digits[(b >> 4) & 0xF]);
      buffer.write(digits[b & 0xF]);
    }
    return buffer.toString();
  }
}
