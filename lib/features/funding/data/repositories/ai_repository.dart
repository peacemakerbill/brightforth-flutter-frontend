import '../../../../core/network/api.dart';

/// API access for this feature. Screens and widgets call this and never build URLs themselves.
class AiRepository {
  static Future<dynamic> postCampaignCoach(Object? body, {String? key}) =>
      Api.post('$ai/ai/campaign-coach', body, key: key);

  static Future<dynamic> getPrivacyExport() => Api.get('$ai/privacy/export');
}
