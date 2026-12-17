import 'package:material_ui/material_ui.dart';
import 'package:livekit_client/livekit_client.dart';
import '../../../../../core/network/api.dart';
import '../../../../../core/ui/ui.dart';
import '../../../data/repositories/legacy_chat_repository.dart';

class CallScreen extends StatefulWidget {
  const CallScreen({super.key, required this.conversationId});
  final String conversationId;
  @override
  State<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends State<CallScreen> {
  final room = Room();
  String status = 'Connecting...';
  bool mic = true, camera = true, sharing = false;

  @override
  void initState() {
    super.initState();
    room.addListener(update);
    join();
  }

  void update() {
    if (mounted) setState(() {});
  }

  Future<void> join() async {
    try {
      final r = await LegacyChatRepository.postConversationsCall(
          widget.conversationId, {});
      await room.connect(r['url'] as String, r['token'] as String);
      await room.localParticipant?.setMicrophoneEnabled(true);
      await room.localParticipant?.setCameraEnabled(true);
      status = '';
    } catch (e) {
      status = Api.message(e);
    }
    update();
  }

  Iterable<VideoTrack> get tracks sync* {
    final people = <Participant>[
      if (room.localParticipant != null) room.localParticipant!,
      ...room.remoteParticipants.values,
    ];
    for (final p in people) {
      for (final pub in p.videoTrackPublications) {
        final t = pub.track;
        if (t is VideoTrack && !pub.muted) yield t;
      }
    }
  }

  @override
  void dispose() {
    room.removeListener(update);
    room.disconnect().whenComplete(room.dispose);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final me = room.localParticipant;
    return Scaffold(
      backgroundColor: Colors.black,
      body: status.isNotEmpty
          ? Center(child: Text(status, style: const TextStyle(color: paper)))
          : GridView.extent(
              maxCrossAxisExtent: 520,
              children: [for (final t in tracks) VideoTrackRenderer(t)]),
      bottomNavigationBar: SafeArea(
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          IconButton(
              color: paper,
              icon: Icon(mic ? Icons.mic : Icons.mic_off),
              onPressed: () => attempt(context, () async {
                    await me?.setMicrophoneEnabled(!mic);
                    setState(() => mic = !mic);
                  })),
          IconButton(
              color: paper,
              icon: Icon(camera ? Icons.videocam : Icons.videocam_off),
              onPressed: () => attempt(context, () async {
                    await me?.setCameraEnabled(!camera);
                    setState(() => camera = !camera);
                  })),
          IconButton(
              color: paper,
              icon:
                  Icon(sharing ? Icons.stop_screen_share : Icons.screen_share),
              onPressed: () => attempt(context, () async {
                    await me?.setScreenShareEnabled(!sharing);
                    setState(() => sharing = !sharing);
                  })),
          IconButton(
              color: Colors.red,
              icon: const Icon(Icons.call_end),
              onPressed: () => Navigator.pop(context)),
        ]),
      ),
    );
  }
}
