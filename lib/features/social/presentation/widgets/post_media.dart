// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'package:material_ui/material_ui.dart';
import '../../../../core/network/media.dart';
import '../../../../core/ui/ui.dart';
import '../../../../core/widgets/post_video.dart';
import 'post_card.dart';

/// A post's pictures, edge to edge, one at a time with arrows, dots and a counter. A video plays in place.
class PostMedia extends StatefulWidget {
  const PostMedia({super.key, required this.items});
  final List<Map<String, dynamic>> items;
  @override
  State<PostMedia> createState() => _PostMediaState();
}

class _PostMediaState extends State<PostMedia> {
  final pages = PageController();
  int page = 0;

  @override
  void dispose() {
    pages.dispose();
    super.dispose();
  }

  void go(int step) => pages.animateToPage(page + step,
      duration: const Duration(milliseconds: 250), curve: Curves.easeOut);

  Widget arrow(IconData icon, String tip, VoidCallback onTap) => Material(
        color: Colors.black45,
        shape: CircleBorder(),
        child: IconButton(
            tooltip: tip,
            iconSize: 18,
            visualDensity: VisualDensity.compact,
            color: Colors.white,
            icon: Icon(icon),
            onPressed: onTap),
      );

  Widget picture(int i) {
    final a = widget.items[i];
    return GestureDetector(
      onTap: () => Attachments(items: widget.items).open(context, i),
      child: Stack(fit: StackFit.expand, children: [
        Image.network(Media.url(a['id']),
            fit: BoxFit.cover,
            loadingBuilder: (x, child, progress) =>
                progress == null ? child : Container(color: tint),
            errorBuilder: (x, e, s) => Container(
                color: tint,
                child: Icon(Icons.broken_image_outlined, color: inkMuted))),
        if (a['kind'] == 'gif')
          Positioned(
              left: 10,
              bottom: 10,
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(6)),
                child: Text('GIF',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w700)),
              )),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    if (items.first['kind'] == 'video') {
      return PostVideo(url: Media.url(items.first['id']));
    }
    final n = items.length;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      // Square, but never taller than the screen comfortably shows.
      ConstrainedBox(
        constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.68),
        child: AspectRatio(
          aspectRatio: 1,
          child: Stack(children: [
            PageView(
                controller: pages,
                onPageChanged: (i) => setState(() => page = i),
                children: [for (var i = 0; i < n; i++) picture(i)]),
            if (n > 1) ...[
              Positioned(
                  top: 10,
                  right: 10,
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(20)),
                    child: Text('${page + 1}/$n',
                        style: TextStyle(color: Colors.white, fontSize: 12)),
                  )),
              if (page > 0)
                Positioned(
                    left: 8,
                    top: 0,
                    bottom: 0,
                    child: Center(
                        child: arrow(Icons.chevron_left, 'Previous picture',
                            () => go(-1)))),
              if (page < n - 1)
                Positioned(
                    right: 8,
                    top: 0,
                    bottom: 0,
                    child: Center(
                        child: arrow(Icons.chevron_right, 'Next picture',
                            () => go(1)))),
            ],
          ]),
        ),
      ),
      if (n > 1)
        Padding(
          padding: EdgeInsets.only(top: 8),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 0; i < n; i++)
              Container(
                width: 6,
                height: 6,
                margin: EdgeInsets.symmetric(horizontal: 2.5),
                decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i == page ? accent : inkLine),
              ),
          ]),
        ),
    ]);
  }
}

/// Shows a heart over the post when it is tapped twice.
class DoubleTapLove extends StatefulWidget {
  const DoubleTapLove(
      {super.key, required this.child, required this.onLove, this.onTap});
  final Widget child;
  final VoidCallback onLove;
  final VoidCallback? onTap;
  @override
  State<DoubleTapLove> createState() => _DoubleTapLoveState();
}

class _DoubleTapLoveState extends State<DoubleTapLove>
    with SingleTickerProviderStateMixin {
  late final AnimationController beat = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 800));

  @override
  void dispose() {
    beat.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onDoubleTap: () {
          beat.forward(from: 0);
          widget.onLove();
        },
        child: Stack(alignment: Alignment.center, children: [
          SizedBox(width: double.infinity, child: widget.child),
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: beat,
                builder: (context, _) {
                  final t = beat.value;
                  if (t == 0 || t == 1) return SizedBox.shrink();
                  final grow = Curves.elasticOut
                      .transform((t / 0.6).clamp(0.0, 1.0));
                  final fade = t < 0.65 ? 1.0 : (1 - t) / 0.35;
                  return Center(
                    child: Opacity(
                      opacity: fade,
                      child: Transform.scale(
                        scale: grow,
                        child: Icon(Icons.favorite,
                            size: 96,
                            color: const Color(0xFFFF5A36),
                            shadows: const [
                              Shadow(blurRadius: 24, color: Colors.black38)
                            ]),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ]),
      );
}
