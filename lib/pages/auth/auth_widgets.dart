import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:oktoast/oktoast.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:transientmobile/components/common/iconBtn.dart';
import 'package:transientmobile/utils/getDevice.dart';

import '../../api/index.dart' show ApiRequestException;
import '../../extensions/assetsImage.dart';
import '../../styles/app_glass.dart';
import '../../styles/custom.dart';

Color authAccent(BuildContext context) =>
    Theme.of(context).extension<CustomColors>()?.pc ??
    Theme.of(context).colorScheme.primary;

bool isAuthEmail(String value) =>
    RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value);

class AuthPageScaffold extends StatelessWidget {
  const AuthPageScaffold(
      {super.key,
      required this.title,
      required this.child,
      required this.footer});

  final String title;
  final Widget child;
  final Widget footer;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = authAccent(context);
    final foreground = theme.colorScheme.onSurface;
    return Scaffold(
      /*extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: const BackIcon(),
      ),*/
      backgroundColor: theme.scaffoldBackgroundColor,
      body: Stack(children: [
        Positioned.fill(
            child: DecoratedBox(
                decoration: BoxDecoration(
          gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color.alphaBlend(accent.withValues(alpha: .07),
                    theme.scaffoldBackgroundColor),
                theme.scaffoldBackgroundColor,
                Color.alphaBlend(accent.withValues(alpha: .04),
                    theme.scaffoldBackgroundColor),
              ]),
        ))),
        Positioned(
            top: -100, right: -100, child: _GlowOrb(color: accent, size: 280)),
        Positioned(
            bottom: -100,
            left: -120,
            child: _GlowOrb(color: accent, size: 300)),
        SafeArea(child: LayoutBuilder(builder: (context, constraints) {
          return SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                  minHeight:
                      (constraints.maxHeight - 56).clamp(0.0, double.infinity)),
              child: Center(
                  child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Image.asset('icon'.imgStr(), width: 76, height: 76),
                      const SizedBox(height: 16),
                      Text('Transient',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              color: foreground,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 4)),
                      const SizedBox(height: 28),
                      Text(title,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              color: foreground,
                              fontSize: 32,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1)),
                      const SizedBox(height: 32),
                      child,
                      const SizedBox(height: 24),
                      footer,
                      const SizedBox(height: 28),
                      Text('© 2026 TRANSIENT. Power by xczcdjx.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              color: foreground.withValues(alpha: .4),
                              fontSize: 10,
                              letterSpacing: 1.5)),
                    ]),
              )),
            ),
          );
        })),
        if (isDesktop)
          const Positioned(
            left: 10,
            top: 10,
            child: BackIcon(),
          ),
      ]),
    );
  }
}

class AuthCard extends StatelessWidget {
  const AuthCard({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = authAccent(context);
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Color.alphaBlend(accent.withValues(alpha: .04),
            scheme.surface.withValues(alpha: .8)),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: accent.withValues(alpha: .2)),
        boxShadow: [
          BoxShadow(
              color: accent.withValues(alpha: .06),
              blurRadius: 40,
              offset: const Offset(0, 20))
        ],
      ),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    );
  }
}

class AuthField extends StatelessWidget {
  const AuthField(
      {super.key,
      required this.label,
      required this.controller,
      required this.placeholder,
      this.icon,
      this.password = false,
      this.enabled = true,
      this.keyboardType,
      this.onSubmitted,
      this.autofillHints = const [],
      this.suffix,
      this.validator,
      this.fieldKey});

  final String label;
  final TextEditingController controller;
  final String placeholder;
  final IconData? icon;
  final bool password;
  final bool enabled;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onSubmitted;
  final Iterable<String> autofillHints;
  final Widget? suffix;
  final FormFieldValidator<String>? validator;
  final GlobalKey<FormFieldState<String>>? fieldKey;

  @override
  Widget build(BuildContext context) {
    final foreground = Theme.of(context).colorScheme.onSurface;
    final accent = authAccent(context);
    final style = TextStyle(color: foreground, fontSize: 14);
    final hintStyle =
        TextStyle(color: foreground.withValues(alpha: .45), fontSize: 14);
    const shape = LiquidRoundedSuperellipse(borderRadius: 16);
    return FormField<String>(
      key: fieldKey,
      initialValue: controller.text,
      validator: (_) => validator?.call(controller.text),
      autovalidateMode: AutovalidateMode.onUserInteraction,
      builder: (field) => Padding(
        padding: const EdgeInsets.only(bottom: 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label,
              style: TextStyle(
                  color: foreground.withValues(alpha: .75),
                  fontSize: 13,
                  fontWeight: FontWeight.w500)),
          const SizedBox(height: 10),
          if (password)
            GlassPasswordField(
                controller: controller,
                onChanged: field.didChange,
                placeholder: placeholder,
                enabled: enabled,
                autofillHints: autofillHints,
                textInputAction: onSubmitted == null
                    ? TextInputAction.next
                    : TextInputAction.done,
                onSubmitted: onSubmitted,
                textStyle: style,
                placeholderStyle: hintStyle,
                color: accent.withValues(alpha: .08),
                glowColor: accent,
                shape: shape,
                useOwnLayer: true,
                quality: AppGlass.quality,
                showPasswordSemanticLabel: '显示密码',
                hidePasswordSemanticLabel: '隐藏密码',
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 15))
          else
            GlassTextField(
                controller: controller,
                onChanged: field.didChange,
                placeholder: placeholder,
                enabled: enabled,
                keyboardType: keyboardType,
                autofillHints: autofillHints,
                textInputAction: onSubmitted == null
                    ? TextInputAction.next
                    : TextInputAction.done,
                onSubmitted: onSubmitted,
                autocorrect: false,
                prefixIcon: icon == null
                    ? null
                    : Icon(icon,
                        color: foreground.withValues(alpha: .6), size: 20),
                suffixIcon: suffix,
                iconSpacing: 8,
                textStyle: style,
                placeholderStyle: hintStyle,
                height: 56,
                color: accent.withValues(alpha: .08),
                glowColor: accent,
                shape: shape,
                useOwnLayer: true,
                quality: AppGlass.quality),
          if (field.hasError) ...[
            const SizedBox(height: 6),
            Semantics(
              liveRegion: true,
              child: Text(field.errorText!,
                  style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                      fontSize: 12,
                      height: 1.4)),
            ),
          ],
        ]),
      ),
    );
  }
}

