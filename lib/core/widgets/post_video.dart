// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';
import '../ui/ui.dart';
import 'play_outside.dart';

/// A video in a post. It loads when it is first played, with a play button, a progress bar and sound control.
class PostVideo extends StatefulWidget {
  const PostVideo({super.key, required this.url});
  final String url;

  @override
  State<PostVideo> createState() => _PostVideoState();
}

class _PostVideoState extends State<PostVideo> {
  VideoPlayerController? controller;
  bool loading = false;
  bool failed = false;

  Future<void> toggle() async {
    if (!playsInside) return playOutside(widget.url);
    if (controller == null) {
      setState(() => loading = true);
      final made = VideoPlayerController.networkUrl(Uri.parse(widget.url));
      try {
        await made.initialize();
      } catch (_) {
        await made.dispose();
        if (mounted) {
          setState(() {
            loading = false;
            failed = true;
          });
        }
        return;
      }
      made.addListener(() {
        if (mounted) setState(() {});
      });
      controller = made;
      loading = false;
    }
    final c = controller!;
    if (c.value.isPlaying) {
      await c.pause();
    } else {
      if (c.value.position >= c.value.duration) await c.seekTo(Duration.zero);
      await c.play();
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final ready = c != null && c.value.isInitialized;
    final playing = ready && c.value.isPlaying;
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Container(
        color: Colors.black,
        child: AspectRatio(
          aspectRatio: ready ? c.value.aspectRatio : 16 / 9,
          child: Stack(alignment: Alignment.center, children: [
            if (ready) VideoPlayer(c),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: failed ? null : toggle,
              child: SizedBox.expand(
                child: Center(
                  child: failed
                      ? Text('This video cannot be played',
                          style: TextStyle(color: Colors.white70))
                      : loading
                          ? SizedBox(
                              width: 32,
                              height: 32,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2.5, color: Colors.white))
                          : playing
                              ? SizedBox.shrink()
                              : DecoratedBox(
                                  decoration: BoxDecoration(
                                      color: Colors.black54,
                                      shape: BoxShape.circle),
                                  child: Padding(
                                      padding: EdgeInsets.all(10),
                                      child: Icon(Icons.play_arrow_rounded,
                                          color: Colors.white, size: 44))),
                ),
              ),
            ),
            if (ready)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Row(children: [
                  IconButton(
                      tooltip: playing ? 'Pause' : 'Play',
                      icon: Icon(playing ? Icons.pause : Icons.play_arrow,
                          color: Colors.white),
                      onPressed: toggle),
                  Expanded(
                    child: VideoProgressIndicator(c,
                        allowScrubbing: true,
                        colors: VideoProgressColors(
                            playedColor: accent,
                            bufferedColor: Colors.white24,
                            backgroundColor: Colors.white12)),
                  ),
                  IconButton(
                      tooltip: c.value.volume == 0 ? 'Unmute' : 'Mute',
                      icon: Icon(
                          c.value.volume == 0
                              ? Icons.volume_off
                              : Icons.volume_up,
                          color: Colors.white),
                      onPressed: () =>
                          c.setVolume(c.value.volume == 0 ? 1 : 0)),
                ]),
              ),
          ]),
        ),
      ),
    );
  }
}
