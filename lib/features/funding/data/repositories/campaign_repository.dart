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

  static Future<dynamic> postCampaignsDrafts(Object? body) =>
      Api.post('$funding/campaigns/drafts', body);

  static Future<dynamic> putCampaignsDraft(Object? id, Object? body) =>
      Api.put('$funding/campaigns/$id/draft', body);

  static Future<dynamic> postCampaignsSubmit(Object? id) =>
      Api.post('$funding/campaigns/$id/submit', {});

  static Future<dynamic> deleteCampaign(Object? id) =>
      Api.delete('$funding/campaigns/$id');

  static Future<dynamic> getCampaignDocuments(Object? id) =>
      Api.get('$funding/campaigns/$id/documents');

  static Future<dynamic> uploadCampaignDocument(Object? id, List<int> bytes,
          {required String title,
          required String kind,
          required bool shared}) =>
      Api.uploadJson(
          '$funding/campaigns/$id/documents?title=${Uri.encodeQueryComponent(title)}&kind=$kind&shared=$shared',
          bytes);

  static Future<dynamic> deleteCampaignDocument(Object? id, Object? docId) =>
      Api.delete('$funding/campaigns/$id/documents/$docId');

  static Future<dynamic> putCampaignDocumentShared(
          Object? id, Object? docId, bool shared) =>
      Api.put(
          '$funding/campaigns/$id/documents/$docId/shared', {'shared': shared});

  static Future<dynamic> getCampaignDocumentLink(Object? id, Object? docId) =>
      Api.get('$funding/campaigns/$id/documents/$docId/link');

  static Future<dynamic> postAdminCampaignDocumentReview(
          Object? id, Object? docId, Object? body) =>
      Api.post('$funding/admin/campaigns/$id/documents/$docId/review', body);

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
