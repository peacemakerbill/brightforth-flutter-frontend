import '../../../../core/network/api.dart';

/// API access for this feature. Screens and widgets call this and never build URLs themselves.
class SocialRepository {
  static Future<dynamic> putProfilesMe([Object? body]) =>
      Api.put('$social/profiles/me', body);

  static Future<dynamic> getPrivacyExport() =>
      Api.get('$social/privacy/export');

  static Future<dynamic> getAdminReports() => Api.get('$social/admin/reports');

  static Future<dynamic> deleteAdminPostsById(Object? postId) =>
      Api.delete('$social/admin/posts/$postId');

  static Future<dynamic> deleteAdminReportsById(Object? reportId) =>
      Api.delete('$social/admin/reports/$reportId');

  static Future<dynamic> getPostsComments(Object? postId) =>
      Api.get('$social/posts/$postId/comments');

  static Future<dynamic> postPostsComments(Object? postId, Object? body,
          {String? key}) =>
      Api.post('$social/posts/$postId/comments', body, key: key);

  static Future<dynamic> getFeed([int page = 0, String scope = 'all']) =>
      Api.get('$social/feed?page=$page&scope=$scope');

  static Future<dynamic> getUsersPosts(Object? userId, int page) =>
      Api.get('$social/users/$userId/posts?page=$page');

  static Future<dynamic> putPostsById(Object? postId, Object? body) =>
      Api.put('$social/posts/$postId', body);

  static Future<dynamic> deletePostsById(Object? postId) =>
      Api.delete('$social/posts/$postId');

  static Future<dynamic> deletePostsCommentsById(
          Object? postId, Object? commentId) =>
      Api.delete('$social/posts/$postId/comments/$commentId');

  static Future<dynamic> getProfilesById(Object? userId) =>
      Api.get('$social/profiles/$userId');

  static Future<dynamic> getFollowsStatus(Object? userId) =>
      Api.get('$social/follows/$userId/status');

  static Future<dynamic> deleteFollowsById(Object? userId) =>
      Api.delete('$social/follows/$userId');

  static Future<dynamic> getReviewsById(Object? userId) =>
      Api.get('$social/reviews/$userId');

  static Future<dynamic> postReviewsById(Object? userId, Object? body,
          {String? key}) =>
      Api.post('$social/reviews/$userId', body, key: key);

  static Future<dynamic> postPosts(Object? body, {String? key}) =>
      Api.post('$social/posts', body, key: key);

  static Future<dynamic> deletePostsLike(Object? postId) =>
      Api.delete('$social/posts/$postId/like');

  static Future<dynamic> putPostsLike(Object? postId, [Object? body]) =>
      Api.put('$social/posts/$postId/like', body);

  static Future<dynamic> putFollowsById(Object? followId, [Object? body]) =>
      Api.put('$social/follows/$followId', body);
}
