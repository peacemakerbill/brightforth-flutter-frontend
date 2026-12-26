import 'dart:async';
import '../../../../core/ui/live_refresh.dart';
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/ui.dart';
import '../../data/repositories/call_repository.dart';
import '../../data/repositories/chat_repository.dart';
import '../../data/repositories/group_repository.dart';
import '../../data/repositories/status_repository.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Notifications')),
        body: Loader(
          empty: 'No notifications',
          searchHint: 'Search notifications',
          load: () async => await ChatRepository.getNotifications() as List,
          header: (reload) =>
              Wrap(alignment: WrapAlignment.end, spacing: 4, children: [
            TextButton(
                onPressed: () => attempt(context, () async {
                      await ChatRepository.postNotificationsReadAll({});
                      reload();
                    }),
                child: const Text('Mark all as read')),
            TextButton(
                onPressed: () async {
                  if (!await ask2(context, 'Delete every notification?')) {
                    return;
                  }
                  if (!context.mounted) return;
                  await attempt(context, () async {
                    await ChatRepository.deleteNotifications();
                    reload();
                  });
                },
                child: const Text('Clear all')),
          ]),
          item: (c, x, reload) => Card(
            child: ListTile(
              leading: Icon(
                  x['read'] == true
                      ? Icons.notifications_none
                      : Icons.notifications_active,
                  color: x['read'] == true ? strong : accent),
              title: Text((x['title'] ?? 'Notification').toString()),
              subtitle: x['body'] == null ? null : Text(x['body'].toString()),
              trailing: IconButton(
                tooltip: 'Delete',
                icon: const Icon(Icons.close),
                onPressed: () => attempt(c, () async {
                  await ChatRepository.deleteNotificationsById(x['id']);
                  reload();
                }),
              ),
              onTap: () => attempt(c, () async {
                await ChatRepository.postNotificationsRead(x['id'], {});
                reload();
              }),
            ),
          ),
        ),
      );
}

/// A yes or no question in a rounded dialog.
Future<bool> ask2(BuildContext context, String question) async =>
    await confirmPanel(context, title: question, confirm: 'Yes');

class PastStatusesScreen extends StatelessWidget {
  const PastStatusesScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Past statuses')),
        body: Loader(
          empty: 'Statuses that have disappeared will show up here',
          load: () async {
            final all = <dynamic>[];
            for (var page = 0; page < 10; page++) {
              final r = await StatusRepository.getStatusMinePast(page);
              all.addAll(r['items'] as List);
              if (r['hasMore'] != true) break;
            }
            return all;
          },
          item: (c, x, reload) => Card(
            child: ListTile(
              title: Text(
                  (x['text'] ?? x['caption'] ?? x['fileName'] ?? 'Status')
                      .toString()),
              subtitle: Text(
                  '${x['stats']?['views'] ?? 0} views, ${x['stats']?['likes'] ?? 0} likes, ${x['stats']?['comments'] ?? 0} comments'),
              trailing: IconButton(
                  tooltip: 'Delete',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => attempt(c, () async {
                        await StatusRepository.deleteStatusById(x['id']);
                        reload();
                      })),
            ),
          ),
        ),
      );
}

Future<void> showInviteQr(BuildContext context, String groupId) =>
    attempt(context, () async {
      try {
        await GroupRepository.getGroupsInvite(groupId);
      } catch (_) {
        await GroupRepository.postGroupsInvite(groupId, {});
      }
      final png = Uint8List.fromList(
          await GroupRepository.downloadGroupsInviteQr(groupId));
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Scan to join'),
          content: SizedBox(width: 280, height: 280, child: Image.memory(png)),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(c), child: const Text('Close'))
          ],
        ),
      );
    });

/// Sends the current position to a chat, and keeps live shares up to date while the app is open.
class LocationSharing {
  static final Map<String, Timer> _live = {};

  static Future<Position> _here() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw Exception('Location is switched off on this device');
    }
    var p = await Geolocator.checkPermission();
    if (p == LocationPermission.denied) {
      p = await Geolocator.requestPermission();
    }
    if (p == LocationPermission.denied ||
        p == LocationPermission.deniedForever) {
      throw Exception('Brightforth is not allowed to use your location');
    }
    return Geolocator.getCurrentPosition();
  }

  static Future<void> share(String chatId, int minutes) async {
    final at = await _here();
    final m = await ChatRepository.postMessages({
      'chatId': chatId,
      'messageType': 'LOCATION',
      'latitude': at.latitude,
      'longitude': at.longitude,
      'accuracyMeters': at.accuracy,
      if (minutes > 0) 'liveMinutes': minutes,
    });
    if (minutes > 0) keep(m['id'].toString());
  }

  static void keep(String messageId) {
    _live[messageId]?.cancel();
    _live[messageId] = Timer.periodic(const Duration(seconds: 20), (t) async {
      try {
        final at = await _here();
        final r = await ChatRepository.putMessagesLocation(messageId, {
          'latitude': at.latitude,
          'longitude': at.longitude,
          'accuracyMeters': at.accuracy,
        });
        if (r['location']?['active'] != true) stopTimer(messageId);
      } catch (_) {
        stopTimer(messageId);
      }
    });
  }

  static void stopTimer(String messageId) => _live.remove(messageId)?.cancel();
}

