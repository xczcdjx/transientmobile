import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../router/routes.dart';
import 'auth_widgets.dart';

class LoginPage extends StatefulWidget {
  const LoginPage(
      {super.key,
      this.onLogin,
      this.onLoadCaptcha,
      this.onEmailLogin,
      this.onSendEmailCode,
      this.onForgotPassword,
      this.onRegister});

  final Future<void> Function(String account, String password, String code)?
      onLogin;

  /// Return the captcha image widget (for example Image.memory or SvgPicture).
  /// Called on entry and whenever the user taps the captcha to refresh it.
  final Future<Widget> Function()? onLoadCaptcha;
  final Future<void> Function(String email, String code)? onEmailLogin;
  final Future<void> Function(String email)? onSendEmailCode;
  final VoidCallback? onForgotPassword;
  final VoidCallback? onRegister;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _accountController = TextEditingController();
  final _passwordController = TextEditingController();
  final _emailController = TextEditingController();
  final _codeController = TextEditingController();
  final _captchaController = TextEditingController();
  Widget? _captchaImage;
  bool _captchaLoading = false;
  bool _emailLogin = false;
  bool _rememberMe = true;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    if (widget.onLoadCaptcha != null) _refreshCaptcha();
  }

  Future<void> _refreshCaptcha() async {
    if (_captchaLoading || _loading) return;
    if (widget.onLoadCaptcha == null) {
      showAuthMessage(context, '请接入图片验证码接口');
      return;
    }
    setState(() {
      _captchaLoading = true;
      _captchaImage = null;
      _captchaController.clear();
    });
    try {
      final image = await widget.onLoadCaptcha!();
      if (mounted) setState(() => _captchaImage = image);
    } catch (error) {
      if (mounted) showAuthMessage(context, '验证码加载失败：$error');
    } finally {
      if (mounted) setState(() => _captchaLoading = false);
    }
  }

  @override
  void dispose() {
    _accountController.dispose();
    _passwordController.dispose();
    _emailController.dispose();
    _codeController.dispose();
    _captchaController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_loading) return;
    FocusScope.of(context).unfocus();
    final account = _emailLogin
        ? _emailController.text.trim()
        : _accountController.text.trim();
    final secret =
        _emailLogin ? _codeController.text.trim() : _passwordController.text;
    if (_emailLogin ? !isAuthEmail(account) : account.isEmpty) {
      showAuthMessage(context, _emailLogin ? '请输入有效的邮箱地址' : '请输入账号');
      return;
    }
    if (secret.isEmpty) {
      showAuthMessage(context, _emailLogin ? '请输入邮箱验证码' : '请输入密码');
      return;
    }
    final captcha = _captchaController.text.trim();
    if (!_emailLogin && (_captchaLoading || captcha.isEmpty)) {
      showAuthMessage(context, _captchaLoading ? '请等待验证码加载完成' : '请输入图片验证码');
      return;
    }
    if (_emailLogin ? widget.onEmailLogin == null : widget.onLogin == null) {
      showAuthMessage(context, '请接入登录接口');
      return;
    }
    setState(() => _loading = true);
    try {
      if (_emailLogin) {
        await widget.onEmailLogin!(account, secret);
      } else {
        await widget.onLogin!(account, secret, captcha);
      }
    } catch (error) {
      if (mounted) showAuthMessage(context, '登录失败：$error');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = authAccent(context);
    final foreground = Theme.of(context).colorScheme.onSurface;
    return AuthPageScaffold(
      title: '欢迎回来',
      footer: Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('还没有账号？',
                style: TextStyle(
                    color: foreground.withValues(alpha: .6), fontSize: 13)),
            TextButton(
                onPressed: _loading
                    ? null
                    : () {
                        if (widget.onRegister != null) {
                          widget.onRegister!();
                        } else {
                          context.push(Routes.registry);
                        }
                      },
                style: TextButton.styleFrom(foregroundColor: accent),
                child: const Text('立即注册',
                    style:
                        TextStyle(fontWeight: FontWeight.w600, fontSize: 13))),
          ]),
      child: AuthCard(children: [
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
              color: accent.withValues(alpha: .06),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: accent.withValues(alpha: .16))),
          child: Row(children: [
            for (final email in [false, true])
              Expanded(
                  child: Semantics(
                selected: _emailLogin == email,
                child: TextButton(
                  style: TextButton.styleFrom(
                      foregroundColor: _emailLogin == email
                          ? accent
                          : foreground.withValues(alpha: .6),
                      backgroundColor: _emailLogin == email
                          ? accent.withValues(alpha: .15)
                          : Colors.transparent,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                      padding: const EdgeInsets.symmetric(vertical: 12)),
                  onPressed: _loading
                      ? null
                      : () {
                          FocusScope.of(context).unfocus();
                          setState(() => _emailLogin = email);
                        },
                  child: Text(email ? '邮箱登录' : '账号登录',
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                ),
              )),
          ]),
        ),
        const SizedBox(height: 12),
        Text(_emailLogin ? '使用邮箱验证码，快捷登录' : '登录账号，开启属于你的精彩体验',
            style: TextStyle(
                fontSize: 12, color: foreground.withValues(alpha: .5))),
        const SizedBox(height: 28),
        // Keep the code field mounted across tab changes so its cooldown persists.
        Offstage(
            offstage: !_emailLogin,
            child: Column(children: [
              AuthField(
                  label: '邮箱',
                  controller: _emailController,
                  placeholder: '请输入邮箱地址',
                  icon: Icons.mail_outline_rounded,
                  enabled: !_loading,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email]),
              AuthEmailCodeField(
                  emailController: _emailController,
                  codeController: _codeController,
                  enabled: !_loading,
                  onSendCode: widget.onSendEmailCode,
                  onSubmitted: (_) => _submit()),
            ])),
        if (!_emailLogin) ...[
          AuthField(
              label: '账号',
              controller: _accountController,
              placeholder: '邮箱 / 手机号 / 用户名',
              icon: Icons.person_outline_rounded,
              enabled: !_loading,
              autofillHints: const [AutofillHints.username]),
          AuthField(
              label: '密码',
              controller: _passwordController,
              placeholder: '请输入密码',
              password: true,
              enabled: !_loading,
              autofillHints: const [AutofillHints.password]),
          AuthField(
              label: '验证码',
              controller: _captchaController,
              placeholder: '请输入图片验证码',
              enabled: !_loading && !_captchaLoading,
              onSubmitted: (_) => _submit(),
              suffix: SizedBox(
                width: 92,
                height: 36,
                child: Tooltip(
                  message: '点击刷新图片验证码',
                  child: TextButton(
                    onPressed:
                        _loading || _captchaLoading ? null : _refreshCaptcha,
                    style: TextButton.styleFrom(
                      foregroundColor: accent,
                      backgroundColor: accent.withValues(alpha: .08),
                      padding: const EdgeInsets.all(2),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                    child: _captchaLoading
                        ? SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: accent))
                        : _captchaImage == null
                            ? const Text('点击加载', style: TextStyle(fontSize: 12))
                            : ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: SizedBox.expand(child: _captchaImage)),
                  ),
                ),
              )),
          Row(children: [
            SizedBox(
                width: 24,
                height: 24,
                child: Checkbox(
                    value: _rememberMe,
                    activeColor: accent,
                    onChanged: _loading
                        ? null
                        : (value) =>
                            setState(() => _rememberMe = value ?? false),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(5)))),
            const SizedBox(width: 8),
            Text('记住我',
                style: TextStyle(
                    fontSize: 12, color: foreground.withValues(alpha: .65))),
            const Spacer(),
            TextButton(
                onPressed: _loading ? null : widget.onForgotPassword,
                style: TextButton.styleFrom(foregroundColor: accent),
                child: const Text('忘记密码？', style: TextStyle(fontSize: 12))),
          ]),
          const SizedBox(height: 20),
        ],
        AuthSubmitButton(label: '登 录', loading: _loading, onPressed: _submit),
      ]),
    );
  }
}
