import 'package:dio/dio.dart';
import 'package:transientmobile/api/index.dart';
import 'package:transientmobile/models/comModels.dart';
import 'package:transientmobile/models/req/auth_login_entity.dart';

import 'captcha_svg.dart';

class AuthService {
  AuthService._();

  static final _api = Http();

  static Future<(String, String)> onLoadCaptcha() async {
    final result = await _api.safeGet<String>(
      UserU.code,
      options: Options(responseType: ResponseType.plain),
    );
    if (!result.ok) {
      throw ApiRequestException(
        message: result.error ?? '验证码加载失败',
        statusCode: result.statusCode,
        businessCode: result.businessCode,
        retryAfter: result.retryAfter,
        type: result.f,
      );
    }
    final svg = result.success?.data;
    final key = result.success?.headers.value('cookieCode');
    if (svg == null || svg.isEmpty || key == null || key.isEmpty) {
      throw const ApiRequestException(message: '验证码加载失败');
    }
    return (key, normalizeCaptchaSvg(svg));
  }

  /// [captchaKey] is cookieCode from the most recent captcha response.
  static Future<AuthLoginEntity> onLogin(
    String account,
    String password,
    String code, {
    required String captchaKey,
  }) async {
    if (captchaKey.isEmpty) {
      throw const ApiRequestException(message: '请先加载图片验证码');
    }
    final r = await _api.safePostJson<BaseRes<AuthLoginEntity>>(UserU.login,
        data: {
          'username': account.trim(),
          'password': password,
          'code': code.trim(),
          'Tcode': captchaKey,
        },
        fromJson: BaseRes.decoder(AuthLoginEntity.fromJson));
    return r.unwrap();
  }

  static Future<AuthLoginEntity> onEmailLogin(String email, String code) async {
    final r =
        await _api.safePostJson<BaseRes<AuthLoginEntity>>(UserU.loginByEmail,
            data: {
              'email': email.trim(),
              'code': code.trim(),
            },
            fromJson: BaseRes.decoder(AuthLoginEntity.fromJson));
    return r.unwrap();
  }

  /// Send a code for email login (not registration).
  static Future<String> onSendEmailCode(String email) =>
      _postMessage(UserU.sendLoginCode, {'email': email.trim()});

  static Future<String> onSendRegisterEmailCode(String email) =>
      _postMessage(UserU.registerCode, {'email': email.trim()});

  static Future<String> onRegister(Map<String,dynamic> data) =>
      _postMessage(UserU.register, data);

  static Future<String> onForgotPassword(String email) =>
      _postMessage(UserU.retrievePass, {'email': email.trim()});

  /// These endpoints return a message and may omit response data.
  static Future<String> _postMessage(
      String path, Map<String, dynamic> data) async {
    final result = await _api.safePostJson<BaseRes<void>>(
      path,
      data: data,
      fromJson: BaseRes.voidDecoder,
    );
    result.unwrap();
    final message = result.message;
    return message == null || message.trim().isEmpty ? '操作成功' : message;
  }
}
