import '../services/api.dart';

/// Every request the views make for this feature. Views call these and never build URLs themselves.
class AiController {
  static Future<dynamic> postCampaignCoach(Object? body, {String? key}) =>
      Api.post('$ai/ai/campaign-coach', body, key: key);

  static Future<dynamic> getPrivacyExport() => Api.get('$ai/privacy/export');
}
