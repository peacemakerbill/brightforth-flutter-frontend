import 'package:material_ui/material_ui.dart';
import '../network/api.dart';
import '../widgets/brand.dart';
import 'look.dart';

export '../widgets/brand.dart' show BrandSpinner;
export 'look.dart';

// The three colours of the Brightforth brand. They never change with the theme, so the logo and the dark panels stay as designed.
const paper = Color(0xFFF7F7F8);
const ink = Color(0xFF101014);
const coral = Color(0xFFFF5A36);

// Everything else follows the theme and the mode the person chose under Appearance.
Color get accent => Look.p.accent;
Color get strong => Look.p.text;
Color get inkMuted => Look.p.muted;
Color get inkLine => Look.p.line;
Color get surface => Look.p.surface;
Color get tint => Look.p.field.withValues(alpha: Look.dark ? 0.5 : 0.35);
Color get mineBubble => Look.dark ? Look.p.field : Look.p.deep;

ThemeData brightforthTheme() {
  final p = Look.p;
  final dark = Look.dark;
  final family = Look.font.family;
  OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: c, width: w));
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(10));
  const label =
      TextStyle(fontWeight: FontWeight.w600, fontSize: 15, letterSpacing: 0.1);
  final scheme = ColorScheme.fromSeed(
    seedColor: p.accent,
    brightness: dark ? Brightness.dark : Brightness.light,
  ).copyWith(
    primary: Look.button,
    onPrimary: Look.onButton,
    secondary: p.accent,
    onSecondary: dark ? p.bg : Colors.white,
    surface: p.surface,
    onSurface: p.text,
    onSurfaceVariant: p.muted,
    outline: p.field,
    outlineVariant: p.line,
    surfaceTint: Colors.transparent,
    error: dark ? const Color(0xFFF2B8B5) : const Color(0xFFB3261E),
  );
  final base = ThemeData(
    brightness: dark ? Brightness.dark : Brightness.light,
    fontFamily: family,
    colorScheme: scheme,
    scaffoldBackgroundColor: Colors.transparent,
    canvasColor: p.surface,
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: BackdropTransitions(),
      TargetPlatform.iOS: BackdropTransitions(),
      TargetPlatform.linux: BackdropTransitions(),
      TargetPlatform.macOS: BackdropTransitions(),
      TargetPlatform.windows: BackdropTransitions(),
      TargetPlatform.fuchsia: BackdropTransitions(),
    }),
    dividerTheme: DividerThemeData(color: p.line, space: 1, thickness: 1),
    appBarTheme: AppBarTheme(
      backgroundColor: p.deep,
      foregroundColor: Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      shape: Border(bottom: BorderSide(color: p.accent, width: 3)),
      titleTextStyle: TextStyle(
          fontFamily: family,
          fontWeight: FontWeight.w600,
          fontSize: 17,
          color: Colors.white),
    ),
    cardTheme: CardThemeData(
      color: p.surface,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: p.line)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      labelStyle: TextStyle(color: p.muted),
      border: border(p.field),
      enabledBorder: border(p.field),
      focusedBorder: border(p.accent, 1.8),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
          backgroundColor: Look.button,
          foregroundColor: Look.onButton,
          shape: shape,
          minimumSize: const Size(0, 48),
          textStyle: label,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14)),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
          foregroundColor: p.text,
          side: BorderSide(color: p.field),
          shape: shape,
          minimumSize: const Size(0, 48),
          textStyle: label,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14)),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
          foregroundColor: dark ? p.accent : p.text, textStyle: label),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      height: 68,
      indicatorColor: p.accent.withValues(alpha: 0.18),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: p.surface,
      indicatorColor: p.accent.withValues(alpha: 0.18),
      selectedIconTheme: IconThemeData(color: p.text),
      unselectedIconTheme: IconThemeData(color: p.muted),
      selectedLabelTextStyle:
          TextStyle(color: p.text, fontWeight: FontWeight.w600, fontSize: 12),
      unselectedLabelTextStyle: TextStyle(color: p.muted, fontSize: 12),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      titleTextStyle: TextStyle(
          fontFamily: family,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: p.text),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: dark ? p.field : p.deep,
      actionTextColor: dark ? p.text : p.accent,
      contentTextStyle:
          TextStyle(fontFamily: family, color: Colors.white, fontSize: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: p.accent),
    listTileTheme: ListTileThemeData(iconColor: p.text.withValues(alpha: 0.85)),
  );
  final text = base.textTheme
      .merge(const TextTheme(
        headlineSmall:
            TextStyle(fontWeight: FontWeight.w700, letterSpacing: -0.3),
        titleLarge: TextStyle(fontWeight: FontWeight.w700, letterSpacing: -0.2),
        titleMedium: TextStyle(fontWeight: FontWeight.w600),
        titleSmall: TextStyle(fontWeight: FontWeight.w600),
        labelLarge: TextStyle(fontWeight: FontWeight.w600),
      ))
      .apply(bodyColor: p.text, displayColor: p.text);
  return base.copyWith(textTheme: text);
}

