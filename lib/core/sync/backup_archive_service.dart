import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:cryptography/cryptography.dart';

import 'package:henji/core/security/security_service.dart';

/// 备份归档管道（PRD 2.4.2）：
///
///   本地加密数据库(.db) + 纸张配置(JSON)
///      → ZIP 归档
///      → 主密码派生密钥 AES-256-GCM 二次零知识加密
///      → `.enc` 上传
///
/// .enc 文件头格式（自描述，供未来格式升级）：
///   [8B magic "HENJIBK1"][2B formatVersion][16B salt][12B nonce][16B mac][cipherText]
class BackupArchiveService {
  BackupArchiveService({SecurityService? securityService})
      : _security = securityService;

  final SecurityService? _security;

  static const String _magic = 'HENJIBK1';
  static const int _formatVersion = 1;
  static const int _saltLength = 16;
  static const int _nonceLength = 12;
  static const int _macLength = 16;

  final AesGcm _aesGcm = AesGcm.with256bits();

  // =========================================================================
  // 打包
  // =========================================================================

  /// 将数据库字节与配置文件打包为 ZIP 归档字节流。
  Uint8List buildZipArchive({
    required Map<String, List<int>> files,
  }) {
    final archive = Archive();
    files.forEach((name, bytes) {
      archive.addFile(ArchiveFile(name, bytes.length, bytes));
    });
    return Uint8List.fromList(ZipEncoder().encode(archive)!);
  }

  /// 完整管道：ZIP → AES-256-GCM → .enc 字节流。
  ///
  /// [masterPassword] 为主密码；根密钥模式下由调用方保证已解锁。
  Future<Uint8List> encryptArchive(
    Uint8List zipBytes,
    String masterPassword,
  ) async {
    final salt = _randomBytes(_saltLength);
    final kek = await _deriveKek(masterPassword, salt);
    final box = await _aesGcm.encrypt(
      zipBytes,
      secretKey: SecretKey(kek),
      nonce: _randomBytes(_nonceLength),
    );

    final out = BytesBuilder();
    out.add(utf8.encode(_magic));
    out.addUint16(_formatVersion);
    out.add(salt);
    out.add(box.nonce);
    out.add(box.mac.bytes);
    out.add(box.cipherText);
    return out.toBytes();
  }

  // =========================================================================
  // 恢复
  // =========================================================================

  /// 解析 .enc 字节流并解密还原 ZIP 明文。
  /// 密码错误 / 文件损坏时抛 [FormatException]。
  Future<Uint8List> decryptArchive(
    Uint8List encBytes,
    String masterPassword,
  ) async {
    if (encBytes.length < 8 + 2 + _saltLength + _nonceLength + _macLength) {
      throw const FormatException('备份文件损坏：长度不足');
    }
    final magic = utf8.decode(encBytes.sublist(0, 8));
    if (magic != _magic) {
      throw const FormatException('备份文件损坏：魔术字不匹配');
    }
    final byteData = ByteData.sublistView(encBytes);
    final formatVersion = byteData.getUint16(8);
    if (formatVersion > _formatVersion) {
      throw FormatException('备份格式版本过新: v$formatVersion');
    }

    var offset = 10;
    final salt = encBytes.sublist(offset, offset + _saltLength);
    offset += _saltLength;
    final nonce = encBytes.sublist(offset, offset + _nonceLength);
    offset += _nonceLength;
    final mac = encBytes.sublist(offset, offset + _macLength);
    offset += _macLength;
    final cipherText = encBytes.sublist(offset);

    final kek = await _deriveKek(masterPassword, Uint8List.fromList(salt));
    final plain = await _aesGcm.decrypt(
      SecretBox(cipherText, nonce: nonce, mac: Mac(mac)),
      secretKey: SecretKey(kek),
    );
    return Uint8List.fromList(plain);
  }

  /// 从解密后的 ZIP 中抽取文件字节。
  Map<String, List<int>> extractZip(Uint8List zipBytes) {
    final archive = ZipDecoder().decodeBytes(zipBytes);
    final result = <String, List<int>>{};
    for (final file in archive) {
      if (!file.isFile) continue;
      result[file.name] = file.content as List<int>;
    }
    return result;
  }

  // =========================================================================
  // 内部
  // =========================================================================

  Future<Uint8List> _deriveKek(String password, Uint8List salt) {
    final service = _security;
    if (service != null) return service.deriveKey(password, salt);
    // 独立使用（如单元测试）：包内派生，保持与 SecurityService 参数一致
    const kdf = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: 120000,
      bits: 256,
    );
    return kdf
        .deriveKey(secretKey: SecretKey(utf8.encode(password)), nonce: salt)
        .then((key) async => Uint8List.fromList(await key.extractBytes()));
  }

  static Uint8List _randomBytes(int length) =>
      Uint8List.fromList(List<int>.generate(
        length,
        (_) => Random.secure().nextInt(256),
      ));
}

extension _BytesBuilderUint16 on BytesBuilder {
  void addUint16(int value) => add([(value >> 8) & 0xFF, value & 0xFF]);
}
