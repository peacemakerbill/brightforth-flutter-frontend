// What the editor draws. The preview and the saved picture come from the same code, so they always match.
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';

/// Colour matrices are 4 rows of 5, as ColorFilter.matrix takes them.
typedef Matrix = List<double>;

const Matrix identity = [
  1, 0, 0, 0, 0, //
  0, 1, 0, 0, 0, //
  0, 0, 1, 0, 0, //
  0, 0, 0, 1, 0,
];

/// The matrix that does [first] and then [then].
Matrix after(Matrix first, Matrix then) {
  final out = List<double>.filled(20, 0);
  for (var r = 0; r < 4; r++) {
    for (var c = 0; c < 5; c++) {
      var v = c == 4 ? then[r * 5 + 4] : 0.0;
      for (var k = 0; k < 4; k++) {
        v += then[r * 5 + k] * first[k * 5 + c];
      }
      out[r * 5 + c] = v;
    }
  }
  return out;
}

Matrix _saturate(double s) {
  const r = 0.2126, g = 0.7152, b = 0.0722;
  return [
    r * (1 - s) + s, g * (1 - s), b * (1 - s), 0, 0, //
    r * (1 - s), g * (1 - s) + s, b * (1 - s), 0, 0, //
    r * (1 - s), g * (1 - s), b * (1 - s) + s, 0, 0, //
    0, 0, 0, 1, 0,
  ];
}

Matrix _levels(
        {double r = 1,
        double g = 1,
        double b = 1,
        double lift = 0,
        double liftR = 0,
        double liftB = 0}) =>
    [
      r, 0, 0, 0, lift + liftR, //
      0, g, 0, 0, lift, //
      0, 0, b, 0, lift + liftB, //
      0, 0, 0, 1, 0,
    ];

Matrix _contrast(double c) =>
    _levels(r: c, g: c, b: c, lift: 127.5 * (1 - c));

final Map<String, Matrix> filters = {
  'Original': identity,
  'Vivid': after(_saturate(1.45), _contrast(1.1)),
  'Warm': _levels(r: 1.12, g: 1.02, b: 0.88),
  'Cool': _levels(r: 0.9, g: 1.0, b: 1.14),
  'Golden': after(_saturate(1.15), _levels(r: 1.15, g: 1.05, b: 0.8, lift: 6)),
  'Rose': _levels(r: 1.1, g: 0.95, b: 1.02, liftR: 10),
  'Teal': _levels(r: 0.88, g: 1.05, b: 1.08, liftB: 8),
  'Fade': after(_saturate(0.8), _levels(r: 0.86, g: 0.86, b: 0.86, lift: 34)),
  'Vintage': after(_saturate(0.55), _levels(r: 1.08, g: 0.98, b: 0.82, lift: 14)),
  'Sepia': [
    0.393, 0.769, 0.189, 0, 0, //
    0.349, 0.686, 0.168, 0, 0, //
    0.272, 0.534, 0.131, 0, 0, //
    0, 0, 0, 1, 0,
  ],
  'Mono': _saturate(0),
  'Noir': after(_saturate(0), _contrast(1.35)),
  'Dramatic': after(_saturate(0.85), _contrast(1.3)),
  'Night': _levels(r: 0.75, g: 0.82, b: 1.05),
  'Invert': [
    -1, 0, 0, 0, 255, //
    0, -1, 0, 0, 255, //
    0, 0, -1, 0, 255, //
    0, 0, 0, 1, 0,
  ],
};

/// Slider values, all from -1 to 1 apart from vignette and blur, which start at 0.
class Adjust {
  double brightness = 0, contrast = 0, saturation = 0, warmth = 0, tint = 0;
  double fade = 0, vignette = 0, blur = 0;

  Adjust copy() => Adjust()
    ..brightness = brightness
    ..contrast = contrast
    ..saturation = saturation
    ..warmth = warmth
    ..tint = tint
    ..fade = fade
    ..vignette = vignette
    ..blur = blur;

  Matrix get matrix {
    var m = _saturate(1 + saturation);
    m = after(m, _contrast(1 + contrast * 0.6));
    m = after(m, _levels(lift: brightness * 90));
    m = after(
        m,
        _levels(
            r: 1 + warmth * 0.18,
            g: 1 - tint * 0.12,
            b: 1 - warmth * 0.18));
    return after(
        m,
        _levels(
            r: 1 - fade * 0.25,
            g: 1 - fade * 0.25,
            b: 1 - fade * 0.25,
            lift: fade * 60));
  }
}

