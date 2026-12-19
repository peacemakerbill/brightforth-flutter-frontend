import '../../../../core/network/api.dart';

/// API access for this feature. Screens and widgets call this and never build URLs themselves.
class StatusRepository {
  static Future<dynamic> getStatusSettings() =>
      Api.get('$messenger/status/settings');

  static Future<dynamic> putStatusSettings([Object? body]) =>
      Api.put('$messenger/status/settings', body);

  static Future<dynamic> getStatusMinePast(Object? page) =>
      Api.get('$messenger/status/mine/past?page=$page');

  static Future<dynamic> deleteStatusById(Object? statuId) =>
      Api.delete('$messenger/status/$statuId');

  static Future<dynamic> getStatusMine() => Api.get('$messenger/status/mine');

  static Future<dynamic> getStatusFeed() => Api.get('$messenger/status/feed');

  static Future<dynamic> postStatus(Object? body, {String? key}) =>
      Api.post('$messenger/status', body, key: key);

  static Future<dynamic> postStatusView(Object? statuId, Object? body,
          {String? key}) =>
      Api.post('$messenger/status/$statuId/view', body, key: key);

  static Future<dynamic> deleteStatusLike(Object? statuId) =>
      Api.delete('$messenger/status/$statuId/like');

  static Future<dynamic> putStatusLike(Object? statuId, [Object? body]) =>
      Api.put('$messenger/status/$statuId/like', body);

  static Future<dynamic> deleteStatusReaction(Object? statuId) =>
      Api.delete('$messenger/status/$statuId/reaction');

  static Future<dynamic> putStatusReaction(Object? statuId, [Object? body]) =>
      Api.put('$messenger/status/$statuId/reaction', body);

  static Future<dynamic> getStatusInsights(Object? statuId) =>
      Api.get('$messenger/status/$statuId/insights');

  static Future<dynamic> getStatusComments(Object? statuId) =>
      Api.get('$messenger/status/$statuId/comments');

  static Future<dynamic> postStatusComments(Object? statuId, Object? body,
          {String? key}) =>
      Api.post('$messenger/status/$statuId/comments', body, key: key);

  static Future<dynamic> deleteStatusCommentsById(
          Object? statuId, Object? commentId) =>
      Api.delete('$messenger/status/$statuId/comments/$commentId');
}
