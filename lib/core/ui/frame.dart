import 'package:material_ui/material_ui.dart';

/// Space at the sides of a page: a little on a phone, more as the window grows.
double pageGap(double width) => width < 600
    ? 16
    : width < 900
        ? 24
        : width < 1300
            ? 32
            : 40;

/// What to add at each side of a page that is [width] wide. It is the same at every size up to [maxWidth],
/// and past that the page stays centred at that width. [inner] is the space the page's own lists already add.
double pageSide(double width, {double maxWidth = 1600, double inner = 0}) {
  final centred = (width - maxWidth) / 2;
  final gap = pageGap(width);
  final side = centred > gap ? centred : gap;
  return side > inner ? side - inner : 0;
}

/// Padding for a scrolling list that follows the same rule as [PageFrame].
EdgeInsets pageInsets(double width,
    {double maxWidth = 1600,
    double inner = 0,
    double top = 0,
    double bottom = 0}) {
  final s = pageSide(width, maxWidth: maxWidth, inner: inner);
  return EdgeInsets.fromLTRB(s, top, s, bottom);
}

/// Gives a screen even space at its sides, and keeps it from stretching across a very wide window.
class PageFrame extends StatelessWidget {
  const PageFrame(
      {super.key, required this.child, this.maxWidth = 1600, this.inner = 0});
  final Widget child;
  final double maxWidth;
  final double inner;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) => Padding(
          padding: EdgeInsets.symmetric(
              horizontal: pageSide(box.maxWidth, maxWidth: maxWidth, inner: inner)),
          child: child,
        ),
      );
}

/// Filters and strips that run past the window: a row you can scroll sideways with arrows at the ends, a dragging mouse or the wheel.
class HStrip extends StatefulWidget {
  const HStrip({super.key, required this.children, this.gap = 10});
  final List<Widget> children;
  final double gap;

  @override
  State<HStrip> createState() => _HStripState();
}

class _HStripState extends State<HStrip> {
  final scroll = ScrollController();
  bool before = false;
  bool after = false;

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  void measure(ScrollMetrics m) {
    final b = m.pixels > 1;
    final a = m.pixels < m.maxScrollExtent - 1;
    if (b != before || a != after) setState(() {
      before = b;
      after = a;
    });
  }

  void move(int dir) {
    if (!scroll.hasClients) return;
    final p = scroll.position;
    final to = (p.pixels + dir * p.viewportDimension * 0.7)
        .clamp(0.0, p.maxScrollExtent)
        .toDouble();
    scroll.animateTo(to,
        duration: const Duration(milliseconds: 240), curve: Curves.easeOut);
  }

  Widget arrow(IconData icon, int dir, bool on) => SizedBox(
        width: 34,
        child: IconButton(
          padding: EdgeInsets.zero,
          tooltip: dir < 0 ? 'Scroll left' : 'Scroll right',
          icon: Icon(icon, size: 22),
          onPressed: on ? () => move(dir) : null,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final strip = ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
      child: NotificationListener<ScrollMetricsNotification>(
        onNotification: (n) {
          measure(n.metrics);
          return false;
        },
        child: NotificationListener<ScrollNotification>(
          onNotification: (n) {
            measure(n.metrics);
            return false;
          },
          child: SingleChildScrollView(
            controller: scroll,
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (var i = 0; i < widget.children.length; i++) ...[
                if (i > 0) SizedBox(width: widget.gap),
                widget.children[i],
              ],
            ]),
          ),
        ),
      ),
    );
    return Row(children: [
      if (before || after) arrow(Icons.chevron_left, -1, before),
      Expanded(child: strip),
      if (before || after) arrow(Icons.chevron_right, 1, after),
    ]);
  }
}
