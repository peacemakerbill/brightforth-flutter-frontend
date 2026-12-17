import '../services/api.dart';

/// Every request the views make for this feature. Views call these and never build URLs themselves.
class KycController {
  static Future<String> uploadKycDocuments(List<int> bytes) =>
      Api.upload('$auth/kyc/documents', bytes);

  static Future<dynamic> postKyc(Object? body, {String? key}) =>
      Api.post('$auth/kyc', body, key: key);
}
