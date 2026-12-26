// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import '../../../../core/ui/live_refresh.dart';
import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:dio/dio.dart';
import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';
import '../../../../core/emoji/emoji.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/format.dart';
import '../../../../core/ui/status_backdrops.dart';
import '../../../../core/ui/ui.dart';
import '../../../../core/widgets/my_picture.dart';
import '../../../../core/widgets/play_outside.dart';
import 'extras.dart';
import '../../data/services/live.dart';
import '../widgets/people.dart';
import '../widgets/pills.dart';
import 'safety.dart';
import 'status_composer.dart';
import '../../data/repositories/status_repository.dart';
import '../../../../core/compress/compressor.dart';
import '../../../../core/editor/photo_editor.dart';
import '../../../../core/editor/status_form.dart';
import '../../../../core/editor/video_edit.dart';

String get _status => '$messenger/status';

class StatusesTab extends StatefulWidget {
  const StatusesTab({super.key});
  @override
  State<StatusesTab> createState() => _StatusesTabState();
}

class _StatusesTabState extends State<StatusesTab> with LiveRefresh {
  @override
  Duration get liveEvery => const Duration(seconds: 12);

  @override
  Future<void> liveReload() => load();

  List<Map<String, dynamic>>? mine, feed;
  String? problem;
  bool posting = false;
  late final Live live =
      Live(queues: const ['status'], onEvent: (_) => load(), onConnected: load);

  @override
  void initState() {
    super.initState();
    load();
    live.start();
  }

  List<Map<String, dynamic>> _maps(dynamic rows) => [
        for (final r in (rows is List ? rows : const []))
          Map<String, dynamic>.from(r as Map)
      ];

  Future<void> load() async {
    try {
      final got = await Future.wait(
          [StatusRepository.getStatusMine(), StatusRepository.getStatusFeed()]);
      if (!mounted) return;
      setState(() {
        mine = _maps(got[0]);
        feed = _maps(got[1]);
        problem = null;
      });
    } catch (e) {
      if (mounted) setState(() => problem = Api.message(e));
    }
  }

  Future<void> post(Future<dynamic> Function() send) async {
    setState(() => posting = true);
    try {
      await send();
      await load();
      if (mounted) toast(context, 'Status posted');
    } catch (e) {
      if (mounted) toast(context, Api.message(e));
    } finally {
      if (mounted) setState(() => posting = false);
    }
  }

  Future<void> text() async {
    final v = await composeTextStatus(context);
    if (v == null || !mounted) return;
    await post(() => StatusRepository.postStatus(
        {'text': v.text, 'backgroundColor': v.backdropId}));
  }

  static const _videoKinds = [
    'mp4',
    'mov',
    'm4v',
    'webm',
    'mkv',
    'avi',
    '3gp',
    'mpeg',
    'mpg'
  ];

  Future<void> media() async {
    final file = await openFile();
    if (file == null || !mounted) return;
    final dot = file.name.lastIndexOf('.');
    final kind = dot < 0 ? '' : file.name.substring(dot + 1).toLowerCase();
    if (isEditablePicture(file.name)) {
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      final made = await openPhotoEditor(context,
          source: bytes, name: file.name, caption: true, done: 'Post');
      if (made == null || !mounted) return;
      await post(() => StatusRepository.postStatus(pictureStatus(made)));
      return;
    }
    if (isEditableVideo(file.name)) {
      final most = await storySeconds();
      if (!mounted) return;
      await attempt(context, () async {
        final made = await openVideoEditor(context, file,
            caption: true, done: 'Post', mostSeconds: most);
        if (made == null || !mounted) return;
        await post(() => StatusRepository.postStatus(pictureStatus(made)));
      });
      return;
    }
    int? most;
    if (_videoKinds.contains(kind)) {
      try {
        final s = await StatusRepository.getStatusSettings();
        most = s is Map ? (s['maxVideoSeconds'] as num?)?.toInt() : null;
      } catch (_) {
        most = null;
      }
      if (!mounted) return;
    }
    final v = await askForm(
        context, 'New status', [PanelField('Caption (optional)')],
        subtitle: most == null ? null : 'Videos can be up to $most seconds.',
        confirm: 'Post');
    if (v == null || !mounted) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    final out = await fitForSending(context, bytes, file.name);
    if (out == null || !mounted) return;
    await post(() async => StatusRepository.postStatus(FormData.fromMap({
          'file': MultipartFile.fromBytes(out.bytes, filename: out.name),
          if (v[0].isNotEmpty) 'caption': v[0],
        })));
  }

