import '../services/api.dart';

/// Every request the views make for this feature. Views call these and never build URLs themselves.
class SponsorController {
  static Future<dynamic> postSponsorApplications(Object? body, {String? key}) =>
      Api.post('$auth/sponsor-applications', body, key: key);
}
