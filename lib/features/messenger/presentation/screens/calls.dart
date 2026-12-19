import 'package:flutter/services.dart';
import 'package:livekit_client/livekit_client.dart';
import 'package:material_ui/material_ui.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/format.dart';
import '../../../../core/ui/ui.dart';
import '../../data/services/live.dart';
import '../widgets/people.dart';
import '../widgets/pills.dart';
import '../../data/repositories/call_repository.dart';

Future<void> _enter(BuildContext context, dynamic joined) async {
  if (joined['reason'] == 'BUSY') {
    toast(context, 'They are on another call right now');
    return;
  }
  await Navigator.push(
      context,
      MaterialPageRoute(
          builder: (_) => LiveCallScreen(
              joined: Map<String, dynamic>.from(joined as Map))));
}

/// Rings everyone else in the chat, or joins the call if one is already running there.
Future<void> startCall(BuildContext context, String chatId,
        {required bool video}) =>
    attempt(context, () async {
      final r = await CallRepository.postCalls(
          {'chatId': chatId, 'type': video ? 'VIDEO' : 'AUDIO'});
      if (context.mounted) await _enter(context, r);
    });

class LiveCallScreen extends StatefulWidget {
  const LiveCallScreen({super.key, required this.joined});
  final Map<String, dynamic> joined;
  @override
  State<LiveCallScreen> createState() => _LiveCallScreenState();
}

class _LiveCallScreenState extends State<LiveCallScreen> {
  final room = Room();
  EventsListener<RoomEvent>? listener;
  late Map<String, dynamic> call =
      Map<String, dynamic>.from(widget.joined['call'] as Map);
  late final Live live =
      Live(queues: const ['calls'], onEvent: onLive, onConnected: () {});
  String status = 'Connecting...';
  bool mic = true, camera = false, sharing = false, gone = false;

  String get id => call['id'].toString();

  bool get manager {
    for (final p in (call['participants'] as List? ?? [])) {
      if (p['userId'] == Api.user['id']) {
        return p['role'] == 'HOST' || p['role'] == 'COHOST';
      }
    }
    return false;
  }

  @override
  void initState() {
    super.initState();
    camera = call['type'] == 'VIDEO';
    room.addListener(update);
    listener = room.createListener()..on<RoomDisconnectedEvent>((_) => close());
    live.start();
    connect();
  }

  void update() {
    if (mounted) setState(() {});
  }

  void close() {
    if (gone || !mounted) return;
    gone = true;
    final route = ModalRoute.of(context);
    if (route == null) return;
    final nav = Navigator.of(context);
    nav.popUntil((r) => r == route);
    nav.pop();
  }

  void onLive(LiveEvent e) {
    final b = e.body;
    if (b is! Map || b['callId'] != id || !mounted) return;
    if (b['call'] is Map) {
      call = Map<String, dynamic>.from(b['call'] as Map);
    }
    switch (b['type']) {
      case 'ENDED':
        close();
      case 'PARTICIPANT_REMOVED':
        if (b['userId'] == Api.user['id']) close();
      case 'PARTICIPANT_DECLINED':
        toast(context, 'The call was declined');
      case 'MUTED_BY_HOST':
        if (b['userId'] == null || b['userId'] == Api.user['id']) {
          setState(() => mic = false);
        }
      default:
        update();
    }
  }

  Future<void> connect() async {
    try {
      await room.connect(
          widget.joined['url'] as String, widget.joined['token'] as String);
      status = '';
    } catch (e) {
      status =
          'Could not reach the call server. Is LiveKit running?\n\n${Api.message(e)}';
      update();
      return;
    }
    try {
      await room.localParticipant?.setMicrophoneEnabled(true);
    } catch (_) {
      mic = false;
    }
    if (camera) {
      try {
        await room.localParticipant?.setCameraEnabled(true);
      } catch (_) {
        camera = false;
      }
    }
    update();
  }