enum Tool { pen, marker, neon, eraser, line, arrow, box, oval }

/// A line or shape drawn by hand. Points are fractions of the canvas, the width is a fraction of its width.
class Stroke {
  Stroke(this.tool, this.color, this.width, this.points, {this.from, this.to});

  /// The part of a video this shows for, in seconds. Null for all of it.
  final double? from, to;
  final Tool tool;
  final Color color;
  final double width;
  final List<Offset> points;
}

/// Words or a sticker placed on the picture. The position is a fraction of the canvas.
class Item {
  Item(
      {required this.text,
      this.sticker = false,
      this.color = Colors.white,
      this.backing = 0,
      this.bold = true,
      this.italic = false,
      this.family,
      this.align = TextAlign.center,
      this.at = const Offset(0.5, 0.5),
      this.scale = 1,
      this.angle = 0,
      this.from,
      this.to});

  /// The part of a video this shows for, in seconds. Null for all of it.
  double? from, to;
  String text;
  final bool sticker;
  Color color;

  /// 0 none, 1 solid box, 2 see-through box, 3 outline, 4 glow.
  int backing;
  bool bold, italic;
  String? family;
  TextAlign align;
  Offset at;
  double scale, angle;

  Item copy() => Item(
      text: text,
      sticker: sticker,
      color: color,
      backing: backing,
      bold: bold,
      italic: italic,
      family: family,
      align: align,
      at: at,
      scale: scale,
      angle: angle,
      from: from,
      to: to);

  TextPainter painter(double unit) {
    final size = unit * (sticker ? 0.18 : 0.07) * scale;
    final ink = backing == 1
        ? (color.computeLuminance() > 0.5 ? Colors.black : Colors.white)
        : color;
    return TextPainter(
      textAlign: align,
      textDirection: TextDirection.ltr,
      text: TextSpan(
          text: text,
          style: TextStyle(
              fontSize: size,
              height: 1.2,
              fontFamily: family,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w400,
              fontStyle: italic ? FontStyle.italic : FontStyle.normal,
              color: ink,
              shadows: backing == 4
                  ? [
                      Shadow(color: color, blurRadius: size * 0.5),
                      Shadow(color: color, blurRadius: size * 0.25),
                    ]
                  : backing == 0 && !sticker
                      ? [Shadow(color: Colors.black45, blurRadius: size * 0.15)]
                      : null)),
    )..layout(maxWidth: unit * 0.92 * math.max(1, scale));
  }

  /// Whether a point on the canvas falls on this item.
  bool hit(Offset point, Size canvas) {
    final p = painter(canvas.width);
    final d = point - Offset(at.dx * canvas.width, at.dy * canvas.height);
    final c = math.cos(-angle), s = math.sin(-angle);
    final local = Offset(d.dx * c - d.dy * s, d.dx * s + d.dy * c);
    final pad = canvas.width * 0.03;
    return local.dx.abs() <= p.width / 2 + pad &&
        local.dy.abs() <= p.height / 2 + pad;
  }
}

/// A wash of colour over the picture.
class Wash {
  const Wash(this.colors, {this.opacity = 0.45, this.turn = 1});
  final List<Color> colors;
  final double opacity;

  /// 0 left to right, 1 top to bottom, 2 corner to corner, 3 the other corners, 4 from the middle.
  final int turn;

  Wash copy({List<Color>? colors, double? opacity, int? turn}) =>
      Wash(colors ?? this.colors,
          opacity: opacity ?? this.opacity, turn: turn ?? this.turn);

  ui.Shader shader(Rect r, double alpha) {
    final c = [for (final x in colors) x.withValues(alpha: x.a * alpha)];
    final stops = [for (var i = 0; i < c.length; i++) i / (c.length - 1)];
    if (turn == 4) {
      return ui.Gradient.radial(r.center, r.longestSide * 0.7, c, stops);
    }
    final (from, to) = switch (turn) {
      0 => (r.centerLeft, r.centerRight),
      1 => (r.topCenter, r.bottomCenter),
      2 => (r.topLeft, r.bottomRight),
      _ => (r.topRight, r.bottomLeft),
    };
    return ui.Gradient.linear(from, to, c, stops);
  }
}

/// Music added to a video.
class Song {
  const Song(this.name, this.bytes);
  final String name;
  final List<int> bytes;
}

/// Everything that has been done to the picture. A copy of this is one step of undo.
class Edit {
  int quarters = 0;
  bool mirrored = false;
  double straighten = 0;

