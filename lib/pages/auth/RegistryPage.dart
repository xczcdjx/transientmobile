import 'package:flutter/material.dart';
import 'package:oktoast/oktoast.dart';
import 'package:go_router/go_router.dart';
import 'package:transientmobile/models/router/LoginPageEntity.dart';

import '../../api/index.dart' show ApiRequestException;
import '../../router/routes.dart';
import 'auth_widgets.dart';
import 'authService.dart';

class RegistryPage extends StatefulWidget {
  const RegistryPage({super.key, this.onLogin});

  final VoidCallback? onLogin;

  @override
  State<RegistryPage> createState() => _RegistryPageState();
}

class _RegistryPageState extends State<RegistryPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailFieldKey = GlobalKey<FormFieldState<String>>();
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
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _loading = true);
    try {
      final email = _emailController.text.trim();
      final password = _passwordController.text;
      final username = _usernameController.text.trim();
      await AuthService.onRegister({
        "email": email,
        "username": username,
        "password": password,
        "confirmPassword": _confirmPasswordController.text,
        "code": _codeController.text.trim()
      });
      // Navigation after registration belongs to the caller.

      context.replace(Routes.login,
          extra: LoginPageEntity(
              email: email, username: username, password: password));
    } on ApiRequestException catch (error) {
      if (mounted) showToast(error.message);
    } catch (error) {
      if (mounted) showToast('注册失败：$error');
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
      child: Form(
        key: _formKey,
        child: AuthCard(children: [
          Text('注册 Transient',
              style: TextStyle(
                  color: foreground,
                  fontSize: 19,
                  fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Text('加入 Transient，开启属于你的精彩体验',
              style: TextStyle(
                  fontSize: 12, color: foreground.withValues(alpha: .5))),
          const SizedBox(height: 28),
          AuthField(
              label: '邮箱',
              fieldKey: _emailFieldKey,
              validator: (value) =>
                  isAuthEmail(value!.trim()) ? null : '请输入有效的邮箱地址',
              controller: _emailController,
              placeholder: '请输入邮箱地址',
              icon: Icons.mail_outline_rounded,
              enabled: !_loading,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email]),
          AuthField(
              label: '用户名',
              validator: (value) => value!.trim().isEmpty ? '请输入用户名' : null,
              controller: _usernameController,
              placeholder: '请输入用户名',
              icon: Icons.person_outline_rounded,
              enabled: !_loading,
              autofillHints: const [AutofillHints.newUsername]),
          AuthField(
              label: '密码',
              validator: (value) => value!.isEmpty ? '请输入密码' : null,
              controller: _passwordController,
              placeholder: '请输入密码',
              password: true,
              enabled: !_loading,
              autofillHints: const [AutofillHints.newPassword]),
          AuthField(
              label: '确认密码',
              validator: (value) => value!.isEmpty
                  ? '请再次输入密码'
                  : value != _passwordController.text
                      ? '两次输入的密码不一致'
                      : null,
              controller: _confirmPasswordController,
              placeholder: '请再次输入密码',
              password: true,
              enabled: !_loading,
              autofillHints: const [AutofillHints.newPassword]),
          AuthEmailCodeField(
              emailController: _emailController,
              codeController: _codeController,
              validateEmail: () =>
                  _emailFieldKey.currentState?.validate() ?? false,
              validator: (value) => value!.trim().isEmpty ? '请输入邮箱验证码' : null,
              enabled: !_loading,
              onSendCode: AuthService.onSendRegisterEmailCode,
              onError: () {
                _emailController.clear();
              },
              onSubmitted: (_) => _submit()),
          const SizedBox(height: 4),
          AuthSubmitButton(label: '注 册', loading: _loading, onPressed: _submit),
        ]),
      ),
    );
  }
}
