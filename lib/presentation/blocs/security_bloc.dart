import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:henji/core/security/lock_state.dart';
import 'package:henji/domain/usecases/security_usecases.dart';

/// 全局安全门禁 Bloc：驱动 app.dart 的三态路由分发
/// （未初始化 → 首启引导；locked → 锁屏页；unlocked → 首页）。
class SecurityBloc extends Bloc<SecurityEvent, SecurityState> {
  SecurityBloc({
    required SetupMasterPasswordUseCase setupUseCase,
    required UnlockAppUseCase unlockUseCase,
    required ResetMasterPasswordUseCase resetUseCase,
  })  : _setup = setupUseCase,
        _unlock = unlockUseCase,
        _reset = resetUseCase,
        super(const SecurityState.unchecked()) {
    on<SecurityCheckRequested>(_onCheck);
    on<SecuritySetupSubmitted>(_onSetup);
    on<SecurityUnlockWithPassword>(_onUnlockWithPassword);
    on<SecurityUnlockWithBiometrics>(_onUnlockWithBiometrics);
    on<SecurityLockRequested>(_onLock);
    on<SecurityPasswordResetSubmitted>(_onReset);
  }

  final SetupMasterPasswordUseCase _setup;
  final UnlockAppUseCase _unlock;
  final ResetMasterPasswordUseCase _reset;

  Future<void> _onCheck(
    SecurityCheckRequested event,
    Emitter<SecurityState> emit,
  ) async {
    final initialized = await _setupConfirmed();
    emit(initialized
        ? const SecurityState.locked(LockReason.manual)
        : const SecurityState.uninitialized());
  }

  Future<bool> _setupConfirmed() async {
    // SecurityService.isSetupComplete 间接经 usecase 暴露，避免 bloc 直连
    // infrastructure；此处用 trySetup 语义拆分为独立查询。
    return _setup.isSetupComplete();
  }

  Future<void> _onSetup(
    SecuritySetupSubmitted event,
    Emitter<SecurityState> emit,
  ) async {
    emit(const SecurityState.authenticating());
    final ok = await _setup(
      masterPassword: event.masterPassword,
      confirmedMnemonic: event.confirmedMnemonic,
    );
    emit(ok
        ? const SecurityState.unlocked()
        : const SecurityState.setupFailed('主密码或助记词确认失败'));
  }

  Future<void> _onUnlockWithPassword(
    SecurityUnlockWithPassword event,
    Emitter<SecurityState> emit,
  ) async {
    emit(const SecurityState.authenticating());
    final ok = await _unlock.withPassword(event.password);
    emit(ok
        ? const SecurityState.unlocked()
        : const SecurityState.locked(LockReason.manual, wrongCredential: true));
  }

  Future<void> _onUnlockWithBiometrics(
    SecurityUnlockWithBiometrics event,
    Emitter<SecurityState> emit,
  ) async {
    final ok = await _unlock.withBiometrics();
    if (ok) {
      emit(const SecurityState.unlocked());
    } else {
      // 生物识别失败回落锁屏页（不视为错误态，用户可转密码）
      emit(const SecurityState.locked(LockReason.manual));
    }
  }

  Future<void> _onLock(
    SecurityLockRequested event,
    Emitter<SecurityState> emit,
  ) async {
    emit(SecurityState.locked(event.reason));
  }

  Future<void> _onReset(
    SecurityPasswordResetSubmitted event,
    Emitter<SecurityState> emit,
  ) async {
    emit(const SecurityState.authenticating());
    final ok = await _reset(
      mnemonic: event.mnemonic,
      newMasterPassword: event.newMasterPassword,
    );
    emit(ok
        ? const SecurityState.unlocked()
        : const SecurityState.setupFailed('助记词校验失败，无法重置'));
  }
}

// ===========================================================================
// 事件
// ===========================================================================

sealed class SecurityEvent extends Equatable {
  const SecurityEvent();

  @override
  List<Object?> get props => [];
}

/// 启动时检查初始化状态。
class SecurityCheckRequested extends SecurityEvent {
  const SecurityCheckRequested();
}

/// 首启引导提交（主密码 + 已确认助记词）。
class SecuritySetupSubmitted extends SecurityEvent {
  const SecuritySetupSubmitted({
    required this.masterPassword,
    required this.confirmedMnemonic,
  });

  final String masterPassword;
  final String confirmedMnemonic;

  @override
  List<Object?> get props => [masterPassword, confirmedMnemonic];
}

/// 主密码解锁。
class SecurityUnlockWithPassword extends SecurityEvent {
  const SecurityUnlockWithPassword(this.password);

  final String password;

  @override
  List<Object?> get props => [password];
}

/// 生物识别解锁。
class SecurityUnlockWithBiometrics extends SecurityEvent {
  const SecurityUnlockWithBiometrics();
}

/// 立即 / 超时锁定。
class SecurityLockRequested extends SecurityEvent {
  const SecurityLockRequested(this.reason);

  final LockReason reason;

  @override
  List<Object?> get props => [reason];
}

/// 助记词重置主密码。
class SecurityPasswordResetSubmitted extends SecurityEvent {
  const SecurityPasswordResetSubmitted({
    required this.mnemonic,
    required this.newMasterPassword,
  });

  final String mnemonic;
  final String newMasterPassword;

  @override
  List<Object?> get props => [mnemonic, newMasterPassword];
}

// ===========================================================================
// 状态
// ===========================================================================

class SecurityState extends Equatable {
  const SecurityState._({
    required this.phase,
    this.reason = LockReason.manual,
    this.wrongCredential = false,
    this.errorMessage,
  });

  /// 启动初值：尚未检查（显示启动门/空帧，防内容透出）。
  const SecurityState.unchecked()
      : this._(phase: SecurityPhase.unchecked);

  const SecurityState.uninitialized()
      : this._(phase: SecurityPhase.uninitialized);

  const SecurityState.locked(LockReason reason, {bool wrongCredential = false})
      : this._(
          phase: SecurityPhase.locked,
          reason: reason,
          wrongCredential: wrongCredential,
        );

  const SecurityState.authenticating()
      : this._(phase: SecurityPhase.authenticating);

  const SecurityState.unlocked() : this._(phase: SecurityPhase.unlocked);

  const SecurityState.setupFailed(String message)
      : this._(phase: SecurityPhase.setupFailed, errorMessage: message);

  final SecurityPhase phase;
  final LockReason reason;
  final bool wrongCredential;
  final String? errorMessage;

  bool get isUnlocked => phase == SecurityPhase.unlocked;
  bool get isLocked => phase == SecurityPhase.locked;

  @override
  List<Object?> get props => [phase, reason, wrongCredential, errorMessage];
}

enum SecurityPhase {
  unchecked,
  uninitialized,
  locked,
  authenticating,
  unlocked,
  setupFailed,
}
