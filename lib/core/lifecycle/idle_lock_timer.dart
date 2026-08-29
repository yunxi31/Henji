import 'dart:async';

import 'package:henji/core/security/lock_state.dart';

/// 闲置/后台超时自动锁屏计时器。
///
/// 触发来源（PRD 2.1.2）：
/// 1. **闲置超时**：根视图 [Listener] 在每次触摸时调用 [reset]；
///    无操作达到 [timeout] 触发 [onTimeout]。
/// 2. **切后台**：由 AppLifecycleListener onHide 调用 [onBackground]，
///    onShow 调用 [onForeground] 校验后台时长是否已超时。
class IdleLockTimer {
  IdleLockTimer({this.timeout = const Duration(minutes: 1)});

  /// 锁定阈值：1/3/5 分钟或立即（Duration.zero）。
  Duration timeout;

  Timer? _idleTimer;
  Timer? _backgroundTimer;
  DateTime? _pausedAt;
  bool _locked = false;

  /// 闲置超时回调（上层通常注入 () => securityBloc.add(const LockNow(...))）。
  void Function(LockReason reason)? onTimeout;

  /// 用户产生交互（触摸/按键），重置闲置计时。
  void reset() {
    if (_locked || timeout == Duration.zero) return;
    _idleTimer?.cancel();
    if (onTimeout != null) {
      _idleTimer = Timer(timeout, () => onTimeout?.call(LockReason.idleTimeout));
    }
  }

  /// 进入后台：按 PRD「进入后台即开始计时」。
  void onBackground() {
    _pausedAt = DateTime.now();
    _idleTimer?.cancel();
    if (onTimeout != null && timeout != Duration.zero) {
      _backgroundTimer = Timer(
        timeout,
        () => onTimeout?.call(LockReason.backgroundTimeout),
      );
    }
  }

  /// 回到前台：后台停留超过阈值则锁定；否则恢复闲置计时。
  /// 返回 true 表示触发了锁定。
  bool onForeground() {
    _backgroundTimer?.cancel();
    _backgroundTimer = null;
    final paused = _pausedAt;
    _pausedAt = null;
    if (paused == null || _locked) return _locked;
    if (timeout == Duration.zero ||
        DateTime.now().difference(paused) >= timeout) {
      onTimeout?.call(LockReason.backgroundTimeout);
      _locked = true;
      return true;
    }
    reset();
    return false;
  }

  /// 手动立即锁定（PRD：可选「立即锁定」档）。
  void lockNow() {
    _idleTimer?.cancel();
    _backgroundTimer?.cancel();
    _locked = true;
    onTimeout?.call(LockReason.manual);
  }

  /// 解锁成功后调用：恢复监听。
  void unlock() {
    _locked = false;
    _pausedAt = null;
    reset();
  }

  /// 切换超时档位（设置页 1/3/5 分钟、立即锁定）。
  void updateTimeout(Duration duration) {
    timeout = duration;
    reset();
  }

  void dispose() {
    _idleTimer?.cancel();
    _backgroundTimer?.cancel();
  }
}
