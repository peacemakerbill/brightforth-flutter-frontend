// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import '../../../../core/ui/live_refresh.dart';
import 'dart:async';
import 'package:flutter/services.dart';
import 'package:livekit_client/livekit_client.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/network/api.dart';
import '../../../../core/services/sounds.dart';
import '../../../../core/ui/format.dart';
import '../../../../core/ui/toasts.dart';
import '../../../../core/ui/ui.dart';
import '../../data/services/live.dart';
import '../widgets/people.dart';
import '../widgets/pills.dart';
import '../widgets/stamps.dart';
import '../../data/repositories/chat_repository.dart';
import '../../data/repositories/call_repository.dart';
import '../../../social/presentation/widgets/person_panel.dart';
import 'conversation.dart';
import 'group_info.dart';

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
      if (Sounds.prefs.value.confirmCall) {
        final yes = await confirmPanel(context,
            title: video ? 'Start a video call?' : 'Start a voice call?',
            confirm: 'Call');
        if (yes != true || !context.mounted) return;
      }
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
    mic = !Sounds.prefs.value.startMuted;
    camera = call['type'] == 'VIDEO' && !Sounds.prefs.value.cameraOff;
    room.addListener(update);
    listener = room.createListener()..on<RoomDisconnectedEvent>((_) => close());
    live.start();
    connect();
  }

  /// The caller hears a tone until somebody else is in the call.
  bool waitingTone = false;

  void waitTone() {
    final alone = !gone &&
        status.isEmpty &&
        room.remoteParticipants.isEmpty &&
        call['initiatorId'] == Api.user['id'];
    if (alone == waitingTone) return;
    waitingTone = alone;
    alone ? Sounds.startWaiting() : Sounds.stopRinging();
  }

  void update() {
    waitTone();
    if (mounted) setState(() {});
  }

  @override
  void deactivate() {
    if (waitingTone) Sounds.stopRinging();
    waitingTone = false;
    super.deactivate();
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
          'The call could not connect. Check your connection and try again.';
      debugPrint('call: $e');
      update();
      return;
    }
    try {
      if (mic) await room.localParticipant?.setMicrophoneEnabled(true);
    } catch (e) {
      mic = false;
      if (mounted) toast(context, Api.message(e));
    }
    if (camera) {
      try {
        await room.localParticipant?.setCameraEnabled(true);
      } catch (e) {
        camera = false;
        if (mounted) toast(context, Api.message(e));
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
          leading: avatar((p['displayName'] ?? '?').toString(),
              radius: 18, url: p['profilePictureUrl']),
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

class _CallChatState extends State<_CallChat> with LiveRefresh {
  @override
  Duration get liveEvery => const Duration(seconds: 5);

  @override
  Future<void> liveReload() async {
    final r = await CallRepository.getCallsMessages(widget.callId) as List;
    if (mounted) setState(() => rows = r);
  }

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
  late final Live live = Live(
      queues: const ['calls', 'messages'], onEvent: onLive, onConnected: () {});
  String? ringing;

  /// Messages already announced, and what is known about each chat.
  final Set<String> heard = {};
  final Map<String, bool> groups = {};

  Future<void> announce(Map<dynamic, dynamic> m) async {
    final id = '${m['id']}', chat = '${m['chatId']}';
    if (m['senderId'] == Api.user['id'] ||
        m['messageType'] == 'CALL' ||
        m['editedAt'] != null ||
        m['deletedForEveryone'] == true ||
        !heard.add(id)) {
      return;
    }
    try {
      final preferences = await ChatRepository.getChatsPreferences(chat);
      if (preferences['muted'] == true) return;
      if (!groups.containsKey(chat)) {
        for (final c in await ChatRepository.getChats() as List) {
          groups['${c['id']}'] = c['chatType'] == 'GROUP';
        }
      }
    } catch (_) {}
    if (!mounted) return;
    Sounds.message(chat, group: groups[chat] ?? false);
    final prefs = Sounds.prefs.value;
    if (prefs.popups && Sounds.openChat != chat && !prefs.quietAt(DateTime.now())) {
      final words = '${m['content'] ?? ''}'.trim();
      Toasts.show(
          !prefs.popupText
              ? 'You have a new message'
              : (words.isEmpty ? 'Sent an attachment' : (words.length > 120 ? '${words.substring(0, 120)}...' : words)),
          kind: ToastKind.info,
          title: '${m['senderName'] ?? 'New message'}');
    }
  }
  Route<void>? dialog;
  static bool linkHandled = false;

  @override
  void initState() {
    super.initState();
    Sounds.load();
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
    final yes = await confirmPanel(context,
        title: 'Join this call?',
        message: 'Your microphone will turn on when you join.',
        confirm: 'Join',
        cancel: 'Not now');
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
    Sounds.stopRinging();
    if (d != null && d.isActive) d.navigator?.removeRoute(d);
  }

  void onLive(LiveEvent e) {
    final b = e.body;
    if (b is! Map || !mounted) return;
    if (e.queue == 'messages') {
      announce(b);
      return;
    }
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
    Sounds.startRinging();
    final route = DialogRoute<void>(
      context: context,
      barrierDismissible: false,
      builder: (c) => IncomingCallCard(
        name: '$from',
        video: video,
        onDecline: () {
          dismiss();
          CallRepository.postCallsDecline(id, {})
              .then((_) {}, onError: (_) {});
        },
        onAccept: () {
          dismiss();
          attempt(context, () async {
            final r = await CallRepository.postCallsJoin(id, {});
            if (mounted) await _enter(context, r);
          });
        },
      ),
    );
    dialog = route;
    Navigator.of(context).push(route);
  }

  @override
  void dispose() {
    Sounds.stopRinging();
    live.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The ringing screen: who is calling, with rings spreading from their picture, and two large buttons.
class IncomingCallCard extends StatefulWidget {
  const IncomingCallCard(
      {super.key,
      required this.name,
      required this.video,
      required this.onDecline,
      required this.onAccept});
  final String name;
  final bool video;
  final VoidCallback onDecline, onAccept;
  @override
  State<IncomingCallCard> createState() => _IncomingCallCardState();
}

class _IncomingCallCardState extends State<IncomingCallCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController pulse = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1600))
    ..repeat();

  @override
  void dispose() {
    pulse.dispose();
    super.dispose();
  }

  Widget answer(IconData icon, String label, Color color, VoidCallback onTap) =>
      Column(mainAxisSize: MainAxisSize.min, children: [
        Material(
          color: color,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
                width: 68,
                height: 68,
                child: Icon(icon, color: Colors.white, size: 30)),
          ),
        ),
        const SizedBox(height: 8),
        Text(label,
            style: const TextStyle(color: Colors.white, fontSize: 13)),
      ]);

  @override
  Widget build(BuildContext context) => Dialog(
        backgroundColor: const Color(0xFF111B21),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(28, 32, 28, 28),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(widget.video ? 'Incoming video call' : 'Incoming voice call',
                  style: const TextStyle(color: Color(0xFF8696A0), fontSize: 14)),
              const SizedBox(height: 16),
              SizedBox(
                width: 170,
                height: 170,
                child: AnimatedBuilder(
                  animation: pulse,
                  builder: (context, child) =>
                      Stack(alignment: Alignment.center, children: [
                    for (final shift in const [0.0, 0.5])
                      Builder(builder: (context) {
                        final at = (pulse.value + shift) % 1;
                        return Container(
                          width: 100 + 70 * at,
                          height: 100 + 70 * at,
                          decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                  color: Colors.white
                                      .withValues(alpha: 0.35 * (1 - at)),
                                  width: 2)),
                        );
                      }),
                    child!,
                  ]),
                  child: avatar(widget.name, radius: 50),
                ),
              ),
              const SizedBox(height: 12),
              Text(widget.name,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w700)),
              const SizedBox(height: 30),
              Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                answer(Icons.call_end, 'Decline', const Color(0xFFE5484D),
                    widget.onDecline),
                answer(widget.video ? Icons.videocam : Icons.call, 'Accept',
                    const Color(0xFF2DA44E), widget.onAccept),
              ]),
            ]),
          ),
        ),
      );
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
      if (t.isEmpty) people = [];
    });
    ticket++;
    if (t.isEmpty || kind == 'groups') return;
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
  Map<String, Map<String, dynamic>> chats = {};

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

  Future<void> copyLink(Map<String, dynamic> call) =>
      copyLinkText(context, call['linkUrl'].toString());

  Future<void> emailLink(Map<String, dynamic> call) => emailLinkTo(
      context, call['title']?.toString(), call['linkUrl'].toString());

  Future<void> sendInChat(Map<String, dynamic> call) => sendLinkInChat(
      context, call['title']?.toString(), call['linkUrl'].toString());

  Future<void> openLinks() async {
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => const CallLinksScreen()));
    reload();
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
                  PillButton('Manage links', icon: Icons.link, filled: false,
                      onTap: () {
                    Navigator.pop(c);
                    openLinks();
                  }),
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
        final go = await confirmPanel(context,
            title: (pre['title'] ?? 'Join this call').toString(),
            message:
                'Hosted by $host. ${n == 0 ? 'Nobody has joined yet.' : n == 1 ? '1 person is in the call.' : '$n people are in the call.'}',
            confirm: 'Join');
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
        load: () async {
          // The chats give each call its picture. The history works without them.
          try {
            chats = {
              for (final c in await ChatRepository.getChats() as List)
                '${c['id']}': Map<String, dynamic>.from(c as Map)
            };
          } catch (_) {}
          return await CallRepository.getCalls() as List;
        },
        empty: 'No calls yet. Start one above.',
        header: (_) => Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            actions(),
            const SizedBox(height: 18),
            CallLinksStrip(key: ValueKey(version), onOpen: openLinks),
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
                  onPressed: () async {
                    final yes = await confirmPanel(context,
                        title: 'Clear your call history?',
                        message: 'Every call is removed from your history only.',
                        confirm: 'Clear');
                    if (!yes || !context.mounted) return;
                    await attempt(context, () async {
                      await CallRepository.deleteCalls();
                      reload();
                    });
                  },
                  child:
                      Text('Clear history', style: TextStyle(color: inkMuted))),
            ]),
          ]),
        ),
        item: (c, x, _) {
          final call = Map<String, dynamic>.from(x as Map);
          return _CallRow(
              call: call,
              name: label(call),
              chat: chats[call['chatId']?.toString()],
              onReload: reload,
              onShare: () => showLink(call));
        },
      );
}