void toast(BuildContext c, String text) =>
    ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(text)));

/// Asks for some text fields in a dialog. Returns null if cancelled.
Future<List<String>?> ask(
    BuildContext context, String title, List<String> labels) {
  final fields = [for (final _ in labels) TextEditingController()];
  return showDialog<List<String>>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < labels.length; i++)
            TextField(
                controller: fields[i],
                decoration: InputDecoration(labelText: labels[i])),
        ]),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
        FilledButton(
            onPressed: () =>
                Navigator.pop(c, [for (final f in fields) f.text.trim()]),
            child: const Text('OK')),
      ],
    ),
  );
}

/// Loads a list and rebuilds with pull to refresh.
class Loader extends StatefulWidget {
  const Loader(
      {super.key,
      required this.load,
      required this.item,
      this.empty = 'Nothing here yet',
      this.header});
  final Future<List<dynamic>> Function() load;
  final Widget Function(BuildContext, Map<String, dynamic>, VoidCallback reload)
      item;
  final Widget Function(VoidCallback reload)? header;
  final String empty;

  @override
  State<Loader> createState() => _LoaderState();
}

class _LoaderState extends State<Loader> {
  late Future<List<dynamic>> future = widget.load();

  void reload() => setState(() {
        future = widget.load();
      });

  @override
  Widget build(BuildContext context) => FutureBuilder<List<dynamic>>(
        future: future,
        builder: (c, s) {
          if (s.connectionState != ConnectionState.done) {
            return const Center(child: BrandSpinner());
          }
          final rows = s.data ?? [];
          return RefreshIndicator(
            onRefresh: () async => reload(),
            child: ListView(padding: const EdgeInsets.all(12), children: [
              if (widget.header != null) widget.header!(reload),
              if (s.hasError)
                EmptyState(Api.message(s.error!),
                    icon: Icons.cloud_off_outlined),
              if (!s.hasError && rows.isEmpty) EmptyState(widget.empty),
              for (final r in rows)
                widget.item(c, Map<String, dynamic>.from(r), reload),
            ]),
          );
        },
      );
}

Future<void> attempt(
    BuildContext context, Future<void> Function() action) async {
  try {
    await action();
  } catch (e) {
    if (context.mounted) toast(context, Api.message(e));
  }
}

/// What a list shows when there is nothing in it, or when it could not be loaded.
class EmptyState extends StatelessWidget {
  const EmptyState(this.text, {super.key, this.icon = Icons.inbox_outlined});
  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 56, horizontal: 24),
        child: Column(children: [
          Icon(icon, size: 40, color: inkMuted),
          const SizedBox(height: 12),
          Text(text,
              textAlign: TextAlign.center,
              style: TextStyle(color: inkMuted, height: 1.45)),
        ]),
      );
}
