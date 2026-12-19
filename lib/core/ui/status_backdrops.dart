// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'backgrounds.dart';

/// The three kinds of background a text status can sit on.
enum StatusBackdropGroup { colours, patterns, animated }

/// One background for a text status: a pair of colours, one of the fine patterns, or a slow animation.
/// The id is what is stored with the status.
class StatusBackdrop {
  const StatusBackdrop(this.id, this.label, this.group, this.text,
      {this.colors = const [], this.post, this.motion});
  final String id, label;
  final StatusBackdropGroup group;
  final Color text;
  final List<Color> colors;
  final PostBackground? post;
  final String? motion;
}

const _white = Color(0xFFFFFFFF);

const _colours = <StatusBackdrop>[
  StatusBackdrop('tone-ink', 'Ink', StatusBackdropGroup.colours, _white,
      colors: [Color(0xFF16181D), Color(0xFF2B3039)]),
  StatusBackdrop('tone-royal', 'Royal', StatusBackdropGroup.colours, _white,
      colors: [Color(0xFF1B3A8A), Color(0xFF2F6FDB)]),
  StatusBackdrop('tone-teal', 'Teal', StatusBackdropGroup.colours, _white,
      colors: [Color(0xFF0E5A5F), Color(0xFF1B9AA0)]),
  StatusBackdrop('tone-green', 'Green', StatusBackdropGroup.colours, _white,
      colors: [Color(0xFF14532D), Color(0xFF2E9E5B)]),
  StatusBackdrop('tone-amber', 'Amber', StatusBackdropGroup.colours, _white,
      colors: [Color(0xFFB45309), Color(0xFFF2A33A)]),
  StatusBackdrop('tone-coral', 'Coral', StatusBackdropGroup.colours, _white,
      colors: [Color(0xFFB93A1E), Color(0xFFFF6B4A)]),
  StatusBackdrop('tone-rose', 'Rose', StatusBackdropGroup.colours, _white,
      colors: [Color(0xFF9D174D), Color(0xFFE5518D)]),
  StatusBackdrop('tone-violet', 'Violet', StatusBackdropGroup.colours, _white,
      colors: [Color(0xFF4C1D95), Color(0xFF8B5CF6)]),
  StatusBackdrop(
      'tone-sky', 'Sky', StatusBackdropGroup.colours, Color(0xFF0B2A3D),
      colors: [Color(0xFFBFE3F7), Color(0xFF8CCBEE)]),
  StatusBackdrop(
      'tone-blush', 'Blush', StatusBackdropGroup.colours, Color(0xFF4A1020),
      colors: [Color(0xFFFAD4D8), Color(0xFFF4A9B6)]),
  StatusBackdrop(
      'tone-lemon', 'Lemon', StatusBackdropGroup.colours, Color(0xFF3D2F00),
      colors: [Color(0xFFFFF3B0), Color(0xFFFFD966)]),
  StatusBackdrop(
      'tone-sage', 'Sage', StatusBackdropGroup.colours, Color(0xFF1E3318),
      colors: [Color(0xFFD9E8D0), Color(0xFFB4D0A4)]),
];

const _animated = <StatusBackdrop>[
  StatusBackdrop(
      'motion-aurora', 'Aurora', StatusBackdropGroup.animated, _white,
      colors: [
        Color(0xFF07131F),
        Color(0xFF2DD4BF),
        Color(0xFF8B5CF6),
        Color(0xFF38BDF8)
      ],
      motion: 'aurora'),
  StatusBackdrop(
      'motion-bubbles', 'Bubbles', StatusBackdropGroup.animated, _white,
      colors: [Color(0xFF0B4F6C), Color(0xFF1BA0C8)], motion: 'bubbles'),
  StatusBackdrop(
      'motion-night', 'Night sky', StatusBackdropGroup.animated, _white,
      colors: [Color(0xFF050816), Color(0xFF1B1F4B)], motion: 'night'),
  StatusBackdrop('motion-tides', 'Tides', StatusBackdropGroup.animated, _white,
      colors: [Color(0xFF083D77), Color(0xFF0E7FA8)], motion: 'tides'),
  StatusBackdrop(
      'motion-embers', 'Embers', StatusBackdropGroup.animated, _white,
      colors: [Color(0xFF1C0A05), Color(0xFF5A1A0A)], motion: 'embers'),
  StatusBackdrop('motion-prism', 'Prism', StatusBackdropGroup.animated, _white,
      colors: [
        Color(0xFF7C3AED),
        Color(0xFF2563EB),
        Color(0xFF06B6D4),
        Color(0xFFEC4899)
      ],
      motion: 'prism'),
];

