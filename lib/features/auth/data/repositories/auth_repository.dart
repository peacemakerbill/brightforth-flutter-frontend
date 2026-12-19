import '../../../../core/network/api.dart';

/// API access for this feature. Screens and widgets call this and never build URLs themselves.
class AuthRepository {
  static Future<dynamic> postRegister(Object? body) =>
      Api.postPublic('$auth/auth/register', body);

  static Future<dynamic> putSecurityPush([Object? body]) =>
      Api.put('$auth/auth/security/push', body);

  static Future<dynamic> postActivationResend(Object? body) =>
      Api.postPublic('$auth/auth/activation/resend', body);

  static Future<dynamic> postPasswordForgot(Object? body) =>
      Api.postPublic('$auth/auth/password/forgot', body);

  static Future<dynamic> postPasswordReset(Object? body) =>
      Api.postPublic('$auth/auth/password/reset', body);

  static Future<dynamic> postPasswordChange(Object? body, {String? key}) =>
      Api.post('$auth/auth/password/change', body, key: key);

  static Future<dynamic> postLoginPrompt(Object? body) =>
      Api.postPublic('$auth/auth/login/prompt', body);

  static Future<dynamic> getSocialProviders() =>
      Api.get('$auth/auth/social/providers');

  static Future<dynamic> postSocialFinish(Object? body) =>
      Api.postPublic('$auth/auth/social/finish', body);

  static Future<dynamic> getMe() => Api.get('$auth/auth/me');

  static Future<dynamic> putSecurity([Object? body]) =>
      Api.put('$auth/auth/security', body);

  static Future<dynamic> putMe([Object? body]) =>
      Api.put('$auth/auth/me', body);

  static Future<dynamic> getVisibility() => Api.get('$auth/auth/visibility');

  static Future<dynamic> putVisibility(Object? body) =>
      Api.put('$auth/auth/visibility', body);

  static Future<dynamic> getPerson(Object? id) =>
      Api.get('$auth/auth/people/$id');

  static Future<dynamic> getUsernameCheck(String name) => Api.get(
      '$auth/auth/username/check?name=${Uri.encodeQueryComponent(name)}');

  static Future<dynamic> putUsername(Object? body) =>
      Api.put('$auth/auth/username', body);

  static Future<dynamic> postSecurityVerifySend(Object? verifyId, Object? body,
          {String? key}) =>
      Api.post('$auth/auth/security/verify/$verifyId/send', body, key: key);

  static Future<dynamic> postSecurityVerifyConfirm(
          Object? verifyId, Object? body,
          {String? key}) =>
      Api.post('$auth/auth/security/verify/$verifyId/confirm', body, key: key);

  static Future<dynamic> postSecurity2faSetup(Object? body, {String? key}) =>
      Api.post('$auth/auth/security/2fa/setup', body, key: key);

  static Future<dynamic> postSecurity2faEnable(Object? body, {String? key}) =>
      Api.post('$auth/auth/security/2fa/enable', body, key: key);

  static Future<dynamic> postSecurity2faDisable(Object? body, {String? key}) =>
      Api.post('$auth/auth/security/2fa/disable', body, key: key);

  static Future<dynamic> postSecurityConfirm(Object? body, {String? key}) =>
      Api.post('$auth/auth/security/confirm', body, key: key);

  static Future<dynamic> getSecuritySessions() =>
      Api.get('$auth/auth/security/sessions');

  static Future<dynamic> deleteSecuritySessionsById(Object? sessionId) =>
      Api.delete('$auth/auth/security/sessions/$sessionId');

  static Future<dynamic> postSecurityEmailStart(Object? body, {String? key}) =>
      Api.post('$auth/auth/security/email/start', body, key: key);

  static Future<dynamic> postSecurityEmailConfirm(Object? body,
          {String? key}) =>
      Api.post('$auth/auth/security/email/confirm', body, key: key);

  static Future<dynamic> getSecurityActivity() =>
      Api.get('$auth/auth/security/activity');

  static Future<dynamic> getSecurityPrompts() =>
      Api.get('$auth/auth/security/prompts');

  static Future<dynamic> postSecurityPromptsById(Object? promptId, Object? body,
          {String? key}) =>
      Api.post('$auth/auth/security/prompts/$promptId', body, key: key);
}
