import 'dart:async';
import 'package:flutter/services.dart';
import 'package:livekit_client/livekit_client.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/format.dart';
import '../../../../core/ui/ui.dart';
import '../../data/services/live.dart';
import '../widgets/people.dart';
import '../widgets/pills.dart';
import '../widgets/stamps.dart';
import '../../data/repositories/chat_repository.dart';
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
/// Calls one person. Every call lives in a chat, so their private chat is opened first.
Future<void> callPerson(BuildContext context, String userId,
        {required bool video}) =>
    attempt(context, () async {
      final c = await ChatRepository.postChatsPrivate({'otherUserId': userId});
      if (!context.mounted) return;
      await startCall(context, c['id'].toString(), video: video);
    });

String _spoken(int seconds) {
  if (seconds <= 0) return '';
  if (seconds < 60) return '$seconds s';
  final m = (seconds / 60).round();
  return m < 60 ? '$m min' : '${m ~/ 60} h ${m % 60} min';
}

typedef _Pick = (String, String, bool);

/// Chooses who to call: people you already chat with, groups, or anyone you search for.
class _CallPicker extends StatefulWidget {
  const _CallPicker({required this.groupsOnly});
  final bool groupsOnly;
  @override
  State<_CallPicker> createState() => _CallPickerState();
}

