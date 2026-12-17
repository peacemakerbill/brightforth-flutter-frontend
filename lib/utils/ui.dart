import 'package:material_ui/material_ui.dart';
import '../services/api.dart';

const paper = Color(0xFFF7F7F8);
const ink = Color(0xFF101014);
const coral = Color(0xFFFF5A36);

ThemeData brightforthTheme() {
  OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: c, width: w));
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
  return ThemeData(
    colorScheme: ColorScheme.fromSeed(
        seedColor: coral, primary: const Color(0xFFD93D1A), secondary: ink),
    scaffoldBackgroundColor: paper,
    appBarTheme:
        const AppBarTheme(backgroundColor: ink, foregroundColor: paper),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: border(Colors.black12),
      enabledBorder: border(Colors.black12),
      focusedBorder: border(ink, 1.6),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
          shape: shape,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16)),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
          shape: shape,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16)),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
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
            return const Center(child: CircularProgressIndicator());
          }
          final rows = s.data ?? [];
          return RefreshIndicator(
            onRefresh: () async => reload(),
            child: ListView(padding: const EdgeInsets.all(12), children: [
              if (widget.header != null) widget.header!(reload),
              if (s.hasError)
                Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(Api.message(s.error!))),
              if (!s.hasError && rows.isEmpty)
                Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(widget.empty)),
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
