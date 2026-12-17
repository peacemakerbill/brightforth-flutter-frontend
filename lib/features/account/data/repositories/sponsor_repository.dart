import '../../../../core/network/api.dart';

/// API access for this feature. Screens and widgets call this and never build URLs themselves.
class SponsorRepository {
  static Future<dynamic> postSponsorApplications(Object? body, {String? key}) =>
      Api.post('$auth/sponsor-applications', body, key: key);
}