/// One call in the history: who it was with, how it went, and one tap to message or call again.
class _CallRow extends StatelessWidget {
  const _CallRow(
      {required this.call,
      required this.name,
      required this.chat,
      required this.onReload,
      required this.onShare});
  final Map<String, dynamic> call;
  final String name;

  /// The chat the call was made in, when it is known.
  final Map<String, dynamic>? chat;
  final VoidCallback onReload, onShare;

  bool get link => call['kind'] == 'LINK';
  bool get group => chat?['chatType'] == 'GROUP' || call['groupId'] != null;

  /// The other person in a call between two.
  Map<dynamic, dynamic>? get other {
    if (group || link) return null;
    for (final p in (call['participants'] as List? ?? [])) {
      if (p is Map && p['userId'] != Api.user['id']) return p;
    }
    return null;
  }

  String? get peerId {
    final o = chat?['otherUser'];
    if (!group && o is Map) return o['id']?.toString();
    return other?['userId']?.toString();
  }

  Object? get photo {
    if (group) return chat?['groupPhotoUrl'];
    final o = chat?['otherUser'];
    return (o is Map ? o['profilePictureUrl'] : null) ??
        other?['profilePictureUrl'];
  }

  void profile(BuildContext context) {
    final groupId = (chat?['groupId'] ?? call['groupId'])?.toString();
    if (group && groupId != null) {
      Navigator.push(
          context,
          MaterialPageRoute<void>(
              builder: (_) => GroupInfoScreen(groupId: groupId)));
      return;
    }
    final id = peerId;
    if (id != null) showPerson(context, id, name: name);
  }

