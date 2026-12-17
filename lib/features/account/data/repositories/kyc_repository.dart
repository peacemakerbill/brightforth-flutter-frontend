import '../../../../core/network/api.dart';

/// API access for this feature. Screens and widgets call this and never build URLs themselves.
class KycRepository {
  static Future<String> uploadKycDocuments(List<int> bytes) =>
      Api.upload('$auth/kyc/documents', bytes);

  static Future<dynamic> postKyc(Object? body, {String? key}) =>
      Api.post('$auth/kyc', body, key: key);
}
