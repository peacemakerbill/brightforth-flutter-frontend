import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:material_ui/material_ui.dart';

/// The colours of one theme in one mode.
class Palette {
  const Palette({
    required this.bg,
    required this.surface,
    required this.deep,
    required this.accent,
    required this.text,
    required this.muted,
    required this.line,
    required this.field,
  });

  final Color bg;
  final Color surface;
  final Color deep;
  final Color accent;
  final Color text;
  final Color muted;
  final Color line;
  final Color field;
}

/// The pattern drawn behind the screens. Every theme has its own.
enum BackdropStyle {
  lattice,
  tide,
  canopy,
  orbit,
  strata,
  halftone,
  silk,
  constellation
}

class ThemeSpec {
  const ThemeSpec({
    required this.id,
    required this.name,
    required this.note,
    required this.style,
    required this.light,
    required this.dark,
  });

  final String id;
  final String name;
  final String note;
  final BackdropStyle style;
  final Palette light;
  final Palette dark;
}

const themes = <ThemeSpec>[
  ThemeSpec(
    id: 'brightforth',
    name: 'Brightforth',
    note: 'Graphite and coral, with a fine lattice',
    style: BackdropStyle.lattice,
    light: Palette(
        bg: Color(0xFFF4F4F6),
        surface: Color(0xFFFFFFFF),
        deep: Color(0xFF101014),
        accent: Color(0xFFFF5A36),
        text: Color(0xFF101014),
        muted: Color(0xFF62626C),
        line: Color(0xFFE4E4E8),
        field: Color(0xFFD4D4DB)),
    dark: Palette(
        bg: Color(0xFF0E0E12),
        surface: Color(0xFF17171D),
        deep: Color(0xFF0A0A0D),
        accent: Color(0xFFFF6A47),
        text: Color(0xFFF2F2F5),
        muted: Color(0xFFA0A0AC),
        line: Color(0xFF2A2A33),
        field: Color(0xFF3A3A45)),
  ),
  ThemeSpec(
    id: 'ocean',
    name: 'Ocean',
    note: 'Deep teal, with slow rolling tides',
    style: BackdropStyle.tide,
    light: Palette(
        bg: Color(0xFFEDF4F5),
        surface: Color(0xFFFFFFFF),
        deep: Color(0xFF0B2F3A),
        accent: Color(0xFF0E8A9A),
        text: Color(0xFF0B2229),
        muted: Color(0xFF55707A),
        line: Color(0xFFD9E7EA),
        field: Color(0xFFC3D6DA)),
    dark: Palette(
        bg: Color(0xFF071619),
        surface: Color(0xFF0E2428),
        deep: Color(0xFF0A1C20),
        accent: Color(0xFF36B5C4),
        text: Color(0xFFE6F3F5),
        muted: Color(0xFF8CAAB1),
        line: Color(0xFF1A3A40),
        field: Color(0xFF285058)),
  ),
  ThemeSpec(
    id: 'forest',
    name: 'Forest',
    note: 'Evergreen, with a honeycomb canopy',
    style: BackdropStyle.canopy,
    light: Palette(
        bg: Color(0xFFF1F5F1),
        surface: Color(0xFFFFFFFF),
        deep: Color(0xFF14301F),
        accent: Color(0xFF2F8F5B),
        text: Color(0xFF11221A),
        muted: Color(0xFF5C6E63),
        line: Color(0xFFDDE6DF),
        field: Color(0xFFC7D5CB)),
    dark: Palette(
        bg: Color(0xFF0A130E),
        surface: Color(0xFF111F17),
        deep: Color(0xFF0C1912),
        accent: Color(0xFF4FC083),
        text: Color(0xFFE9F2EC),
        muted: Color(0xFF8FA79A),
        line: Color(0xFF1F3328),
        field: Color(0xFF2E4A3B)),
  ),
  ThemeSpec(
    id: 'dusk',
    name: 'Dusk',
    note: 'Indigo, with orbits turning slowly',
    style: BackdropStyle.orbit,
    light: Palette(
        bg: Color(0xFFF3F2F8),
        surface: Color(0xFFFFFFFF),
        deep: Color(0xFF25204A),
        accent: Color(0xFF6556D8),
        text: Color(0xFF18162E),
        muted: Color(0xFF66647E),
        line: Color(0xFFE3E1EF),
        field: Color(0xFFCDCBE0)),
    dark: Palette(
        bg: Color(0xFF0D0C1A),
        surface: Color(0xFF17152B),
        deep: Color(0xFF110F22),
        accent: Color(0xFF9488FF),
        text: Color(0xFFEEEDF8),
        muted: Color(0xFF9C9AB8),
        line: Color(0xFF2A2745),
        field: Color(0xFF3B3860)),
  ),
  ThemeSpec(
    id: 'sandstone',
    name: 'Sandstone',
    note: 'Warm clay, with drifting strata',
    style: BackdropStyle.strata,
    light: Palette(
        bg: Color(0xFFF7F3EE),
        surface: Color(0xFFFFFFFF),
        deep: Color(0xFF3A2A1E),
        accent: Color(0xFFB8601C),
        text: Color(0xFF26190F),
        muted: Color(0xFF78685A),
        line: Color(0xFFEAE1D6),
        field: Color(0xFFD8CBBB)),
    dark: Palette(
        bg: Color(0xFF140E0A),
        surface: Color(0xFF1F1610),
        deep: Color(0xFF1A120D),
        accent: Color(0xFFE58B3D),
        text: Color(0xFFF5ECE3),
        muted: Color(0xFFB09B88),
        line: Color(0xFF33261C),
        field: Color(0xFF4A382A)),
  ),
  ThemeSpec(
    id: 'slate',
    name: 'Slate',
    note: 'Steel blue, with a pulsing halftone',
    style: BackdropStyle.halftone,
    light: Palette(
        bg: Color(0xFFF2F4F6),
        surface: Color(0xFFFFFFFF),
        deep: Color(0xFF1F2933),
        accent: Color(0xFF3B6EA8),
        text: Color(0xFF17202A),
        muted: Color(0xFF5F6B78),
        line: Color(0xFFDEE3E8),
        field: Color(0xFFC9D1D9)),
    dark: Palette(
        bg: Color(0xFF0C1015),
        surface: Color(0xFF151B22),
        deep: Color(0xFF10151B),
        accent: Color(0xFF6FA3DB),
        text: Color(0xFFE9EDF1),
        muted: Color(0xFF93A0AD),
        line: Color(0xFF232C36),
        field: Color(0xFF33404D)),
  ),
  ThemeSpec(
    id: 'rose',
    name: 'Rose',
    note: 'Garnet and rose, with flowing silk',
    style: BackdropStyle.silk,
    light: Palette(
        bg: Color(0xFFF8F3F5),
        surface: Color(0xFFFFFFFF),
        deep: Color(0xFF3B1426),
        accent: Color(0xFFC2395B),
        text: Color(0xFF2A0F1B),
        muted: Color(0xFF7A6169),
        line: Color(0xFFEBDDE2),
        field: Color(0xFFD9C6CE)),
    dark: Palette(
        bg: Color(0xFF150910),
        surface: Color(0xFF21121A),
        deep: Color(0xFF1B0E15),
        accent: Color(0xFFE8678A),
        text: Color(0xFFF8ECF0),
        muted: Color(0xFFB79AA5),
        line: Color(0xFF3A2430),
        field: Color(0xFF52353F)),
  ),
  ThemeSpec(
    id: 'midnight',
    name: 'Midnight',
    note: 'Navy and gold, with a quiet constellation',
    style: BackdropStyle.constellation,
    light: Palette(
        bg: Color(0xFFF3F4F8),
        surface: Color(0xFFFFFFFF),
        deep: Color(0xFF101A3A),
        accent: Color(0xFFB07F12),
        text: Color(0xFF0F1530),
        muted: Color(0xFF5E6482),
        line: Color(0xFFE1E4EF),
        field: Color(0xFFCBD0E2)),
    dark: Palette(
        bg: Color(0xFF070B1C),
        surface: Color(0xFF0E1530),
        deep: Color(0xFF0A1024),
        accent: Color(0xFFE0B04A),
        text: Color(0xFFEEF0F8),
        muted: Color(0xFF959BBA),
        line: Color(0xFF1D2548),
        field: Color(0xFF2B3562)),
  ),
];

