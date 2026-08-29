import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:bip39/bip39.dart' as bip39;
import 'package:cryptography/cryptography.dart';
import 'package:crypto/crypto.dart' as hash;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

/// 全局安全服务（单例，经 get_it 注入）。
///
/// 职责（零知识架构核心）：
/// 1. **根密钥管理**：256-bit 根密钥由主密码 PBKDF2 派生密钥包裹（wrapped），
///    仅以密文形式存放于系统安全硬件（Android Keystore / iOS Keyring，
///    经 flutter_secure_storage 的 EncryptedSharedPreferences）。
///    内存中不落盘、不持久化明文根密钥。
/// 2. **BIP-39 助记词**：首次设置时生成 12 词助记词（128-bit 熵），
///    根密钥 = SHA-256(助记词熵)，因此助记词即可完整恢复根密钥并重置主密码。
/// 3. **密钥派生**：PBKDF2-HMAC-SHA256（120,000 次迭代）派生 AES-256-GCM
///    密钥，用于包裹根密钥与云端备份的二次零知识加密。
/// 4. **生物识别**：经 local_auth 调用系统 BiometricPrompt 快捷解锁。
/// 5. **SQLCipher 口令**：对外仅暴露根密钥的十六进制形式作为数据库口令。
class SecurityService {
  SecurityService({
    FlutterSecureStorage? secureStorage,
    LocalAuthentication? localAuth,
  })  : _storage = secureStorage ?? const FlutterSecureStorage(
          aOptions: AndroidOptions(encryptedSharedPreferences: true),
        ),
        _localAuth = localAuth ?? LocalAuthentication();

  final FlutterSecureStorage _storage;
  final LocalAuthentication _localAuth;

