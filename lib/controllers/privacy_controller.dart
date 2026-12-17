import '../services/api.dart';

/// Every request the views make for this feature. Views call these and never build URLs themselves.
class PrivacyController {
  static Future<dynamic> getPrivacyExport() => Api.get('$auth/privacy/export');

  static Future<dynamic> postPrivacyDeletion(Object? body, {String? key}) =>
      Api.post('$auth/privacy/deletion', body, key: key);

  static Future<dynamic> deletePrivacyDeletion() =>
      Api.delete('$auth/privacy/deletion');
}