final List<StatusBackdrop> _patterns = [
  for (final b in postBackgrounds)
    StatusBackdrop(b.id, b.label, StatusBackdropGroup.patterns, b.text,
        post: b),
];

/// Every background in one group, in the order they are offered.
List<StatusBackdrop> statusBackdrops(StatusBackdropGroup group) =>
    switch (group) {
      StatusBackdropGroup.colours => _colours,
      StatusBackdropGroup.patterns => _patterns,
      StatusBackdropGroup.animated => _animated,
    };

List<StatusBackdrop> get allStatusBackdrops =>
    [..._colours, ..._patterns, ..._animated];

/// The background with this id. A plain colour such as #1B3A8A, from statuses posted before there were choices, becomes a flat one.
StatusBackdrop? statusBackdropFor(Object? id) {
  final s = (id ?? '').toString();
  if (s.isEmpty) return null;
  for (final b in allStatusBackdrops) {
    if (b.id == s) return b;
  }
  final hex = s.replaceFirst('#', '');
  final n = hex.length == 6 ? int.tryParse(hex, radix: 16) : null;
  if (n == null) return null;
  final c = Color(0xFF000000 | n);
  return StatusBackdrop(s, 'Colour', StatusBackdropGroup.colours,
      c.computeLuminance() > 0.55 ? Color(0xFF1B1B1F) : _white,
      colors: [c, c]);
}

/// The words of a status: large when short, and lifted off the moving backgrounds by a soft shadow.
TextStyle statusTextStyle(StatusBackdrop b, String text) {
  final base = b.post != null
      ? backgroundTextStyle(b.post!, text)
      : TextStyle(
          color: b.text,
          fontSize: backgroundTextSize(text),
          fontWeight: FontWeight.w700,
          height: 1.3);
  return b.motion == null
      ? base
      : base.copyWith(
          shadows: [Shadow(color: Color(0x66000000), blurRadius: 10)]);
}

/// A background filling its space, with anything given as the child on top.
/// The animated ones loop every 24 seconds, and stand still when the device is set to reduce motion.
class StatusBackdropView extends StatefulWidget {
  const StatusBackdropView({super.key, required this.backdrop, this.child});
  final StatusBackdrop backdrop;
  final Widget? child;

  @override
  State<StatusBackdropView> createState() => _StatusBackdropViewState();
}

class _StatusBackdropViewState extends State<StatusBackdropView>
    with SingleTickerProviderStateMixin {
  late final AnimationController clock =
      AnimationController(vsync: this, duration: Duration(seconds: 24));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.disableAnimationsOf(context);
    if (widget.backdrop.motion == null || still) {
      clock.stop();
      clock.value = 0.3;
    } else if (!clock.isAnimating) {
      clock.repeat();
    }
  }

  @override
  void didUpdateWidget(StatusBackdropView old) {
    super.didUpdateWidget(old);
    if (old.backdrop.id != widget.backdrop.id) didChangeDependencies();
  }

  @override
  void dispose() {
    clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.backdrop;
    final child = widget.child ?? SizedBox.shrink();
    if (b.post != null) {
      return SizedBox.expand(
          child: BackgroundCanvas(
              background: b.post!, clip: false, minHeight: 0, child: child));
    }
    if (b.motion != null) {
      return SizedBox.expand(
          child: CustomPaint(painter: _MotionPainter(b, clock), child: child));
    }
    return SizedBox.expand(
      child: DecoratedBox(
        decoration: BoxDecoration(
            gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: b.colors)),
        child: child,
      ),
    );
  }
}