class AuthSubmitButton extends StatelessWidget {
  const AuthSubmitButton(
      {super.key,
      required this.label,
      required this.loading,
      required this.onPressed});

  final String label;
  final bool loading;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final accent = authAccent(context);
    final foreground =
        ThemeData.estimateBrightnessForColor(accent) == Brightness.dark
            ? Colors.white
            : const Color(0xFF18202D);
    return GlassButton.custom(
      onTap: onPressed,
      enabled: !loading,
      width: double.infinity,
      height: 56,
      useOwnLayer: true,
      quality: AppGlass.quality,
      shape: const LiquidRoundedSuperellipse(borderRadius: 18),
      style: GlassButtonStyle.prominent,
      tintColor: accent,
      glowColor: accent,
      child: loading
          ? SizedBox(
              width: 22,
              height: 22,
              child:
                  CircularProgressIndicator(strokeWidth: 2, color: foreground))
          : Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text(label,
                  style: TextStyle(
                      color: foreground,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 3)),
              const SizedBox(width: 12),
              Icon(Icons.arrow_forward_rounded, color: foreground, size: 20),
            ]),
    );
  }
}

/// The caller supplies delivery logic; success and rate limits start a cooldown.
class AuthEmailCodeField extends StatefulWidget {
  const AuthEmailCodeField(
      {super.key,
      required this.emailController,
      required this.codeController,
      required this.validateEmail,
      this.validator,
      this.onSendCode,
      this.enabled = true,
      this.onError,
      this.onSubmitted});

  final TextEditingController emailController;
  final TextEditingController codeController;
  final bool Function() validateEmail;
  final FormFieldValidator<String>? validator;
  final Future<void> Function(String email)? onSendCode;
  final bool enabled;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onError;

  @override
  State<AuthEmailCodeField> createState() => _AuthEmailCodeFieldState();
}

class _AuthEmailCodeFieldState extends State<AuthEmailCodeField> {
  Timer? _timer;
  DateTime? _retryAt;
  int _remaining = 0;
  bool _sending = false;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startCountDown(int seconds) {
    _timer?.cancel();
    _retryAt = DateTime.now().add(Duration(seconds: seconds));
    setState(() => _remaining = seconds);
    if (seconds <= 0) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final remaining =
          (_retryAt!.difference(DateTime.now()).inMilliseconds / 1000).ceil();
      setState(() => _remaining = remaining.clamp(0, seconds));
      if (_remaining == 0) timer.cancel();
    });
  }

  Future<void> _send() async {
    if (_sending || _remaining > 0 || !widget.enabled) return;
    final email = widget.emailController.text.trim();
    if (!widget.validateEmail()) return;
    if (widget.onSendCode == null) {
      showToast('请接入发送验证码接口');
      return;
    }
    setState(() => _sending = true);
    try {
      await widget.onSendCode!(email);
      if (!mounted) return;
      _startCountDown(120);
      showToast('验证码已发送，请查收邮箱');
    } on ApiRequestException catch (error) {
      if (!mounted) return;
      if (error.statusCode == 429 || error.businessCode == 429) {
        _startCountDown(error.retryAfter ?? 120);
      }
      widget.onError?.call();
      showToast(error.message);
    } catch (error) {
      if (mounted) showToast('验证码发送失败：$error');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => AuthField(
        label: '邮箱验证码',
        controller: widget.codeController,
        validator: widget.validator,
        placeholder: '请输入验证码',
        keyboardType: TextInputType.number,
        enabled: widget.enabled,
        autofillHints: const [AutofillHints.oneTimeCode],
        onSubmitted: widget.onSubmitted,
        suffix: TextButton(
          style: TextButton.styleFrom(
              foregroundColor: authAccent(context),
              padding: const EdgeInsets.symmetric(horizontal: 4),
              minimumSize: const Size(0, 44),
              textStyle: const TextStyle(fontSize: 12)),
          onPressed:
              !widget.enabled || _sending || _remaining > 0 ? null : _send,
          child: Text(_sending
              ? '发送中…'
              : _remaining > 0
                  ? '${_remaining}s 后重发'
                  : '发送验证码'),
        ),
      );
}

class _GlowOrb extends StatelessWidget {
  const _GlowOrb({required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => IgnorePointer(
          child: ImageFiltered(
        imageFilter: ImageFilter.blur(sigmaX: 65, sigmaY: 65),
        child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
                shape: BoxShape.circle, color: color.withValues(alpha: .22))),
      ));
}
