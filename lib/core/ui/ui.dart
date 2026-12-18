import 'package:material_ui/material_ui.dart';
import '../network/api.dart';
import '../widgets/brand.dart';

export '../widgets/brand.dart' show BrandSpinner;

const paper = Color(0xFFF7F7F8);
const ink = Color(0xFF101014);
const coral = Color(0xFFFF5A36);
const inkSoft = Color(0xFF2A2A33);
const inkMuted = Color(0xFF62626C);
const inkLine = Color(0xFFE4E4E8);
const inkField = Color(0xFFD4D4DB);

ThemeData brightforthTheme() {
  OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: c, width: w));
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(10));
  const label =
      TextStyle(fontWeight: FontWeight.w600, fontSize: 15, letterSpacing: 0.1);
  final scheme = ColorScheme.fromSeed(seedColor: coral).copyWith(
    primary: ink,
    onPrimary: Colors.white,
    secondary: coral,
    onSecondary: Colors.white,
    surface: Colors.white,
    onSurface: ink,
    onSurfaceVariant: inkMuted,
    outline: inkField,
    outlineVariant: inkLine,
    surfaceTint: Colors.transparent,
    error: const Color(0xFFB3261E),
  );
  return ThemeData(
    fontFamily: 'Inter',
    colorScheme: scheme,
    scaffoldBackgroundColor: const Color(0xFFF4F4F6),
    dividerTheme:
        const DividerThemeData(color: inkLine, space: 1, thickness: 1),
    textTheme: const TextTheme(
      headlineSmall:
          TextStyle(fontWeight: FontWeight.w700, letterSpacing: -0.3),
      titleLarge: TextStyle(fontWeight: FontWeight.w700, letterSpacing: -0.2),
      titleMedium: TextStyle(fontWeight: FontWeight.w600),
      titleSmall: TextStyle(fontWeight: FontWeight.w600),
      labelLarge: TextStyle(fontWeight: FontWeight.w600),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: ink,
      foregroundColor: Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      shape: Border(bottom: BorderSide(color: coral, width: 3)),
      titleTextStyle: TextStyle(
          fontFamily: 'Inter',
          fontWeight: FontWeight.w600,
          fontSize: 17,
          color: Colors.white),
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: inkLine)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      labelStyle: const TextStyle(color: inkMuted),
      border: border(inkField),
      enabledBorder: border(inkField),
      focusedBorder: border(coral, 1.8),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
          backgroundColor: ink,
          foregroundColor: Colors.white,
          shape: shape,
          minimumSize: const Size(0, 48),
          textStyle: label,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14)),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
          foregroundColor: ink,
          side: const BorderSide(color: inkField),
          shape: shape,
          minimumSize: const Size(0, 48),
          textStyle: label,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14)),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: ink, textStyle: label),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      height: 68,
      indicatorColor: coral.withValues(alpha: 0.16),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: Colors.white,
      indicatorColor: coral.withValues(alpha: 0.16),
      selectedIconTheme: const IconThemeData(color: ink),
      unselectedIconTheme: const IconThemeData(color: inkMuted),
      selectedLabelTextStyle: const TextStyle(
          color: ink, fontWeight: FontWeight.w600, fontSize: 12),
      unselectedLabelTextStyle: const TextStyle(color: inkMuted, fontSize: 12),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      titleTextStyle: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: ink),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: ink,
      actionTextColor: coral,
      contentTextStyle: const TextStyle(
          fontFamily: 'Inter', color: Colors.white, fontSize: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: coral),
    listTileTheme: const ListTileThemeData(iconColor: inkSoft),
  );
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
              style: const TextStyle(color: inkMuted, height: 1.45)),
        ]),
      );
}