class _CallPickerState extends State<_CallPicker> {
  List<Map<String, dynamic>>? chats;
  List<Map<String, dynamic>> people = [];
  String? problem;
  String q = '';
  late String kind = widget.groupsOnly ? 'groups' : 'all';
  Timer? debounce;
  int ticket = 0;

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    debounce?.cancel();
    super.dispose();
  }

  Future<void> load() async {
    try {
      final rows = await ChatRepository.getChats() as List;
      final list = [for (final r in rows) Map<String, dynamic>.from(r as Map)];
      list.sort((a, b) => (b['lastMessageAt'] ?? '')
          .toString()
          .compareTo((a['lastMessageAt'] ?? '').toString()));
      if (mounted) setState(() => chats = list);
    } catch (e) {
      if (mounted) setState(() => problem = Api.message(e));
    }
  }

  bool isGroup(Map<String, dynamic> c) => c['chatType'] == 'GROUP';

  String nameOf(Map<String, dynamic> c) => isGroup(c)
      ? (c['groupName'] ?? 'Group').toString()
      : personName(c['otherUser']);

  Object? photoOf(Map<String, dynamic> c) {
    if (isGroup(c)) return c['groupPhotoUrl'];
    final o = c['otherUser'];
    return o is Map ? o['profilePictureUrl'] : null;
  }

  void typed(String v) {
    debounce?.cancel();
    final t = v.trim();
    setState(() {
      q = t;
      if (t.length < 2) people = [];
    });
    ticket++;
    if (t.length < 2 || kind == 'groups') return;
    debounce = Timer(const Duration(milliseconds: 350), () => search(t));
  }

  Future<void> search(String t) async {
    final mine = ++ticket;
    try {
      final rows =
          await ChatRepository.getUsersSearch(Uri.encodeQueryComponent(t))
              as List;
      if (!mounted || mine != ticket) return;
      final have = {
        for (final c in chats ?? <Map<String, dynamic>>[])
          if (!isGroup(c) && c['otherUser'] is Map)
            c['otherUser']['id'].toString()
      };
      setState(() => people = [
            for (final r in rows)
              if (r is Map &&
                  r['id'].toString() != Api.user['id'].toString() &&
                  !have.contains(r['id'].toString()))
                Map<String, dynamic>.from(r)
          ]);
    } catch (_) {
      // The chats below still work without the search.
    }
  }

  Widget tile(String name, String sub, Object? photo, bool group, _Pick voice,
          _Pick video) =>
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Row(children: [
          avatar(name, group: group, radius: 24, url: photo),
          const SizedBox(width: 14),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w600,
                      color: strong)),
              Text(sub, style: TextStyle(fontSize: 13, color: inkMuted)),
            ]),
          ),
          RoundIcon(Icons.call_outlined,
              tooltip: 'Voice call',
              onTap: () => Navigator.pop(context, voice)),
          RoundIcon(Icons.videocam_outlined,
              tooltip: 'Video call',
              onTap: () => Navigator.pop(context, video)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final all = chats;
    final text = q.toLowerCase();
    final shown = [
      for (final c in all ?? <Map<String, dynamic>>[])
        if ((kind == 'all' ||
                (kind == 'groups' && isGroup(c)) ||
                (kind == 'people' && !isGroup(c))) &&
            nameOf(c).toLowerCase().contains(text))
          c
    ];
    final none = BorderSide.none;
    final field = OutlineInputBorder(
        borderRadius: BorderRadius.circular(30), borderSide: none);
    return FractionallySizedBox(
      heightFactor: 0.88,
      child: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 8, 0),
            child: Row(children: [
              Expanded(
                child: Text(widget.groupsOnly ? 'Group call' : 'New call',
                    style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: strong)),
              ),
              IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              onChanged: typed,
              decoration: InputDecoration(
                hintText: widget.groupsOnly
                    ? 'Search your groups'
                    : 'Search people and groups',
                prefixIcon: Icon(Icons.search, color: inkMuted),
                filled: true,
                fillColor: tint,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 13),
                border: field,
                enabledBorder: field,
                focusedBorder: field,
              ),
            ),
          ),
          if (!widget.groupsOnly)
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                children: [
                  for (final e in const {
                    'all': 'All',
                    'people': 'People',
                    'groups': 'Groups'
                  }.entries) ...[
                    PillChip(e.value,
                        on: kind == e.key,
                        onTap: () => setState(() => kind = e.key)),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
          Expanded(
            child: all == null
                ? Center(
                    child:
                        problem == null ? const BrandSpinner() : Text(problem!))
                : ListView(children: [
                    for (final c in shown)
                      tile(
                          nameOf(c),
                          isGroup(c)
                              ? (c['memberCount'] == null
                                  ? 'Group'
                                  : '${c['memberCount']} members')
                              : 'Chat',
                          photoOf(c),
                          isGroup(c),
                          ('chat', c['id'].toString(), false),
                          ('chat', c['id'].toString(), true)),
                    if (people.isNotEmpty && kind != 'groups') ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
                        child: Text('More people',
                            style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: inkMuted)),
                      ),
                      for (final u in people)
                        tile(
                            personName(u),
                            (u['username'] ?? '').toString().isEmpty
                                ? 'Member'
                                : '@${u['username']}',
                            u['profilePictureUrl'],
                            false,
                            ('user', u['id'].toString(), false),
                            ('user', u['id'].toString(), true)),
                    ],
                    if (shown.isEmpty && people.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(40),
                        child: Text(
                            q.isEmpty
                                ? 'No chats yet. Search for someone by name to call them.'
                                : 'Nobody found. Try another name.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: inkMuted, height: 1.4)),
                      ),
                  ]),
          ),
        ]),
      ),
    );
  }
}

/// What to put on a new call link: a name, voice or video, and how long it works.
class _NewLink extends StatefulWidget {
  const _NewLink();
  @override
  State<_NewLink> createState() => _NewLinkState();
}

class _NewLinkState extends State<_NewLink> {
  final title = TextEditingController();
  bool video = true;
  int? hours;

  @override
  void dispose() {
    title.dispose();
    super.dispose();
  }

