import 'package:audioplayers/audioplayers.dart';
import '../screens/sound_settings.dart';
import '../../data/repositories/chat_list_repository.dart';
import 'package:file_selector/file_selector.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:video_player/video_player.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/ui.dart';
import '../../../../core/widgets/play_outside.dart';
import '../../data/repositories/chat_repository.dart';

/// Tap to start recording a voice note, tap again to send it.
class VoiceButton extends StatefulWidget {
  const VoiceButton({super.key, required this.chatId, required this.onSent});
  final String chatId;
  final VoidCallback onSent;
  @override
  State<VoiceButton> createState() => _VoiceButtonState();
}

class _VoiceButtonState extends State<VoiceButton> {
  final recorder = AudioRecorder();
  bool recording = false, sending = false;

  Future<void> toggle() => attempt(context, () async {
        if (!recording) {
          if (!await recorder.hasPermission()) {
            throw Exception('Brightforth is not allowed to use the microphone');
          }
          var path = '';
          if (!kIsWeb) {
            final dir = await getTemporaryDirectory();
            path = '${dir.path}/voice-note.wav';
          }
          await recorder.start(
              const RecordConfig(
                  encoder: AudioEncoder.wav, numChannels: 1, sampleRate: 16000),
              path: path);
          if (mounted) setState(() => recording = true);
          return;
        }
        final path = await recorder.stop();
        if (!mounted) return;
        setState(() {
          recording = false;
          sending = true;
        });
        try {
          if (path == null) throw Exception('Nothing was recorded');
          final bytes = await XFile(path).readAsBytes();
          final up = await ChatRepository.postAttachments(FormData.fromMap({
            'chatId': widget.chatId,
            'file': MultipartFile.fromBytes(bytes, filename: 'voice-note.wav'),
          }));
          await ChatRepository.postMessages(
              {'chatId': widget.chatId, 'attachmentId': up['attachmentId']});
          widget.onSent();
        } finally {
          if (mounted) setState(() => sending = false);
        }
      });

  @override
  void dispose() {
    recorder.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: recording ? 'Stop and send' : 'Record a voice note',
        color: recording ? accent : null,
        icon: Icon(recording ? Icons.stop_circle : Icons.mic_none),
        onPressed: sending ? null : toggle,
      );
}

class AudioBubble extends StatefulWidget {
  const AudioBubble({super.key, required this.url, required this.color});
  final String url;
  final Color color;
  @override
  State<AudioBubble> createState() => _AudioBubbleState();
}

class _AudioBubbleState extends State<AudioBubble> {
  AudioPlayer? player;
  bool playing = false;

  Future<void> toggle() => attempt(context, () async {
        var p = player;
        if (p == null) {
          p = player = AudioPlayer();
          p.onPlayerComplete.listen((_) {
            if (mounted) setState(() => playing = false);
          });
        }
        if (playing) {
          await p.pause();
        } else {
          await p.play(UrlSource(widget.url));
        }
        if (mounted) setState(() => playing = !playing);
      });

  @override
  void dispose() {
    player?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      Row(mainAxisSize: MainAxisSize.min, children: [
        IconButton(
            tooltip: playing ? 'Pause' : 'Play',
            color: accent,
            iconSize: 36,
            icon: Icon(playing ? Icons.pause_circle : Icons.play_circle),
            onPressed: toggle),
        Text('Voice note', style: TextStyle(color: widget.color)),
      ]);
}

class VideoBubble extends StatefulWidget {
  const VideoBubble({super.key, required this.url});
  final String url;
  @override
  State<VideoBubble> createState() => _VideoBubbleState();
}

class _VideoBubbleState extends State<VideoBubble> {
  VideoPlayerController? controller;

  Future<void> toggle() => attempt(context, () async {
        if (!playsInside) return playOutside(widget.url);
        var c = controller;
        if (c == null) {
          c = VideoPlayerController.networkUrl(Uri.parse(widget.url));
          controller = c;
          await c.initialize();
        }
        c.value.isPlaying ? await c.pause() : await c.play();
        if (mounted) setState(() {});
      });

  @override
  void dispose() {
    controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final ready = c != null && c.value.isInitialized;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: GestureDetector(
        onTap: toggle,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: AspectRatio(
            aspectRatio: ready ? c.value.aspectRatio : 16 / 9,
            child: Stack(alignment: Alignment.center, children: [
              if (ready) VideoPlayer(c) else Container(color: Colors.black87),
              if (!ready || !c.value.isPlaying)
                const Icon(Icons.play_circle, color: paper, size: 56),
            ]),
          ),
        ),
      ),
    );
  }
}

class _MessageList extends StatelessWidget {
  const _MessageList(
      {required this.title, required this.load, required this.empty});
  final String title, empty;
  final Future<dynamic> Function() load;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: Loader(
          empty: empty,
          load: () async => await load() as List,
          item: (c, x, _) => _row(x),
        ),
      );
}

