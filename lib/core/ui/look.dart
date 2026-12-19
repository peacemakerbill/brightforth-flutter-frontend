import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:material_ui/material_ui.dart';

/// The colours of one style in one mode.
class Palette {
  const Palette({
    required this.bg,
    required this.surface,
    required this.fill,
    required this.primary,
    required this.accent,
    required this.text,
    required this.muted,
    required this.line,
    required this.field,
  });

  /// The page behind everything.
  final Color bg;

  /// Cards, sheets, dialogs and bars.
  final Color surface;

  /// Quiet fills: chips, search boxes, the other person's chat bubble.
  final Color fill;

  /// The fill of a filled button. White text is always readable on it.
  final Color primary;

  /// Links, selected icons and small highlights.
  final Color accent;
  final Color text;
  final Color muted;

  /// Dividers and thin card borders.
  final Color line;

  /// The border of a text box and an outlined button.
  final Color field;
}

/// One way for the whole app to look and feel: its colours in light and dark, and the shapes and bars it uses.
class UiStyle {
  const UiStyle({
    required this.id,
    required this.name,
    required this.note,
    required this.light,
    required this.dark,
    required this.cardRadius,
    required this.inputRadius,
    required this.sheetRadius,
    required this.cardBorder,
    required this.centerTitle,
    required this.navLabels,
    required this.navPill,
    required this.softFields,
  });

  final String id;
  final String name;
  final String note;
  final Palette light;
  final Palette dark;
  final double cardRadius;
  final double inputRadius;
  final double sheetRadius;

  /// A thin line around cards. Without it a card is told apart by its fill alone.
  final bool cardBorder;
  final bool centerTitle;

  /// Words under the icons of the bottom bar and the side rail.
  final bool navLabels;

  /// A soft pill behind the chosen destination.
  final bool navPill;

  /// Text boxes sit on a quiet fill with no border until they are used.
  final bool softFields;
}

