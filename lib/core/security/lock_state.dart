/// 全局锁屏状态模型。
///
/// 由 SecurityBloc 持有；锁屏原因决定恢复流程（超时→输入密码/生物识别，
/// 首次初始化→设置主密码 + 助记词）。
enum LockReason {
  /// 尚未完成首次初始化（主密码 / 助记词设置）。
  uninitialized,

  /// 用户手动上锁。
  manual,

  /// 闲置超时（默认 1 分钟，可选 1/3/5 分钟、立即）。
  idleTimeout,

  /// 切后台超时 / 回前台校验失败。
  backgroundTimeout,
}

/// 全局安全门禁状态。
class LockState {
  const LockState({
    required this.initialized,
    required this.locked,
    this.reason = LockReason.manual,
  });

  const LockState.initialized()
      : this(initialized: true, locked: false);

  const LockState.uninitialized()
      : this(initialized: false, locked: true, reason: LockReason.uninitialized);

  const LockState.locked(LockReason reason)
      : this(initialized: true, locked: true, reason: reason);

  /// 是否已完成首次初始化。
  final bool initialized;

  /// 当前是否处于锁定态。
  final bool locked;

  final LockReason reason;

  LockState copyWith({bool? initialized, bool? locked, LockReason? reason}) {
    return LockState(
      initialized: initialized ?? this.initialized,
      locked: locked ?? this.locked,
      reason: reason ?? this.reason,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is LockState &&
      other.initialized == initialized &&
      other.locked == locked &&
      other.reason == reason;

  @override
  int get hashCode => Object.hash(initialized, locked, reason);
}