  Future<void> invite() async {
    final picked = await pickPeople(context, title: 'Add to call', many: true);
    if (picked == null || picked.isEmpty || !mounted) return;
    await attempt(context, () async {
      await CallRepository.postCallsInvite(id, {
        'userIds': [for (final p in picked) p['id'].toString()]
      });
    });
  }

  void chat() => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => _CallChat(callId: id),
      );

  List<Widget> get tiles {
    final people = <Participant>[
      if (room.localParticipant != null) room.localParticipant!,
      ...room.remoteParticipants.values,
    ];
    final out = <Widget>[];
    for (final p in people) {
      final videos = <VideoTrack>[];
      for (final pub in p.videoTrackPublications) {
        final t = pub.track;
        if (t is VideoTrack && !pub.muted) videos.add(t);
      }
      final name = p.name.isEmpty ? 'Guest' : p.name;
      if (videos.isEmpty) {
        out.add(_tile(name, Center(child: avatar(name, radius: 46))));
      } else {
        for (final t in videos) {
          out.add(_tile(name, VideoTrackRenderer(t)));
        }
      }
    }
    return out;
  }

  Widget _tile(String name, Widget child) => Container(
        margin: const EdgeInsets.all(4),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
            color: const Color(0xFF1D1D24),
            borderRadius: BorderRadius.circular(16)),
        child: Stack(fit: StackFit.expand, children: [
          child,
          Positioned(
              left: 10,
              bottom: 8,
              child: Text(name, style: const TextStyle(color: paper))),
        ]),
      );

  @override
  void dispose() {
    live.close();
    CallRepository.postCallsLeave(id, {}).then((_) {}, onError: (_) {});
    room.removeListener(update);
    listener?.dispose();
    room.disconnect().whenComplete(room.dispose);
    super.dispose();
  }

  Widget button(IconData icon, String tip, VoidCallback onPressed,
          {Color color = paper}) =>
      IconButton(
          tooltip: tip, color: color, icon: Icon(icon), onPressed: onPressed);

  @override
  Widget build(BuildContext context) {
    final me = room.localParticipant;
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: status.isNotEmpty
            ? Center(
                child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(status,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: paper)),
              ))
            : GridView.extent(
                maxCrossAxisExtent: 520,
                padding: const EdgeInsets.all(8),
                children: tiles),
      ),
      bottomNavigationBar: SafeArea(
        child: Wrap(alignment: WrapAlignment.center, spacing: 8, children: [
          button(
              mic ? Icons.mic : Icons.mic_off,
              mic ? 'Mute' : 'Unmute',
              () => attempt(context, () async {
                    await me?.setMicrophoneEnabled(!mic);
                    setState(() => mic = !mic);
                  })),
          button(
              camera ? Icons.videocam : Icons.videocam_off,
              'Camera',
              () => attempt(context, () async {
                    await me?.setCameraEnabled(!camera);
                    setState(() => camera = !camera);
                  })),
          button(
              sharing ? Icons.stop_screen_share : Icons.screen_share,
              'Share screen',
              () => attempt(context, () async {
                    await me?.setScreenShareEnabled(!sharing);
                    setState(() => sharing = !sharing);
                  })),
          button(Icons.chat_bubble_outline, 'Chat', chat),
          button(Icons.person_add_alt, 'Add people', invite),
          button(
              Icons.people_outline,
              'People in this call',
              () => showModalBottomSheet<void>(
                  context: context,
                  showDragHandle: true,
                  builder: (_) => _CallPeople(call: call, manager: manager))),
          if (manager)
            PopupMenuButton<String>(
              tooltip: 'Host controls',
              icon: const Icon(Icons.more_vert, color: paper),
              onSelected: (v) => attempt(context, () async {
                switch (v) {
                  case 'mute':
                    await CallRepository.postCallsMuteAll(id, {});
                  case 'lock':
                    await CallRepository.postCallsLock(
                        id, {'locked': call['locked'] != true});
                  case 'record':
                    await CallRepository.postCallsRecordingStart(id, {});
                    if (context.mounted) toast(context, 'Recording started');
                  case 'stop-recording':
                    await CallRepository.postCallsRecordingStop(id, {});
                    if (context.mounted) toast(context, 'Recording stopped');
                  case 'end':
                    await CallRepository.postCallsEnd(id, {});
                    close();
                }
              }),
              itemBuilder: (_) => [
                const PopupMenuItem(
                    value: 'mute', child: Text('Mute everyone')),
                PopupMenuItem(
                    value: 'lock',
                    child: Text(
                        call['locked'] == true ? 'Unlock call' : 'Lock call')),
                const PopupMenuItem(
                    value: 'record', child: Text('Start recording')),
                const PopupMenuItem(
                    value: 'stop-recording', child: Text('Stop recording')),
                const PopupMenuItem(
                    value: 'end', child: Text('End for everyone')),
              ],
            ),
          button(Icons.call_end, 'Leave', close, color: Colors.red),
        ]),
      ),
    );
  }
}

