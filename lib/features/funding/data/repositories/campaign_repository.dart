import '../../../../core/network/api.dart';

/// API access for this feature. Screens and widgets call this and never build URLs themselves.
class CampaignRepository {
  static Future<dynamic> getPrivacyExport() =>
      Api.get('$funding/privacy/export');

  static Future<dynamic> getAdminCampaigns() =>
      Api.get('$funding/admin/campaigns');

  static Future<dynamic> postAdminCampaignsDecision(
          Object? campaignId, Object? body,
          {String? key}) =>
      Api.post('$funding/admin/campaigns/$campaignId/decision', body, key: key);

  static Future<dynamic> getAdminCampaignsByStatus(String status) =>
      Api.get('$funding/admin/campaigns?status=$status');

  static Future<dynamic> postAdminCampaignsRefund(Object? campaignId) =>
      Api.post('$funding/admin/campaigns/$campaignId/refund', {});

  static Future<dynamic> getAdminCampaigns2() =>
      Api.get('$funding/admin/campaigns?status=FUNDED');

  static Future<dynamic> postAdminCampaignsMilestonesRelease(
          Object? campaignId, Object? milestoneId, Object? body,
          {String? key}) =>
      Api.post(
          '$funding/admin/campaigns/$campaignId/milestones/$milestoneId/release',
          body,
          key: key);

  static Future<dynamic> getStuckContributions() =>
      Api.get('$funding/admin/contributions/stuck');

  static Future<dynamic> resolveContribution(Object? id) =>
      Api.post('$funding/admin/contributions/resolve', {'id': id});

  static Future<dynamic> postCampaigns(Object? body, {String? key}) =>
      Api.post('$funding/campaigns', body, key: key);

  static Future<dynamic> postCampaignsContributions(
          Object? campaignId, Object? body,
          {String? key}) =>
      Api.post('$funding/campaigns/$campaignId/contributions', body, key: key);

  static Future<dynamic> getCampaigns(Object? suffix) =>
      Api.get('$funding/campaigns$suffix');

  static Future<dynamic> getCampaignById(Object? id) =>
      Api.get('$funding/campaigns/$id');

  static Future<dynamic> postCampaignsMilestonesEvidence(
          Object? campaignId, Object? milestoneId, Object? body,
          {String? key}) =>
      Api.post(
          '$funding/campaigns/$campaignId/milestones/$milestoneId/evidence',
          body,
          key: key);
}