  /// The part kept, as fractions of the turned picture.
  Rect crop = const Rect.fromLTWH(0, 0, 1, 1);
  String filter = 'Original';
  double strength = 1;
  Adjust adjust = Adjust();
  Wash? wash;
  List<Stroke> strokes = [];
  List<Item> items = [];

  // Only used for video. Times are seconds into the original.
  double start = 0, end = 0, speed = 1, volume = 1, musicVolume = 0.8;
  bool mute = false, reverse = false, fade = false;
  Song? song;

  Edit copy() => Edit()
    ..start = start
    ..end = end
    ..speed = speed
    ..volume = volume
    ..musicVolume = musicVolume
    ..mute = mute
    ..reverse = reverse
    ..fade = fade
    ..song = song
    ..quarters = quarters
    ..mirrored = mirrored
    ..straighten = straighten
    ..crop = crop
    ..filter = filter
    ..strength = strength
    ..adjust = adjust.copy()
    ..wash = wash
    ..strokes = [...strokes]
    ..items = [for (final i in items) i.copy()];

  Matrix get matrix {
    final f = filters[filter] ?? identity;
    final mixed = [
      for (var i = 0; i < 20; i++)
        identity[i] + (f[i] - identity[i]) * strength
    ];
    return after(mixed, adjust.matrix);
  }
}

/// The size of the picture once turned by quarters.
Size turned(Size s, int quarters) => quarters.isOdd ? s.flipped : s;

/// Draws the whole edit into a canvas of [size]. [image] is null for a design that starts from colours only.
/// [ground] is false for a video, where only what sits on top of the frame is wanted. [shows] picks the words and
/// drawings by the time they are for, and [base] leaves out the colour wash and vignette when false.
void paintEdit(Canvas canvas, Size size, ui.Image? image, Edit edit,
    {bool ground = true,
    bool base = true,
    bool Function(double? from, double? to)? shows}) {
  final r = Offset.zero & size;
  canvas.save();
  canvas.clipRect(r);
  if (ground) {
    if (image == null) {
      canvas.drawRect(r, Paint()..color = const Color(0xFF111827));
    } else {
      paintPicture(canvas, size, image, edit);
    }
  }
  final wash = edit.wash;
  if (base && wash != null) {
    canvas.drawRect(r, Paint()..shader = wash.shader(r, wash.opacity));
  }
  if (base && edit.adjust.vignette > 0) {
    canvas.drawRect(
        r,
        Paint()
          ..shader = ui.Gradient.radial(r.center, r.longestSide * 0.72, [
            Colors.transparent,
            Colors.black.withValues(alpha: edit.adjust.vignette * 0.85)
          ], [
            0.45,
            1
          ]));
  }
  // The eraser removes drawing only, so drawing gets its own layer.
  canvas.saveLayer(r, Paint());
  for (final s in edit.strokes) {
    // The eraser works on whatever it was drawn over.
    if (s.tool != Tool.eraser && shows != null && !shows(s.from, s.to)) {
      continue;
    }
    paintStroke(canvas, size, s);
  }
  canvas.restore();
  for (final item in edit.items) {
    if (shows != null && !shows(item.from, item.to)) continue;
    paintItem(canvas, size, item);
  }
  canvas.restore();
}

void paintPicture(Canvas canvas, Size size, ui.Image image, Edit edit) {
  final whole = turned(
      Size(image.width.toDouble(), image.height.toDouble()), edit.quarters);
  final crop = edit.crop;
  // Size of the turned picture when its cropped part fills the canvas.
  final full = Size(size.width / crop.width, size.height / crop.height);
  final a = edit.straighten * math.pi / 180;
  final ratio = math.max(
      size.width / size.height, size.height / size.width);
  final cover = math.cos(a).abs() + math.sin(a).abs() * ratio;
  final paint = Paint()
    ..filterQuality = FilterQuality.high
    ..colorFilter = ColorFilter.matrix(edit.matrix);
  if (edit.adjust.blur > 0) {
    final sigma = edit.adjust.blur * size.width * 0.02;
    paint.imageFilter = ui.ImageFilter.blur(
        sigmaX: sigma, sigmaY: sigma, tileMode: TileMode.clamp);
  }
  canvas.save();
  canvas.translate(size.width / 2, size.height / 2);
  canvas.rotate(a);
  canvas.scale(cover);
  canvas.translate(-size.width / 2, -size.height / 2);
  canvas.translate(-crop.left * full.width, -crop.top * full.height);
  canvas.scale(full.width / whole.width, full.height / whole.height);
  canvas.translate(whole.width / 2, whole.height / 2);
  if (edit.mirrored) canvas.scale(-1, 1);
  canvas.rotate(edit.quarters * math.pi / 2);
  canvas.drawImage(
      image, Offset(-image.width / 2, -image.height / 2), paint);
  canvas.restore();
}