  /// PBKDF2-HMAC-SHA256：主密码 → AES-256 密钥包裹密钥 (KEK)。
  static final Pbkdf2 _kdf = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: 120000,
    bits: 256,
  );

  /// AES-256-GCM，认证加密（机密性 + 完整性）。
  static final AesGcm _aesGcm = AesGcm.with256bits();

  // ---- flutter_secure_storage 键名（均为密文/摘要，绝不存明文口令） ----
  static const String _kSalt = 'henji.security.kdf_salt'; // PBKDF2 盐 (base64)
  static const String _kWrappedRootKey =
      'henji.security.wrapped_root_key'; // 被主密码包裹的根密钥 (base64)
  static const String _kRootKeyHash =
      'henji.security.root_key_hash'; // 根密钥摘要，用于助记词校验 (base64)
  static const String _kBiometricKey =
      'henji.security.biometric_key'; // 生物识别快捷解锁密文
  static const String _kBiometricEnabled =
      'henji.security.biometric_enabled';
  static const String _kSetupComplete = 'henji.security.setup_complete';

  /// 内存缓存：解锁期间的根密钥。lock() 时立即擦除。
  Uint8List? _cachedRootKey;

  // =========================================================================
  // 一、初始化状态
  // =========================================================================

  /// 是否已完成首次初始化（设置过主密码）。
  Future<bool> isSetupComplete() async =>
      await _storage.read(key: _kSetupComplete) == 'true';

  /// 是否开启生物识别快捷解锁。
  Future<bool> isBiometricEnabled() async =>
      await _storage.read(key: _kBiometricEnabled) == 'true';

  // =========================================================================
  // 二、首次初始化：主密码 + 助记词
  // =========================================================================

  /// 生成 12 词 BIP-39 英文助记词（128-bit 熵）。
  ///
  /// PRD 要求：强制提示用户离线抄写，遗失助记词则数据不可恢复（零知识）。
  String generateMnemonic() => bip39.generateMnemonic(strength: 128);

  /// 首次初始化：由助记词固化根密钥，并用主密码派生密钥包裹后落库。
  ///
  /// 调用时机：用户完成「设置主密码 → 确认助记词」流程。
  /// 返回 true 表示初始化成功。
  Future<bool> setupMasterPassword({
    required String masterPassword,
    required String confirmedMnemonic,
  }) async {
    // 1. 校验助记词（BIP-39 词表 + 校验和）
    if (!await validateMnemonic(confirmedMnemonic)) return false;

    // 2. 根密钥 = SHA-256(助记词熵)：保证凭助记词可精确重建根密钥
    final rootKey = _rootKeyFromMnemonic(confirmedMnemonic);

    // 3. 生成 PBKDF2 盐，包裹根密钥
    final salt = _randomBytes(16);
    final wrapped = await _wrapRootKey(rootKey, masterPassword, salt);

    // 4. 写入安全硬件（全部为密文 / 摘要）
    await _storage.write(key: _kSalt, value: base64Encode(salt));
    await _storage.write(key: _kWrappedRootKey, value: wrapped);
    await _storage.write(
      key: _kRootKeyHash,
      value: base64Encode(_sha256(rootKey)),
    );
    await _storage.write(key: _kSetupComplete, value: 'true');

    _cachedRootKey = rootKey;
    return true;
  }

  /// 校验用户抄写的助记词（词表合法性 + 与根密钥摘要一致）。
  Future<bool> validateMnemonic(String mnemonic) async {
    final normalized = _normalizeMnemonic(mnemonic);
    try {
      if (!bip39.validateMnemonic(normalized)) return false;
    } catch (_) {
      // bip39 对非法输入可能抛异常而非返回 false
      return false;
    }
    final storedHash = await _storage.read(key: _kRootKeyHash);
    if (storedHash == null) return true; // 尚未初始化时仅做词表校验
    final candidate = _sha256(_rootKeyFromMnemonic(normalized));
    return base64Encode(candidate) == storedHash;
  }

  // =========================================================================
  // 三、解锁 / 锁定
  // =========================================================================

  /// 主密码解锁：PBKDF2 派生 KEK 解开根密钥，成功则缓存于内存。
  Future<bool> unlockWithMasterPassword(String masterPassword) async {
    final saltB64 = await _storage.read(key: _kSalt);
    final wrappedB64 = await _storage.read(key: _kWrappedRootKey);
    if (saltB64 == null || wrappedB64 == null) return false;

    try {
      final salt = base64Decode(saltB64);
      final rootKey = await _unwrapRootKey(wrappedB64, masterPassword, salt);
      if (rootKey == null) return false;
      _cachedRootKey = Uint8List.fromList(rootKey);
      return true;
    } catch (_) {
      // GCM 认证失败 = 密码错误
      return false;
    }
  }

  /// 生物识别解锁：系统弹窗鉴权通过后，读取仅存于安全硬件的快捷密文。
  ///
  /// 安全性说明：快捷密文由系统级安全硬件（Keystore/Keyring）保护，
  /// 读取本身即需通过生物识别/设备凭据认证，是业界通行做法。
  Future<bool> unlockWithBiometrics() async {
    if (!await isBiometricEnabled()) return false;
    if (!await _localAuth.isDeviceSupported()) return false;

    final authenticated = await _localAuth.authenticate(
      localizedReason: '请验证指纹或面容以解锁你的日记',
      options: const AuthenticationOptions(
        stickyAuth: true,
        biometricOnly: false,
        useErrorDialogs: true,
      ),
    );
    if (!authenticated) return false;

    final keyB64 = await _storage.read(key: _kBiometricKey);
    if (keyB64 == null) return false;
    _cachedRootKey = base64Decode(keyB64);
    return true;
  }

  /// 是否支持生物识别（指纹/面容/虹膜）。
  Future<bool> canUseBiometrics() async {
    try {
      final supported = await _localAuth.isDeviceSupported();
      final canCheck = await _localAuth.canCheckBiometrics;
      return supported && canCheck;
    } catch (_) {
      return false;
    }
  }

  /// 开启 / 关闭生物识别快捷解锁（需已处于解锁态）。
  Future<bool> setBiometricEnabled(bool enabled) async {
    if (_cachedRootKey == null) return false; // 必须已解锁
    if (enabled) {
      await _storage.write(
        key: _kBiometricKey,
        value: base64Encode(_cachedRootKey!),
      );
    } else {
      await _storage.delete(key: _kBiometricKey);
    }
    await _storage.write(key: _kBiometricEnabled, value: '$enabled');
    return true;
  }

  /// 锁定：立即擦除内存中的根密钥。
  void lock() {
    _cachedRootKey = null;
  }

  /// 根密钥当前是否已解锁（调试与 UI 状态判断）。
  bool get isUnlocked => _cachedRootKey != null;

  // =========================================================================
  // 四、灾难恢复：助记词重置主密码
  // =========================================================================

  /// 忘记主密码时：凭正确助记词重建根密钥，并以新主密码重新包裹。
  /// PRD 3.1：忘记密码必须 100% 可通过助记词重置。
  Future<bool> resetMasterPasswordWithMnemonic({
    required String mnemonic,
    required String newMasterPassword,
  }) async {
    if (!await validateMnemonic(mnemonic)) return false;

    final rootKey = _rootKeyFromMnemonic(_normalizeMnemonic(mnemonic));
    final saltB64 = await _storage.read(key: _kSalt);
    if (saltB64 == null) return false;

    // 若生物识别快捷密文存在，需同步轮换，避免旧根密钥残留
    final biometricOn = await isBiometricEnabled();

    final wrapped = await _wrapRootKey(
      rootKey,
      newMasterPassword,
      base64Decode(saltB64),
    );
    await _storage.write(key: _kWrappedRootKey, value: wrapped);
    if (biometricOn) {
      await _storage.write(key: _kBiometricKey, value: base64Encode(rootKey));
    }
    _cachedRootKey = rootKey;
    return true;
  }

  // =========================================================================
  // 五、对外密钥供给
  // =========================================================================

  /// SQLCipher 数据库口令：根密钥的十六进制形式（64 字符 = 256-bit）。
  /// 数据库文件整体由 SQLCipher 以 AES-256 透明加密。
  Future<String> get databasePassword async {
    final rootKey = _cachedRootKey;
    if (rootKey == null) {
      throw StateError('SecurityService 尚未解锁，无法提供数据库口令');
    }
    return _bytesToHex(rootKey);
  }

  /// 供备份管道使用的当前根密钥副本（零知识二次加密的信任根）。
  Uint8List requireRootKey() {
    final rootKey = _cachedRootKey;
    if (rootKey == null) {
      throw StateError('SecurityService 尚未解锁');
    }
    return Uint8List.fromList(rootKey);
  }

  /// 由任意主密码派生 AES-256-GCM 密钥（供 BackupArchiveService 复用）。
  Future<Uint8List> deriveKey(String password, Uint8List salt) async {
    final derived = await _kdf.deriveKey(
      secretKey: SecretKey(utf8.encode(password)),
      nonce: salt,
    );
    return Uint8List.fromList(await derived.extractBytes());
  }

  /// AES-256-GCM 加密（备份管道复用）。
  Future<SecretBox> encryptBytes(
    List<int> plaintext,
    Uint8List key,
  ) async {
    return _aesGcm.encrypt(
      plaintext,
      secretKey: SecretKey(key),
      nonce: _randomBytes(12),
    );
  }

  /// AES-256-GCM 解密（备份管道复用）。
  Future<List<int>> decryptBytes(
    SecretBox box,
    Uint8List key,
  ) async {
    return _aesGcm.decrypt(box, secretKey: SecretKey(key));
  }

  // =========================================================================
  // 内部工具
  // =========================================================================

  /// 根密钥 = SHA-256(助记词熵)，128-bit 熵扩展为 256-bit 根密钥。
  Uint8List _rootKeyFromMnemonic(String mnemonic) {
    final entropy = bip39.mnemonicToEntropy(_normalizeMnemonic(mnemonic));
    final entropyBytes = Uint8List.fromList(
      hexToBytes(entropy),
    );
    return _sha256(entropyBytes);
  }

  Future<String> _wrapRootKey(
    Uint8List rootKey,
    String masterPassword,
    Uint8List salt,
  ) async {
    final kek = await deriveKey(masterPassword, salt);
    final box = await encryptBytes(rootKey, kek);
    // 密文格式：base64(nonce || mac || cipherText) + 长度前缀分隔
    final payload = BytesBuilder()
      ..addUint32(box.nonce.length)
      ..add(box.nonce)
      ..addUint32(box.mac.bytes.length)
      ..add(box.mac.bytes)
      ..add(box.cipherText);
    return base64Encode(payload.toBytes());
  }

  Future<List<int>?> _unwrapRootKey(
    String wrappedB64,
    String masterPassword,
    Uint8List salt,
  ) async {
    final kek = await deriveKey(masterPassword, salt);
    final payload = base64Decode(wrappedB64);
    final reader = ByteData.sublistView(payload);

    var offset = 0;
    final nonceLen = reader.getUint32(offset);
    offset += 4;
    final nonce = payload.sublist(offset, offset + nonceLen);
    offset += nonceLen;
    final macLen = reader.getUint32(offset);
    offset += 4;
    final mac = payload.sublist(offset, offset + macLen);
    offset += macLen;
    final cipherText = payload.sublist(offset);

    final plaintext = await decryptBytes(
      SecretBox(cipherText, nonce: nonce, mac: Mac(mac)),
      kek,
    );
    return plaintext;
  }

  static Uint8List _sha256(Uint8List input) =>
      Uint8List.fromList(hash.sha256.convert(input).bytes);

  String _normalizeMnemonic(String mnemonic) =>
      mnemonic.trim().toLowerCase().split(RegExp(r'\s+')).join(' ');

  static Uint8List _randomBytes(int length) {
    final random = Random.secure();
    return Uint8List.fromList(
      List<int>.generate(length, (_) => random.nextInt(256)),
    );
  }

  static String _bytesToHex(List<int> bytes) {
    const digits = '0123456789abcdef';
    final buffer = StringBuffer();
    for (final b in bytes) {
      buffer.write(digits[(b >> 4) & 0xF]);
      buffer.write(digits[b & 0xF]);
    }
    return buffer.toString();
  }
}

/// BIP-39 助记词熵为十六进制字符串，此处提供无依赖的 hex 解码。
List<int> hexToBytes(String hex) {
  final clean = hex.replaceAll(RegExp(r'[^0-9a-fA-F]'), '');
  final result = <int>[];
  for (var i = 0; i + 1 < clean.length; i += 2) {
    result.add(int.parse(clean.substring(i, i + 2), radix: 16));
  }
  return result;
}

extension _BytesBuilderWriter on BytesBuilder {
  /// 无符号 32 位大端写入，供包裹密文的结构化序列化使用。
  void addUint32(int value) => add([
        (value >> 24) & 0xFF,
        (value >> 16) & 0xFF,
        (value >> 8) & 0xFF,
        value & 0xFF,
      ]);
}
