import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';

import 'package:henji/core/security/lock_state.dart';
import 'package:henji/domain/usecases/security_usecases.dart';
import 'package:henji/presentation/blocs/security_bloc.dart';
import 'package:henji/presentation/pages/lock/mnemonic_recovery_page.dart';

/// 全屏锁屏页（PRD 2.1.2）：
/// PIN/主密码输入 + 生物识别快捷解锁；验证通过前不透出任何日记内容。
class LockPage extends StatefulWidget {
  const LockPage({super.key, required this.reason});

  final LockReason reason;

  @override
  State<LockPage> createState() => _LockPageState();
}

class _LockPageState extends State<LockPage> {
  final _passwordController = TextEditingController();
  bool _biometricsAvailable = false;

  @override
  void initState() {
    super.initState();
    _checkBiometrics();
    // 进入锁屏页即尝试生物识别（超时锁定的最短路径）
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_biometricsAvailable) {
        context.read<SecurityBloc>().add(const SecurityUnlockWithBiometrics());
      }
    });
  }

  Future<void> _checkBiometrics() async {
    final useCase = GetIt.instance<UnlockAppUseCase>();
    final available = await useCase.biometricsAvailable();
    if (mounted) setState(() => _biometricsAvailable = available);
  }

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.lock_outline, size: 56),
              const SizedBox(height: 12),
              Text(
                switch (widget.reason) {
                  LockReason.uninitialized => '请先完成安全初始化',
                  LockReason.idleTimeout => '长时间未操作，日记已上锁',
                  LockReason.backgroundTimeout => '已切换后台，日记已上锁',
                  LockReason.manual => '日记已上锁',
                },
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              TextField(
                controller: _passwordController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: '主密码 / PIN',
                  border: OutlineInputBorder(),
                ),
                onSubmitted: (_) => _submitPassword(),
              ),
              const SizedBox(height: 16),
              BlocBuilder<SecurityBloc, SecurityState>(
                builder: (context, state) {
                  final wrong = state.wrongCredential;
                  return Column(
                    children: [
                      if (wrong)
                        const Padding(
                          padding: EdgeInsets.only(bottom: 8),
                          child: Text(
                            '密码不正确',
                            style: TextStyle(color: Colors.redAccent),
                          ),
                        ),
                      FilledButton(
                        onPressed:
                            state.phase == SecurityPhase.authenticating
                                ? null
                                : _submitPassword,
                        child: const Text('解锁'),
                      ),
                    ],
                  );
                },
              ),
              if (_biometricsAvailable) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  icon: const Icon(Icons.fingerprint),
                  label: const Text('使用指纹 / 面容解锁'),
                  onPressed: () => context
                      .read<SecurityBloc>()
                      .add(const SecurityUnlockWithBiometrics()),
                ),
              ],
              const SizedBox(height: 24),
              TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const _MnemonicResetEntry(),
                  ),
                ),
                child: const Text('忘记密码？用助记词重置'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _submitPassword() {
    context
        .read<SecurityBloc>()
        .add(SecurityUnlockWithPassword(_passwordController.text));
  }
}

/// 助记词重置入口（mnemonic_recovery_page 的路由挂载点，
/// 便于 lock 页导航；实际页面文件见 mnemonic_recovery_page.dart）。
class _MnemonicResetEntry extends StatelessWidget {
  const _MnemonicResetEntry();

  @override
  Widget build(BuildContext context) {
    return const MnemonicRecoveryPageHost();
  }
}