void paintStroke(Canvas canvas, Size size, Stroke s) {
  if (s.points.isEmpty) return;
  Offset at(Offset p) => Offset(p.dx * size.width, p.dy * size.height);
  final width = s.width * size.width;
  final paint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..strokeWidth = width
    ..color = s.color;
  if (s.tool == Tool.marker) {
    paint
      ..strokeWidth = width * 2.6
      ..strokeCap = StrokeCap.square
      ..color = s.color.withValues(alpha: 0.4);
  }
  if (s.tool == Tool.eraser) {
    paint
      ..blendMode = BlendMode.clear
      ..strokeWidth = width * 2.5;
  }
  final a = at(s.points.first), b = at(s.points.last);
  final path = Path();
  switch (s.tool) {
    case Tool.line:
      path
        ..moveTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy);
    case Tool.arrow:
      final dir = (b - a).direction;
      final head = math.max(width * 3.5, size.width * 0.03);
      path
        ..moveTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy);
      for (final side in [-2.6, 2.6]) {
        final tip = b + Offset.fromDirection(dir + side, head);
        path
          ..moveTo(b.dx, b.dy)
          ..lineTo(tip.dx, tip.dy);
      }
    case Tool.box:
      path.addRRect(RRect.fromRectAndRadius(
          Rect.fromPoints(a, b), Radius.circular(width)));
    case Tool.oval:
      path.addOval(Rect.fromPoints(a, b));
    default:
      path.moveTo(a.dx, a.dy);
      if (s.points.length == 1) path.lineTo(a.dx + 0.1, a.dy);
      for (var i = 1; i < s.points.length; i++) {
        final prev = at(s.points[i - 1]), next = at(s.points[i]);
        final mid = (prev + next) / 2;
        path.quadraticBezierTo(prev.dx, prev.dy, mid.dx, mid.dy);
      }
      path.lineTo(b.dx, b.dy);
  }
  if (s.tool == Tool.neon) {
    canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = width * 2.4
          ..color = s.color
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, width));
    paint.color = Colors.white;
  }
  canvas.drawPath(path, paint);
}

void paintItem(Canvas canvas, Size size, Item item) {
  final p = item.painter(size.width);
  canvas.save();
  canvas.translate(item.at.dx * size.width, item.at.dy * size.height);
  canvas.rotate(item.angle);
  final box = Rect.fromCenter(
      center: Offset.zero,
      width: p.width + size.width * 0.04 * item.scale,
      height: p.height + size.width * 0.02 * item.scale);
  final round = Radius.circular(size.width * 0.018 * item.scale);
  if (!item.sticker && (item.backing == 1 || item.backing == 2)) {
    canvas.drawRRect(
        RRect.fromRectAndRadius(box, round),
        Paint()
          ..color = item.backing == 1
              ? item.color
              : Colors.black.withValues(alpha: 0.45));
  }
  if (!item.sticker && item.backing == 3) {
    final edge = item.color.computeLuminance() > 0.5
        ? Colors.black
        : Colors.white;
    final d = p.preferredLineHeight * 0.045;
    final under = Item(text: item.text, bold: item.bold, italic: item.italic,
        family: item.family, align: item.align, scale: item.scale,
        color: edge, backing: 1);
    under.color = edge.computeLuminance() > 0.5 ? Colors.black : Colors.white;
    final q = under.painter(size.width);
    for (var k = 0; k < 8; k++) {
      q.paint(
          canvas,
          Offset(-q.width / 2, -q.height / 2) +
              Offset.fromDirection(k * math.pi / 4, d));
    }
  }
  p.paint(canvas, Offset(-p.width / 2, -p.height / 2));
  canvas.restore();
}

/// Draws the edit into an image of [size] and returns it as PNG bytes.
Future<List<int>> renderPng(Size size, ui.Image? image, Edit edit,
    {bool ground = true,
    bool base = true,
    bool Function(double? from, double? to)? shows}) async {
  final recorder = ui.PictureRecorder();
  paintEdit(Canvas(recorder), size, image, edit,
      ground: ground, base: base, shows: shows);
  final made = await recorder
      .endRecording()
      .toImage(size.width.round(), size.height.round());
  final data = await made.toByteData(format: ui.ImageByteFormat.png);
  made.dispose();
  return data!.buffer.asUint8List();
}
