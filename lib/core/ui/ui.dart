import 'package:material_ui/material_ui.dart';
import 'live_refresh.dart';
import '../network/api.dart';
import '../widgets/brand.dart';
import 'filters.dart';
import 'look.dart';
import 'panels.dart';
import 'toasts.dart';

export '../widgets/brand.dart' show BrandSpinner;
export 'look.dart';
export 'filters.dart';
export 'panels.dart';
export 'currencies.dart';
export 'toasts.dart' show ToastKind, ToastLayer;
export 'frame.dart';

// The three colours of the Brightforth brand. They never change with the style, so the logo and the dark panels stay as designed.
const paper = Color(0xFFF7F7F8);
const ink = Color(0xFF101014);
const coral = Color(0xFFFF5A36);

// Everything else follows the style and the mode the person chose under Appearance.
Color get accent => Look.p.accent;
Color get strong => Look.p.text;
Color get inkMuted => Look.p.muted;
Color get inkLine => Look.p.line;
Color get surface => Look.p.surface;
Color get tint => Look.p.fill;
Color get mineBubble => Look.p.primary;

/// A round-cornered border for a menu, a dialog or a card.
RoundedRectangleBorder softShape(double radius, {bool line = true}) =>
    RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
        side: line ? BorderSide(color: Look.p.line) : BorderSide.none);