const uiStyles = <UiStyle>[
  // White pages, thin lines and a bar of icons: the photo-first look.
  UiStyle(
    id: 'gallery',
    name: 'Gallery',
    note: 'Photo first. White pages, thin lines and a bar of icons.',
    cardRadius: 14,
    inputRadius: 12,
    sheetRadius: 24,
    cardBorder: true,
    centerTitle: true,
    navLabels: false,
    navPill: false,
    softFields: true,
    light: Palette(
        bg: Color(0xFFFFFFFF),
        surface: Color(0xFFFFFFFF),
        fill: Color(0xFFEFEFEF),
        primary: Color(0xFF0095F6),
        accent: Color(0xFF0074CC),
        text: Color(0xFF111111),
        muted: Color(0xFF737373),
        line: Color(0xFFDBDBDB),
        field: Color(0xFFC7C7C7)),
    dark: Palette(
        bg: Color(0xFF000000),
        surface: Color(0xFF0C0C0C),
        fill: Color(0xFF262626),
        primary: Color(0xFF0A84E0),
        accent: Color(0xFF58AEF7),
        text: Color(0xFFF5F5F5),
        muted: Color(0xFFA8A8A8),
        line: Color(0xFF262626),
        field: Color(0xFF3E3E3E)),
  ),
  // Soft blue, roomy cards and plain words: the look of a payments app.
  UiStyle(
    id: 'ledger',
    name: 'Ledger',
    note: 'Calm and trusted. Roomy cards, soft blue and clear amounts.',
    cardRadius: 18,
    inputRadius: 14,
    sheetRadius: 28,
    cardBorder: true,
    centerTitle: false,
    navLabels: true,
    navPill: true,
    softFields: false,
    light: Palette(
        bg: Color(0xFFF5F7FA),
        surface: Color(0xFFFFFFFF),
        fill: Color(0xFFEAEFF5),
        primary: Color(0xFF0070E0),
        accent: Color(0xFF0B5FBF),
        text: Color(0xFF0B2545),
        muted: Color(0xFF5F6C7B),
        line: Color(0xFFE1E7EE),
        field: Color(0xFFB9C4D0)),
    dark: Palette(
        bg: Color(0xFF0B1220),
        surface: Color(0xFF121B2D),
        fill: Color(0xFF1B2740),
        primary: Color(0xFF0B6BD6),
        accent: Color(0xFF5AA9FF),
        text: Color(0xFFF1F5FB),
        muted: Color(0xFF9AA9BF),
        line: Color(0xFF223049),
        field: Color(0xFF3A4C6B)),
  ),
  // Black pages with a hot pink accent: made for short videos and fast scrolling.
  UiStyle(
    id: 'stream',
    name: 'Stream',
    note: 'Bold and fast. Black pages, bright pink and a small bar of tabs.',
    cardRadius: 12,
    inputRadius: 14,
    sheetRadius: 20,
    cardBorder: false,
    centerTitle: true,
    navLabels: true,
    navPill: false,
    softFields: true,
    light: Palette(
        bg: Color(0xFFFFFFFF),
        surface: Color(0xFFF7F7F8),
        fill: Color(0xFFEFEFF1),
        primary: Color(0xFFE8244C),
        accent: Color(0xFFD01C42),
        text: Color(0xFF161823),
        muted: Color(0xFF6E7078),
        line: Color(0xFFE6E6E8),
        field: Color(0xFFC9C9CE)),
    dark: Palette(
        bg: Color(0xFF000000),
        surface: Color(0xFF121212),
        fill: Color(0xFF242424),
        primary: Color(0xFFE8244C),
        accent: Color(0xFFFF4D72),
        text: Color(0xFFFFFFFF),
        muted: Color(0xFF8E8F96),
        line: Color(0xFF2A2A2A),
        field: Color(0xFF444444)),
  ),
  // Grey pages, boxed cards and a steady blue: the look of a professional network.
  UiStyle(
    id: 'network',
    name: 'Network',
    note: 'Professional. Grey pages, boxed cards and a steady blue.',
    cardRadius: 8,
    inputRadius: 8,
    sheetRadius: 16,
    cardBorder: true,
    centerTitle: false,
    navLabels: true,
    navPill: false,
    softFields: false,
    light: Palette(
        bg: Color(0xFFF4F2EE),
        surface: Color(0xFFFFFFFF),
        fill: Color(0xFFEBE8E2),
        primary: Color(0xFF0A66C2),
        accent: Color(0xFF0A66C2),
        text: Color(0xFF191919),
        muted: Color(0xFF666666),
        line: Color(0xFFE0DDD6),
        field: Color(0xFFB4B1AA)),
    dark: Palette(
        bg: Color(0xFF0F1114),
        surface: Color(0xFF1B1F23),
        fill: Color(0xFF2A3036),
        primary: Color(0xFF0A66C2),
        accent: Color(0xFF71B7FB),
        text: Color(0xFFEAEAEA),
        muted: Color(0xFF9DA5AD),
        line: Color(0xFF38434F),
        field: Color(0xFF55616D)),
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

/// What the screens read their colours and shapes from. It follows [appearance].
class Look {
  static UiStyle style = uiStyles[1];
  static AppFont font = fonts.first;
  static bool dark = false;

  static Palette get p => dark ? style.dark : style.light;

  /// The fill of a filled button, and the text on it.
  static Color get button => p.primary;
  static Color get onButton => Colors.white;
}

/// The person's choices, kept on this device.
class Appearance extends ChangeNotifier {
  String styleId = uiStyles[1].id;
  String fontId = fonts.first.id;
  ThemeMode mode = ThemeMode.system;
  double scale = 1.0;

  static const _store = FlutterSecureStorage();
  static const _key = 'appearance';

  /// Works out what the screens should use right now.
  void resolve() {
    Look.style =
        uiStyles.firstWhere((s) => s.id == styleId, orElse: () => uiStyles[1]);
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
        styleId = (m['style'] ?? styleId).toString();
        fontId = (m['font'] ?? fontId).toString();
        mode = switch (m['mode']) {
          'light' => ThemeMode.light,
          'dark' => ThemeMode.dark,
          _ => ThemeMode.system,
        };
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
            'style': styleId,
            'font': fontId,
            'mode': mode.name,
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

  void setStyle(String id) {
    styleId = id;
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

  void setScale(double s) {
    scale = s;
    _changed();
  }

  void reset() {
    styleId = uiStyles[1].id;
    fontId = fonts.first.id;
    mode = ThemeMode.system;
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

/// A page fades and slides in a few pixels. It works the same on every platform.
class SoftTransitions extends PageTransitionsBuilder {
  const SoftTransitions();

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
        position: Tween<Offset>(begin: const Offset(0.02, 0), end: Offset.zero)
            .animate(curved),
        child: child,
      ),
    );
  }
}
