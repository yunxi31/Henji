import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';

import 'package:henji/core/lifecycle/idle_lock_timer.dart';
import 'package:henji/core/theme/app_colors.dart';
import 'package:henji/core/theme/paper_theme_manager.dart';
import 'package:henji/domain/usecases/queries/query_diaries_usecase.dart';
import 'package:henji/domain/usecases/security_usecases.dart';
import 'package:henji/presentation/blocs/home_bloc.dart';
import 'package:henji/presentation/blocs/security_bloc.dart';
import 'package:henji/presentation/pages/home/home_page.dart';
import 'package:henji/presentation/pages/lock/lock_page.dart';
import 'package:henji/presentation/pages/lock/setup_lock_page.dart';

/// 应用根组件：
/// - 全局动态纸张主题注入（ListenableBuilder 监听 PaperThemeManager）；
/// - 安全门禁三态路由分发：未初始化 → 首启引导；locked → 锁屏；unlocked → 首页；
/// - AppLifecycleListener + 全局触摸监听接入闲置/后台超时锁屏。
class HenjiApp extends StatelessWidget {
  const HenjiApp({super.key, required this.initialized});

  /// main 阶段探测的「是否已完成首启安全初始化」。
  final bool initialized;

  @override
  Widget build(BuildContext context) {
    final manager = GetIt.instance<PaperThemeManager>();
    return ListenableBuilder(
      listenable: manager,
      builder: (context, _) {
        final paper = manager.current;
        return MaterialApp(
          title: '痕迹 · 离线加密日记',
          debugShowCheckedModeBanner: false,
          theme: AppColors.lightTheme(
            paper.backgroundColor,
            paper.primaryTextColor,
          ),
          darkTheme: AppColors.darkTheme(
            paper.backgroundColor,
            paper.primaryTextColor,
          ),
          themeMode: paper.isDark ? ThemeMode.dark : ThemeMode.light,
          home: SecurityGate(initialized: initialized),
        );
      },
    );
  }
}

/// 安全门禁壳：持有 SecurityBloc，串联生命周期锁屏与路由分发。
class SecurityGate extends StatefulWidget {
  const SecurityGate({super.key, required this.initialized});

  final bool initialized;

  @override
  State<SecurityGate> createState() => _SecurityGateState();
}

class _SecurityGateState extends State<SecurityGate> {
  late final SecurityBloc _securityBloc;
  late final IdleLockTimer _idleTimer;
  late final AppLifecycleListener _lifecycleListener;

  @override
  void initState() {
    super.initState();
    _securityBloc = SecurityBloc(
      setupUseCase: GetIt.instance<SetupMasterPasswordUseCase>(),
      unlockUseCase: GetIt.instance<UnlockAppUseCase>(),
      resetUseCase: GetIt.instance<ResetMasterPasswordUseCase>(),
    );

    _idleTimer = GetIt.instance<IdleLockTimer>();
    // 闲置 / 后台超时 → 全局锁屏（SecurityBloc 擦除根密钥并切 locked）
    _idleTimer.onTimeout = (reason) {
      _securityBloc.add(SecurityLockRequested(reason));
    };

    _lifecycleListener = AppLifecycleListener(
      onHide: () => _idleTimer.onBackground(),
      onShow: () => _idleTimer.onForeground(),
    );

    if (widget.initialized) {
      // 启动即处于锁定态，验证通过前不透出任何内容（PRD 3.1）
      _securityBloc.add(const SecurityLockRequested(LockReason.manual));
    } else {
      _securityBloc.add(const SecurityCheckRequested());
    }
  }

  @override
  void dispose() {
    _lifecycleListener.dispose();
    _idleTimer.onTimeout = null;
    _securityBloc.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 根级手势监听：任何触摸重置闲置计时（超时锁屏拦截器入口）
    return _GestureResetGate(
      child: BlocProvider.value(
        value: _securityBloc,
        child: BlocConsumer<SecurityBloc, SecurityState>(
          listener: (context, state) {
            if (state.isUnlocked) {
              _idleTimer.unlock(); // 解锁成功：重置闲置计时
            } else if (state.isLocked) {
              _lockSecurity(); // 锁定时擦除内存根密钥
            }
          },
          builder: (context, state) {
            return switch (state.phase) {
              SecurityPhase.unchecked => const _SplashGate(),
              SecurityPhase.uninitialized => const SetupLockPage(),
              SecurityPhase.locked => LockPage(reason: state.reason),
              SecurityPhase.authenticating => LockPage(reason: state.reason),
              SecurityPhase.unlocked => BlocProvider(
                  create: (_) => HomeBloc(
                    queryUseCase: GetIt.instance<QueryDiariesUseCase>(),
                    repository: GetIt.instance(),
                  )..add(const HomeLoaded()),
                  child: const HomePage(),
                ),
              SecurityPhase.setupFailed => const SetupLockPage(),
            };
          },
        ),
      ),
    );
  }

  void _lockSecurity() {
    GetIt.instance<UnlockAppUseCase>().lock();
  }
}

/// 启动瞬间的空白门（防内容透出，配合 800ms 冷启动验收）。
class _SplashGate extends StatelessWidget {
  const _SplashGate();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(child: CircularProgressIndicator()),
    );
  }
}

/// 根级手势监听：任何触摸都重置闲置计时器（Timeout LockScreen 拦截器入口）。
class _GestureResetGate extends StatelessWidget {
  const _GestureResetGate({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final timer = GetIt.instance<IdleLockTimer>();
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => timer.reset(),
      onPointerMove: (_) => timer.reset(),
      child: child,
    );
  }
}