class AppFont {
  const AppFont(this.id, this.label, this.family, this.note);
  final String id;
  final String label;
  final String family;
  final String note;
}

const fonts = <AppFont>[
  AppFont('inter', 'Inter', 'Inter', 'Clean and neutral'),
  AppFont('poppins', 'Poppins', 'Poppins', 'Geometric and friendly'),
  AppFont('source', 'Source Sans', 'SourceSans3', 'Calm and easy to read'),
  AppFont('nunito', 'Nunito', 'Nunito', 'Soft and rounded'),
  AppFont('lora', 'Lora', 'Lora', 'A refined serif for reading'),
  AppFont('playfair', 'Playfair Display', 'PlayfairDisplay',
      'Editorial and elegant'),
  AppFont('grotesk', 'Space Grotesk', 'SpaceGrotesk',
      'Modern, with a technical edge'),
  AppFont('plex', 'IBM Plex Mono', 'IBMPlexMono', 'Monospaced and precise'),
];

const textSizes = <(String, double)>[
  ('Small', 0.9),
  ('Default', 1.0),
  ('Large', 1.12),
  ('Larger', 1.25),
];

/// What the screens read their colours from. It follows [appearance].
class Look {
  static ThemeSpec spec = themes.first;
  static AppFont font = fonts.first;
  static bool dark = false;

