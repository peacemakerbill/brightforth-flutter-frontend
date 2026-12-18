// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';

/// A look for a post that is only words: two colours, a fine pattern drawn over them, and the colour of the words.
/// The ids match what the social service accepts.
class PostBackground {
  const PostBackground(this.id, this.label, this.from, this.to, this.pattern,
      this.mark, this.text,
      {this.markAlpha = 0.12});
  final String id, label, pattern;
  final Color from, to, mark, text;
  final double markAlpha;
}

const postBackgrounds = <PostBackground>[
  PostBackground('midnight-grid', 'Midnight grid', Color(0xFF111A2E),
      Color(0xFF1C2B4A), 'grid', Color(0xFFFFFFFF), Color(0xFFF4F6FB)),
  PostBackground('dusk-dots', 'Dusk dots', Color(0xFF3B2A5C), Color(0xFF6A4C93),
      'dots', Color(0xFFFFFFFF), Color(0xFFFFFFFF),
      markAlpha: 0.18),
  PostBackground('ocean-waves', 'Ocean waves', Color(0xFF0B3C5D),
      Color(0xFF1C7C9C), 'waves', Color(0xFFFFFFFF), Color(0xFFFFFFFF)),
  PostBackground('forest-hex', 'Forest hex', Color(0xFF123524),
      Color(0xFF2F6B4A), 'hex', Color(0xFFFFFFFF), Color(0xFFF2F8F4)),
  PostBackground('ember-stripes', 'Ember stripes', Color(0xFF7A2E1D),
      Color(0xFFB5502F), 'stripes', Color(0xFFFFFFFF), Color(0xFFFFFFFF),
      markAlpha: 0.10),
  PostBackground('rose-rings', 'Rose rings', Color(0xFF7D2E4C),
      Color(0xFFB4506F), 'rings', Color(0xFFFFFFFF), Color(0xFFFFFFFF)),
  PostBackground('gold-chevrons', 'Gold chevrons', Color(0xFF6B4E16),
      Color(0xFFA9822B), 'chevrons', Color(0xFFFFFFFF), Color(0xFFFFFFFF),
      markAlpha: 0.14),
  PostBackground('slate-blueprint', 'Slate blueprint', Color(0xFF263847),
      Color(0xFF3B5568), 'blueprint', Color(0xFFFFFFFF), Color(0xFFF1F5F8)),
  PostBackground('sunrise-rays', 'Sunrise rays', Color(0xFFE08A3C),
      Color(0xFFF2C14E), 'rays', Color(0xFFFFFFFF), Color(0xFF2A1A08),
      markAlpha: 0.22),
  PostBackground('mint-scales', 'Mint scales', Color(0xFFCFEBDD),
      Color(0xFFA5D8C0), 'scales', Color(0xFF1F5E46), Color(0xFF0F3325),
      markAlpha: 0.20),
  PostBackground('plum-triangles', 'Plum triangles', Color(0xFFE6D9F0),
      Color(0xFFCDB6E3), 'triangles', Color(0xFF4A2A6B), Color(0xFF2A1640),
      markAlpha: 0.12),
  PostBackground('sand-contours', 'Sand contours', Color(0xFFF1E6D2),
      Color(0xFFE2CFAE), 'contours', Color(0xFF7A5A2B), Color(0xFF3A2A10),
      markAlpha: 0.28),
  PostBackground('paper-lines', 'Paper lines', Color(0xFFFAF7F0),
      Color(0xFFF1ECDF), 'lines', Color(0xFF3B5C8A), Color(0xFF1E2430),
      markAlpha: 0.22),
  PostBackground('cream-dots', 'Cream dots', Color(0xFFFFF4E0),
      Color(0xFFFBE3B6), 'dots', Color(0xFFB5502F), Color(0xFF3A1F10),
      markAlpha: 0.22),
];

PostBackground? backgroundFor(Object? id) {
  for (final b in postBackgrounds) {
    if (b.id == id) return b;
  }
  return null;
}

/// The words of a post with a background get larger the shorter they are, as on the best-known networks.
double backgroundTextSize(String text) {
  final n = text.runes.length;
  if (n <= 40) return 30;
  if (n <= 90) return 25;
  if (n <= 160) return 21;
  return 18;
}