class _CallPeople extends StatelessWidget {
  const _CallPeople({required this.call, required this.manager});
  final Map<String, dynamic> call;
  final bool manager;

  @override
  Widget build(BuildContext context) {
    final id = call['id'];
    final people = [
      for (final p in (call['participants'] as List? ?? []))
        if (p['state'] == 'JOINED' || p['state'] == 'INVITED') p
    ];
    Future<void> run(String userId, String action) =>
        attempt(context, () async {
          switch (action) {
            case 'mute':
              await CallRepository.postCallsParticipantsMute(id, userId, {});
            case 'remove':
              await CallRepository.postCallsParticipantsRemove(id, userId, {});
            case 'cohost':
              await CallRepository.postCallsParticipantsRole(
                  id, userId, {'role': 'COHOST'});
            case 'member':
              await CallRepository.postCallsParticipantsRole(
                  id, userId, {'role': 'MEMBER'});
          }
          if (context.mounted) Navigator.pop(context);
        });
    return ListView(shrinkWrap: true, children: [
      for (final p in people)
        ListTile(
          leading: avatar((p['displayName'] ?? '?').toString(), radius: 18),
          title: Text((p['displayName'] ?? 'Someone').toString()),
          subtitle: Text(p['state'] == 'INVITED'
              ? 'Ringing'
              : p['role'].toString().toLowerCase()),
          trailing:
              manager && p['userId'] != Api.user['id'] && p['role'] != 'HOST'
                  ? PopupMenuButton<String>(
                      onSelected: (v) => run(p['userId'].toString(), v),
                      itemBuilder: (_) => [
                        const PopupMenuItem(value: 'mute', child: Text('Mute')),
                        if (p['role'] == 'COHOST')
                          const PopupMenuItem(
                              value: 'member', child: Text('Remove as co-host'))
                        else
                          const PopupMenuItem(
                              value: 'cohost', child: Text('Make co-host')),
                        const PopupMenuItem(
                            value: 'remove', child: Text('Remove from call')),
                      ],
                    )
                  : null,
        ),
    ]);
  }
}

class _CallChat extends StatefulWidget {
  const _CallChat({required this.callId});
  final String callId;
  @override
  State<_CallChat> createState() => _CallChatState();
}

class _CallChatState extends State<_CallChat> {
  final input = TextEditingController();
  List<dynamic> rows = [];
  late final Live live = Live(
      queues: const ['calls'],
      onEvent: (e) {
        if (e.body is Map &&
            e.body['type'] == 'CHAT' &&
            e.body['callId'] == widget.callId) {
          load();
        }
      },
      onConnected: load);

  @override
  void initState() {
    super.initState();
    load();
    live.start();
  }

  Future<void> load() async {
    try {
      final r = await CallRepository.getCallsMessages(widget.callId) as List;
      if (mounted) setState(() => rows = r);
    } catch (e) {
      if (mounted) toast(context, Api.message(e));
    }
  }

  Future<void> send() async {
    final text = input.text.trim();
    if (text.isEmpty) return;
    input.clear();
    await attempt(context, () async {
      await CallRepository.postCallsMessages(widget.callId, {'text': text});
      await load();
    });
  }