  Future<void> view(String title, List<Map<String, dynamic>> items,
      {Object? photo}) async {
    await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) =>
                StatusViewer(title: title, items: items, photo: photo)));
    load();
  }

  @override
  void dispose() {
    live.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final groups = feed, own = mine;
    if (groups == null || own == null) {
      return Center(
          child: problem == null
              ? const BrandSpinner()
              : Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(problem!),
                  const SizedBox(height: 12),
                  OutlinedButton(
                      onPressed: load, child: const Text('Try again')),
                ]));
    }
    final unseen = [
      for (final g in groups)
        if ((g['unseenCount'] ?? 0) > 0) g
    ];
    final viewed = [
      for (final g in groups)
        if ((g['unseenCount'] ?? 0) <= 0) g
    ];
    final myName = (Api.user['name'] ?? 'Me').toString();
    Widget heading(String label) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
          child: Text(label,
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.2,
                  color: inkMuted)),
        );
    Widget ring(Map<String, dynamic> g, bool fresh) {
      final user = g['user'];
      final items = _maps(g['statuses']);
      final latest = items.isEmpty ? null : items.last['createdAt'];
      final n = (g['unseenCount'] ?? 0) as num;
      final time = latest == null ? '' : ago(latest);
      return InkWell(
        onTap: () => view(personName(user), items,
            photo: user is Map ? user['profilePictureUrl'] : null),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(children: [
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(width: 2.5, color: fresh ? accent : inkLine),
              ),
              child: avatar(personName(user),
                  radius: 24,
                  url: user is Map ? user['profilePictureUrl'] : null),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(personName(user),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w600,
                            color: strong)),
                    const SizedBox(height: 2),
                    Text(
                        [fresh ? '$n new' : 'Viewed', if (time.isNotEmpty) time]
                            .join(', '),
                        style: TextStyle(fontSize: 13.5, color: inkMuted)),
                  ]),
            ),
          ]),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: load,
      child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        InkWell(
          onTap: own.isNotEmpty ? () => view('My status', own) : text,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
            child: Row(children: [
              Stack(children: [
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                        width: 2.5, color: own.isNotEmpty ? accent : inkLine),
                  ),
                  child: avatar(myName, radius: 24, url: MyPicture.url.value),
                ),
                if (own.isEmpty)
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                          color: mineBubble,
                          shape: BoxShape.circle,
                          border: Border.all(color: surface, width: 2)),
                      child:
                          const Icon(Icons.add, size: 14, color: Colors.white),
                    ),
                  ),
              ]),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('My status',
                          style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w600,
                              color: strong)),
                      const SizedBox(height: 2),
                      Text(
                          own.isEmpty
                              ? 'Share what you are up to'
                              : own.length == 1
                                  ? '1 update'
                                  : '${own.length} updates',
                          style: TextStyle(fontSize: 13.5, color: inkMuted)),
                    ]),
              ),
              RoundIcon(Icons.edit_outlined,
                  tooltip: 'Text status', onTap: posting ? null : text),
              RoundIcon(Icons.photo_camera_outlined,
                  tooltip: 'Photo, video or audio',
                  onTap: posting ? null : media),
            ]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
          child: Align(
            alignment: Alignment.centerLeft,
            child: PillButton('Past statuses',
                icon: Icons.history,
                filled: false,
                onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const PastStatusesScreen()))),
          ),
        ),
        if (groups.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(32, 48, 32, 32),
            child: Column(children: [
              Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: accent.withValues(alpha: 0.12)),
                child: Icon(Icons.auto_awesome_motion_outlined,
                    size: 38, color: accent),
              ),
              const SizedBox(height: 18),
              Text('No updates yet',
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: strong)),
              const SizedBox(height: 8),
              Text('Statuses from people you follow will show up here.',
                  textAlign: TextAlign.center,
                  style:
                      TextStyle(fontSize: 14.5, height: 1.4, color: inkMuted)),
            ]),
          ),
        if (unseen.isNotEmpty) heading('RECENT UPDATES'),
        for (final g in unseen) ring(g, true),
        if (viewed.isNotEmpty) heading('VIEWED'),
        for (final g in viewed) ring(g, false),
      ]),
    );
  }
}

