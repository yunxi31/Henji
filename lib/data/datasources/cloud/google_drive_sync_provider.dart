import 'dart:async';
import 'dart:typed_data';

import 'package:googleapis/drive/v3.dart' as drive;
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis_auth/auth_io.dart' as gauth;
import 'package:http/http.dart' as http;

import 'package:henji/core/sync/cloud_sync_provider.dart';

/// Google Drive 云同步 provider（v1.0 落地实现）。
///
/// 架构定位：实现 [CloudSyncProvider] 抽象契约；业务层永不直接引用本类。
/// 权限收敛在 Google Drive AppData 隐藏目录（appDataFolder），
/// 用户不可见、不与其他 App 共享（PRD 2.4.1）。
class GoogleDriveSyncProvider implements CloudSyncProvider {
  GoogleDriveSyncProvider({
    this.deviceId = 'unknown-device',
    this.appVersion = '1.0.0',
    GoogleSignIn? googleSignIn,
  }) : _googleSignIn = googleSignIn ??
            GoogleSignIn(scopes: const [kDriveAppdataScope]);

  static const String providerIdStatic = 'google_drive';
  static const String kDriveAppdataScope =
      'https://www.googleapis.com/auth/drive.appdata';

  final String deviceId;
  final String appVersion;
  final GoogleSignIn _googleSignIn;

  GoogleSignInAccount? _account;

  @override
  String get providerId => providerIdStatic;

  @override
  String get displayName => 'Google Drive';

  @override
  Future<bool> get isAuthenticated async => _account != null;

  @override
  Future<bool> authenticate() async {
    try {
      final account = await _googleSignIn.signIn();
      if (account == null) return false; // 用户取消
      _account = account;
      return true;
    } catch (_) {
      // 网络异常 / 未配置 SHA-1 等；由 UI 呈现重试提示
      return false;
    }
  }

  @override
  Future<void> signOut() async {
    await _googleSignIn.signOut();
    _account = null;
  }

  /// 构造经 OAuth 凭证注入的 Drive API 客户端。
  Future<drive.DriveApi> _driveApi() async {
    final account = _account;
    if (account == null) {
      throw const SyncProviderException('尚未完成 Google 授权');
    }
    final auth = await account.authentication;
    final accessToken = auth.accessToken;
    if (accessToken == null || accessToken.isEmpty) {
      throw const SyncProviderException('未能取得 Google 访问令牌');
    }
    final credentials = gauth.AccessCredentials(
      gauth.AccessToken(
        'Bearer',
        accessToken,
        DateTime.now().toUtc().add(const Duration(hours: 1)),
      ),
      null,
      const [kDriveAppdataScope],
    );
    final client = gauth.authenticatedClient(http.Client(), credentials);
    return drive.DriveApi(client);
  }

  @override
  Future<BackupNode> uploadBackup({
    required String fileName,
    required List<int> bytes,
    Map<String, dynamic> metadata = const {},
  }) async {
    final api = await _driveApi();

    final file = drive.File()
      ..name = fileName
      ..parents = ['appDataFolder']
      ..appProperties = {
        'deviceId': deviceId,
        'appVersion': appVersion,
        'formatVersion': '1',
        ...metadata.map((k, v) => MapEntry(k, '$v')),
      };

    final media = drive.Media(
      Stream<List<int>>.value(bytes),
      bytes.length,
    );
    final uploaded = await api.files.create(file, uploadMedia: media);

    return BackupNode(
      id: uploaded.id ?? '',
      name: uploaded.name ?? fileName,
      sizeBytes: bytes.length,
      modifiedAt: DateTime.now().toUtc(),
      providerId: providerId,
      deviceId: deviceId,
      appVersion: appVersion,
      extra: const {},
    );
  }

  @override
  Future<List<BackupNode>> listBackups() async {
    final api = await _driveApi();
    final result = await api.files.list(
      q: "'appDataFolder' in parents and name contains 'henji_backup_'"
          " and trashed = false",
      spaces: 'appDataFolder',
      orderBy: 'modifiedTime desc',
      $fields: 'files(id, name, size, modifiedTime, appProperties)',
    );

    final nodes = <BackupNode>[];
    for (final file in result.files ?? const <drive.File>[]) {
      nodes.add(BackupNode(
        id: file.id ?? '',
        name: file.name ?? '',
        sizeBytes: int.tryParse(file.size ?? '0') ?? 0,
        modifiedAt: _parseDriveTime(file.modifiedTime),
        providerId: providerId,
        deviceId: file.appProperties?['deviceId'],
        appVersion: file.appProperties?['appVersion'],
        backupFormatVersion:
            int.tryParse(file.appProperties?['formatVersion'] ?? '1') ?? 1,
      ));
    }
    return nodes;
  }

  @override
  Future<Uint8List> downloadBackup(String nodeId) async {
    final api = await _driveApi();
    final media = await api.files.get(
      nodeId,
      downloadOptions: drive.DownloadOptions.fullMedia,
    ) as drive.Media;

    final builder = BytesBuilder(copy: false);
    await for (final chunk in media.stream) {
      builder.add(chunk);
    }
    return builder.toBytes();
  }

  @override
  Future<void> deleteBackup(String nodeId) async {
    final api = await _driveApi();
    await api.files.delete(nodeId);
  }

  DateTime _parseDriveTime(String? raw) {
    if (raw == null) return DateTime.now().toUtc();
    return DateTime.tryParse(raw) ?? DateTime.now().toUtc();
  }
}

/// provider 层异常（UI 捕获后给出明确 Toast 与手动重试）。
class SyncProviderException implements Exception {
  const SyncProviderException(this.message);
  final String message;

  @override
  String toString() => 'SyncProviderException: $message';
}