Widget _row(Map<String, dynamic> x) => Card(
      child: ListTile(
        title: Text((x['content'] ?? x['fileName'] ?? 'Message').toString()),
        subtitle: Text((x['createdAt'] ?? '')
            .toString()
            .replaceFirst('T', '  ')
            .split('.')
            .first),
      ),
    );

void openStarred(BuildContext context) => Navigator.push(
    context,
    MaterialPageRoute(
        builder: (_) => _MessageList(
            title: 'Starred messages',
            load: () => ChatRepository.getStarred(),
            empty: 'Long press a message and choose Star to keep it here')));

/// Search, pinned messages, mute and disappearing messages for one chat.
class ChatTools extends StatelessWidget {
  const ChatTools(
      {super.key,
      required this.chatId,
      required this.isGroup,
      required this.onGone});
  final String chatId;
  final bool isGroup;

  /// Closes the conversation once it has left the list.
  final VoidCallback onGone;

  Future<void> run(BuildContext context, String action) =>
      attempt(context, () async {
        switch (action) {
          case 'search':
            await Navigator.push(context,
                MaterialPageRoute(builder: (_) => _Search(chatId: chatId)));
          case 'pins':
            await Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => _MessageList(
                        title: 'Pinned messages',
                        load: () => ChatRepository.getChatsPins(chatId),
                        empty: 'Nothing is pinned in this chat')));
          case 'mute':
            final p = await ChatRepository.getChatsPreferences(chatId);
            final next = p['muted'] != true;
            await ChatRepository.putChatsMute(chatId, {'muted': next});
            if (context.mounted) {
              toast(
                  context,
                  next
                      ? 'Notifications muted for this chat'
                      : 'Notifications on');
            }
          case 'sound':
            await Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => SoundSettingsScreen(chatId: chatId)));
          case 'pin':
            final on =
                !(await ChatListRepository.get()).pins.contains(chatId);
            await ChatListRepository.setPinned(chatId, on);
            if (context.mounted) {
              toast(context, on ? 'Chat pinned' : 'Chat unpinned');
            }
          case 'archive':
            final on =
                !(await ChatListRepository.get()).archived.contains(chatId);
            await ChatListRepository.setArchived(chatId, on);
            if (context.mounted) {
              toast(context, on ? 'Chat archived' : 'Chat unarchived');
              if (on) onGone();
            }
          case 'delete':
            final yes = await confirmPanel(context,
                title: 'Delete this chat?',
                message:
                    'It is removed from your list. The other person keeps their copy.',
                confirm: 'Delete');
            if (yes != true) return;
            await ChatRepository.deleteChatsById(chatId);
            if (context.mounted) {
              toast(context, 'Chat deleted');
              onGone();
            }
          case 'disappearing':
            final seconds = await pickOne<int>(
                context,
                'New messages disappear after',
                const [
                  PickOption<int>(0, 'Never'),
                  PickOption<int>(3600, '1 hour'),
                  PickOption<int>(86400, '1 day'),
                  PickOption<int>(604800, '1 week'),
                ],
                icon: Icons.timer_outlined);
            if (seconds == null) return;
            await ChatRepository.putChatsDisappearing(
                chatId, {'seconds': seconds});
            if (context.mounted) toast(context, 'Saved');
        }
      });

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
        tooltip: 'Chat tools',
        icon: const Icon(Icons.tune),
        onSelected: (v) => run(context, v),
        itemBuilder: (_) => [
          const PopupMenuItem(value: 'search', child: Text('Search messages')),
          const PopupMenuItem(value: 'pins', child: Text('Pinned messages')),
          const PopupMenuItem(value: 'mute', child: Text('Mute or unmute')),
          const PopupMenuItem(value: 'sound', child: Text('Chat settings')),
          const PopupMenuItem(
              value: 'disappearing', child: Text('Disappearing messages')),
          const PopupMenuItem(value: 'pin', child: Text('Pin or unpin chat')),
          const PopupMenuItem(
              value: 'archive', child: Text('Archive or unarchive')),
          if (!isGroup)
            const PopupMenuItem(value: 'delete', child: Text('Delete chat')),
        ],
      );
}

class _Search extends StatefulWidget {
  const _Search({required this.chatId});
  final String chatId;
  @override
  State<_Search> createState() => _SearchState();
}

class _SearchState extends State<_Search> {
  List<dynamic> results = [];
  int request = 0;

  Future<void> search(String text) async {
    final mine = ++request;
    if (text.trim().isEmpty) {
      setState(() => results = []);
      return;
    }
    try {
      final r = await ChatRepository.getChatsSearch(
          widget.chatId, Uri.encodeQueryComponent(text.trim())) as List;
      if (mounted && mine == request) setState(() => results = r);
    } catch (e) {
      if (mounted && mine == request) toast(context, Api.message(e));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: TextField(
            autofocus: true,
            onChanged: search,
            decoration: const InputDecoration(hintText: 'Search this chat'),
          ),
        ),
        body: ListView(padding: const EdgeInsets.all(12), children: [
          for (final x in results) _row(Map<String, dynamic>.from(x as Map)),
        ]),
      );
}
