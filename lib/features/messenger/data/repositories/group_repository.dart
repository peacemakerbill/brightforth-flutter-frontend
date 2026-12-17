import '../../../../core/network/api.dart';

/// API access for this feature. Screens and widgets call this and never build URLs themselves.
class GroupRepository {
  static Future<dynamic> postGroups(Object? query, Object? body,
          {String? key}) =>
      Api.post('$messenger/groups?$query', body, key: key);

  static Future<dynamic> postGroupInvitesJoin(
          Object? groupInviteId, Object? body,
          {String? key}) =>
      Api.post('$messenger/group-invites/$groupInviteId/join', body, key: key);

  static Future<dynamic> getGroupsById(Object? groupId) =>
      Api.get('$messenger/groups/$groupId');

  static Future<dynamic> putGroupsName(Object? groupId, Object? name,
          [Object? body]) =>
      Api.put('$messenger/groups/$groupId/name?name=$name', body);

  static Future<dynamic> putGroupsDescription(
          Object? groupId, Object? description, [Object? body]) =>
      Api.put('$messenger/groups/$groupId/description?description=$description',
          body);

  static Future<dynamic> postGroupsPhoto(Object? groupId, Object? body,
          {String? key}) =>
      Api.post('$messenger/groups/$groupId/photo', body, key: key);

  static Future<dynamic> postGroupsMembersBulk(Object? groupId, Object? body,
          {String? key}) =>
      Api.post('$messenger/groups/$groupId/members/bulk', body, key: key);

  static Future<dynamic> getGroupsInvite(Object? groupId) =>
      Api.get('$messenger/groups/$groupId/invite');

  static Future<dynamic> postGroupsInvite(Object? groupId, Object? body,
          {String? key}) =>
      Api.post('$messenger/groups/$groupId/invite', body, key: key);

  static Future<dynamic> postGroupsLeave(
          Object? groupId, Object? suffix, Object? body,
          {String? key}) =>
      Api.post('$messenger/groups/$groupId/leave$suffix', body, key: key);

  static Future<dynamic> postGroupsAdminsBulk(Object? groupId, Object? body,
          {String? key}) =>
      Api.post('$messenger/groups/$groupId/admins/bulk', body, key: key);

  static Future<dynamic> deleteGroupsAdminsById(
          Object? groupId, Object? adminId) =>
      Api.delete('$messenger/groups/$groupId/admins/$adminId');

  static Future<dynamic> postGroupsTransferAdmin(
          Object? groupId, Object? newAdminId, Object? body, {String? key}) =>
      Api.post(
          '$messenger/groups/$groupId/transfer-admin?newAdminId=$newAdminId',
          body,
          key: key);

  static Future<dynamic> deleteGroupsMembersById(
          Object? groupId, Object? memberId) =>
      Api.delete('$messenger/groups/$groupId/members/$memberId');

  static Future<List<int>> downloadGroupsInviteQr(Object? groupId) =>
      Api.bytes('$messenger/groups/$groupId/invite/qr');
}