  void message(BuildContext context, String chatId) => Navigator.push(
      context,
      MaterialPageRoute<void>(
          builder: (_) => ConversationScreen(
              chatId: chatId,
              title: name,
              groupId: (chat?['groupId'] ?? call['groupId'])?.toString(),
              peerId: peerId,
              photo: photo)));

  Widget action(IconData icon, String tip, VoidCallback onTap) => IconButton(
      tooltip: tip,
      icon: Icon(icon, color: accent, size: 21),
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 36, height: 36),
      onPressed: onTap);

  Future<void> remove(BuildContext context) async {
    final yes = await confirmPanel(context,
        title: 'Remove this call?',
        message: 'It is removed from your history only.',
        confirm: 'Remove');
    if (!yes || !context.mounted) return;
    await attempt(context, () async {
      await CallRepository.deleteCallsById(call['id']);
      onReload();
    });
  }

  @override
  Widget build(BuildContext context) {
    final open = ['RINGING', 'ACTIVE', 'WAITING'].contains(call['status']);
    final video = call['type'] == 'VIDEO';
    final out = call['initiatorId'] == Api.user['id'];
    final status = call['status'].toString().toLowerCase();
    final bad = const ['missed', 'declined', 'cancelled'].contains(status);
    final stamp = ago(call['createdAt'] ?? call['startedAt'] ?? call['endedAt']);
    final length = _spoken(((call['durationSeconds'] ?? 0) as num).toInt());
    final chatId = call['chatId']?.toString();
    final detail = [
      if (bad) (out ? 'No answer' : 'Missed') else if (length.isNotEmpty) length,
      if (stamp.isNotEmpty) stamp
    ].join(', ');
    return Column(children: [
      InkWell(
        onTap: chatId == null || link ? null : () => message(context, chatId),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(children: [
            InkWell(
              customBorder: const CircleBorder(),
              onTap: () => profile(context),
              child: link
                  ? CircleAvatar(
                      radius: 23,
                      backgroundColor: tint,
                      child: Icon(Icons.link, color: strong))
                  : avatar(name, group: group, radius: 23, url: photo),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w600,
                            color: bad && !out
                                ? const Color(0xFFE5484D)
                                : strong)),
                    const SizedBox(height: 2),
                    Row(children: [
                      Icon(
                          bad && !out
                              ? Icons.call_missed
                              : (out ? Icons.call_made : Icons.call_received),
                          size: 14,
                          color: bad
                              ? const Color(0xFFE5484D)
                              : const Color(0xFF2DA44E)),
                      const SizedBox(width: 4),
                      Icon(video ? Icons.videocam_outlined : Icons.call_outlined,
                          size: 14, color: inkMuted),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(detail,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 13, color: inkMuted)),
                      ),
                    ]),
                  ]),
            ),
            if (open)
              PillButton('Join',
                  onTap: () => attempt(context, () async {
                        final r = await CallRepository.postCallsJoin(
                            call['id'], {});
                        if (context.mounted) await _enter(context, r);
                        onReload();
                      }))
            else if (chatId != null && !link) ...[
              action(Icons.chat_bubble_outline, 'Message',
                  () => message(context, chatId)),
              action(Icons.call_outlined, 'Voice call', () async {
                await startCall(context, chatId, video: false);
                onReload();
              }),
              action(Icons.videocam_outlined, 'Video call', () async {
                await startCall(context, chatId, video: true);
                onReload();
              }),
            ] else if (link && call['linkUrl'] != null)
              action(Icons.ios_share, 'Share the link', onShare),
            SizedBox(
              width: 28,
              child: PopupMenuButton<String>(
                tooltip: 'More',
                padding: EdgeInsets.zero,
                icon: Icon(Icons.more_vert, color: inkMuted, size: 19),
                onSelected: (v) {
                  if (v == 'profile') profile(context);
                  if (v == 'remove') remove(context);
                },
                itemBuilder: (_) => [
                  if (!link)
                    PopupMenuItem(
                        value: 'profile',
                        child: Text(group ? 'Group info' : 'View profile')),
                  const PopupMenuItem(
                      value: 'remove', child: Text('Remove from history')),
                ],
              ),
            ),
          ]),
        ),
      ),
      Divider(height: 1, thickness: 1, color: inkLine),
    ]);
  }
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

