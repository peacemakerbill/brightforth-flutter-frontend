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

  static Future<dynamic> getPost(Object? postId) =>
      Api.get('$social/posts/$postId');

  /// The first comments on a post. [sort] is top, new or old.
  static Future<dynamic> getPostComments(Object? postId,
          [String sort = 'top', int page = 0]) =>
      Api.get('$social/posts/$postId/comments?sort=$sort&page=$page');

  /// Every reply in the thread that starts at this comment, oldest first.
  static Future<dynamic> getReplies(Object? commentId) =>
      Api.get('$social/comments/$commentId/replies');

  static Future<dynamic> postPostsComments(Object? postId, Object? body,
          {String? key}) =>
      Api.post('$social/posts/$postId/comments', body, key: key);

  static Future<dynamic> putComments(Object? commentId, Object? body) =>
      Api.put('$social/comments/$commentId', body);

  static Future<dynamic> putCommentsLike(Object? commentId) =>
      Api.put('$social/comments/$commentId/like');

  static Future<dynamic> deleteCommentsLike(Object? commentId) =>
      Api.delete('$social/comments/$commentId/like');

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

  static Future<dynamic> postPostsRepost(Object? postId) =>
      Api.post('$social/posts/$postId/repost', null);

  static Future<dynamic> deletePostsRepost(Object? postId) =>
      Api.delete('$social/posts/$postId/repost');

  static Future<dynamic> deletePostsLike(Object? postId) =>
      Api.delete('$social/posts/$postId/like');

  static Future<dynamic> putPostsLike(Object? postId, [Object? body]) =>
      Api.put('$social/posts/$postId/like', body);

  static Future<dynamic> putPostsReaction(Object? postId, String type) =>
      Api.put('$social/posts/$postId/reaction/$type');

  static Future<dynamic> putPostsBookmark(Object? postId) =>
      Api.put('$social/posts/$postId/bookmark');

  static Future<dynamic> deletePostsBookmark(Object? postId) =>
      Api.delete('$social/posts/$postId/bookmark');

  static Future<dynamic> getBookmarks([int page = 0]) =>
      Api.get('$social/bookmarks?page=$page');

  static Future<dynamic> postReports(Object? body) =>
      Api.post('$social/reports', body);

  static Future<dynamic> putFollowsById(Object? followId, [Object? body]) =>
      Api.put('$social/follows/$followId', body);

  static Future<dynamic> getFollowsMeFollowing() =>
      Api.get('$social/follows/me/following');

  static Future<dynamic> getFollowsMeFollowers() =>
      Api.get('$social/follows/me/followers');

  static Future<dynamic> getPeopleSuggested({int limit = 12, int offset = 0}) =>
      Api.get('$social/people/suggested?limit=$limit&offset=$offset');

  /// Sets or clears the wide picture across the top of the caller's profile.
  static Future<dynamic> putProfilesCover(Object? body) =>
      Api.put('$social/profiles/me/cover', body);

  /// Name, username, pictures, headline and follower count for each of these people. At most 60 at a time.
  static Future<List<Map<String, dynamic>>> getPeopleCards(
      List<String> ids) async {
    final r = await Api.get(
        '$social/people/cards?ids=${Uri.encodeQueryComponent(ids.join(','))}');
    return r is List
        ? [
            for (final p in r)
              if (p is Map) Map<String, dynamic>.from(p)
          ]
        : <Map<String, dynamic>>[];
  }

  /// The picture each person uses, by user id. People without one are left out.
  static Future<Map<String, dynamic>> getAvatars(List<String> ids) async {
    final r = await Api.get(
        '$social/profiles/avatars?ids=${Uri.encodeQueryComponent(ids.join(','))}');
    return r is Map ? Map<String, dynamic>.from(r) : <String, dynamic>{};
  }
}
