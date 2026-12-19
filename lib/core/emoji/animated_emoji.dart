// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'dart:async';
import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';

/// Google's animated emoji are named by their code points: lower case hex, joined by underscores.
String animatedEmojiUrl(String emoji) =>
    'https://fonts.gstatic.com/s/e/notoemoji/latest/${[
      for (final r in emoji.runes) r.toRadixString(16)
    ].join('_')}/512.gif';

/// Emoji with no animation, found out the first time a picture fails to load. They show as plain emoji from then on.
final Set<String> _noAnimation = {};

/// One emoji. It plays its animation when there is one and shows the plain emoji when there is not, while a picture
/// loads, or when the device is offline.
class AnimatedEmoji extends StatelessWidget {
  const AnimatedEmoji(this.emoji,
      {super.key, this.size = 24, this.animate = true});
  final String emoji;
  final double size;
  final bool animate;

  Widget still() => SizedBox(
        width: size,
        height: size,
        child: Center(
          child: Text(emoji,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: size * 0.78, height: 1.0)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    if (!animate || _noAnimation.contains(emoji)) return still();
    final wanted = (size * MediaQuery.of(context).devicePixelRatio).round();
    final width = wanted < 48 ? 48 : (wanted > 256 ? 256 : wanted);
    return SizedBox(
      width: size,
      height: size,
      child: Image.network(
        animatedEmojiUrl(emoji),
        width: size,
        height: size,
        fit: BoxFit.contain,
        gaplessPlayback: true,
        cacheWidth: width,
        frameBuilder: (context, child, frame, sync) =>
            frame == null ? still() : child,
        errorBuilder: (context, error, stack) {
          _noAnimation.add(emoji);
          return still();
        },
      ),
    );
  }
}

/// A few emoji, large, as a message made only of emoji. They sit still until tapped, and play once when the message is
/// new, the way a big emoji does in the other messengers.
class BigEmoji extends StatefulWidget {
  const BigEmoji(this.text, {super.key, this.autoplay = false});
  final String text;
  final bool autoplay;

  @override
  State<BigEmoji> createState() => _BigEmojiState();
}

class _BigEmojiState extends State<BigEmoji> {
  bool playing = false;
  Timer? stop;

  @override
  void initState() {
    super.initState();
    if (widget.autoplay) play();
  }

  @override
  void dispose() {
    stop?.cancel();
    super.dispose();
  }

  void play() {
    stop?.cancel();
    playing = true;
    stop = Timer(const Duration(milliseconds: 3200), () {
      if (mounted) setState(() => playing = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final parts = emojiClusters(widget.text);
    final size = parts.length == 1 ? 72.0 : (parts.length == 2 ? 56.0 : 46.0);
    return GestureDetector(
      onTap: () => setState(play),
      child: Wrap(spacing: 4, children: [
        for (final e in parts)
          TweenAnimationBuilder<double>(
            key: ValueKey('$e$playing'),
            tween: Tween(begin: playing ? 0.7 : 1.0, end: 1.0),
            duration: const Duration(milliseconds: 500),
            curve: Curves.elasticOut,
            builder: (context, s, child) =>
                Transform.scale(scale: s, child: child),
            child: AnimatedEmoji(e, size: size, animate: playing),
          ),
      ]),
    );
  }
}

final RegExp _cluster = RegExp(
    r'(?:[\u{1F1E6}-\u{1F1FF}]{2}|[#*0-9]\uFE0F?\u20E3|(?:[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}\u{2190}-\u{21FF}\u{2300}-\u{23FF}\u{2B00}-\u{2BFF}\u{2900}-\u{297F}\u203C\u2049\u25AA-\u25FE\u3030\u303D\u3297\u3299])[\uFE0F\u{1F3FB}-\u{1F3FF}]?(?:\u200D[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}\u{2B00}-\u{2BFF}][\uFE0F\u{1F3FB}-\u{1F3FF}]?)*)',
    unicode: true);

/// The emoji in a text, one entry for each (a flag or a family is one).
List<String> emojiClusters(String text) =>
    [for (final m in _cluster.allMatches(text)) m.group(0)!];

/// True when a text is nothing but one to three emoji.
bool isEmojiOnly(String text) {
  final t = text.replaceAll(RegExp(r'\s+'), '');
  if (t.isEmpty) return false;
  final found = _cluster.allMatches(t).toList();
  final covered = found.fold<int>(0, (sum, m) => sum + (m.end - m.start));
  return found.isNotEmpty && found.length <= 3 && covered == t.length;
}

/// Shows an emoji popping up from [at] with a few more flying out around it, then fading away. Used when someone reacts.
void showReactionBurst(BuildContext context, String emoji, Offset at) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  final screen = MediaQuery.of(context).size;
  final from =
      at == Offset.zero ? Offset(screen.width / 2, screen.height / 2) : at;
  late final OverlayEntry entry;
  entry = OverlayEntry(
      builder: (_) =>
          _Burst(emoji: emoji, at: from, onDone: () => entry.remove()));
  overlay.insert(entry);
}

class _Burst extends StatefulWidget {
  const _Burst({required this.emoji, required this.at, required this.onDone});
  final String emoji;
  final Offset at;
  final VoidCallback onDone;

  @override
  State<_Burst> createState() => _BurstState();
}

class _BurstState extends State<_Burst> with SingleTickerProviderStateMixin {
  late final AnimationController ctl;

  @override
  void initState() {
    super.initState();
    ctl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1600))
      ..forward().whenComplete(widget.onDone);
  }

  @override
  void dispose() {
    ctl.dispose();
    super.dispose();
  }

  double unit(double v) => v < 0 ? 0 : (v > 1 ? 1 : v);

  @override
  Widget build(BuildContext context) {
    const big = 104.0;
    const small = 22.0;
    return IgnorePointer(
      child: SizedBox.expand(
        child: AnimatedBuilder(
          animation: ctl,
          builder: (context, _) {
            final t = ctl.value;
            final pop = Curves.elasticOut.transform(unit(t / 0.38));
            final rise = Curves.easeOut.transform(unit((t - 0.3) / 0.7));
            final fade = t < 0.62 ? 1.0 : unit(1 - (t - 0.62) / 0.38);
            final out = Curves.easeOutCubic.transform(unit(t / 0.75));
            final dim = t < 0.45 ? 1.0 : unit(1 - (t - 0.45) / 0.4);
            return Stack(clipBehavior: Clip.none, children: [
              for (var i = 0; i < 9; i++)
                Positioned(
                  left: widget.at.dx +
                      math.cos(i * 2 * math.pi / 9 + 0.4) * (26 + 110 * out) -
                      small / 2,
                  top: widget.at.dy +
                      math.sin(i * 2 * math.pi / 9 + 0.4) * (26 + 110 * out) -
                      small / 2 -
                      40 * rise,
                  child: Opacity(
                    opacity: dim,
                    child: Transform.scale(
                      scale: 0.5 + 0.7 * (1 - out) + 0.3,
                      child: Text(widget.emoji,
                          style: const TextStyle(
                              fontSize: small,
                              height: 1.0,
                              decoration: TextDecoration.none)),
                    ),
                  ),
                ),
              Positioned(
                left: widget.at.dx - big / 2,
                top: widget.at.dy - big / 2 - 120 * rise,
                child: Opacity(
                  opacity: fade,
                  child: Transform.scale(
                    scale: pop,
                    child: AnimatedEmoji(widget.emoji, size: big),
                  ),
                ),
              ),
            ]);
          },
        ),
      ),
    );
  }
}
