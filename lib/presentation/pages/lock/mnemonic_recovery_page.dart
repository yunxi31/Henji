import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:henji/presentation/blocs/security_bloc.dart';

/// 助记词恢复页（PRD 2.1.2 密码找回）：
/// 输入正确助记词 → 设置新主密码 → SecurityService 重建根密钥包裹。
class MnemonicRecoveryPageHost extends StatelessWidget {
  const MnemonicRecoveryPageHost({super.key});

  @override
  Widget build(BuildContext context) {
    // Host 包装便于 lock_page 直接 push；bloc 由 app.dart 根部提供
    return const MnemonicRecoveryPage();
  }
}

class MnemonicRecoveryPage extends StatefulWidget {
  const MnemonicRecoveryPage({super.key});

  @override
  State<MnemonicRecoveryPage> createState() => _MnemonicRecoveryPageState();
}

class _MnemonicRecoveryPageState extends State<MnemonicRecoveryPage> {
  final _mnemonicController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  @override
  void dispose() {
    _mnemonicController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  bool get _inputValid =>
      _mnemonicController.text.trim().split(RegExp(r'\s+')).length == 12 &&
      _passwordController.text.length >= 6 &&
      _passwordController.text == _confirmController.text;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('助记词重置主密码')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              '输入初始生成的 12 词助记词，并设置新的主密码。\n'
              '助记词遗失时，受零知识机制限制，数据将不可恢复。',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            TextField(
              controller: _mnemonicController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: '12 词助记词（空格分隔）',
                border: OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _passwordController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: '新主密码 / PIN（6 位以上）',
                border: OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _confirmController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: '确认新密码',
                border: OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 24),
            BlocBuilder<SecurityBloc, SecurityState>(
              builder: (context, state) {
                if (state.phase == SecurityPhase.setupFailed &&
                    state.errorMessage != null) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      state.errorMessage!,
                      style: const TextStyle(color: Colors.redAccent),
                    ),
                  );
                }
                return const SizedBox.shrink();
              },
            ),
            FilledButton(
              onPressed: _inputValid ? _submit : null,
              child: const Text('重置并解锁'),
            ),
          ],
        ),
      ),
    );
  }

  void _submit() {
    context.read<SecurityBloc>().add(SecurityPasswordResetSubmitted(
          mnemonic: _mnemonicController.text,
          newMasterPassword: _passwordController.text,
        ));
  }
}