class StatusViewer extends StatefulWidget {
  const StatusViewer(
      {super.key, required this.title, required this.items, this.photo});
  final String title;
  final Object? photo;
  final List<Map<String, dynamic>> items;
  @override
  State<StatusViewer> createState() => _StatusViewerState();
}

class _StatusViewerState extends State<StatusViewer>
    with SingleTickerProviderStateMixin {
  int index = 0;
  late final List<Map<String, dynamic>> items = [...widget.items];
  late final AnimationController clock = AnimationController(vsync: this);
  final ValueNotifier<double> progress = ValueNotifier<double>(0);
  final List<StreamSubscription<dynamic>> subs = [];
  VideoPlayerController? video;
  AudioPlayer? audio;

  /// The longest a video plays here, from the setting the administrators control.
  Duration videoCap = const Duration(seconds: 60);

  /// Counts the items shown, so a late answer for an earlier one is ignored.
  int turn = 0;

  /// More than zero while a finger is held down or a sheet is open.
  int stops = 0;
  bool usesClock = false;
  bool broken = false;
  bool finished = false;

  Map<String, dynamic> get current => items[index];
  String? get url => current['mediaUrl']?.toString();
  String get words => (current['text'] ?? current['caption'] ?? '').toString();

  @override
  void initState() {
    super.initState();
    clock.addListener(() => progress.value = clock.value);
    clock.addStatusListener((s) {
      if (s == AnimationStatus.completed) go(1);
    });
    seen();
    StatusRepository.getStatusSettings().then((s) {
      final n = s is Map ? s['maxVideoSeconds'] : null;
      if (n is num && n > 0) videoCap = Duration(seconds: n.toInt());
    }, onError: (_) {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) play();
    });
  }

  @override
  void dispose() {
    turn++;
    clear();
    clock.dispose();
    progress.dispose();
    super.dispose();
  }

  void seen() {
    if (items.isEmpty || current['mine'] == true) return;
    StatusRepository.postStatusView(current['id'], {})
        .then((_) {}, onError: (_) {});
  }

  /// Lets go of whatever the last item was playing.
  void clear() {
    clock.stop();
    clock.reset();
    for (final s in subs) {
      s.cancel();
    }
    subs.clear();
    video?.removeListener(onVideo);
    video?.dispose();
    video = null;
    audio?.dispose();
    audio = null;
    usesClock = false;
    broken = false;
    finished = false;
    progress.value = 0;
  }

  void runClock(Duration length) {
    if (!mounted) return;
    usesClock = true;
    clock.duration = length;
    if (stops == 0) clock.forward(from: 0);
  }

  Future<void> play() async {
    clear();
    final mine = ++turn;
    final s = current;
    final link = url;
    if (s['type'] == 'VIDEO' && link != null) {
      await playVideo(link, mine);
    } else if (s['type'] == 'AUDIO' && link != null) {
      await playAudio(link, mine);
    } else if (s['type'] == 'IMAGE' && link != null) {
      try {
        await precacheImage(NetworkImage(link), context);
      } catch (_) {
        // The picture shows its own error below.
      }
      if (mine == turn) runClock(const Duration(seconds: 6));
    } else {
      final n = (4500 + words.length * 55).clamp(5000, 12000).toInt();
      runClock(Duration(milliseconds: n));
    }
    if (mounted) setState(() {});
  }

  Future<void> playVideo(String link, int mine) async {
    if (!playsInside) {
      await playOutside(link);
      if (mine == turn && mounted) runClock(const Duration(seconds: 15));
      return;
    }
    final made = VideoPlayerController.networkUrl(Uri.parse(link));
    try {
      await made.initialize();
    } catch (_) {
      await made.dispose();
      if (mine == turn && mounted) {
        setState(() => broken = true);
        runClock(const Duration(seconds: 8));
      }
      return;
    }
    if (mine != turn || !mounted) {
      await made.dispose();
      return;
    }
    video = made;
    made.addListener(onVideo);
    setState(() {});
    if (stops == 0) await made.play();
  }

  /// Moves the bar with the video, and moves on when it has played to its end.
  void onVideo() {
    final v = video;
    if (v == null || !v.value.isInitialized || finished) return;
    if (v.value.hasError) {
      finished = true;
      setState(() => broken = true);
      runClock(const Duration(seconds: 8));
      return;
    }
    final real = v.value.duration.inMilliseconds;
    if (real <= 0) return;
    final cap = videoCap.inMilliseconds;
    final cut = cap > 0 && cap < real;
    final total = cut ? cap : real;
    final at = v.value.position.inMilliseconds;
    progress.value = (at / total).clamp(0.0, 1.0).toDouble();
    if (at >= total - 80 && (cut || !v.value.isPlaying)) {
      finished = true;
      go(1);
    }
  }

  Future<void> playAudio(String link, int mine) async {
    final player = AudioPlayer();
    audio = player;
    Duration? total;
    subs.add(player.onDurationChanged.listen((d) => total = d));
    subs.add(player.onPositionChanged.listen((at) {
      final t = total;
      if (t != null && t.inMilliseconds > 0) {
        progress.value =
            (at.inMilliseconds / t.inMilliseconds).clamp(0.0, 1.0).toDouble();
      }
    }));
    subs.add(player.onPlayerComplete.listen((_) {
      if (mine == turn) go(1);
    }));
    try {
      await player.play(UrlSource(link));
      if (stops > 0) await player.pause();
    } catch (_) {
      if (mine == turn && mounted) {
        setState(() => broken = true);
        runClock(const Duration(seconds: 3));
      }
    }
  }

  /// Holds everything still: the bar, the video and the sound.
  void hold() {
    stops++;
    clock.stop();
    video?.pause();
    audio?.pause();
    if (mounted) setState(() {});
  }

  void release() {
    if (stops > 0) stops--;
    if (stops > 0 || !mounted) return;
    if (usesClock && clock.value < 1) clock.forward();
    video?.play();
    audio?.resume();
    setState(() {});
  }

  Future<T> whilePaused<T>(Future<T> Function() job) async {
    hold();
    try {
      return await job();
    } finally {
      if (mounted) release();
    }
  }

  void go(int step) {
    if (!mounted) return;
    final next = index + step;
    if (next >= items.length) {
      Navigator.pop(context);
      return;
    }
    if (next < 0) {
      play();
      return;
    }
    setState(() => index = next);
    seen();
    play();
  }

  void tap(TapUpDetails d) {
    final width = MediaQuery.sizeOf(context).width;
    go(d.localPosition.dx < width * 0.3 ? -1 : 1);
  }

  Future<void> like() => attempt(context, () async {
        final liked = current['likedByMe'] == true;
        final r = liked
            ? await StatusRepository.deleteStatusLike(current['id'])
            : await StatusRepository.putStatusLike(current['id'], {});
        if (mounted && r is Map) {
          setState(() => items[index] = Map<String, dynamic>.from(r));
        }
      });

  Future<void> react(String emoji) => attempt(context, () async {
        final r = current['myReaction'] == emoji
            ? await StatusRepository.deleteStatusReaction(current['id'])
            : await StatusRepository.putStatusReaction(
                current['id'], {'emoji': emoji});
        if (mounted && r is Map) {
          setState(() => items[index] = Map<String, dynamic>.from(r));
        }
      });

  Future<void> comments() => whilePaused(() async {
        await showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          showDragHandle: true,
          builder: (_) => _Comments(statusId: current['id'].toString()),
        );
      });

  Future<void> insights() => whilePaused(() => attempt(context, () async {
        final r = await StatusRepository.getStatusInsights(current['id']);
        if (!mounted) return;
        final viewers = (r['viewers'] as List? ?? []);
        final likers = {
          for (final l in (r['likers'] as List? ?? [])) l['user']?['id']
        };
        await showModalBottomSheet<void>(
          context: context,
          showDragHandle: true,
          builder: (_) => ListView(children: [
            ListTile(
                title: Text(viewers.length == 1
                    ? 'Seen by 1 person'
                    : 'Seen by ${viewers.length} people')),
            for (final v in viewers)
              ListTile(
                leading: avatar(personName(v['user']),
                    radius: 18, url: v['user']?['profilePictureUrl']),
                title: Text(personName(v['user'])),
                trailing: likers.contains(v['user']?['id'])
                    ? Icon(Icons.favorite, color: accent)
                    : null,
              ),
          ]),
        );
      }));

  Future<void> delete() => whilePaused(() async {
        final yes = await confirmPanel(context,
            title: 'Delete this status?',
            message: 'People will no longer be able to see it.',
            confirm: 'Delete',
            danger: true,
            icon: Icons.delete_outline);
        if (!yes || !mounted) return;
        await attempt(context, () async {
          await StatusRepository.deleteStatusById(current['id']);
          if (!mounted) return;
          if (items.length == 1) {
            Navigator.pop(context);
            return;
          }
          setState(() {
            items.removeAt(index);
            if (index >= items.length) index = items.length - 1;
          });
          play();
        });
      });

  Color background(dynamic hex) {
    final s = (hex ?? '').toString().replaceFirst('#', '');
    final n = s.length == 6 ? int.tryParse(s, radix: 16) : null;
    return n == null ? ink : Color(0xFF000000 | n);
  }

  Widget notice(IconData icon, String text) =>
      Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, color: Colors.white70, size: 56),
        const SizedBox(height: 12),
        Text(text, style: const TextStyle(color: Colors.white70, fontSize: 15)),
      ]);

  /// Where the video cannot play inside the app (the Linux desktop build has no video player), it opens in the system player.
  Widget brokenVideo(String link) =>
      Column(mainAxisSize: MainAxisSize.min, children: [
        notice(Icons.videocam_off_outlined, 'This video cannot be played here'),
        const SizedBox(height: 16),
        PillButton('Open video',
            icon: Icons.open_in_new,
            onTap: () => unawaited(whilePaused(() => launchUrl(Uri.parse(link),
                mode: LaunchMode.externalApplication)))),
      ]);

  Widget body() {
    final s = current;
    final backdrop = statusBackdropFor(s['backgroundColor']);
    final link = url;
    final type = s['type'];
    Widget? media;
    if (link != null && type == 'IMAGE') {
      media = Image.network(link,
          fit: BoxFit.contain,
          errorBuilder: (context, error, stack) => notice(
              Icons.broken_image_outlined, 'This picture cannot be shown'));
    } else if (link != null && type == 'VIDEO') {
      final v = video;
      media = broken
          ? brokenVideo(link)
          : v != null && v.value.isInitialized
              ? AspectRatio(
                  aspectRatio: v.value.aspectRatio, child: VideoPlayer(v))
              : const SizedBox(
                  width: 40,
                  height: 40,
                  child: CircularProgressIndicator(
                      strokeWidth: 3, color: Colors.white));
    } else if (link != null) {
      media = broken
          ? notice(Icons.music_off_outlined, 'This audio cannot be played')
          : notice(Icons.graphic_eq, 'Voice status');
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (media != null) Flexible(child: media),
          if (words.isNotEmpty)
            Padding(
              padding: EdgeInsets.only(top: media == null ? 0 : 16),
              child: Text(words,
                  textAlign: TextAlign.center,
                  style: backdrop != null && media == null
                      ? statusTextStyle(backdrop, words)
                      : TextStyle(
                          color: Colors.white,
                          shadows: const [
                            Shadow(blurRadius: 8, color: Colors.black54)
                          ],
                          fontSize: media == null ? 28 : 17)),
            ),
        ]),
      ),
    );
  }

  /// The bars, the back arrow, who it is and how long ago. It sits on a dark fade so it reads on any background.
  Widget header(bool own) {
    final created = current['createdAt'];
    final when = created == null ? '' : ago(created);
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xB3000000), Color(0x00000000)]),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 10, 8, 22),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: ValueListenableBuilder<double>(
                valueListenable: progress,
                builder: (context, value, _) => Row(children: [
                  for (var i = 0; i < items.length; i++)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(2),
                          child: LinearProgressIndicator(
                              value: i < index
                                  ? 1
                                  : i == index
                                      ? value
                                      : 0,
                              minHeight: 3,
                              backgroundColor: Colors.white30,
                              valueColor:
                                  const AlwaysStoppedAnimation(Colors.white)),
                        ),
                      ),
                    ),
                ]),
              ),
            ),
            const SizedBox(height: 6),
            Row(children: [
              IconButton(
                  tooltip: 'Close',
                  color: Colors.white,
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () => Navigator.pop(context)),
              own
                  ? const MyAvatar(radius: 18)
                  : avatar(widget.title, radius: 18, url: widget.photo),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                              shadows: [
                                Shadow(blurRadius: 6, color: Colors.black54)
                              ])),
                      if (when.isNotEmpty)
                        Text(when,
                            style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 12.5,
                                shadows: [
                                  Shadow(blurRadius: 6, color: Colors.black54)
                                ])),
                    ]),
              ),
              if (stops > 0)
                const Padding(
                  padding: EdgeInsets.only(right: 12),
                  child:
                      Icon(Icons.pause_circle_outline, color: Colors.white70),
                ),
            ]),
          ]),
        ),
      ),
    );
  }

  Widget actions(bool own) {
    final s = current;
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [Color(0xB3000000), Color(0x00000000)]),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 28, 8, 6),
          child: Wrap(alignment: WrapAlignment.center, spacing: 4, children: [
            if (own) ...[
              IconButton(
                  tooltip: 'Who saw this',
                  color: Colors.white,
                  icon: const Icon(Icons.visibility_outlined),
                  onPressed: insights),
              IconButton(
                  tooltip: 'Delete',
                  color: Colors.white,
                  icon: const Icon(Icons.delete_outline),
                  onPressed: delete),
            ] else ...[
              IconButton(
                  tooltip: 'Like',
                  color: s['likedByMe'] == true ? accent : Colors.white,
                  icon: Icon(s['likedByMe'] == true
                      ? Icons.favorite
                      : Icons.favorite_border),
                  onPressed: like),
              for (final e in const [
                '\u{1F44D}',
                '\u{1F602}',
                '\u{1F62E}',
                '\u{1F64F}'
              ])
                IconButton(
                    icon: Text(e,
                        style: TextStyle(
                            fontSize: s['myReaction'] == e ? 30 : 22)),
                    onPressed: () => react(e)),
              IconButton(
                  tooltip: 'Report',
                  color: Colors.white,
                  icon: const Icon(Icons.flag_outlined),
                  onPressed: () => whilePaused(() =>
                      report(context, 'STATUS', current['id'].toString()))),
            ],
            IconButton(
                tooltip: 'Comments',
                color: Colors.white,
                icon: const Icon(Icons.mode_comment_outlined),
                onPressed: comments),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = current;
    final own = s['mine'] == true;
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final backdrop = statusBackdropFor(s['backgroundColor']);
    final pad = MediaQuery.paddingOf(context);
    return Scaffold(
      backgroundColor: background(s['backgroundColor']),
      body: Focus(
        autofocus: true,
        onKeyEvent: (node, e) {
          if (e is! KeyDownEvent) return KeyEventResult.ignored;
          if (e.logicalKey == LogicalKeyboardKey.arrowRight) {
            go(1);
          } else if (e.logicalKey == LogicalKeyboardKey.arrowLeft) {
            go(-1);
          } else if (e.logicalKey == LogicalKeyboardKey.escape) {
            Navigator.pop(context);
          } else {
            return KeyEventResult.ignored;
          }
          return KeyEventResult.handled;
        },
        child: Stack(children: [
          if (backdrop != null)
            Positioned.fill(child: StatusBackdropView(backdrop: backdrop)),
          Positioned.fill(
            child: IgnorePointer(
              child: Padding(
                padding: EdgeInsets.only(
                    top: 110 + pad.top, bottom: 90 + pad.bottom),
                child: body(),
              ),
            ),
          ),
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTapUp: tap,
              onLongPressStart: (_) => hold(),
              onLongPressEnd: (_) => release(),
              onVerticalDragEnd: (d) {
                if ((d.primaryVelocity ?? 0) > 400) Navigator.pop(context);
              },
            ),
          ),
          Positioned(top: 0, left: 0, right: 0, child: header(own)),
          Positioned(bottom: 0, left: 0, right: 0, child: actions(own)),
          if (wide) ...[
            Positioned(
              left: 24,
              top: 0,
              bottom: 0,
              child: Center(
                child: IconButton.filledTonal(
                    tooltip: 'Previous',
                    icon: const Icon(Icons.chevron_left),
                    onPressed: () => go(-1)),
              ),
            ),
            Positioned(
              right: 24,
              top: 0,
              bottom: 0,
              child: Center(
                child: IconButton.filledTonal(
                    tooltip: 'Next',
                    icon: const Icon(Icons.chevron_right),
                    onPressed: () => go(1)),
              ),
            ),
          ],
        ]),
      ),
    );
  }
}