// ------------------------------------------------------------------ the links the person made

String _span(int hours) {
  if (hours >= 24 && hours % 24 == 0) {
    final d = hours ~/ 24;
    return d == 1 ? '1 day' : '$d days';
  }
  return hours == 1 ? '1 hour' : '$hours hours';
}

Future<void> copyLinkText(BuildContext context, String url) async {
  await Clipboard.setData(ClipboardData(text: url));
  if (context.mounted) toast(context, 'Link copied');
}

Future<void> emailLinkTo(
    BuildContext context, String? title, String url) async {
  final name = (title == null || title.isEmpty) ? 'Brightforth call' : title;
  final subject = Uri.encodeComponent('Join my call: $name');
  final body = Uri.encodeComponent('Join the call here:\n$url');
  final ok = await launchUrl(Uri.parse('mailto:?subject=$subject&body=$body'));
  if (!ok && context.mounted) {
    toast(context, 'No email app is set up on this device');
  }
}

Future<void> sendLinkInChat(
    BuildContext context, String? title, String url) async {
  final chat = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (c) => const _ChatPicker(),
  );
  if (chat == null || !context.mounted) return;
  final name = (title == null || title.isEmpty) ? 'my call' : title;
  await attempt(context, () async {
    await ChatRepository.postMessages(
        {'chatId': chat, 'content': 'Join $name: $url'});
    if (context.mounted) toast(context, 'Link sent');
  });
}