class _PatternPainter extends CustomPainter {
  _PatternPainter(this.b);
  final PostBackground b;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [b.from, b.to]).createShader(rect));
    canvas.save();
    canvas.clipRect(rect);
    final mark = b.mark.withValues(alpha: b.markAlpha);
    final line = Paint()
      ..color = mark
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    final fill = Paint()..color = mark;
    switch (b.pattern) {
      case 'grid':
        _grid(canvas, size, line, 28);
      case 'blueprint':
        _grid(canvas, size, line..strokeWidth = 0.7, 14);
        _grid(canvas, size, line..strokeWidth = 1.3, 70);
        canvas.drawCircle(
            Offset(size.width * 0.86, size.height * 0.2), 46, line);
        canvas.drawCircle(
            Offset(size.width * 0.86, size.height * 0.2), 22, line);
      case 'dots':
        final step = b.id == 'cream-dots' ? 26.0 : 20.0;
        final r = b.id == 'cream-dots' ? 3.2 : 1.8;
        var row = 0;
        for (var y = step / 2; y < size.height + step; y += step) {
          final shift = row.isEven ? 0.0 : step / 2;
          for (var x = shift; x < size.width + step; x += step) {
            canvas.drawCircle(Offset(x, y), r, fill);
          }
          row++;
        }
      case 'waves':
        for (var y = 16.0; y < size.height + 24; y += 22) {
          final path = Path()..moveTo(0, y);
          for (var x = 0.0; x <= size.width; x += 4) {
            path.lineTo(x, y + math.sin(x / 38 + y / 30) * 7);
          }
          canvas.drawPath(path, line);
        }
      case 'hex':
        const r = 22.0;
        final w = r * math.sqrt(3);
        var row = 0;
        for (var y = 0.0; y < size.height + r * 2; y += r * 1.5) {
          final shift = row.isEven ? 0.0 : w / 2;
          for (var x = shift - w; x < size.width + w; x += w) {
            final path = Path();
            for (var i = 0; i < 6; i++) {
              final a = math.pi / 6 + i * math.pi / 3;
              final p = Offset(x + r * math.cos(a), y + r * math.sin(a));
              i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
            }
            path.close();
            canvas.drawPath(path, line);
          }
          row++;
        }
      case 'stripes':
        final reach = size.width + size.height;
        for (var d = -size.height; d < reach; d += 16) {
          canvas.drawLine(Offset(d, size.height), Offset(d + size.height, 0),
              line..strokeWidth = 5);
        }
      case 'rings':
        final centre = Offset(size.width * 0.9, size.height * 1.05);
        final reach = size.width + size.height;
        for (var r = 26.0; r < reach; r += 26) {
          canvas.drawCircle(centre, r, line);
        }
      case 'chevrons':
        const h = 18.0;
        for (var y = 0.0; y < size.height + h * 2; y += h * 1.6) {
          final path = Path()..moveTo(-h, y);
          var up = false;
          for (var x = -h; x < size.width + h * 2; x += h * 1.6) {
            path.lineTo(x + h * 0.8, up ? y : y + h);
            up = !up;
          }
          canvas.drawPath(path, line..strokeWidth = 2);
        }
      case 'rays':
        final centre = Offset(size.width / 2, size.height * 1.15);
        final reach = size.width + size.height;
        for (var i = 0; i < 28; i++) {
          final a = math.pi + (i / 27) * math.pi;
          final path = Path()
            ..moveTo(centre.dx, centre.dy)
            ..lineTo(centre.dx + reach * math.cos(a - 0.03),
                centre.dy + reach * math.sin(a - 0.03))
            ..lineTo(centre.dx + reach * math.cos(a + 0.03),
                centre.dy + reach * math.sin(a + 0.03))
            ..close();
          if (i.isEven) canvas.drawPath(path, fill);
        }
      case 'scales':
        const r = 20.0;
        var row = 0;
        for (var y = 0.0; y < size.height + r * 2; y += r * 0.9) {
          final shift = row.isEven ? 0.0 : r;
          for (var x = shift - r * 2; x < size.width + r * 2; x += r * 2) {
            canvas.drawArc(Rect.fromCircle(center: Offset(x, y), radius: r), 0,
                math.pi, false, line);
          }
          row++;
        }
      case 'triangles':
        const s = 44.0;
        final hgt = s * math.sqrt(3) / 2;
        var row = 0;
        for (var y = 0.0; y < size.height + hgt; y += hgt) {
          for (var x = -s; x < size.width + s; x += s) {
            final o = row.isEven ? 0.0 : s / 2;
            final up = Path()
              ..moveTo(x + o, y + hgt)
              ..lineTo(x + o + s / 2, y)
              ..lineTo(x + o + s, y + hgt)
              ..close();
            canvas.drawPath(up, line);
            if (((x / s).floor() + row) % 3 == 0) canvas.drawPath(up, fill);
          }
          row++;
        }
      case 'contours':
        final centre = Offset(size.width * 0.78, size.height * 0.3);
        for (var k = 1; k < 16; k++) {
          final path = Path();
          for (var i = 0; i <= 120; i++) {
            final a = i / 120 * math.pi * 2;
            final wobble = 1 +
                0.12 * math.sin(a * 3 + k * 0.5) +
                0.06 * math.sin(a * 5 - k);
            final p = Offset(centre.dx + math.cos(a) * k * 22 * wobble * 1.3,
                centre.dy + math.sin(a) * k * 22 * wobble);
            i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
          }
          path.close();
          canvas.drawPath(path, line);
        }
      case 'lines':
        for (var y = 38.0; y < size.height; y += 30) {
          canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
        }
        canvas.drawLine(
            Offset(44, 0),
            Offset(44, size.height),
            Paint()
              ..color = const Color(0xFFC0392B).withValues(alpha: 0.28)
              ..strokeWidth = 1.2);
    }
    canvas.restore();
  }

  void _grid(Canvas canvas, Size size, Paint line, double step) {
    for (var x = 0.0; x <= size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), line);
    }
    for (var y = 0.0; y <= size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    }
  }

  @override
  bool shouldRepaint(_PatternPainter old) => old.b.id != b.id;
}