class LocationButton extends StatelessWidget {
  const LocationButton({super.key, required this.chatId, required this.onSent});
  final String chatId;
  final VoidCallback onSent;

  @override
  Widget build(BuildContext context) => PopupMenuButton<int>(
        tooltip: 'Share location',
        icon: const Icon(Icons.location_on_outlined),
        onSelected: (minutes) => attempt(context, () async {
          await LocationSharing.share(chatId, minutes);
          onSent();
        }),
        itemBuilder: (_) => const [
          PopupMenuItem(value: 0, child: Text('Send where I am now')),
          PopupMenuItem(value: 15, child: Text('Share live for 15 minutes')),
          PopupMenuItem(value: 60, child: Text('Share live for 1 hour')),
        ],
      );
}

/// Administrators: call recording and the state of the call server and file storage.
class MessengerAdminScreen extends StatefulWidget {
  const MessengerAdminScreen({super.key});
  @override
  State<MessengerAdminScreen> createState() => _MessengerAdminScreenState();
}

class _MessengerAdminScreenState extends State<MessengerAdminScreen> with LiveRefresh {
  @override
  Duration get liveEvery => const Duration(seconds: 30);

  @override
  Future<void> liveReload() => load();

  Map<String, dynamic> calls = {}, server = {}, storage = {}, status = {};
  String? problem;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final r = await Future.wait([
        CallRepository.getCallSettings(),
        CallRepository.getCallServer(),
        ChatRepository.getStorageSettings(),
        StatusRepository.getStatusSettings(),
      ]);
      if (!mounted) return;
      setState(() {
        calls = Map<String, dynamic>.from(r[0] as Map);
        server = Map<String, dynamic>.from(r[1] as Map);
        storage = Map<String, dynamic>.from(r[2] as Map);
        status = Map<String, dynamic>.from(r[3] as Map);
        problem = null;
      });
    } catch (e) {
      if (mounted) setState(() => problem = Api.message(e));
    }
  }

  Future<void> changeVideoLimit() async {
    final v = await askForm(
        context,
        'Longest status video',
        [
          PanelField('Seconds',
              hint: '5 to 300',
              keyboard: TextInputType.number,
              initial: '${status['maxVideoSeconds'] ?? 60}')
        ],
        subtitle:
            'People cannot post a status video longer than this. It applies at once.',
        confirm: 'Save');
    if (v == null || !mounted) return;
    final n = int.tryParse(v[0]);
    if (n == null || n < 5 || n > 300) {
      toast(context, 'Enter a number of seconds from 5 to 300');
      return;
    }
    await attempt(context, () async {
      await StatusRepository.putStatusSettings({'maxVideoSeconds': n});
      await load();
    });
  }

  List<Widget> rows(String title, Map<String, dynamic> data) => [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 20, 4, 6),
          child: Text(title,
              style:
                  const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: SelectableText(data.isEmpty
                ? 'Loading...'
                : data.entries
                    .where((e) => e.value != null)
                    .map((e) => '${e.key}: ${e.value}')
                    .join('\n')),
          ),
        ),
      ];

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Messenger settings')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          if (problem != null) Text(problem!),
          SwitchListTile(
            title: const Text('Allow hosts to record calls'),
            value: calls['recordingEnabled'] == true,
            onChanged: (on) => attempt(context, () async {
              await CallRepository.putCallSettingsRecording({'enabled': on});
              await load();
            }),
          ),
          ListTile(
            title: const Text('Longest status video'),
            subtitle: Text(status['maxVideoSeconds'] == null
                ? 'Loading...'
                : '${status['maxVideoSeconds']} seconds. Longer videos cannot be posted.'),
            trailing: OutlinedButton(
                onPressed: changeVideoLimit, child: const Text('Change')),
          ),
          ...rows('Recording', calls),
          ...rows('Call server', server),
          ...rows('File storage', storage),
        ]),
      );
}