(String, Color) _linkState(String state) => switch (state) {
      'ACTIVE' => ('Active', accent),
      'EXPIRED' => ('Expired', inkMuted),
      'REVOKED' => ('Revoked', coral),
      _ => ('Ended', inkMuted),
    };

Widget _statePill(String state) {
  final (label, color) = _linkState(state);
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
    decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20)),
    child: Text(label,
        style: TextStyle(
            fontSize: 11.5, fontWeight: FontWeight.w700, color: color)),
  );
}

/// Runs one change to a link and says so. True when it worked.
Future<bool> _change(
    BuildContext context, Future<dynamic> Function() job, String done) async {
  var ok = false;
  await attempt(context, () async {
    await job();
    ok = true;
  });
  if (ok && context.mounted) toast(context, done);
  return ok;
}

/// Everything the person can do with one of their links. True when the link changed, so the list should be read again.
Future<bool> manageLink(BuildContext context, Map<String, dynamic> link) async {
  final state = (link['state'] ?? 'ENDED').toString();
  final live = state == 'ACTIVE';
  final url = (link['url'] ?? '').toString();
  final id = link['id'].toString();
  final locked = link['locked'] == true;
  final name = (link['title'] ?? '').toString();
  final people = [
    for (final x in (link['people'] as List? ?? const [])) x.toString()
  ];
  final joinedNow = ((link['joinedNow'] ?? 0) as num).toInt();
  final joins = ((link['totalJoins'] ?? 0) as num).toInt();
  final ends = chatTime(link['expiresAt']);
  final made = chatTime(link['createdAt']);

  final choice = await showPanel<String>(context,
      title: name.isEmpty ? 'Call link' : name,
      subtitle: made == null
          ? null
          : 'Made ${chatDayLabel(made)}, ${chatClock(made)}',
      icon: link['type'] == 'VIDEO'
          ? Icons.videocam_outlined
          : Icons.call_outlined,
      maxWidth: 520, builder: (c) {
    Widget action(IconData icon, String title, String key,
            {String? sub, bool danger = false}) =>
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(icon, color: danger ? coral : accent),
          title: Text(title,
              style: TextStyle(
                  fontWeight: FontWeight.w600, color: danger ? coral : strong)),
          subtitle: sub == null ? null : Text(sub),
          onTap: () => Navigator.pop(c, key),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        _statePill(state),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
              [
                if (ends != null)
                  live
                      ? 'Works until ${chatDayLabel(ends)}, ${chatClock(ends)}'
                      : 'Ran out ${chatDayLabel(ends)}, ${chatClock(ends)}',
                if (joinedNow > 0) '$joinedNow in the call now',
              ].join(', '),
              style: TextStyle(fontSize: 13.5, color: inkMuted)),
        ),
      ]),
      if (live)
        Container(
          margin: const EdgeInsets.only(top: 14),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
              color: tint, borderRadius: BorderRadius.circular(14)),
          child: SelectableText(url,
              style: TextStyle(fontSize: 14, color: strong)),
        ),
      if (joins > 0 || people.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 14),
          child: PanelNote(
              [
                joins == 1 ? 'Joined 1 time' : 'Joined $joins times',
                if (people.isNotEmpty) people.take(8).join(', '),
              ].join('. '),
              icon: Icons.group_outlined),
        ),
      const SizedBox(height: 8),
      if (live) ...[
        action(Icons.play_arrow, 'Start now', 'start',
            sub: 'Join the call yourself'),
        action(Icons.copy, 'Copy link', 'copy'),
        action(Icons.chat_bubble_outline, 'Send in a chat', 'chat'),
        action(Icons.mail_outline, 'Email', 'email'),
      ],
      if (state != 'REVOKED')
        action(Icons.update, live ? 'Extend' : 'Open again', 'extend',
            sub: live
                ? 'Keep it working for longer'
                : 'Make it work again for a while'),
      action(Icons.edit_outlined, 'Rename', 'rename'),
      if (live)
        action(locked ? Icons.lock_open_outlined : Icons.lock_outline,
            locked ? 'Let new people join' : 'Stop new people joining', 'lock',
            sub: 'People already in the call can stay'),
      if (live)
        action(Icons.link_off, 'Revoke link', 'revoke',
            sub: 'It stops working now and the call ends', danger: true),
      action(Icons.delete_outline, 'Delete', 'delete',
          sub: 'Remove it from your list', danger: true),
    ]);
  });
  if (choice == null || !context.mounted) return false;

  switch (choice) {
    case 'start':
      await attempt(context, () async {
        final r = await CallRepository.postCallsJoin(id, {});
        if (context.mounted) await _enter(context, r);
      });
      return true;
    case 'copy':
      await copyLinkText(context, url);
      return false;
    case 'chat':
      await sendLinkInChat(context, name, url);
      return false;
    case 'email':
      await emailLinkTo(context, name, url);
      return false;
    case 'extend':
      final most = ((link['maxHours'] ?? 168) as num).toInt();
      final steps = <int, String>{
        for (final e in const {1: '1 hour', 24: '1 day', 72: '3 days'}.entries)
          if (e.key < most) e.key: e.value
      };
      steps[most] = 'The longest allowed (${_span(most)})';
      final hours = await pickOne<int>(
          context,
          live ? 'Extend by' : 'Open again for',
          [for (final e in steps.entries) PickOption<int>(e.key, e.value)],
          icon: Icons.update);
      if (hours == null || !context.mounted) return false;
      return _change(
          context,
          () => CallRepository.postCallsLinksExtend(id, {'hours': hours}),
          live ? 'Link extended' : 'The link works again');
    case 'rename':
      final v = await askForm(
          context,
          'Rename link',
          [
            PanelField('Name',
                initial: name, hint: 'Weekly check in', maxLength: 80)
          ],
          confirm: 'Save',
          icon: Icons.edit_outlined);
      if (v == null || !context.mounted) return false;
      return _change(
          context,
          () => CallRepository.putCallsLinksById(id, {'title': v[0]}),
          'Name saved');
    case 'lock':
      return _change(
          context,
          () => CallRepository.postCallsLock(id, {'locked': !locked}),
          locked ? 'New people can join again' : 'No one new can join');
    case 'revoke':
      final yes = await confirmPanel(context,
          title: 'Revoke this link?',
          message:
              'It stops working straight away, and anyone in the call is disconnected.',
          confirm: 'Revoke',
          danger: true,
          icon: Icons.link_off);
      if (!yes || !context.mounted) return false;
      return _change(context, () => CallRepository.postCallsLinksRevoke(id, {}),
          'Link revoked');
    case 'delete':
      final sure = await confirmPanel(context,
          title: 'Delete this link?',
          message: live
              ? 'It stops working, and it is removed from your list.'
              : 'It is removed from your list.',
          confirm: 'Delete',
          danger: true,
          icon: Icons.delete_outline);
      if (!sure || !context.mounted) return false;
      return _change(context, () => CallRepository.deleteCallsLinksById(id),
          'Link deleted');
    default:
      return false;
  }
}