class _Comments extends StatefulWidget {
  const _Comments({required this.statusId});
  final String statusId;
  @override
  State<_Comments> createState() => _CommentsState();
}

class _CommentsState extends State<_Comments> with LiveRefresh {
  @override
  Duration get liveEvery => const Duration(seconds: 10);

  @override
  Future<void> liveReload() => load();

  final input = TextEditingController();
  List<dynamic> rows = [];

  String get path => '$_status/${widget.statusId}/comments';

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() => attempt(context, () async {
        final r =
            await StatusRepository.getStatusComments(widget.statusId) as List;
        if (mounted) setState(() => rows = r);
      });

  Future<void> send() async {
    final text = input.text.trim();
    if (text.isEmpty) return;
    input.clear();
    await attempt(context, () async {
      await StatusRepository.postStatusComments(
          widget.statusId, {'content': text});
      await load();
    });
  }

  @override
  void dispose() {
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
                  ? const Center(child: Text('No comments yet'))
                  : ListView(children: [
                      for (final c in rows)
                        ListTile(
                          leading: avatar(personName(c['author']),
                              radius: 18,
                              url: c['author'] is Map
                                  ? c['author']['profilePictureUrl']
                                  : null),
                          title: Text(personName(c['author'])),
                          subtitle: Text((c['content'] ?? '').toString()),
                          trailing: c['canDelete'] == true
                              ? IconButton(
                                  tooltip: 'Delete comment',
                                  icon: const Icon(Icons.delete_outline),
                                  onPressed: () => attempt(context, () async {
                                        await StatusRepository
                                            .deleteStatusCommentsById(
                                                widget.statusId, c['id']);
                                        await load();
                                      }))
                              : null,
                        ),
                    ]),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: TextField(
                controller: input,
                onSubmitted: (_) => send(),
                decoration: InputDecoration(
                    hintText: 'Add a comment',
                    suffixIcon: Row(mainAxisSize: MainAxisSize.min, children: [
                      EmojiButton(controller: input),
                      IconButton(icon: const Icon(Icons.send), onPressed: send),
                    ])),
              ),
            ),
          ]),
        ),
      );
}