  @override
  void dispose() {
    live.close();
    input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SizedBox(
          height: 420,
          child: Column(children: [
            Expanded(
              child: rows.isEmpty
                  ? const Center(child: Text('No messages in this call yet'))
                  : ListView(children: [
                      for (final m in rows)
                        ListTile(
                          dense: true,
                          title: Text((m['text'] ?? '').toString()),
                          subtitle: Text((m['senderName'] ?? '').toString()),
                        ),
                    ]),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: TextField(
                controller: input,
                onSubmitted: (_) => send(),
                decoration: InputDecoration(
                    hintText: 'Message everyone in the call',
                    suffixIcon: IconButton(
                        icon: const Icon(Icons.send), onPressed: send)),
              ),
            ),
          ]),
        ),
      );
}

/// Listens for calls while the app is open and shows Accept or Decline, whichever screen the person is on.
class IncomingCalls extends StatefulWidget {
  const IncomingCalls({super.key, required this.child});
  final Widget child;
  @override
  State<IncomingCalls> createState() => _IncomingCallsState();
}

class _IncomingCallsState extends State<IncomingCalls> {
  late final Live live =
      Live(queues: const ['calls'], onEvent: onLive, onConnected: () {});
  String? ringing;
  Route<void>? dialog;
  static bool linkHandled = false;

  @override
  void initState() {
    super.initState();
    live.start();
    WidgetsBinding.instance.addPostFrameCallback((_) => openLink());
  }

