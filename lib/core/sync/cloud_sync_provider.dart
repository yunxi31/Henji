import 'dart:convert';
import 'dart:typed_data';

/// 云端备份节点（provider 无关的统一模型）。
///
/// 任何云盘（Google Drive / WebDAV / OneDrive / iCloud）的备份文件
/// 都会被归一化为该实体，业务层与 UI 只消费本模型。
class BackupNode {
  const BackupNode({
    required this.id,
    required this.name,
    required this.sizeBytes,
    required this.modifiedAt,
    required this.providerId,
    this.deviceId,
    this.appVersion,
    this.backupFormatVersion = 1,
    this.extra = const {},
  });

  /// 云端文件唯一标识（各 provider 语义不同：Drive fileId / WebDAV 路径等）。
  final String id;

  /// 备份文件名，约定形如 `henji_backup_20260829_2353.enc`。
  final String name;

  /// 文件字节数。
  final int sizeBytes;

  /// 云端最后修改时间（UTC）。
  final DateTime modifiedAt;

  /// 产生该节点的 provider 标识，如 `google_drive`。
  final String providerId;

  /// 产生备份的设备标识（写入文件 appProperties，便于多设备区分）。
  final String? deviceId;

  /// 产生备份时的 App 版本。
  final String? appVersion;

  /// 备份包格式版本，为未来归档结构升级预留。
  final int backupFormatVersion;

  /// 其他 provider 特有元数据（低成本扩展位）。
  final Map<String, dynamic> extra;

  BackupNode copyWith({
    String? id,
    String? name,
    int? sizeBytes,
    DateTime? modifiedAt,
    String? providerId,
    String? deviceId,
    String? appVersion,
    int? backupFormatVersion,
    Map<String, dynamic>? extra,
  }) {
    return BackupNode(
      id: id ?? this.id,
      name: name ?? this.name,
      sizeBytes: sizeBytes ?? this.sizeBytes,
      modifiedAt: modifiedAt ?? this.modifiedAt,
      providerId: providerId ?? this.providerId,
      deviceId: deviceId ?? this.deviceId,
      appVersion: appVersion ?? this.appVersion,
      backupFormatVersion: backupFormatVersion ?? this.backupFormatVersion,
      extra: extra ?? this.extra,
    );
  }

  @override
  String toString() =>
      'BackupNode($providerId, $name, ${sizeBytes}B, ${modifiedAt.toIso8601String()})';
}

/// 多云同步统一抽象契约。
///
/// 架构铁律：
/// - **业务层严禁与任何具体云盘硬编码耦合**。domain/usecases 与 presentation
///   只依赖本抽象与 [BackupNode]。
/// - 新接入一家云盘 = 新增一个 [CloudSyncProvider] 实现 + 在 DI 中注册，
///   零业务代码改动（开闭原则）。
///
/// v1.0 落地实现：[GoogleDriveSyncProvider]（data/datasources/cloud/）。
/// 未来扩展示例：
/// ```dart
/// class WebDavSyncProvider implements CloudSyncProvider { ... }
/// class OneDriveSyncProvider implements CloudSyncProvider { ... }
/// ```
abstract class CloudSyncProvider {
  /// provider 标识，如 `google_drive`、`webdav`、`onedrive`。
  String get providerId;

  /// 展示名，如 `Google Drive`。
  String get displayName;

  /// 是否已完成 OAuth 授权 / 登录。
  Future<bool> get isAuthenticated;

  /// 发起授权（OAuth 弹窗 / WebDAV 账密配置）。
  /// 返回 true 表示授权成功。
  Future<bool> authenticate();

  /// 上传一个已完成客户端二次加密（.enc）的备份包。
  ///
  /// [fileName] 约定 `henji_backup_yyyyMMdd_HHmm.enc`；
  /// [bytes] 为加密后的字节流；[metadata] 写入云端文件属性，
  /// 用于在备份历史列表展示设备名、App 版本等。
  Future<BackupNode> uploadBackup({
    required String fileName,
    required List<int> bytes,
    Map<String, dynamic> metadata = const {},
  });

  /// 列出云端全部备份节点（按时间倒序由实现方保证）。
  Future<List<BackupNode>> listBackups();

  /// 下载指定节点的 .enc 密文字节流（解密由上层管道完成）。
  Future<Uint8List> downloadBackup(String nodeId);

  /// 删除云端备份节点。
  Future<void> deleteBackup(String nodeId);

  /// 可选：撤销授权。
  Future<void> signOut() async {}
}

/// 多云 provider 注册表（热插拔扩展点）。
///
/// DI 初始化时注册各 provider 工厂；设置页按用户选择实例化，
/// SyncManager 全程只面向 [CloudSyncProvider] 抽象。
///
/// 扩展示例（接入 WebDAV 只需两行）：
/// ```dart
/// registry.register<WebDavSyncProvider>(
///   'webdav', (config) => WebDavSyncProvider(config),
/// );
/// ```
class SyncProviderRegistry {
  final Map<String, CloudSyncProvider Function(Map<String, dynamic> config)>
      _factories = {};
  final Map<String, CloudSyncProvider> _instances = {};

  /// 注册一个 provider 工厂。重复注册同一 id 时覆盖（便于测试注入）。
  void register<T extends CloudSyncProvider>(
    String providerId,
    T Function(Map<String, dynamic> config) factory,
  ) {
    _factories[providerId] = factory;
  }

  /// 按 id 创建（或复用）provider 实例，可按具体类型泛型取用。
  T create<T extends CloudSyncProvider>(
    String providerId, [
    Map<String, dynamic> config = const {},
  ]) {
    final existing = _instances[providerId];
    if (existing != null) return existing as T;

    final factory = _factories[providerId];
    if (factory == null) {
      throw StateError('未注册的云同步 provider: $providerId');
    }
    final instance = factory(config);
    _instances[providerId] = instance;
    return instance as T;
  }

  /// 已注册的 provider id 列表（供设置页枚举）。
  List<String> get registeredIds => _factories.keys.toList(growable: false);

  void unregister(String providerId) {
    _factories.remove(providerId);
    _instances.remove(providerId);
  }
}

/// 备份文件命名工具：`henji_backup_20260829_2353.enc`
String buildBackupFileName(DateTime utcNow) {
  String two(int v) => v.toString().padLeft(2, '0');
  final y = utcNow.year.toString().padLeft(4, '0');
  final m = two(utcNow.month);
  final d = two(utcNow.day);
  final hh = two(utcNow.hour);
  final mm = two(utcNow.minute);
  return 'henji_backup_${y}${m}${d}_$hh$mm.enc';
}

/// .enc 备份包元数据 JSON（写入云端文件属性，供列表展示）。
String encodeBackupMetadata(Map<String, dynamic> metadata) =>
    jsonEncode(metadata);