/// One link in a list: what it is, how it stands and a button to copy it. Tapping it opens everything that can be done.
class _LinkTile extends StatelessWidget {
  const _LinkTile({required this.link, required this.onChanged});
  final Map<String, dynamic> link;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final state = (link['state'] ?? 'ENDED').toString();
    final live = state == 'ACTIVE';
    final url = (link['url'] ?? '').toString();
    final name = (link['title'] ?? '').toString();
    final ends = chatTime(link['expiresAt']);
    final joinedNow = ((link['joinedNow'] ?? 0) as num).toInt();
    final joins = ((link['totalJoins'] ?? 0) as num).toInt();
    final meta = [
      if (ends != null)
        live
            ? 'Until ${chatDayLabel(ends)}, ${chatClock(ends)}'
            : 'Ran out ${chatDayLabel(ends)}, ${chatClock(ends)}',
      if (joinedNow > 0) '$joinedNow in the call',
      if (joins > 0) (joins == 1 ? '1 join' : '$joins joins'),
    ].join(', ');
    return Material(
      color: surface,
      shape: softShape(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () async {
          if (await manageLink(context, link)) onChanged();
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
          child: Row(children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: live ? accent.withValues(alpha: 0.16) : tint),
              child: Icon(
                  link['type'] == 'VIDEO'
                      ? Icons.videocam_outlined
                      : Icons.call_outlined,
                  color: live ? accent : inkMuted,
                  size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Flexible(
                        child: Text(name.isEmpty ? 'Call link' : name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                                color: strong)),
                      ),
                      const SizedBox(width: 8),
                      _statePill(state),
                    ]),
                    if (meta.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(meta,
                            style: TextStyle(fontSize: 12.5, color: inkMuted)),
                      ),
                    if (live)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(url,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12.5, color: inkMuted)),
                      ),
                  ]),
            ),
            if (live)
              IconButton(
                  tooltip: 'Copy link',
                  icon: const Icon(Icons.copy, size: 20),
                  onPressed: () => copyLinkText(context, url))
            else
              const Icon(Icons.chevron_right),
          ]),
        ),
      ),
    );
  }
}

