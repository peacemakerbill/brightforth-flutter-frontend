import 'package:material_ui/material_ui.dart';
import '../../../../core/services/sounds.dart';
import '../../../../core/ui/ui.dart';

/// The colours of a conversation in light and in dark.
class ChatColors {
  const ChatColors(this.page, this.mine, this.theirs, this.ink, this.accent, this.doodle);
  final Color page, mine, theirs, ink, accent, doodle;
}

class ChatStyle {
  const ChatStyle(this.id, this.name, this.light, this.dark);
  final String id, name;
  final ChatColors light, dark;
}

const chatStyles = <ChatStyle>[
  ChatStyle(
      'fresh',
      'Fresh green',
      ChatColors(Color(0xFFEFEAE2), Color(0xFFD9FDD3), Color(0xFFFFFFFF), Color(0xFF111B21), Color(0xFF00A884), Color(0x14667781)),
      ChatColors(Color(0xFF0B141A), Color(0xFF005C4B), Color(0xFF202C33), Color(0xFFE9EDEF), Color(0xFF00A884), Color(0x12FFFFFF))),
  ChatStyle(
      'sky',
      'Clear sky',
      ChatColors(Color(0xFFD6E4EF), Color(0xFFEEFFDE), Color(0xFFFFFFFF), Color(0xFF0F1A24), Color(0xFF2481CC), Color(0x1A2F5773)),
      ChatColors(Color(0xFF0E1621), Color(0xFF2B5278), Color(0xFF182533), Color(0xFFF5F5F5), Color(0xFF5EB5F7), Color(0x12FFFFFF))),
  ChatStyle(
      'sand',
      'Warm sand',
      ChatColors(Color(0xFFF4ECDF), Color(0xFFFFE7BF), Color(0xFFFFFCF7), Color(0xFF2A2116), Color(0xFFB7791F), Color(0x1A8A6A3A)),
      ChatColors(Color(0xFF17130E), Color(0xFF5A4320), Color(0xFF29231A), Color(0xFFF3EBDD), Color(0xFFE0A64B), Color(0x12FFFFFF))),
  ChatStyle(
      'plum',
      'Soft plum',
      ChatColors(Color(0xFFEEEAF4), Color(0xFFE6DAFB), Color(0xFFFFFFFF), Color(0xFF1F1830), Color(0xFF7A55C7), Color(0x176B5A94)),
      ChatColors(Color(0xFF120F1A), Color(0xFF453169), Color(0xFF221D30), Color(0xFFEFEAF8), Color(0xFFB095EE), Color(0x12FFFFFF))),
  ChatStyle(
      'slate',
      'Quiet grey',
      ChatColors(Color(0xFFF1F3F5), Color(0xFFDCE3E9), Color(0xFFFFFFFF), Color(0xFF15202B), Color(0xFF47657F), Color(0x14405A70)),
      ChatColors(Color(0xFF101418), Color(0xFF34414D), Color(0xFF1C232A), Color(0xFFECEFF2), Color(0xFF8FAFC9), Color(0x10FFFFFF))),
];

/// The colours in use now, following the person's choice and the light or dark mode.
ChatColors chatColors([String? id]) {
  final wanted = id ?? Sounds.prefs.value.chatStyle;
  final style = chatStyles.firstWhere((s) => s.id == wanted, orElse: () => chatStyles.first);
  return Look.p.bg.computeLuminance() < 0.4 ? style.dark : style.light;
}

/// A rounded message bubble, with a small tail on the first of a run.
class BubbleShape extends ShapeBorder {
  const BubbleShape({required this.mine, required this.tail});
  final bool mine, tail;

  /// Room kept at the side for the tail.
  static const reach = 8.0;

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) {
    const r = Radius.circular(14);
    final body = Rect.fromLTRB(rect.left + (mine ? 0 : reach), rect.top,
        rect.right - (mine ? reach : 0), rect.bottom);
    final path = Path()
      ..addRRect(RRect.fromRectAndCorners(body,
          topLeft: !mine && tail ? Radius.zero : r,
          topRight: mine && tail ? Radius.zero : r,
          bottomLeft: r,
          bottomRight: r));
    if (!tail) return path;
    final edge = mine ? body.right : body.left;
    final tip = mine ? rect.right : rect.left;
    final point = Path()
      ..moveTo(edge, body.top)
      ..lineTo(tip, body.top)
      ..quadraticBezierTo(edge, body.top + 5, edge, body.top + 13)
      ..close();
    return Path.combine(PathOperation.union, path, point);
  }

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => getOuterPath(rect);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {}

  @override
  ShapeBorder scale(double t) => this;
}

/// The quiet pattern behind a conversation: small outlines of everyday things.
class Wallpaper extends CustomPainter {
  const Wallpaper(this.color);
  final Color color;

  static const _icons = [
    Icons.chat_bubble_outline,
    Icons.favorite_border,
    Icons.star_border,
    Icons.music_note_outlined,
    Icons.photo_camera_outlined,
    Icons.local_cafe_outlined,
    Icons.eco_outlined,
    Icons.lightbulb_outline,
    Icons.sentiment_satisfied_alt,
    Icons.call_outlined,
    Icons.wb_sunny_outlined,
    Icons.card_giftcard,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final drawn = [
      for (final icon in _icons)
        TextPainter(
            text: TextSpan(
                text: String.fromCharCode(icon.codePoint),
                style: TextStyle(
                    fontSize: 22,
                    color: color,
                    fontFamily: icon.fontFamily,
                    package: icon.fontPackage)),
            textDirection: TextDirection.ltr)
          ..layout()
    ];
    const step = 74.0;
    var row = 0;
    for (var y = 12.0; y < size.height; y += step, row++) {
      var column = 0;
      for (var x = 14.0 + (row.isOdd ? step / 2 : 0); x < size.width; x += step, column++) {
        drawn[(row * 5 + column * 7) % drawn.length]
            .paint(canvas, Offset(x, y + (column.isOdd ? 14 : 0)));
      }
    }
  }

  @override
  bool shouldRepaint(Wallpaper old) => old.color != color;
}