  static Palette get p => dark ? spec.dark : spec.light;

  /// The fill of a filled button: the deep tone on light screens, the accent on dark ones.
  static Color get button => dark ? p.accent : p.deep;
  static Color get onButton => dark ? p.bg : Colors.white;
}

/// The person's choices, kept on this device.
class Appearance extends ChangeNotifier {
  String themeId = themes.first.id;
  String fontId = fonts.first.id;
  ThemeMode mode = ThemeMode.system;
  bool animated = true;
  double scale = 1.0;

  static const _store = FlutterSecureStorage();
  static const _key = 'appearance';

  /// Works out what the screens should use right now.
  void resolve() {
    Look.spec =
        themes.firstWhere((t) => t.id == themeId, orElse: () => themes.first);
    Look.font =
        fonts.firstWhere((f) => f.id == fontId, orElse: () => fonts.first);
    Look.dark = mode == ThemeMode.dark ||
        (mode == ThemeMode.system &&
            WidgetsBinding.instance.platformDispatcher.platformBrightness ==
                Brightness.dark);
  }

  Future<void> load() async {
    try {
      final raw = await _store.read(key: _key);
      if (raw != null && raw.isNotEmpty) {
        final m = jsonDecode(raw) as Map<String, dynamic>;
        themeId = (m['theme'] ?? themeId).toString();
        fontId = (m['font'] ?? fontId).toString();
        mode = switch (m['mode']) {
          'light' => ThemeMode.light,
          'dark' => ThemeMode.dark,
          _ => ThemeMode.system,
        };
        animated = m['animated'] != false;
        final s = m['scale'];
        if (s is num) {
          scale = textSizes
              .map((e) => e.$2)
              .reduce((a, b) => (a - s).abs() <= (b - s).abs() ? a : b);
        }
      }
    } catch (_) {
      // Nothing saved yet, or the store is not available: the defaults are fine.
    }
    resolve();
  }

