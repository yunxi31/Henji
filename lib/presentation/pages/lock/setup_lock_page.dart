import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';

import 'package:henji/domain/usecases/security_usecases.dart';
import 'package:henji/presentation/blocs/security_bloc.dart';

/// 首次启动引导（PRD 2.1.1）：
/// 步骤 1 设置 6 位以上 PIN/主密码 → 步骤 2 生成并展示 12 词助记词
/// → 步骤 3 确认助记词验证 → 完成初始化进入首页。
class SetupLockPage extends StatefulWidget {
  const SetupLockPage({super.key});

  @override
  State<SetupLockPage> createState() => _SetupLockPageState();
}

enum _SetupStep { password, mnemonic, confirm }

class _SetupLockPageState extends State<SetupLockPage> {
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  final _mnemonicInputController = TextEditingController();

  _SetupStep _step = _SetupStep.password;
  String _generatedMnemonic = '';

  SetupMasterPasswordUseCase get _useCase =>
      GetIt.instance<SetupMasterPasswordUseCase>();

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmController.dispose();
    _mnemonicInputController.dispose();
    super.dispose();
  }

  bool get _passwordValid {
    final password = _passwordController.text;
    return password.length >= 6 &&
        password == _confirmController.text;
  }

  Future<void> _generateMnemonic() async {
    final mnemonic = _useCase.generateMnemonic();
    setState(() {
      _generatedMnemonic = mnemonic;
      _step = _SetupStep.mnemonic;
    });
  }

  Future<void> _confirmAndFinish() async {
    final valid = await _useCase.confirmMnemonic(_mnemonicInputController.text);
    if (!valid || _mnemonicInputController.text.trim() != _generatedMnemonic) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('助记词不一致，请检查抄写内容')),
      );
      return;
    }
    if (!mounted) return;
    context.read<SecurityBloc>().add(SecuritySetupSubmitted(
          masterPassword: _passwordController.text,
          confirmedMnemonic: _generatedMnemonic,
        ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('初始化安全设置')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: switch (_step) {
          _SetupStep.password => _buildPasswordStep(),
          _SetupStep.mnemonic => _buildMnemonicStep(),
          _SetupStep.confirm => _buildConfirmStep(),
        },
      ),
    );
  }

  Widget _buildPasswordStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          '设置主密码 / PIN 码\n（6 位以上，用于解锁与加密备份）',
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
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _confirmController,
          obscureText: true,
          decoration: const InputDecoration(
            labelText: '确认密码',
            border: OutlineInputBorder(),
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: _passwordValid ? _generateMnemonic : null,
          child: const Text('下一步：生成助记词'),
        ),
      ],
    );
  }

  Widget _buildMnemonicStep() {
    final words = _generatedMnemonic.split(' ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          '请立即离线抄写以下 12 词助记词。\n\n'
          '⚠️ 零知识机制下，助记词是数据恢复的唯一凭证，'
          '遗失助记词且忘记主密码则数据不可恢复。',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 20),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            for (var i = 0; i < words.length; i++)
              Chip(label: Text('${i + 1}. ${words[i]}')),
          ],
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: () => setState(() => _step = _SetupStep.confirm),
          child: const Text('我已抄写完成，去验证'),
        ),
      ],
    );
  }

  Widget _buildConfirmStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('请按顺序输入你抄写的 12 个助记词（空格分隔）'),
        const SizedBox(height: 16),
        TextField(
          controller: _mnemonicInputController,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: '助记词',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 24),
        BlocBuilder<SecurityBloc, SecurityState>(
          builder: (context, state) =>
              state.phase == SecurityPhase.authenticating
                  ? const Center(child: CircularProgressIndicator())
                  : FilledButton(
                      onPressed: _confirmAndFinish,
                      child: const Text('完成初始化'),
                    ),
        ),
      ],
    );
  }
}