  /// A call link opens the web app at #/call/CODE. Ask before joining, since joining turns the microphone on.
  Future<void> openLink() async {
    final match =
        RegExp(r'^/?call/([A-Za-z0-9_-]+)').firstMatch(Uri.base.fragment);
    if (match == null || linkHandled || !mounted) return;
    linkHandled = true;
    final code = match.group(1)!;
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Join this call?'),
        content: const Text('Your microphone will turn on when you join.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Not now')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Join')),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    await attempt(context, () async {
      final r = await CallRepository.postCallsLinksJoin(code, {});
      if (mounted) await _enter(context, r);
    });
  }

  void dismiss() {
    final d = dialog;
    dialog = null;
    ringing = null;
    if (d != null && d.isActive) d.navigator?.removeRoute(d);
  }

  void onLive(LiveEvent e) {
    final b = e.body;
    if (b is! Map || !mounted) return;
    final type = b['type'];
    if (type == 'INCOMING' ||
        (type == 'PARTICIPANT_INVITED' && b['userId'] == Api.user['id'])) {
      if (ringing != null) return;
      ring(b['callId'].toString(), b['call']);
      return;
    }
    if (b['callId'] != ringing) return;
    final over = type == 'ENDED';
    final answered = (type == 'PARTICIPANT_JOINED' ||
            type == 'PARTICIPANT_DECLINED' ||
            type == 'PARTICIPANT_MISSED') &&
        b['userId'] == Api.user['id'];
    if (over || answered) dismiss();
  }

  void ring(String id, dynamic call) {
    ringing = id;
    final from = call is Map ? (call['initiatorName'] ?? 'Someone') : 'Someone';
    final video = call is Map && call['type'] == 'VIDEO';
    SystemSound.play(SystemSoundType.alert);
    final route = DialogRoute<void>(
      context: context,
      barrierDismissible: false,
      builder: (c) => AlertDialog(
        icon:
            Icon(video ? Icons.videocam : Icons.call, color: accent, size: 40),
        title: Text('$from is calling'),
        content: Text(video ? 'Video call' : 'Voice call',
            textAlign: TextAlign.center),
        actions: [
          OutlinedButton(
              onPressed: () {
                dismiss();
                CallRepository.postCallsDecline(id, {})
                    .then((_) {}, onError: (_) {});
              },
              child: const Text('Decline')),
          FilledButton(
              onPressed: () {
                dismiss();
                attempt(context, () async {
                  final r = await CallRepository.postCallsJoin(id, {});
                  if (mounted) await _enter(context, r);
                });
              },
              child: const Text('Accept')),
        ],
      ),
    );
    dialog = route;
    Navigator.of(context).push(route);
  }

  @override
  void dispose() {
    live.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Call history, plus making and joining call links.
class CallsTab extends StatefulWidget {
  const CallsTab({super.key});
  @override
  State<CallsTab> createState() => _CallsTabState();
}

class _CallsTabState extends State<CallsTab> {
  int version = 0;

  void reload() {
    if (mounted) setState(() => version++);
  }

  Future<void> newLink() => attempt(context, () async {
        final call = await CallRepository.postCallsLinks({'type': 'VIDEO'});
        await Clipboard.setData(
            ClipboardData(text: call['linkUrl'].toString()));
        if (mounted) toast(context, 'Call link copied');
        reload();
      });

  Future<void> join() async {
    final v = await ask(context, 'Join a call', ['Call link or code']);
    if (v == null || v[0].isEmpty || !mounted) return;
    final code = v[0].split('/').where((s) => s.isNotEmpty).last;
    await attempt(context, () async {
      final r = await CallRepository.postCallsLinksJoin(
          Uri.encodeComponent(code), {});
      if (mounted) await _enter(context, r);
      reload();
    });
  }

  String label(Map<String, dynamic> c) {
    if (c['title'] != null) return c['title'].toString();
    if (c['kind'] == 'LINK') return 'Call link';
    final names = [
      for (final p in (c['participants'] as List? ?? []))
        if (p['userId'] != Api.user['id'])
          (p['displayName'] ?? 'Someone').toString()
    ];
    return names.isEmpty ? 'Call' : names.join(', ');
  }

  @override
  Widget build(BuildContext context) => Loader(
        key: ValueKey(version),
        searchHint: 'Search calls',
        load: () async => await CallRepository.getCalls() as List,
        empty: 'No calls yet',
        header: (_) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              PillButton('New call link', icon: Icons.add_link, onTap: newLink),
              const SizedBox(width: 8),
              PillButton('Join with a link',
                  icon: Icons.login, filled: false, onTap: join),
              const SizedBox(width: 8),
              PillButton('Clear history',
                  icon: Icons.clear_all,
                  filled: false,
                  onTap: () => attempt(context, () async {
                        await CallRepository.deleteCalls();
                        reload();
                      })),
            ]),
          ),
        ),
        item: (c, x, _) {
          final open = ['RINGING', 'ACTIVE', 'WAITING'].contains(x['status']);
          final video = x['type'] == 'VIDEO';
          final link = x['kind'] == 'LINK';
          final status = x['status'].toString().toLowerCase();
          final stamp = ago(x['createdAt'] ?? x['startedAt'] ?? x['endedAt']);
          return Column(children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: open ? accent.withValues(alpha: 0.16) : tint),
                  child: Icon(
                      link
                          ? Icons.link
                          : video
                              ? Icons.videocam_outlined
                              : Icons.call_outlined,
                      color: open ? accent : strong,
                      size: 22),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(label(x),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w600,
                                color: strong)),
                        const SizedBox(height: 2),
                        Text(
                            [
                              video ? 'Video' : 'Voice',
                              status,
                              if (stamp.isNotEmpty) stamp
                            ].join(', '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 13.5, color: inkMuted)),
                      ]),
                ),
                if (open)
                  PillButton('Join',
                      onTap: () => attempt(c, () async {
                            final r =
                                await CallRepository.postCallsJoin(x['id'], {});
                            if (c.mounted) await _enter(c, r);
                            reload();
                          }))
                else
                  IconButton(
                      tooltip: 'Remove from history',
                      icon: Icon(Icons.delete_outline, color: inkMuted),
                      onPressed: () => attempt(c, () async {
                            await CallRepository.deleteCallsById(x['id']);
                            reload();
                          })),
              ]),
            ),
            Divider(height: 1, thickness: 1, color: inkLine),
          ]);
        },
      );
}