  Future<void> _save() async {
    try {
      await _store.write(
          key: _key,
          value: jsonEncode({
            'theme': themeId,
            'font': fontId,
            'mode': mode.name,
            'animated': animated,
            'scale': scale,
          }));
    } catch (_) {
      // The choice still applies for this session.
    }
  }

  void _changed() {
    resolve();
    notifyListeners();
    rebuildEverything();
    _save();
  }

  /// The device switched between light and dark.
  void deviceChanged() {
    if (mode != ThemeMode.system) return;
    resolve();
    notifyListeners();
    rebuildEverything();
  }

  void setTheme(String id) {
    themeId = id;
    _changed();
  }

  void setFont(String id) {
    fontId = id;
    _changed();
  }

  void setMode(ThemeMode m) {
    mode = m;
    _changed();
  }

  void setAnimated(bool on) {
    animated = on;
    _changed();
  }

  void setScale(double s) {
    scale = s;
    _changed();
  }

  void reset() {
    themeId = themes.first.id;
    fontId = fonts.first.id;
    mode = ThemeMode.system;
    animated = true;
    scale = 1.0;
    _changed();
  }
}

final appearance = Appearance();

/// Colours are read from [Look] while screens build, so after a change every screen builds again.
void rebuildEverything() {
  void mark(Element e) {
    e.markNeedsBuild();
    e.visitChildren(mark);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(mark);
}

/// Opens each page over its own copy of the animated background, so pages never show the one under them.
class BackdropTransitions extends PageTransitionsBuilder {
  const BackdropTransitions();

  @override
  Widget buildTransitions<T>(
      PageRoute<T> route,
      BuildContext context,
      Animation<double> animation,
      Animation<double> secondaryAnimation,
      Widget child) {
    final curved =
        CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0.03, 0), end: Offset.zero)
            .animate(curved),
        child: Backdrop(child: child),
      ),
    );
  }
}

final _clock = Stopwatch()..start();

class Backdrop extends StatefulWidget {
  const Backdrop({super.key, required this.child});
  final Widget child;

  @override
  State<Backdrop> createState() => _BackdropState();
}

class _BackdropState extends State<Backdrop> with TickerProviderStateMixin {
  final time = ValueNotifier<double>(BackdropPainter.stillAt);
  late final _ticker = createTicker(_tick);
  int _last = 0;

  void _tick(Duration _) {
    final ms = _clock.elapsedMilliseconds;
    if (ms - _last < 33) return;
    _last = ms;
    time.value = ms / 1000;
  }

  @override
  void dispose() {
    _ticker.dispose();
    time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still =
        !appearance.animated || MediaQuery.of(context).disableAnimations;
    if (still && _ticker.isActive) _ticker.stop();
    if (!still && !_ticker.isActive) _ticker.start();
    return Stack(fit: StackFit.expand, children: [
      RepaintBoundary(
        child: CustomPaint(
          painter: BackdropPainter(Look.spec.style, Look.p, Look.dark,
              still ? BackdropPainter.still : time),
          size: Size.infinite,
        ),
      ),
      widget.child,
    ]);
  }
}

class BackdropPainter extends CustomPainter {
  BackdropPainter(this.style, this.p, this.dark, this.time)
      : super(repaint: time);

  /// The moment shown when nothing moves.
  static const stillAt = 9.0;
  static final still = ValueNotifier<double>(stillAt);

  final BackdropStyle style;
  final Palette p;
  final bool dark;
  final ValueNotifier<double> time;