/// A small preview of a background, for choosing one.
class StatusBackdropSwatch extends StatelessWidget {
  const StatusBackdropSwatch(
      {super.key,
      required this.backdrop,
      required this.selected,
      required this.onTap});
  final StatusBackdrop backdrop;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final b = backdrop;
    if (b.post != null) {
      return BackgroundSwatch(
          background: b.post, selected: selected, onTap: onTap);
    }
    return Semantics(
      label: b.label,
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
                color: selected ? _white : Colors.transparent, width: 2.5),
          ),
          padding: EdgeInsets.all(2),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(9),
            child: b.motion != null
                ? CustomPaint(
                    painter: _MotionPainter(b, AlwaysStoppedAnimation(0.3)),
                    size: Size.infinite)
                : DecoratedBox(
                    decoration: BoxDecoration(
                        gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: b.colors))),
          ),
        ),
      ),
    );
  }
}

const _tau = math.pi * 2;

/// Draws the moving backgrounds. Every movement repeats a whole number of times in one loop, so the loop has no seam.
class _MotionPainter extends CustomPainter {
  _MotionPainter(this.b, this.clock) : super(repaint: clock) {
    final r = math.Random(b.id.hashCode);
    final count = switch (b.motion) {
      'bubbles' => 22,
      'night' => 90,
      'embers' => 44,
      _ => 0,
    };
    for (var i = 0; i < count; i++) {
      _bits.add(_Bit(
          r.nextDouble(), r.nextDouble(), r.nextDouble(), 1 + r.nextInt(3)));
    }
  }

  final StatusBackdrop b;
  final Animation<double> clock;
  final List<_Bit> _bits = [];