/// A short list of the links that work, on the Calls tab, so they are always there to copy or manage.
class CallLinksStrip extends StatefulWidget {
  const CallLinksStrip({super.key, required this.onOpen});
  final VoidCallback onOpen;
  @override
  State<CallLinksStrip> createState() => _CallLinksStripState();
}

class _CallLinksStripState extends State<CallLinksStrip> with LiveRefresh {
  @override
  Duration get liveEvery => const Duration(seconds: 20);

  @override
  Future<void> liveReload() => load();

  List<Map<String, dynamic>>? links;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final rows = await CallRepository.getCallsLinksMine() as List;
      if (!mounted) return;
      setState(() =>
          links = [for (final r in rows) Map<String, dynamic>.from(r as Map)]);
    } catch (_) {
      if (mounted) setState(() => links = []);
    }
  }

  @override
  Widget build(BuildContext context) {
    final all = links;
    final live = [
      for (final l in all ?? const <Map<String, dynamic>>[])
        if (l['state'] == 'ACTIVE') l
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(
          child: Text('Your call links',
              style: TextStyle(
                  fontSize: 16, fontWeight: FontWeight.w700, color: strong)),
        ),
        TextButton(
            onPressed: widget.onOpen,
            child: Text(
                all == null || all.isEmpty
                    ? 'Open'
                    : 'Manage all (${all.length})',
                style: TextStyle(color: accent))),
      ]),
      if (all != null && live.isEmpty)
        Text(
            all.isEmpty
                ? 'Links you create stay here, so you can copy, extend or revoke them later.'
                : 'None of your links works right now. Open the list to bring one back.',
            style: TextStyle(fontSize: 13.5, height: 1.4, color: inkMuted))
      else
        for (final l in live.take(3))
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _LinkTile(link: l, onChanged: load),
          ),
    ]);
  }
}

