import 'package:flutter/material.dart';

import 'package:henji/app.dart';
import 'package:henji/core/di/injection.dart';
import 'package:henji/core/security/security_service.dart';

/// 应用全局入口。
///
/// 启动序列：
/// 1. WidgetsFlutterBinding + get_it 依赖注入（datasource → repo → usecase）；
/// 2. 探测首启状态：未初始化 → 引导设置主密码/助记词；已完成 → 锁屏鉴权 → 首页；
/// 3. 全局纸张主题注入（PaperThemeManager 单例，ListenableBuilder 动态换纸）；
/// 4. AppLifecycleListener + 闲置超时计时器 → 全局安全锁屏拦截（app.dart）。
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 依赖注入初始化（SecurityService / DatabaseHelper / SyncManager / UseCases…）
  await configureDependencies();

  // 首启状态探测：决定路由分发起点
  final security = getIt<SecurityService>();
  final initialized = await security.isSetupComplete();

  runApp(HenjiApp(initialized: initialized));
}
