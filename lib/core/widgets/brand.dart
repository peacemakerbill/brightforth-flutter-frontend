import 'package:material_ui/material_ui.dart';
import '../ui/ui.dart';

/// The Brightforth logo. The chevrons draw in, then the name rises into place.
class BrandLogo extends StatefulWidget {
  const BrandLogo(
      {super.key, this.height = 56, this.onDark = true, this.animate = true});
  final double height;
  final bool onDark;

  /// False shows the finished logo straight away.
  final bool animate;

  @override
  State<BrandLogo> createState() => _BrandLogoState();
}

class _BrandLogoState extends State<BrandLogo>
    with SingleTickerProviderStateMixin {
  late final AnimationController controller = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1800));

  @override
  void initState() {
    super.initState();
    if (widget.animate) {
      controller.forward();
    } else {
      controller.value = 1;
    }
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  double _at(double from, double to) =>
      Interval(from, to, curve: Curves.easeOutCubic)
          .transform(controller.value);

  @override
  Widget build(BuildContext context) {
    final h = widget.height;
    final still = !widget.animate || MediaQuery.of(context).disableAnimations;
    final name = widget.onDark ? 'dark' : 'light';
    return Semantics(
      label: 'Brightforth',
      image: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: AnimatedBuilder(
          animation: controller,
          builder: (context, _) {
            final text = still ? 1.0 : _at(0.5, 1);
            return Row(mainAxisSize: MainAxisSize.min, children: [
              CustomPaint(
                size: Size.square(h),
                painter: BrandMarkPainter(
                  first: still ? 1 : _at(0.05, 0.4),
                  second: still ? 1 : _at(0.22, 0.6),
                  small: widget.onDark ? Colors.white : ink,
                ),
              ),
              SizedBox(width: h * 0.12),
              Opacity(
                opacity: text,
                child: Transform.translate(
                  offset: Offset(0, (1 - text) * h * 0.25),
                  child: Image.asset('assets/branding/wordmark-$name.png',
                      height: h * 0.77, excludeFromSemantics: true),
                ),
              ),
            ]);
          },
        ),
      ),
    );
  }
}

/// The two chevrons on their own.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 28, this.small = Colors.white});
  final double size;
  final Color small;

  @override
  Widget build(BuildContext context) => CustomPaint(
      size: Size.square(size), painter: BrandMarkPainter(small: small));
}

class BrandMarkPainter extends CustomPainter {
  const BrandMarkPainter(
      {this.first = 1,
      this.second = 1,
      this.small = Colors.white,
      this.big = coral});
  final double first;
  final double second;
  final Color small;
  final Color big;

  void _stroke(
      Canvas canvas, Path path, double amount, Color color, double width) {
    if (amount <= 0) return;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = width
      ..color = color;
    for (final m in path.computeMetrics()) {
      canvas.drawPath(m.extractPath(0, m.length * amount), paint);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100);
    _stroke(
        canvas,
        Path()
          ..moveTo(15, 29)
          ..lineTo(36, 50)
          ..lineTo(15, 71),
        first,
        small,
        14);
    _stroke(
        canvas,
        Path()
          ..moveTo(49, 16)
          ..lineTo(83, 50)
          ..lineTo(49, 84),
        second,
        big,
        18);
  }

  @override
  bool shouldRepaint(BrandMarkPainter old) =>
      old.first != first ||
      old.second != second ||
      old.small != small ||
      old.big != big;
}

/// The two chevrons lighting up in turn, for anywhere the app is waiting.
class BrandSpinner extends StatefulWidget {
  const BrandSpinner({super.key, this.size = 44, this.small});
  final double size;
  final Color? small;

  @override
  State<BrandSpinner> createState() => _BrandSpinnerState();
}

class _BrandSpinnerState extends State<BrandSpinner>
    with SingleTickerProviderStateMixin {
  late final AnimationController controller = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1400));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.of(context).disableAnimations) {
      controller.stop();
    } else if (!controller.isAnimating) {
      controller.repeat();
    }
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  /// How lit a chevron is: it rises and fades once a turn, [delay] later.
  double _glow(double delay) {
    final t = (controller.value - delay) % 1;
    final wave = t < 0.5 ? t * 2 : (1 - t) * 2;
    return 0.25 + 0.75 * Curves.easeInOut.transform(wave);
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.of(context).disableAnimations;
    return Semantics(
      label: 'Loading',
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: controller,
          builder: (context, _) => CustomPaint(
            size: Size.square(widget.size),
            painter: BrandMarkPainter(
              small: (widget.small ?? strong)
                  .withValues(alpha: still ? 1 : _glow(0)),
              big: coral.withValues(alpha: still ? 1 : _glow(0.18)),
            ),
          ),
        ),
      ),
    );
  }
}
