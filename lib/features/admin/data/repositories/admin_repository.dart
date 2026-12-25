import '../../../../core/network/api.dart';

/// API access for this feature. Screens and widgets call this and never build URLs themselves.
class AdminRepository {
  static Future<dynamic> getAdminKycFilesById(Object? kycId, Object? fileId) =>
      Api.get('$auth/admin/kyc/$kycId/files/$fileId');

  static Future<dynamic> getAdminKyc() => Api.get('$auth/admin/kyc');

  static Future<dynamic> postAdminKycDecision(Object? kycId, Object? body,
          {String? key}) =>
      Api.post('$auth/admin/kyc/$kycId/decision', body, key: key);

  static Future<dynamic> getAdminSponsors() => Api.get('$auth/admin/sponsors');

  static Future<dynamic> postAdminSponsorsDecision(
          Object? sponsorId, Object? body,
          {String? key}) =>
      Api.post('$auth/admin/sponsors/$sponsorId/decision', body, key: key);

  static Future<dynamic> getAdminStats() => Api.get('$auth/admin/stats');

  static Future<dynamic> getAdminAudit() => Api.get('$auth/admin/audit');

  static Future<dynamic> getAdminUsers(Object? query) =>
      Api.get('$auth/admin/users?$query');

  static Future<dynamic> getAdminUsersById(Object? userId) =>
      Api.get('$auth/admin/users/$userId');

  static Future<dynamic> postAdminUsers(Object? body, {String? key}) =>
      Api.post('$auth/admin/users', body, key: key);

  static Future<dynamic> putAdminUsersById(Object? userId, [Object? body]) =>
      Api.put('$auth/admin/users/$userId', body);

  static Future<dynamic> putAdminUsersRole(Object? userId, [Object? body]) =>
      Api.put('$auth/admin/users/$userId/role', body);

  static Future<dynamic> putAdminUsersStatus(Object? userId, [Object? body]) =>
      Api.put('$auth/admin/users/$userId/status', body);

  static Future<dynamic> putAdminUsersVerification(Object? userId,
          [Object? body]) =>
      Api.put('$auth/admin/users/$userId/verification', body);

  static Future<dynamic> putAdminUsersPassword(Object? userId,
          [Object? body]) =>
      Api.put('$auth/admin/users/$userId/password', body);

  static Future<dynamic> postAdminUsersPasswordReset(
          Object? userId, Object? body,
          {String? key}) =>
      Api.post('$auth/admin/users/$userId/password-reset', body, key: key);

  static Future<dynamic> postAdminUsersLogout(Object? userId, Object? body,
          {String? key}) =>
      Api.post('$auth/admin/users/$userId/logout', body, key: key);

  static Future<dynamic> deleteAdminUsers2fa(Object? userId) =>
      Api.delete('$auth/admin/users/$userId/2fa');

  static Future<dynamic> putAdminUsersOtpChannel(Object? userId,
          [Object? body]) =>
      Api.put('$auth/admin/users/$userId/otp-channel', body);

  static Future<dynamic> deleteAdminUsersById(Object? userId) =>
      Api.delete('$auth/admin/users/$userId');

  static Future<dynamic> getAdminSettings() => Api.get('$auth/admin/settings');

  static Future<dynamic> putAdminSettingsById(Object? settingId,
          [Object? body]) =>
      Api.put('$auth/admin/settings/$settingId', body);
}