/// Anything centred on one of the backgrounds: the words of a post, or the box they are typed into.
class BackgroundCanvas extends StatelessWidget {
  const BackgroundCanvas(
      {super.key,
      required this.background,
      required this.child,
      this.minHeight = 240,
      this.clip = true});
  final PostBackground background;
  final Widget child;
  final double minHeight;
  final bool clip;

  @override
  Widget build(BuildContext context) {
    final body = CustomPaint(
      painter: _PatternPainter(background),
      child: Container(
        constraints: BoxConstraints(minHeight: minHeight),
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
        alignment: Alignment.center,
        child: child,
      ),
    );
    return clip
        ? ClipRRect(borderRadius: BorderRadius.circular(14), child: body)
        : body;
  }
}

TextStyle backgroundTextStyle(PostBackground b, String text) => TextStyle(
    color: b.text,
    fontSize: backgroundTextSize(text),
    fontWeight: FontWeight.w700,
    height: 1.3);

/// The words of a post set on one of the backgrounds.
class BackgroundPost extends StatelessWidget {
  const BackgroundPost(
      {super.key,
      required this.background,
      required this.text,
      this.minHeight = 240});
  final PostBackground background;
  final String text;
  final double minHeight;

  @override
  Widget build(BuildContext context) => BackgroundCanvas(
        background: background,
        minHeight: minHeight,
        child: Text(text,
            textAlign: TextAlign.center,
            style: backgroundTextStyle(background, text)),
      );
}

/// A small swatch of a background, for choosing one.
class BackgroundSwatch extends StatelessWidget {
  const BackgroundSwatch(
      {super.key,
      required this.background,
      required this.selected,
      required this.onTap});
  final PostBackground? background;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final b = background;
    final ring = Theme.of(context).colorScheme.primary;
    return Semantics(
      label: b?.label ?? 'No background',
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
                color: selected ? ring : Colors.transparent, width: 2.5),
          ),
          padding: const EdgeInsets.all(2),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(9),
            child: b == null
                ? Container(
                    decoration: BoxDecoration(
                        border:
                            Border.all(color: Theme.of(context).dividerColor),
                        borderRadius: BorderRadius.circular(9)),
                    child: Icon(Icons.block,
                        size: 18, color: Theme.of(context).hintColor))
                : CustomPaint(painter: _PatternPainter(b), size: Size.infinite),
          ),
        ),
      ),
    );
  }
}