  double get _t => clock.value;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    if (b.motion == 'aurora') {
      canvas.drawRect(rect, Paint()..color = b.colors.first);
    } else if (b.motion != 'prism') {
      canvas.drawRect(
          rect,
          Paint()
            ..shader = LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [b.colors.first, b.colors.last]).createShader(rect));
    }
    switch (b.motion) {
      case 'aurora':
        _aurora(canvas, size);
      case 'bubbles':
        _bubbles(canvas, size);
      case 'night':
        _night(canvas, size);
      case 'tides':
        _tides(canvas, size);
      case 'embers':
        _embers(canvas, size);
      case 'prism':
        _prism(canvas, size);
    }
  }

  void _aurora(Canvas canvas, Size size) {
    final reach = math.min(size.width, size.height) * 0.9;
    const spin = [1, 2, 1];
    const turn = [0.0, 0.33, 0.66];
    for (var i = 0; i < 3; i++) {
      final a = _tau * (_t * spin[i] + turn[i]);
      final c = Offset(size.width * (0.5 + 0.34 * math.sin(a)),
          size.height * (0.5 + 0.3 * math.cos(a)));
      final color = b.colors[i + 1];
      canvas.drawCircle(
          c,
          reach,
          Paint()
            ..shader = RadialGradient(colors: [
              color.withValues(alpha: 0.55),
              color.withValues(alpha: 0)
            ]).createShader(Rect.fromCircle(center: c, radius: reach)));
    }
  }

  void _bubbles(Canvas canvas, Size size) {
    final unit = math.min(size.width, size.height);
    for (final p in _bits) {
      final rise = (_t * p.k + p.c) % 1;
      final y = size.height * (1.1 - rise * 1.25);
      final x =
          size.width * p.a + unit * 0.02 * math.sin(_tau * (_t * p.k + p.b));
      final r = unit * (0.02 + 0.06 * p.b);
      canvas.drawCircle(Offset(x, y), r,
          Paint()..color = Color.fromRGBO(255, 255, 255, 0.10));
      canvas.drawCircle(
          Offset(x, y),
          r,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2
            ..color = Color.fromRGBO(255, 255, 255, 0.28));
    }
  }

  void _night(Canvas canvas, Size size) {
    for (final p in _bits) {
      final wave = 0.5 + 0.5 * math.sin(_tau * (_t * (p.k + 1) * 2 + p.c));
      final alpha = 0.2 + 0.8 * wave * wave;
      canvas.drawCircle(
          Offset(size.width * p.a, size.height * p.b),
          0.6 + 1.3 * p.c,
          Paint()..color = Color.fromRGBO(255, 255, 255, alpha));
    }
    for (var s = 0; s < 2; s++) {
      final run = (_t * 2 + s * 0.5) % 1;
      if (run > 0.12) continue;
      final f = run / 0.12;
      final from = Offset(size.width * (0.15 + 0.5 * s), size.height * 0.12);
      final head = from + Offset(size.width * 0.35, size.height * 0.22) * f;
      final tail = head - Offset(size.width * 0.12, size.height * 0.08);
      canvas.drawLine(
          tail,
          head,
          Paint()
            ..strokeWidth = 1.6
            ..strokeCap = StrokeCap.round
            ..shader = LinearGradient(colors: [
              Color.fromRGBO(255, 255, 255, 0),
              Color.fromRGBO(255, 255, 255, 0.85 * (1 - f))
            ]).createShader(Rect.fromPoints(tail, head)));
    }
  }

  void _tides(Canvas canvas, Size size) {
    const rows = [0.52, 0.62, 0.72, 0.84];
    const speed = [1, -1, 2, -2];
    for (var i = 0; i < rows.length; i++) {
      final path = Path()..moveTo(0, size.height);
      for (double x = 0; x <= size.width + 8; x += 8) {
        final y = size.height * rows[i] +
            size.height *
                0.025 *
                math.sin(_tau *
                    (x / size.width * (1.5 + i * 0.5) +
                        _t * speed[i] +
                        i * 0.2));
        path.lineTo(x, y);
      }
      path
        ..lineTo(size.width, size.height)
        ..close();
      canvas.drawPath(path,
          Paint()..color = Color.fromRGBO(255, 255, 255, 0.07 + i * 0.03));
    }
  }

  void _embers(Canvas canvas, Size size) {
    final glow = Offset(size.width / 2, size.height * 1.05);
    final reach = size.width * 0.9;
    final pulse = 0.28 + 0.1 * math.sin(_tau * _t * 2);
    canvas.drawCircle(
        glow,
        reach,
        Paint()
          ..shader = RadialGradient(colors: [
            Color.fromRGBO(255, 120, 40, pulse),
            Color.fromRGBO(255, 120, 40, 0)
          ]).createShader(Rect.fromCircle(center: glow, radius: reach)));
    for (final p in _bits) {
      final rise = (_t * p.k + p.c) % 1;
      final x = size.width * p.a +
          size.width * 0.03 * math.sin(_tau * (_t * p.k * 2 + p.b));
      final y = size.height * (1.05 - rise * 1.1);
      final heat = Color.lerp(Color(0xFFFFD27A), Color(0xFFFF5A1F), rise)!;
      canvas.drawCircle(Offset(x, y), 1.2 + 2.4 * p.b,
          Paint()..color = heat.withValues(alpha: (1 - rise) * 0.9));
    }
  }

  void _prism(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final loop = [...b.colors, b.colors.first];
    canvas.drawRect(
        rect,
        Paint()
          ..shader = SweepGradient(
                  colors: loop, transform: GradientRotation(_tau * _t))
              .createShader(Rect.fromCircle(
                  center: rect.center, radius: size.longestSide)));
    canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color.fromRGBO(0, 0, 0, 0.05),
                Color.fromRGBO(0, 0, 0, 0.30)
              ]).createShader(rect));
  }

  @override
  bool shouldRepaint(_MotionPainter old) => old.b.id != b.id;
}

/// One bubble, star or spark: where it sits, how big it is, when it starts and how many times it repeats in a loop.
class _Bit {
  const _Bit(this.a, this.b, this.c, this.k);
  final double a, b, c;
  final int k;
}