ThemeData brightforthTheme() {
  final s = Look.style;
  final p = Look.p;
  final dark = Look.dark;
  final family = Look.font.family;
  const pill = StadiumBorder();
  final soft = s.softFields;
  final barColor = s.id == 'stream' ? p.bg : p.surface;
  final dialogRadius = s.sheetRadius > 24 ? 24.0 : s.sheetRadius;

  OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(s.inputRadius),
      borderSide: BorderSide(color: c, width: w));
  const label =
      TextStyle(fontWeight: FontWeight.w700, fontSize: 15, letterSpacing: 0.1);
  final error = dark ? const Color(0xFFFF8A80) : const Color(0xFFC62828);
  final scheme = ColorScheme.fromSeed(
    seedColor: p.primary,
    brightness: dark ? Brightness.dark : Brightness.light,
  ).copyWith(
    primary: p.primary,
    onPrimary: Colors.white,
    primaryContainer: p.fill,
    onPrimaryContainer: p.text,
    secondary: p.accent,
    onSecondary: Colors.white,
    secondaryContainer: p.primary.withValues(alpha: 0.16),
    onSecondaryContainer: p.text,
    surface: p.surface,
    onSurface: p.text,
    onSurfaceVariant: p.muted,
    surfaceContainerLowest: p.bg,
    surfaceContainerLow: p.surface,
    surfaceContainer: p.surface,
    surfaceContainerHigh: p.surface,
    surfaceContainerHighest: p.fill,
    outline: p.field,
    outlineVariant: p.line,
    surfaceTint: Colors.transparent,
    error: error,
  );

  final menuStyle = MenuStyle(
    backgroundColor: WidgetStatePropertyAll(p.surface),
    surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
    elevation: const WidgetStatePropertyAll(6),
    shadowColor: const WidgetStatePropertyAll(Color(0x33000000)),
    shape: WidgetStatePropertyAll(softShape(16)),
    padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(vertical: 8)),
  );

  Color navColor(Set<WidgetState> st) => st.contains(WidgetState.selected)
      ? (s.navPill ? p.accent : p.text)
      : p.muted;

  final base = ThemeData(
    brightness: dark ? Brightness.dark : Brightness.light,
    fontFamily: family,
    colorScheme: scheme,
    scaffoldBackgroundColor: p.bg,
    canvasColor: p.surface,
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: SoftTransitions(),
      TargetPlatform.iOS: SoftTransitions(),
      TargetPlatform.linux: SoftTransitions(),
      TargetPlatform.macOS: SoftTransitions(),
      TargetPlatform.windows: SoftTransitions(),
      TargetPlatform.fuchsia: SoftTransitions(),
    }),
    dividerTheme: DividerThemeData(color: p.line, space: 1, thickness: 1),
    textSelectionTheme: TextSelectionThemeData(
        cursorColor: p.primary,
        selectionColor: p.primary.withValues(alpha: 0.25),
        selectionHandleColor: p.primary),
    appBarTheme: AppBarTheme(
      backgroundColor: barColor,
      foregroundColor: p.text,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      centerTitle: s.centerTitle,
      shape: Border(bottom: BorderSide(color: p.line)),
      iconTheme: IconThemeData(color: p.text),
      actionsIconTheme: IconThemeData(color: p.text),
      titleTextStyle: TextStyle(
          fontFamily: family,
          fontWeight: FontWeight.w700,
          fontSize: 18,
          color: p.text),
    ),
    cardTheme: CardThemeData(
      color: p.surface,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: softShape(s.cardRadius, line: s.cardBorder),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: soft ? p.fill : p.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      labelStyle: TextStyle(color: p.muted),
      floatingLabelStyle: TextStyle(color: p.accent),
      hintStyle: TextStyle(color: p.muted),
      prefixIconColor: p.muted,
      suffixIconColor: p.muted,
      border: border(soft ? Colors.transparent : p.field),
      enabledBorder: border(soft ? Colors.transparent : p.field),
      focusedBorder: border(p.primary, 1.8),
      errorBorder: border(error),
      focusedErrorBorder: border(error, 1.8),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
          backgroundColor: p.primary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: p.fill,
          disabledForegroundColor: p.muted,
          shape: pill,
          minimumSize: const Size(0, 48),
          textStyle: label,
          padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 14)),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
          backgroundColor: p.primary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: p.fill,
          disabledForegroundColor: p.muted,
          elevation: 0,
          shape: pill,
          minimumSize: const Size(0, 48),
          textStyle: label,
          padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 14)),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
          foregroundColor: p.text,
          disabledForegroundColor: p.muted,
          side: BorderSide(color: p.field, width: 1.4),
          shape: pill,
          minimumSize: const Size(0, 48),
          textStyle: label,
          padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 14)),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
          foregroundColor: p.accent,
          disabledForegroundColor: p.muted,
          shape: pill,
          textStyle: label,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12)),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: p.primary,
      foregroundColor: Colors.white,
      elevation: 3,
      highlightElevation: 4,
      shape: pill,
      extendedTextStyle: label,
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        shape: const WidgetStatePropertyAll(pill),
        side: WidgetStatePropertyAll(BorderSide(color: p.field)),
        textStyle: const WidgetStatePropertyAll(
            TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
        backgroundColor: WidgetStateProperty.resolveWith((st) =>
            st.contains(WidgetState.selected)
                ? p.primary.withValues(alpha: 0.16)
                : p.surface),
        foregroundColor: WidgetStateProperty.resolveWith(
            (st) => st.contains(WidgetState.selected) ? p.accent : p.text),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: StadiumBorder(side: BorderSide(color: p.line)),
      side: BorderSide(color: p.line),
      backgroundColor: p.surface,
      selectedColor: p.primary.withValues(alpha: 0.16),
      checkmarkColor: p.accent,
      labelStyle:
          TextStyle(color: p.text, fontWeight: FontWeight.w600, fontSize: 14),
      secondaryLabelStyle:
          TextStyle(color: p.accent, fontWeight: FontWeight.w700, fontSize: 14),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
          (st) => st.contains(WidgetState.selected) ? Colors.white : p.muted),
      trackColor: WidgetStateProperty.resolveWith(
          (st) => st.contains(WidgetState.selected) ? p.primary : p.fill),
      trackOutlineColor: WidgetStateProperty.resolveWith((st) =>
          st.contains(WidgetState.selected) ? Colors.transparent : p.field),
    ),
    checkboxTheme: CheckboxThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
      side: BorderSide(color: p.field, width: 1.6),
      fillColor: WidgetStateProperty.resolveWith((st) =>
          st.contains(WidgetState.selected) ? p.primary : Colors.transparent),
      checkColor: const WidgetStatePropertyAll(Colors.white),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: barColor,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      height: s.navLabels ? 68 : 58,
      indicatorColor:
          s.navPill ? p.primary.withValues(alpha: 0.16) : Colors.transparent,
      indicatorShape: pill,
      labelBehavior: s.navLabels
          ? NavigationDestinationLabelBehavior.alwaysShow
          : NavigationDestinationLabelBehavior.alwaysHide,
      iconTheme: WidgetStateProperty.resolveWith(
          (st) => IconThemeData(color: navColor(st), size: 26)),
      labelTextStyle: WidgetStateProperty.resolveWith((st) => TextStyle(
          fontSize: 12,
          fontWeight: st.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
          color: navColor(st))),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: barColor,
      indicatorColor:
          s.navPill ? p.primary.withValues(alpha: 0.16) : Colors.transparent,
      indicatorShape: pill,
      selectedIconTheme:
          IconThemeData(color: s.navPill ? p.accent : p.text, size: 26),
      unselectedIconTheme: IconThemeData(color: p.muted, size: 26),
      selectedLabelTextStyle:
          TextStyle(color: p.text, fontWeight: FontWeight.w700, fontSize: 12),
      unselectedLabelTextStyle: TextStyle(color: p.muted, fontSize: 12),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 8,
      shadowColor: const Color(0x40000000),
      shape: softShape(dialogRadius),
      titleTextStyle: TextStyle(
          fontFamily: family,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: p.text),
      contentTextStyle: TextStyle(
          fontFamily: family, fontSize: 15, height: 1.45, color: p.text),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.surface,
      modalBackgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      modalElevation: 0,
      showDragHandle: true,
      dragHandleColor: p.field,
      clipBehavior: Clip.antiAlias,
      constraints: const BoxConstraints(maxWidth: 640),
      shape: RoundedRectangleBorder(
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(s.sheetRadius))),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: dark ? p.fill : p.text,
      actionTextColor:
          dark ? p.accent : Color.lerp(p.primary, Colors.white, 0.55),
      contentTextStyle: TextStyle(
          fontFamily: family,
          color: dark ? p.text : Colors.white,
          fontSize: 14.5),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: p.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 6,
      shadowColor: const Color(0x33000000),
      shape: softShape(16),
      position: PopupMenuPosition.under,
      textStyle: TextStyle(fontFamily: family, fontSize: 15, color: p.text),
    ),
    menuTheme: MenuThemeData(style: menuStyle),
    dropdownMenuTheme: DropdownMenuThemeData(
      menuStyle: menuStyle,
      textStyle: TextStyle(fontFamily: family, fontSize: 15, color: p.text),
    ),
    tooltipTheme: TooltipThemeData(
      decoration:
          BoxDecoration(color: p.text, borderRadius: BorderRadius.circular(10)),
      textStyle: TextStyle(fontFamily: family, fontSize: 12.5, color: p.bg),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: softShape(24),
    ),
    expansionTileTheme: const ExpansionTileThemeData(
      shape: RoundedRectangleBorder(),
      collapsedShape: RoundedRectangleBorder(),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: p.text,
      unselectedLabelColor: p.muted,
      indicatorColor: p.primary,
      dividerColor: p.line,
      indicatorSize: TabBarIndicatorSize.label,
      labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
      unselectedLabelStyle:
          const TextStyle(fontWeight: FontWeight.w500, fontSize: 14.5),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: p.primary),
    listTileTheme: ListTileThemeData(
        iconColor: p.text.withValues(alpha: 0.85),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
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

/// Shows a message above everything on screen. Its colour follows what happened: green when it worked, red when it was refused or failed, amber when something needs checking, blue for a note.
void toast(BuildContext c, String text, {ToastKind? kind}) =>
    Toasts.show(text, kind: kind);

/// Asks for some text fields in a panel. Returns null if cancelled. A label such as "Phone, e.g. 2547..." becomes a label with a hint, and the keyboard follows the label.
Future<List<String>?> ask(
    BuildContext context, String title, List<String> labels) {
  return askForm(context, title, [for (final l in labels) _fieldFor(l)],
      confirm: 'OK');
}

PanelField _fieldFor(String raw) {
  var label = raw;
  String? hint;
  final eg = raw.indexOf(', e.g. ');
  final open = raw.indexOf(' (');
  if (eg > 0) {
    label = raw.substring(0, eg);
    hint = raw.substring(eg + 7);
  } else if (open > 0 && raw.endsWith(')')) {
    label = raw.substring(0, open);
    hint = raw.substring(open + 2, raw.length - 1);
  }
  // "Phone number, without 233" is a number on a network of one country, so its code is fixed.
  final code = RegExp(r', without (\d+)$').firstMatch(label);
  if (code != null) label = label.substring(0, code.start);
  final low = label.toLowerCase();
  TextInputType? keyboard;
  IconData? icon;
  if (low.contains('email')) {
    keyboard = TextInputType.emailAddress;
    icon = Icons.alternate_email;
  } else if (low.startsWith('phone') || low.contains('phone number')) {
    keyboard = TextInputType.phone;
    icon = Icons.phone_outlined;
  } else if (low.startsWith('amount')) {
    keyboard = TextInputType.numberWithOptions(decimal: true);
  }
  return PanelField(label,
      hint: hint,
      keyboard: keyboard,
      icon: icon,
      dialCode: code?.group(1),
      capitalize:
          low == 'name' || low.startsWith('your name') || low.endsWith(' name')
              ? TextCapitalization.words
              : TextCapitalization.none);
}

/// Loads a list and rebuilds with pull to refresh. With [searchHint] the list gets a search box that narrows it as you type.
class Loader extends StatefulWidget {
  const Loader(
      {super.key,
      required this.load,
      required this.item,
      this.empty = 'Nothing here yet',
      this.header,
      this.searchHint});
  final Future<List<dynamic>> Function() load;
  final Widget Function(BuildContext, Map<String, dynamic>, VoidCallback reload)
      item;
  final Widget Function(VoidCallback reload)? header;
  final String empty;

  /// When set, a search box is shown and it filters the loaded rows by anything they hold.
  final String? searchHint;

  @override
  State<Loader> createState() => _LoaderState();
}

class _LoaderState extends State<Loader> with LiveRefresh {
  @override
  Duration get liveEvery => const Duration(seconds: 15);

  List<dynamic>? data;
  Object? failed;
  String q = '';

  Future<void> fetch({bool quiet = false}) async {
    try {
      final got = await widget.load();
      if (!mounted) return;
      setState(() {
        data = got;
        failed = null;
      });
    } catch (e) {
      if (!mounted || (quiet && data != null)) return;
      setState(() => failed = e);
    }
  }

  @override
  Future<void> liveReload() => fetch(quiet: true);

  @override
  void initState() {
    super.initState();
    fetch();
  }

  void reload() => fetch();

  @override
  Widget build(BuildContext context) {
          if (data == null && failed == null) {
            return const Center(child: BrandSpinner());
          }
          final rows = data ?? [];
          final shown = q.isEmpty
              ? rows
              : [
                  for (final r in rows)
                    if (matchesSearch(r, q)) r
                ];
          final c = context;
          return RefreshIndicator(
            onRefresh: fetch,
            child: ListView(padding: const EdgeInsets.all(12), children: [
              if (widget.header != null) widget.header!(reload),
              if (widget.searchHint != null && rows.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: LiveSearch(
                      hint: widget.searchHint!,
                      initial: q,
                      delay: const Duration(milliseconds: 150),
                      onQuery: (v) => setState(() => q = v)),
                ),
              if (failed != null)
                EmptyState(Api.message(failed!),
                    icon: Icons.cloud_off_outlined),
              if (failed == null && rows.isEmpty) EmptyState(widget.empty),
              if (rows.isNotEmpty && shown.isEmpty)
                EmptyState('Nothing matches "$q"', icon: Icons.search_off),
              for (final r in shown)
                widget.item(c, Map<String, dynamic>.from(r), reload),
            ]),
          );
  }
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
