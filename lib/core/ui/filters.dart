// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'look.dart';

/// All the words in a row, lower case, so a search can look at everything the row holds.
String searchableText(Object? value, [int depth = 0]) {
  if (value == null || depth > 3) return '';
  if (value is Map) {
    return value.values.map((v) => searchableText(v, depth + 1)).join(' ');
  }
  if (value is Iterable) {
    return value.map((v) => searchableText(v, depth + 1)).join(' ');
  }
  return value.toString().toLowerCase();
}

/// True when every word typed is somewhere in the row.
bool matchesSearch(Object? row, String query) {
  final words =
      query.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
  if (words.isEmpty) return true;
  final text = searchableText(row);
  return words.every(text.contains);
}

/// A rounded search box. [onQuery] runs a moment after each key is released, so results follow what is typed.
class LiveSearch extends StatefulWidget {
  const LiveSearch(
      {super.key,
      required this.hint,
      required this.onQuery,
      this.controller,
      this.initial = '',
      this.autofocus = false,
      this.delay = const Duration(milliseconds: 300)});
  final String hint;
  final ValueChanged<String> onQuery;

  /// Pass one when the screen needs to read the text itself.
  final TextEditingController? controller;
  final String initial;
  final bool autofocus;
  final Duration delay;

  @override
  State<LiveSearch> createState() => _LiveSearchState();
}

class _LiveSearchState extends State<LiveSearch> {
  late final TextEditingController text =
      widget.controller ?? TextEditingController(text: widget.initial);
  Timer? timer;
  String last = '';

  @override
  void initState() {
    super.initState();
    last = text.text.trim();
  }

  @override
  void dispose() {
    timer?.cancel();
    if (widget.controller == null) text.dispose();
    super.dispose();
  }

  void changed(String v) {
    timer?.cancel();
    timer = Timer(widget.delay, () => fire(v));
  }

  void fire(String v) {
    final q = v.trim();
    if (q == last) return;
    last = q;
    widget.onQuery(q);
  }

  @override
  Widget build(BuildContext context) {
    final p = Look.p;
    OutlineInputBorder edge(Color c, [double w = 1]) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(40),
        borderSide: BorderSide(color: c, width: w));
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: text,
      builder: (context, value, _) => TextField(
        controller: text,
        autofocus: widget.autofocus,
        textInputAction: TextInputAction.search,
        onChanged: changed,
        onSubmitted: (v) {
          timer?.cancel();
          fire(v);
        },
        decoration: InputDecoration(
          hintText: widget.hint,
          prefixIcon: Icon(Icons.search),
          suffixIcon: value.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear',
                  icon: Icon(Icons.close),
                  onPressed: () {
                    timer?.cancel();
                    text.clear();
                    fire('');
                  }),
          contentPadding: EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          fillColor: p.fill,
          border: edge(Colors.transparent),
          enabledBorder: edge(Colors.transparent),
          focusedBorder: edge(p.primary, 1.8),
        ),
      ),
    );
  }
}

/// One filter. It shows its name until something is chosen, then shows the choice. The first option means "no filter".
class FilterPill<T extends Object> extends StatelessWidget {
  const FilterPill(
      {super.key,
      required this.label,
      required this.value,
      required this.options,
      required this.onChanged,
      this.icon});
  final String label;
  final T value;

  /// The first entry is the unfiltered choice.
  final Map<T, String> options;
  final ValueChanged<T> onChanged;
  final IconData? icon;

  bool get active => value != options.keys.first;

  @override
  Widget build(BuildContext context) {
    final p = Look.p;
    final color = active ? p.accent : p.text;
    return PopupMenuButton<T>(
      tooltip: label,
      onSelected: onChanged,
      itemBuilder: (_) => [
        for (final e in options.entries)
          CheckedPopupMenuItem<T>(
              value: e.key, checked: e.key == value, child: Text(e.value)),
      ],
      child: Container(
        padding: EdgeInsets.fromLTRB(icon == null ? 16 : 12, 9, 10, 9),
        decoration: ShapeDecoration(
          color: active ? p.primary.withValues(alpha: 0.14) : p.surface,
          shape: StadiumBorder(
              side: BorderSide(
                  color: active ? p.accent : p.field, width: active ? 1.4 : 1)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[
            Icon(icon, size: 18, color: color),
            SizedBox(width: 6),
          ],
          Text(active ? (options[value] ?? label) : label,
              style: TextStyle(
                  color: color,
                  fontSize: 14,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w600)),
          SizedBox(width: 2),
          Icon(Icons.keyboard_arrow_down, size: 20, color: color),
        ]),
      ),
    );
  }
}

/// A row of filters that wraps, with a way to clear them all when any is on.
class FilterBar extends StatelessWidget {
  const FilterBar({super.key, required this.children, this.onClear});
  final List<Widget> children;

  /// Null when nothing is filtered.
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) => Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ...children,
            if (onClear != null)
              TextButton.icon(
                onPressed: onClear,
                icon: Icon(Icons.close, size: 18),
                label: Text('Clear filters'),
                style: TextButton.styleFrom(
                    padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    minimumSize: Size(0, 36)),
              ),
          ]);
}

/// Views of the same screen, as pills in a row that scrolls when it has to.
class PillTabs<T extends Object> extends StatelessWidget {
  const PillTabs(
      {super.key,
      required this.value,
      required this.options,
      required this.onChanged});
  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = Look.p;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        for (final e in options.entries)
          Padding(
            padding: EdgeInsets.only(right: 8),
            child: Material(
              color: e.key == value ? p.primary : p.fill,
              shape: StadiumBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => onChanged(e.key),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  child: Text(e.value,
                      style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: e.key == value ? Colors.white : p.text)),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}