  Widget label(String t) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 8),
        child: Text(t,
            style: TextStyle(
                fontSize: 13, fontWeight: FontWeight.w700, color: inkMuted)),
      );

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(
            20, 8, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
        child: SingleChildScrollView(
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Create a call link',
                    style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: strong)),
                const SizedBox(height: 6),
                Text(
                    'Anyone signed in to Brightforth can join with the link. Share it in a chat, by email or copy it.',
                    style: TextStyle(color: inkMuted, height: 1.4)),
                label('Name (optional)'),
                TextField(
                  controller: title,
                  maxLength: 80,
                  decoration: const InputDecoration(
                      hintText: 'Weekly check in', counterText: ''),
                ),
                label('Type'),
                Row(children: [
                  PillChip('Video',
                      on: video, onTap: () => setState(() => video = true)),
                  const SizedBox(width: 8),
                  PillChip('Voice only',
                      on: !video, onTap: () => setState(() => video = false)),
                ]),
                label('The link works for'),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final e in const {
                    1: '1 hour',
                    24: '1 day',
                    168: '1 week',
                    0: 'As long as allowed'
                  }.entries)
                    PillChip(e.value,
                        on: (hours ?? 0) == e.key,
                        onTap: () =>
                            setState(() => hours = e.key == 0 ? null : e.key)),
                ]),
                const SizedBox(height: 22),
                PillButton('Create link',
                    icon: Icons.add_link,
                    onTap: () => Navigator.pop(context, {
                          'type': video ? 'VIDEO' : 'AUDIO',
                          if (title.text.trim().isNotEmpty)
                            'title': title.text.trim(),
                          if (hours != null) 'expiresInHours': hours,
                        })),
              ]),
        ),
      );
}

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

  Future<void> pickAndCall({required bool groupsOnly}) async {
    final pick = await showModalBottomSheet<_Pick>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => _CallPicker(groupsOnly: groupsOnly),
    );
    if (pick == null || !mounted) return;
    if (pick.$1 == 'chat') {
      await startCall(context, pick.$2, video: pick.$3);
    } else {
      await callPerson(context, pick.$2, video: pick.$3);
    }
    reload();
  }

  Future<void> newLink() async {
    final body = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => const _NewLink(),
    );
    if (body == null || !mounted) return;
    await attempt(context, () async {
      final call = await CallRepository.postCallsLinks(body);
      reload();
      if (mounted) await showLink(Map<String, dynamic>.from(call as Map));
    });
  }

  Future<void> copyLink(Map<String, dynamic> call) async {
    await Clipboard.setData(ClipboardData(text: call['linkUrl'].toString()));
    if (mounted) toast(context, 'Link copied');
  }

  Future<void> emailLink(Map<String, dynamic> call) async {
    final name = (call['title'] ?? 'Brightforth call').toString();
    final subject = Uri.encodeComponent('Join my call: $name');
    final body = Uri.encodeComponent('Join the call here:\n${call['linkUrl']}');
    final uri = Uri.parse('mailto:?subject=$subject&body=$body');
    final ok = await launchUrl(uri);
    if (!ok && mounted) toast(context, 'No email app is set up on this device');
  }

  Future<void> sendInChat(Map<String, dynamic> call) async {
    final chat = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => const _ChatPicker(),
    );
    if (chat == null || !mounted) return;
    final name = (call['title'] ?? 'my call').toString();
    await attempt(context, () async {
      await ChatRepository.postMessages({
        'chatId': chat,
        'content': 'Join $name: ${call['linkUrl']}',
      });
      if (mounted) toast(context, 'Link sent');
    });
  }

  Future<void> startNow(Map<String, dynamic> call) =>
      attempt(context, () async {
        final r = await CallRepository.postCallsJoin(call['id'], {});
        if (mounted) await _enter(context, r);
        reload();
      });

  Future<void> showLink(Map<String, dynamic> call) {
    final video = call['type'] == 'VIDEO';
    final ends = chatTime(call['linkExpiresAt']);
    final url = (call['linkUrl'] ?? '').toString();
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: accent.withValues(alpha: 0.16)),
                    child: Icon(
                        video ? Icons.videocam_outlined : Icons.call_outlined,
                        color: accent),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text((call['title'] ?? 'Call link').toString(),
                              style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: strong)),
                          if (ends != null)
                            Text(
                                'Works until ${chatDayLabel(ends)}, ${chatClock(ends)}',
                                style:
                                    TextStyle(fontSize: 13, color: inkMuted)),
                        ]),
                  ),
                ]),
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                      color: tint, borderRadius: BorderRadius.circular(14)),
                  child: SelectableText(url,
                      style: TextStyle(fontSize: 14, color: strong)),
                ),
                const SizedBox(height: 16),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  PillButton('Start now', icon: Icons.play_arrow, onTap: () {
                    Navigator.pop(c);
                    startNow(call);
                  }),
                  PillButton('Copy link',
                      icon: Icons.copy,
                      filled: false,
                      onTap: () => copyLink(call)),
                  PillButton('Send in a chat',
                      icon: Icons.chat_bubble_outline,
                      filled: false, onTap: () {
                    Navigator.pop(c);
                    sendInChat(call);
                  }),
                  PillButton('Email',
                      icon: Icons.mail_outline,
                      filled: false,
                      onTap: () => emailLink(call)),
                ]),
              ]),
        ),
      ),
    );
  }

  Future<void> join() async {
    final v = await ask(context, 'Join with a link', ['Call link or code']);
    if (v == null || v[0].isEmpty || !mounted) return;
    final code =
        Uri.encodeComponent(v[0].split('/').where((s) => s.isNotEmpty).last);
    await attempt(context, () async {
      final pre = await Api.get('$messenger/calls/links/$code');
      if (!mounted) return;
      if (pre is Map) {
        if (pre['joinable'] == false) {
          toast(
              context,
              pre['full'] == true
                  ? 'This call is full'
                  : pre['locked'] == true
                      ? 'The host has locked this call'
                      : 'This call has ended or the link has expired');
          return;
        }
        final host = (pre['hostName'] ?? 'someone').toString();
        final n = (pre['participantCount'] ?? 0) as num;
        final go = await showDialog<bool>(
              context: context,
              builder: (c) => AlertDialog(
                title: Text((pre['title'] ?? 'Join this call').toString()),
                content: Text(
                    'Hosted by $host. ${n == 0 ? 'Nobody has joined yet.' : n == 1 ? '1 person is in the call.' : '$n people are in the call.'}'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(c, false),
                      child: const Text('Cancel')),
                  FilledButton(
                      onPressed: () => Navigator.pop(c, true),
                      child: const Text('Join')),
                ],
              ),
            ) ??
            false;
        if (!go || !mounted) return;
      }
      final r = await CallRepository.postCallsLinksJoin(code, {});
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

  Widget tile(double width, IconData icon, String title, String sub,
          VoidCallback onTap) =>
      SizedBox(
        width: width,
        child: Material(
          color: surface,
          shape: softShape(18),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: accent.withValues(alpha: 0.14)),
                      child: Icon(icon, color: accent, size: 22),
                    ),
                    const SizedBox(height: 12),
                    Text(title,
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: strong)),
                    const SizedBox(height: 2),
                    Text(sub,
                        maxLines: 2,
                        style: TextStyle(
                            fontSize: 12.5, height: 1.3, color: inkMuted)),
                  ]),
            ),
          ),
        ),
      );

  Widget actions() => LayoutBuilder(builder: (context, box) {
        final w = (box.maxWidth - 10) / 2;
        return Wrap(spacing: 10, runSpacing: 10, children: [
          tile(w, Icons.call_outlined, 'New call', 'Call a person or a group',
              () => pickAndCall(groupsOnly: false)),
          tile(w, Icons.groups_outlined, 'Group call',
              'Ring everyone in a group', () => pickAndCall(groupsOnly: true)),
          tile(w, Icons.add_link, 'Create link', 'Invite anyone with a link',
              newLink),
          tile(w, Icons.login, 'Join with a link', 'Paste a link or a code',
              join),
        ]);
      });

  @override
  Widget build(BuildContext context) => Loader(
        key: ValueKey(version),
        searchHint: 'Search calls',
        load: () async => await CallRepository.getCalls() as List,
        empty: 'No calls yet. Start one above.',
        header: (_) => Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            actions(),
            const SizedBox(height: 18),
            Row(children: [
              Expanded(
                child: Text('Recent calls',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: strong)),
              ),
              TextButton(
                  onPressed: () => attempt(context, () async {
                        await CallRepository.deleteCalls();
                        reload();
                      }),
                  child:
                      Text('Clear history', style: TextStyle(color: inkMuted))),
            ]),
          ]),
        ),
        item: (c, x, _) {
          final open = ['RINGING', 'ACTIVE', 'WAITING'].contains(x['status']);
          final video = x['type'] == 'VIDEO';
          final link = x['kind'] == 'LINK';
          final out = x['initiatorId'] == Api.user['id'];
          final status = x['status'].toString().toLowerCase();
          final stamp = ago(x['createdAt'] ?? x['startedAt'] ?? x['endedAt']);
          final length = _spoken(((x['durationSeconds'] ?? 0) as num).toInt());
          final chat = x['chatId']?.toString();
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
                              if (!link) out ? 'Outgoing' : 'Incoming',
                              status,
                              if (length.isNotEmpty) length,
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
                  PopupMenuButton<String>(
                    tooltip: 'More',
                    icon: Icon(Icons.more_horiz, color: inkMuted),
                    onSelected: (v) async {
                      switch (v) {
                        case 'voice':
                          await startCall(c, chat!, video: false);
                          reload();
                        case 'video':
                          await startCall(c, chat!, video: true);
                          reload();
                        case 'link':
                          await showLink(Map<String, dynamic>.from(x));
                        case 'remove':
                          await attempt(c, () async {
                            await CallRepository.deleteCallsById(x['id']);
                            reload();
                          });
                      }
                    },
                    itemBuilder: (_) => [
                      if (chat != null && !link) ...[
                        PopupMenuItem(
                            value: 'voice', child: Text('Call back by voice')),
                        PopupMenuItem(
                            value: 'video', child: Text('Call back by video')),
                      ],
                      if (link && x['linkUrl'] != null)
                        PopupMenuItem(
                            value: 'link', child: Text('Share the link')),
                      PopupMenuItem(
                          value: 'remove', child: Text('Remove from history')),
                    ],
                  ),
              ]),
            ),
            Divider(height: 1, thickness: 1, color: inkLine),
          ]);
        },
      );
}