  Color get _ink => dark ? p.text : p.deep;
  Color _a(Color c, double o) =>
      c.withValues(alpha: o.clamp(0.0, 1.0).toDouble());

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    canvas.clipRect(rect);
    canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [p.bg, Color.lerp(p.bg, p.accent, dark ? 0.08 : 0.055)!],
          ).createShader(rect));
    final t = time.value;
    switch (style) {
      case BackdropStyle.lattice:
        _lattice(canvas, size, t);
      case BackdropStyle.tide:
        _tide(canvas, size, t);
      case BackdropStyle.canopy:
        _canopy(canvas, size, t);
      case BackdropStyle.orbit:
        _orbit(canvas, size, t);
      case BackdropStyle.strata:
        _strata(canvas, size, t);
      case BackdropStyle.halftone:
        _halftone(canvas, size, t);
      case BackdropStyle.silk:
        _silk(canvas, size, t);
      case BackdropStyle.constellation:
        _constellation(canvas, size, t);
    }
  }

  @override
  bool shouldRepaint(BackdropPainter old) =>
      old.style != style || old.p != p || old.dark != dark;

  // A square grid that drifts, with points that light up as a soft sweep crosses them.
  void _lattice(Canvas canvas, Size s, double t) {
    const g = 56.0;
    final tx = t * 2.4;
    final ty = t * 1.4;
    final minor = Paint()
      ..strokeWidth = 1
      ..color = _a(_ink, dark ? 0.06 : 0.055);
    final major = Paint()
      ..strokeWidth = 1
      ..color = _a(_ink, dark ? 0.11 : 0.095);
    final j0 = ((-g - tx) / g).ceil();
    final j1 = ((s.width + g - tx) / g).floor();
    final k0 = ((-g - ty) / g).ceil();
    final k1 = ((s.height + g - ty) / g).floor();
    for (var j = j0; j <= j1; j++) {
      final x = j * g + tx;
      canvas.drawLine(
          Offset(x, 0), Offset(x, s.height), j % 4 == 0 ? major : minor);
    }
    for (var k = k0; k <= k1; k++) {
      final y = k * g + ty;
      canvas.drawLine(
          Offset(0, y), Offset(s.width, y), k % 4 == 0 ? major : minor);
    }
    final sweep = (t * 0.045) % 1.7 - 0.35;
    final dot = Paint();
    for (var j = j0; j <= j1; j++) {
      for (var k = k0; k <= k1; k++) {
        final x = j * g + tx;
        final y = k * g + ty;
        final u = (x / s.width + y / s.height) / 2;
        final a = 1 - (u - sweep).abs() * 6;
        if (a <= 0) continue;
        dot.color = _a(p.accent, 0.6 * a);
        canvas.drawCircle(Offset(x, y), 1.6 + 2.4 * a, dot);
      }
    }
  }

  // Layers of long waves that roll at different speeds.
  void _tide(Canvas canvas, Size s, double t) {
    const layers = 8;
    for (var i = 0; i < layers; i++) {
      final base = s.height * (0.30 + i * 0.08);
      final amp = 12.0 + i * 3.2;
      final path = Path();
      for (var x = 0.0; x <= s.width + 12; x += 12) {
        final y = base +
            amp * math.sin(x * 0.0055 + t * (0.22 + i * 0.025) + i * 0.9) +
            amp * 0.45 * math.sin(x * 0.012 - t * 0.17 + i * 1.7);
        if (x == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      final fill = Path.from(path)
        ..lineTo(s.width + 12, s.height)
        ..lineTo(0, s.height)
        ..close();
      canvas.drawPath(fill, Paint()..color = _a(p.accent, dark ? 0.03 : 0.022));
      canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2
            ..color = _a(p.accent, (dark ? 0.16 : 0.12) + i * 0.012));
    }
  }

  // A honeycomb whose cells brighten as a slow wave passes.
  void _canopy(Canvas canvas, Size s, double t) {
    const r = 34.0;
    final w = math.sqrt(3) * r;
    const rowH = r * 1.5;
    final outline = Path();
    final glow = Paint();
    final rows = (s.height / rowH).ceil() + 1;
    final cols = (s.width / w).ceil() + 1;
    for (var row = -1; row <= rows; row++) {
      for (var col = -1; col <= cols; col++) {
        final cx = col * w + (row.isOdd ? w / 2 : 0);
        final cy = row * rowH;
        final hex = Path();
        for (var k = 0; k < 6; k++) {
          final a = math.pi / 6 + k * math.pi / 3;
          final x = cx + r * math.cos(a);
          final y = cy + r * math.sin(a);
          if (k == 0) {
            hex.moveTo(x, y);
          } else {
            hex.lineTo(x, y);
          }
        }
        hex.close();
        outline.addPath(hex, Offset.zero);
        final v = math.sin(cx * 0.011 + cy * 0.007 - t * 0.45);
        if (v > 0.78) {
          glow.color = _a(p.accent, (v - 0.78) / 0.22 * (dark ? 0.16 : 0.12));
          canvas.drawPath(hex, glow);
        }
      }
    }
    canvas.drawPath(
        outline,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = _a(_ink, dark ? 0.07 : 0.06));
  }

  // Thin ellipses turning about two centres, with a few small bodies in orbit.
  void _orbit(Canvas canvas, Size s, double t) {
    void system(Offset c, int count, double first, double step, double shift) {
      final stroke = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1;
      final body = Paint();
      for (var i = 0; i < count; i++) {
        final rx = first + i * step;
        final ry = rx * 0.46;
        final dir = i.isEven ? 1 : -1;
        final turn = i * 0.21 + shift + t * 0.012 * dir * (1 + i * 0.05);
        final marked = i % 3 == 0;
        canvas.save();
        canvas.translate(c.dx, c.dy);
        canvas.rotate(turn);
        stroke.color = marked
            ? _a(p.accent, dark ? 0.2 : 0.16)
            : _a(_ink, dark ? 0.09 : 0.06);
        canvas.drawOval(
            Rect.fromCenter(center: Offset.zero, width: rx * 2, height: ry * 2),
            stroke);
        if (marked) {
          final th = t * (0.16 - i * 0.004) + i;
          body.color = _a(p.accent, 0.75);
          canvas.drawCircle(
              Offset(rx * math.cos(th), ry * math.sin(th)), 2.6, body);
        }
        canvas.restore();
      }
    }

    system(Offset(s.width * 0.74, s.height * 0.3), 16, 90, 52, 0);
    system(Offset(s.width * 0.1, s.height * 0.88), 8, 60, 44, 1.3);
  }

  // Diagonal bands that slide past, with a broad soft band of light.
  void _strata(Canvas canvas, Size s, double t) {
    const gap = 26.0;
    final total = t * 7;
    final j0 = ((-s.height - gap - total) / gap).ceil();
    final j1 = ((s.width + gap - total) / gap).floor();
    final paint = Paint();
    for (var j = j0; j <= j1; j++) {
      final c = j * gap + total;
      final thick = j % 5 == 0;
      final wave = 0.65 + 0.35 * math.sin(j * 0.6 + t * 0.35);
      paint
        ..strokeWidth = thick ? 1.6 : 1
        ..color = _a(thick ? p.accent : _ink,
            (thick ? (dark ? 0.2 : 0.15) : (dark ? 0.08 : 0.065)) * wave);
      canvas.drawLine(Offset(c, s.height), Offset(c + s.height, 0), paint);
    }
    final x = (t * 18) % (s.width + 600) - 300;
    final band = Rect.fromLTWH(x - 300, 0, 600, s.height);
    canvas.drawRect(
        band,
        Paint()
          ..shader = LinearGradient(colors: [
            _a(p.accent, 0),
            _a(p.accent, dark ? 0.09 : 0.06),
            _a(p.accent, 0),
          ]).createShader(band));
  }

  // A field of dots that swell around two slowly wandering centres.
  void _halftone(Canvas canvas, Size s, double t) {
    const g = 26.0;
    final reach = math.min(s.width, s.height) * 0.55;
    final c1 = Offset(s.width * (0.5 + 0.35 * math.sin(t * 0.11)),
        s.height * (0.5 + 0.3 * math.cos(t * 0.09)));
    final c2 = Offset(s.width * (0.5 + 0.3 * math.cos(t * 0.07 + 1)),
        s.height * (0.5 + 0.35 * math.sin(t * 0.13 + 2)));
    final dot = Paint();
    for (var x = g / 2; x < s.width; x += g) {
      for (var y = g / 2; y < s.height; y += g) {
        final o = Offset(x, y);
        final f = math.max(0.0, 1 - (o - c1).distance / reach) +
            math.max(0.0, 1 - (o - c2).distance / reach);
        final k = math.min(f, 1.0);
        dot.color = f > 0.12
            ? _a(p.accent, (dark ? 0.12 : 0.09) + (dark ? 0.3 : 0.24) * k)
            : _a(_ink, dark ? 0.09 : 0.075);
        canvas.drawCircle(o, math.min(1.0 + 3.4 * f, 4.4), dot);
      }
    }
  }

  // Long ribbons that cross and part like folds of silk.
  void _silk(Canvas canvas, Size s, double t) {
    const count = 14;
    final fade = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..shader = LinearGradient(colors: [
        _a(p.accent, 0),
        _a(p.accent, dark ? 0.34 : 0.26),
        _a(p.accent, 0),
      ]).createShader(Offset.zero & s);
    final soft = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = _a(_ink, dark ? 0.08 : 0.06);
    for (var i = 0; i < count; i++) {
      final base = s.height * (0.08 + 0.84 * i / (count - 1));
      final path = Path();
      for (var x = 0.0; x <= s.width + 8; x += 8) {
        final y = base +
            46 * math.sin(x * 0.0045 + t * 0.18 + i * 0.45) +
            18 * math.sin(x * 0.0095 - t * 0.14 + i * 0.9);
        if (x == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(path, i.isEven ? fade : soft);
    }
  }

  // Points that drift slowly, joined when they pass near each other.
  void _constellation(Canvas canvas, Size s, double t) {
    final pos = <Offset>[
      for (final n in _stars)
        Offset(n.bx * s.width + 40 * math.sin(t * n.fx + n.ph),
            n.by * s.height + 30 * math.cos(t * n.fy + n.ph)),
    ];
    final reach = math.min(200.0, s.width * 0.2);
    final line = Paint()..strokeWidth = 1;
    for (var i = 0; i < pos.length; i++) {
      for (var j = i + 1; j < pos.length; j++) {
        final d = (pos[i] - pos[j]).distance;
        if (d >= reach) continue;
        line.color = _a(
            i % 5 == 0 ? p.accent : _ink, (1 - d / reach) * (dark ? 0.3 : 0.2));
        canvas.drawLine(pos[i], pos[j], line);
      }
    }
    final dot = Paint();
    for (var i = 0; i < pos.length; i++) {
      final n = _stars[i];
      final twinkle = 0.5 + 0.5 * math.sin(t * 0.8 + n.ph * 3);
      dot.color = _a(
          i % 4 == 0 ? p.accent : _ink, (dark ? 0.4 : 0.28) + 0.35 * twinkle);
      canvas.drawCircle(pos[i], n.size + 0.6 * twinkle, dot);
    }
  }
}

class _Star {
  const _Star(this.bx, this.by, this.fx, this.fy, this.ph, this.size);
  final double bx;
  final double by;
  final double fx;
  final double fy;
  final double ph;
  final double size;
}

final List<_Star> _stars = () {
  final r = math.Random(7);
  return [
    for (var i = 0; i < 44; i++)
      _Star(
          r.nextDouble(),
          r.nextDouble(),
          0.06 + r.nextDouble() * 0.1,
          0.05 + r.nextDouble() * 0.1,
          r.nextDouble() * math.pi * 2,
          1.3 + r.nextDouble() * 1.5),
  ];
}();
