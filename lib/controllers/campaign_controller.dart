import '../services/api.dart';

/// Every request the views make for this feature. Views call these and never build URLs themselves.
class CampaignController {
  static Future<dynamic> getPrivacyExport() =>
      Api.get('$funding/privacy/export');

  static Future<dynamic> getAdminCampaigns() =>
      Api.get('$funding/admin/campaigns');

  static Future<dynamic> postAdminCampaignsDecision(
          Object? campaignId, Object? body,
          {String? key}) =>
      Api.post('$funding/admin/campaigns/$campaignId/decision', body, key: key);

  static Future<dynamic> getAdminCampaigns2() =>
      Api.get('$funding/admin/campaigns?status=FUNDED');

  static Future<dynamic> postAdminCampaignsMilestonesRelease(
          Object? campaignId, Object? milestoneId, Object? body,
          {String? key}) =>
      Api.post(
          '$funding/admin/campaigns/$campaignId/milestones/$milestoneId/release',
          body,
          key: key);

  static Future<dynamic> postCampaigns(Object? body, {String? key}) =>
      Api.post('$funding/campaigns', body, key: key);

  static Future<dynamic> postCampaignsContributions(
          Object? campaignId, Object? body,
          {String? key}) =>
      Api.post('$funding/campaigns/$campaignId/contributions', body, key: key);

  static Future<dynamic> getCampaigns(Object? suffix) =>
      Api.get('$funding/campaigns$suffix');

  static Future<dynamic> postCampaignsMilestonesEvidence(
          Object? campaignId, Object? milestoneId, Object? body,
          {String? key}) =>
      Api.post(
          '$funding/campaigns/$campaignId/milestones/$milestoneId/evidence',
          body,
          key: key);
}
