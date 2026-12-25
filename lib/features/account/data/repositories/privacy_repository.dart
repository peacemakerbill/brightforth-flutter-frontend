import '../../../../core/network/api.dart';

/// API access for this feature. Screens and widgets call this and never build URLs themselves.
class PrivacyRepository {
  static Future<dynamic> getPrivacyExport() => Api.get('$auth/privacy/export');

  /// What the M-Pesa name lookup service keeps about the person.
  static Future<dynamic> getLookupExport() =>
      Api.get('$hakikisha/privacy/export');

  static Future<dynamic> postPrivacyDeletion(Object? body, {String? key}) =>
      Api.post('$auth/privacy/deletion', body, key: key);

  static Future<dynamic> deletePrivacyDeletion() =>
      Api.delete('$auth/privacy/deletion');
}
