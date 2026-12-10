import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../router/routes.dart';
import 'auth_widgets.dart';

/// UI values only; the caller supplies registration and verification APIs.
class RegistrationData {
  const RegistrationData(
      {required this.email,
      required this.username,
      required this.password,
      required this.confirmPassword,
      required this.code});
  final String email;
  final String username;
  final String password;
  final String confirmPassword;
  final String code;
}

class RegistryPage extends StatefulWidget {
  const RegistryPage(
      {super.key, this.onRegister, this.onSendEmailCode, this.onLogin});

  final Future<void> Function(RegistrationData data)? onRegister;
  final Future<void> Function(String email)? onSendEmailCode;
  final VoidCallback? onLogin;

  @override
  State<RegistryPage> createState() => _RegistryPageState();
}

class _RegistryPageState extends State<RegistryPage> {
  final _emailController = TextEditingController();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _codeController = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _emailController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  void _backToLogin() {
    if (widget.onLogin != null) {
      widget.onLogin!();
    } else if (context.canPop()) {
      context.pop();
    } else {
      context.go(Routes.login);
    }
  }

  Future<void> _submit() async {
    if (_loading) return;
    FocusScope.of(context).unfocus();
    final data = RegistrationData(
        email: _emailController.text.trim(),
        username: _usernameController.text.trim(),
        password: _passwordController.text,
        confirmPassword: _confirmPasswordController.text,
        code: _codeController.text.trim());
    String? error;
    if (!isAuthEmail(data.email)) {
      error = '请输入有效的邮箱地址';
    } else if (data.username.isEmpty) {
      error = '请输入用户名';
    } else if (data.password.isEmpty) {
      error = '请输入密码';
    } else if (data.confirmPassword.isEmpty) {
      error = '请再次输入密码';
    } else if (data.password != data.confirmPassword) {
      error = '两次输入的密码不一致';
    } else if (data.code.isEmpty) {
      error = '请输入邮箱验证码';
    }
    if (error != null) {
      showAuthMessage(context, error);
      return;
    }
    if (widget.onRegister == null) {
      showAuthMessage(context, '请接入注册接口');
      return;
    }
    setState(() => _loading = true);
    try {
      await widget.onRegister!(data);
      // Navigation after registration belongs to the caller.
    } catch (error) {
      if (mounted) showAuthMessage(context, '注册失败：$error');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final foreground = Theme.of(context).colorScheme.onSurface;
    final accent = authAccent(context);
    return AuthPageScaffold(
      title: '创建账号',
      footer: Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('已有账号？',
                style: TextStyle(
                    color: foreground.withValues(alpha: .6), fontSize: 13)),
            TextButton(
                onPressed: _loading ? null : _backToLogin,
                style: TextButton.styleFrom(foregroundColor: accent),
                child: const Text('返回登录',
                    style:
                        TextStyle(fontWeight: FontWeight.w600, fontSize: 13))),
          ]),
      child: AuthCard(children: [
        Text('注册 Transient',
            style: TextStyle(
                color: foreground, fontSize: 19, fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        Text('加入 Transient，开启属于你的精彩体验',
            style: TextStyle(
                fontSize: 12, color: foreground.withValues(alpha: .5))),
        const SizedBox(height: 28),
        AuthField(
            label: '邮箱',
            controller: _emailController,
            placeholder: '请输入邮箱地址',
            icon: Icons.mail_outline_rounded,
            enabled: !_loading,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email]),
        AuthField(
            label: '用户名',
            controller: _usernameController,
            placeholder: '请输入用户名',
            icon: Icons.person_outline_rounded,
            enabled: !_loading,
            autofillHints: const [AutofillHints.newUsername]),
        AuthField(
            label: '密码',
            controller: _passwordController,
            placeholder: '请输入密码',
            password: true,
            enabled: !_loading,
            autofillHints: const [AutofillHints.newPassword]),
        AuthField(
            label: '确认密码',
            controller: _confirmPasswordController,
            placeholder: '请再次输入密码',
            password: true,
            enabled: !_loading,
            autofillHints: const [AutofillHints.newPassword]),
        AuthEmailCodeField(
            emailController: _emailController,
            codeController: _codeController,
            enabled: !_loading,
            onSendCode: widget.onSendEmailCode,
            onSubmitted: (_) => _submit()),
        const SizedBox(height: 4),
        AuthSubmitButton(label: '注 册', loading: _loading, onPressed: _submit),
      ]),
    );
  }
}