/// Picks one of your chats and returns its id.
class _ChatPicker extends StatefulWidget {
  const _ChatPicker();
  @override
  State<_ChatPicker> createState() => _ChatPickerState();
}

class _ChatPickerState extends State<_ChatPicker> {
  List<Map<String, dynamic>>? chats;
  String? problem;

  @override
  void initState() {
    super.initState();
    () async {
      try {
        final rows = await ChatRepository.getChats() as List;
        if (mounted) {
          setState(() => chats = [
                for (final r in rows) Map<String, dynamic>.from(r as Map)
              ]);
        }
      } catch (e) {
        if (mounted) setState(() => problem = Api.message(e));
      }
    }();
  }

  @override
  Widget build(BuildContext context) {
    final all = chats;
    return FractionallySizedBox(
      heightFactor: 0.7,
      child: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text('Send to',
                  style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: strong)),
            ),
          ),
          Expanded(
            child: all == null
                ? Center(
                    child:
                        problem == null ? const BrandSpinner() : Text(problem!))
                : all.isEmpty
                    ? Center(
                        child: Text('You have no chats yet',
                            style: TextStyle(color: inkMuted)))
                    : ListView(children: [
                        for (final c in all)
                          InkWell(
                            onTap: () =>
                                Navigator.pop(context, c['id'].toString()),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 20, vertical: 8),
                              child: Row(children: [
                                avatar(
                                    c['chatType'] == 'GROUP'
                                        ? (c['groupName'] ?? 'Group').toString()
                                        : personName(c['otherUser']),
                                    group: c['chatType'] == 'GROUP',
                                    radius: 22,
                                    url: c['chatType'] == 'GROUP'
                                        ? c['groupPhotoUrl']
                                        : (c['otherUser'] is Map
                                            ? c['otherUser']
                                                ['profilePictureUrl']
                                            : null)),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Text(
                                      c['chatType'] == 'GROUP'
                                          ? (c['groupName'] ?? 'Group')
                                              .toString()
                                          : personName(c['otherUser']),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w600,
                                          color: strong)),
                                ),
                              ]),
                            ),
                          ),
                      ]),
          ),
        ]),
      ),
    );
  }
}
