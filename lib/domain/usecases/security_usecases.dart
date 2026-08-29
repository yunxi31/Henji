import 'package:henji/core/security/security_service.dart';

/// 安全门禁用例集合（首启设置 / 解锁 / 灾难恢复）。

/// 首次初始化：设置主密码并确认助记词。
class SetupMasterPasswordUseCase {
  SetupMasterPasswordUseCase(this._security);

  final SecurityService _security;

  /// 是否已完成首次初始化（bloc 启动检查用）。
  Future<bool> isSetupComplete() => _security.isSetupComplete();

  /// 生成 12 词助记词（设置页先展示并要求离线抄写）。
  String generateMnemonic() => _security.generateMnemonic();

  /// 校验用户抄写的助记词（「确认助记词」验证流程）。
  Future<bool> confirmMnemonic(String mnemonic) =>
      _security.validateMnemonic(mnemonic);

  /// 固化根密钥并完成初始化。
  Future<bool> call({
    required String masterPassword,
    required String confirmedMnemonic,
  }) =>
      _security.setupMasterPassword(
        masterPassword: masterPassword,
        confirmedMnemonic: confirmedMnemonic,
      );
}

/// 解锁用例：主密码 或 生物识别。
class UnlockAppUseCase {
  UnlockAppUseCase(this._security);

  final SecurityService _security;

  Future<bool> withPassword(String password) =>
      _security.unlockWithMasterPassword(password);

  Future<bool> withBiometrics() => _security.unlockWithBiometrics();

  Future<bool> biometricsAvailable() => _security.canUseBiometrics();

  /// 立即锁定（擦除内存根密钥）。
  void lock() => _security.lock();
}

/// 灾难恢复用例：助记词重置主密码（PRD：100% 可成功重置）。
class ResetMasterPasswordUseCase {
  ResetMasterPasswordUseCase(this._security);

  final SecurityService _security;

  Future<bool> call({
    required String mnemonic,
    required String newMasterPassword,
  }) =>
      _security.resetMasterPasswordWithMnemonic(
        mnemonic: mnemonic,
        newMasterPassword: newMasterPassword,
      );
}
