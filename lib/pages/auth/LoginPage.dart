import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/svg.dart';
import 'package:go_router/go_router.dart';
import 'package:oktoast/oktoast.dart';
import 'package:transientmobile/models/router/LoginPageEntity.dart';
import 'package:transientmobile/router/RouterParams.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:transientmobile/models/req/auth_login_entity.dart';

import '../../api/index.dart' show ApiRequestException;
import '../../router/routes.dart';
import '../../store/index.dart';
import 'authService.dart' show AuthService;
import 'auth_widgets.dart';
import '../webview/LinkWebviewPage.dart';

class LoginPage extends ConsumerStatefulWidget {
  LoginPage({super.key, this.info});

  LoginPageEntity? info;

  /*final Future<void> Function(String account, String password, String code)?
      onLogin;*/

  /// Return the captcha image widget (for example Image.memory or SvgPicture).
  /// Called on entry and whenever the user taps the captcha to refresh it.

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailFieldKey = GlobalKey<FormFieldState<String>>();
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
  String? captchaKey;

  @override
  void initState() {
    super.initState();
    _refreshCaptcha();
    final info = widget.info;
    if (info != null) {
      _accountController.text = info.username ?? "";
      _passwordController.text = info.password ?? "";
      _emailController.text = info.email ?? "";
    }
  }

  Future<void> _refreshCaptcha() async {
    if (_captchaLoading || _loading) return;
    setState(() {
      _captchaLoading = true;
      _captchaImage = null;
      captchaKey = null;
      _captchaController.clear();
    });
    try {
      final (k, v) = await AuthService.onLoadCaptcha();

      if (mounted) {
        setState(() {
          _captchaImage = SvgPicture.string(v, fit: BoxFit.contain);
          captchaKey = k;
        });
      }
    } on ApiRequestException catch (error) {
      if (mounted) showToast(error.message);
    } catch (error) {
      if (mounted) showToast('验证码加载失败：$error');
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
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final captcha = _captchaController.text.trim();
    setState(() => _loading = true);
    try {
      final userStore = ref.read(userProvider.notifier);
      AuthLoginEntity res;
      if (_emailLogin) {
        res = await AuthService.onEmailLogin(account, secret);
      } else {
        res = await AuthService.onLogin(account, secret, captcha,
            captchaKey: captchaKey ?? '');
      }
      if (!mounted) return;
      if (res.link != null && res.link!.isNotEmpty) {
        await _handleDeviceLimit(res.link!);
        return;
      }
      final rawToken = res.token;
      if (rawToken == null || rawToken.isEmpty) {
        throw const ApiRequestException(message: '登录响应缺少 token');
      }
      await userStore.setToken('${res.type ?? 'Bearer '}$rawToken');
      await userStore.info();
      if (!mounted) return;
      showToast('登录成功');
      if (context.canPop()) {
        context.pop();
      } else {
        context.go(Routes.home);
      }
    } on ApiRequestException catch (error) {
      AuthService.onLoadCaptcha();
      if (mounted) showToast(error.message);
    } catch (error) {
      if (mounted) showToast('登录失败：$error');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _handleDeviceLimit(String link) async {
    final uri = Uri.tryParse(link);
    if (uri == null ||
        uri.host.isEmpty ||
        (uri.scheme != 'http' && uri.scheme != 'https')) {
      throw const ApiRequestException(message: '设备管理链接无效');
    }
    final desktop = kIsWeb ||
        {
          TargetPlatform.windows,
          TargetPlatform.macOS,
          TargetPlatform.linux,
        }.contains(defaultTargetPlatform);
    if (desktop) {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened) {
        throw const ApiRequestException(message: '无法打开浏览器，请重试');
      }
      if (mounted) showToast('请在网页处理完成后重新登录');
    } else {
      // context.push("${Routes.linkWebview}?link=$link");
      context.pushWithQuery(Routes.linkWebview,
          {RouterParams.link: link, RouterParams.title: "'登录设备管理'"});
    }
    if (!mounted) return;
    if (!_emailLogin) {
      setState(() => _loading = false);
      await _refreshCaptcha();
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
                        context.push(Routes.registry);
                      },
                style: TextButton.styleFrom(foregroundColor: accent),
                child: const Text('立即注册',
                    style:
                        TextStyle(fontWeight: FontWeight.w600, fontSize: 13))),
          ]),
      child: Form(
        key: _formKey,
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
                    fieldKey: _emailFieldKey,
                    validator: _emailLogin
                        ? (value) =>
                            isAuthEmail(value!.trim()) ? null : '请输入有效的邮箱地址'
                        : null,
                    controller: _emailController,
                    placeholder: '请输入邮箱地址',
                    icon: Icons.mail_outline_rounded,
                    enabled: !_loading,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email]),
                AuthEmailCodeField(
                    emailController: _emailController,
                    codeController: _codeController,
                    validateEmail: () =>
                        _emailFieldKey.currentState?.validate() ?? false,
                    validator: _emailLogin
                        ? (value) => value!.trim().isEmpty ? '请输入邮箱验证码' : null
                        : null,
                    enabled: !_loading,
                    onError: () {
                      _emailController.clear();
                    },
                    onSendCode: AuthService.onSendEmailCode,
                    onSubmitted: (_) => _submit()),
              ])),
          if (!_emailLogin) ...[
            AuthField(
                label: '账号',
                validator: (value) => value!.trim().isEmpty ? '请输入账号' : null,
                controller: _accountController,
                placeholder: '邮箱 / 手机号 / 用户名',
                icon: Icons.person_outline_rounded,
                enabled: !_loading,
                autofillHints: const [AutofillHints.username]),
            AuthField(
                label: '密码',
                validator: (value) => value!.isEmpty ? '请输入密码' : null,
                controller: _passwordController,
                placeholder: '请输入密码',
                password: true,
                enabled: !_loading,
                autofillHints: const [AutofillHints.password]),
            AuthField(
                label: '验证码',
                validator: (value) => _captchaLoading
                    ? '请等待验证码加载完成'
                    : value!.trim().isEmpty
                        ? '请输入图片验证码'
                        : null,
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
                              ? const Text('点击加载',
                                  style: TextStyle(fontSize: 12))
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
                  onPressed: _loading
                      ? null
                      : () {
                          // AuthService.onForgotPassword(email);
                        },
                  style: TextButton.styleFrom(foregroundColor: accent),
                  child: const Text('忘记密码？', style: TextStyle(fontSize: 12))),
            ]),
            const SizedBox(height: 20),
          ],
          AuthSubmitButton(label: '登 录', loading: _loading, onPressed: _submit),
        ]),
      ),
    );
  }
}
