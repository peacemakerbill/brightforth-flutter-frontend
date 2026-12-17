import 'package:material_ui/material_ui.dart';
import '../../utils/ui.dart';

/// The Brightforth logo. The chevrons draw in, then the name rises into place.
class BrandLogo extends StatefulWidget {
  const BrandLogo({super.key, this.height = 56, this.onDark = true});
  final double height;
  final bool onDark;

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
    controller.forward();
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
    final still = MediaQuery.of(context).disableAnimations;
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
                  child: Image.asset('assets/brand/wordmark-$name.png',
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
      {this.first = 1, this.second = 1, this.small = Colors.white});
  final double first;
  final double second;
  final Color small;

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
        coral,
        18);
  }

  @override
  bool shouldRepaint(BrandMarkPainter old) =>
      old.first != first || old.second != second || old.small != small;
}
