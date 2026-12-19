import '../../../../core/network/api.dart';

/// API access for this feature. Screens and widgets call this and never build URLs themselves.
class CallRepository {
  static Future<dynamic> postCalls(Object? body, {String? key}) =>
      Api.post('$messenger/calls', body, key: key);

  static Future<dynamic> postCallsInvite(Object? callId, Object? body,
          {String? key}) =>
      Api.post('$messenger/calls/$callId/invite', body, key: key);

  static Future<dynamic> postCallsLeave(Object? callId, Object? body,
          {String? key}) =>
      Api.post('$messenger/calls/$callId/leave', body, key: key);

  static Future<dynamic> postCallsMuteAll(Object? callId, Object? body,
          {String? key}) =>
      Api.post('$messenger/calls/$callId/mute-all', body, key: key);

  static Future<dynamic> postCallsLock(Object? callId, Object? body,
          {String? key}) =>
      Api.post('$messenger/calls/$callId/lock', body, key: key);

  static Future<dynamic> postCallsRecordingStart(Object? callId, Object? body,
          {String? key}) =>
      Api.post('$messenger/calls/$callId/recording/start', body, key: key);

  static Future<dynamic> postCallsRecordingStop(Object? callId, Object? body,
          {String? key}) =>
      Api.post('$messenger/calls/$callId/recording/stop', body, key: key);

  static Future<dynamic> postCallsEnd(Object? callId, Object? body,
          {String? key}) =>
      Api.post('$messenger/calls/$callId/end', body, key: key);

  static Future<dynamic> postCallsParticipantsMute(
          Object? callId, Object? participantId, Object? body, {String? key}) =>
      Api.post(
          '$messenger/calls/$callId/participants/$participantId/mute', body,
          key: key);

  static Future<dynamic> postCallsParticipantsRemove(
          Object? callId, Object? participantId, Object? body, {String? key}) =>
      Api.post(
          '$messenger/calls/$callId/participants/$participantId/remove', body,
          key: key);

  static Future<dynamic> postCallsParticipantsRole(
          Object? callId, Object? participantId, Object? body, {String? key}) =>
      Api.post(
          '$messenger/calls/$callId/participants/$participantId/role', body,
          key: key);

  static Future<dynamic> getCallsMessages(Object? callId) =>
      Api.get('$messenger/calls/$callId/messages');

  static Future<dynamic> postCallsMessages(Object? callId, Object? body,
          {String? key}) =>
      Api.post('$messenger/calls/$callId/messages', body, key: key);

  static Future<dynamic> postCallsLinksJoin(Object? linkId, Object? body,
          {String? key}) =>
      Api.post('$messenger/calls/links/$linkId/join', body, key: key);

  static Future<dynamic> postCallsDecline(Object? callId, Object? body,
          {String? key}) =>
      Api.post('$messenger/calls/$callId/decline', body, key: key);

  static Future<dynamic> postCallsJoin(Object? callId, Object? body,
          {String? key}) =>
      Api.post('$messenger/calls/$callId/join', body, key: key);

  static Future<dynamic> postCallsLinks(Object? body, {String? key}) =>
      Api.post('$messenger/calls/links', body, key: key);

  static Future<dynamic> getCallsLinksMine() =>
      Api.get('$messenger/calls/links/mine');

  static Future<dynamic> postCallsLinksExtend(Object? linkId, Object? body,
          {String? key}) =>
      Api.post('$messenger/calls/links/$linkId/extend', body, key: key);

  static Future<dynamic> putCallsLinksById(Object? linkId, Object? body) =>
      Api.put('$messenger/calls/links/$linkId', body);

  static Future<dynamic> postCallsLinksRevoke(Object? linkId, Object? body,
          {String? key}) =>
      Api.post('$messenger/calls/links/$linkId/revoke', body, key: key);

  static Future<dynamic> deleteCallsLinksById(Object? linkId) =>
      Api.delete('$messenger/calls/links/$linkId');

  static Future<dynamic> getCalls() => Api.get('$messenger/calls');

  static Future<dynamic> deleteCalls() => Api.delete('$messenger/calls');

  static Future<dynamic> deleteCallsById(Object? callId) =>
      Api.delete('$messenger/calls/$callId');

  static Future<dynamic> getCallSettings() =>
      Api.get('$messenger/call-settings');

  static Future<dynamic> getCallServer() => Api.get('$messenger/call-server');

  static Future<dynamic> putCallSettingsRecording([Object? body]) =>
      Api.put('$messenger/call-settings/recording', body);
}