/// Every link the person made, with its state, and what can be done with each: copy, share, extend, rename, lock, revoke, delete.
class CallLinksScreen extends StatefulWidget {
  const CallLinksScreen({super.key});
  @override
  State<CallLinksScreen> createState() => _CallLinksScreenState();
}

class _CallLinksScreenState extends State<CallLinksScreen> with LiveRefresh {
  @override
  Duration get liveEvery => const Duration(seconds: 15);

  @override
  Future<void> liveReload() => load();

  List<Map<String, dynamic>>? links;
  String? problem;
  String show = 'all';

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final rows = await CallRepository.getCallsLinksMine() as List;
      if (!mounted) return;
      setState(() {
        problem = null;
        links = [for (final r in rows) Map<String, dynamic>.from(r as Map)];
      });
    } catch (e) {
      if (mounted) setState(() => problem = Api.message(e));
    }
  }

  Future<void> create() async {
    final body = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => const _NewLink(),
    );
    if (body == null || !mounted) return;
    var made = false;
    await attempt(context, () async {
      await CallRepository.postCallsLinks(body);
      made = true;
    });
    if (!made || !mounted) return;
    await load();
    final first = links;
    if (!mounted || first == null || first.isEmpty) return;
    if (await manageLink(context, first.first)) await load();
  }

  @override
  Widget build(BuildContext context) {
    final all = links;
    final shown = [
      for (final l in all ?? const <Map<String, dynamic>>[])
        if (show == 'all' ||
            (show == 'active'
                ? l['state'] == 'ACTIVE'
                : l['state'] != 'ACTIVE'))
          l
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Call links'), actions: [
        IconButton(
            tooltip: 'New link',
            icon: const Icon(Icons.add_link),
            onPressed: create),
        const SizedBox(width: 6),
      ]),
      body: all == null
          ? Center(
              child: problem == null
                  ? const CircularProgressIndicator()
                  : Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(problem!),
                      const SizedBox(height: 12),
                      OutlinedButton(
                          onPressed: load, child: const Text('Try again')),
                    ]))
          : RefreshIndicator(
              onRefresh: load,
              child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  children: [
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 720),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(spacing: 8, runSpacing: 8, children: [
                                PillChip('All (${all.length})',
                                    on: show == 'all',
                                    onTap: () => setState(() => show = 'all')),
                                PillChip('Active',
                                    on: show == 'active',
                                    onTap: () =>
                                        setState(() => show = 'active')),
                                PillChip('Past',
                                    on: show == 'past',
                                    onTap: () => setState(() => show = 'past')),
                              ]),
                              const SizedBox(height: 14),
                              if (shown.isEmpty)
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                      vertical: 48, horizontal: 16),
                                  child: Center(
                                    child: Text(
                                        all.isEmpty
                                            ? 'You have not made a call link yet. Use the button at the top to make one.'
                                            : 'No links in this view.',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                            height: 1.4, color: inkMuted)),
                                  ),
                                )
                              else
                                for (final l in shown)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 10),
                                    child: _LinkTile(link: l, onChanged: load),
                                  ),
                            ]),
                      ),
                    ),
                  ]),
            ),
    );
  }
}
