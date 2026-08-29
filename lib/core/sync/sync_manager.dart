import 'dart:io';

import 'package:path/path.dart' as p;

import 'package:henji/core/sync/backup_archive_service.dart';
import 'package:henji/core/sync/cloud_sync_provider.dart';
import 'package:henji/data/datasources/local/database_helper.dart';

/// 云同步编排器：authenticate → 打包 → 加密 → uploadBackup。
///
/// 全程只面向 [CloudSyncProvider] 抽象，切换云盘零改动。
class SyncManager {
  SyncManager({
    required DatabaseHelper databaseHelper,
    required BackupArchiveService archiveService,
    required CloudSyncProvider provider,
    this.deviceId = 'unknown-device',
    this.appVersion = '1.0.0',
  })  : _db = databaseHelper,
        _archive = archiveService,
        _provider = provider;

  final DatabaseHelper _db;
  final BackupArchiveService _archive;
  final CloudSyncProvider _provider;

  final String deviceId;
  final String appVersion;

  CloudSyncProvider get provider => _provider;

  /// 手动 / 自动触发全量备份，返回云端节点。
  Future<BackupNode> performBackup(String masterPassword) async {
    if (!await _provider.isAuthenticated) {
      final ok = await _provider.authenticate();
      if (!ok) {
        throw const SyncException('云盘授权失败，请重新登录');
      }
    }

    final dbBytes = await _readDatabaseFileBytes();
    final zipBytes = _archive.buildZipArchive(files: {
      DatabaseHelper.dbName: dbBytes,
      'paper_config.json': _defaultPaperConfig(),
    });
    final encBytes = await _archive.encryptArchive(zipBytes, masterPassword);

    try {
      return await _provider.uploadBackup(
        fileName: buildBackupFileName(DateTime.now().toUtc()),
        bytes: encBytes,
        metadata: {
          'deviceId': deviceId,
          'appVersion': appVersion,
          'formatVersion': 1,
        },
      );
    } catch (e) {
      throw SyncException('备份上传失败: $e');
    }
  }

  /// 列出云端备份节点。
  Future<List<BackupNode>> listBackups() => _provider.listBackups();

  /// 下载并解密指定备份，返回 ZIP 内文件映射（上层据此覆盖本地库）。
  Future<Map<String, List<int>>> downloadAndDecrypt(
    String nodeId,
    String masterPassword,
  ) async {
    final encBytes = await _provider.downloadBackup(nodeId);
    final zipBytes = await _archive.decryptArchive(encBytes, masterPassword);
    return _archive.extractZip(zipBytes);
  }

  Future<void> deleteBackup(String nodeId) => _provider.deleteBackup(nodeId);

  Future<List<int>> _readDatabaseFileBytes() async {
    final path = await _db.databaseFilePath();
    final file = File(path);
    if (!file.existsSync()) {
      throw const SyncException('本地数据库文件不存在');
    }
    return file.readAsBytesSync();
  }

  List<int> _defaultPaperConfig() {
    // 纸张配置随包备份（PRD：纸张配置纳入归档包）
    const json = '{"currentPaperId":"soft_paper","fontScale":1.0}';
    return json.codeUnits;
  }
}

/// 同步链路异常（UI 层捕获后展示 Toast/弹窗并支持手动重试）。
class SyncException implements Exception {
  const SyncException(this.message);
  final String message;

  @override
  String toString() => 'SyncException: $message';
}
