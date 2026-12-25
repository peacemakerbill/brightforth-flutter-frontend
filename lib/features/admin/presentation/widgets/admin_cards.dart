import 'package:material_ui/material_ui.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/ui.dart';

/// How a status reads at a glance: green when it is fine, amber when it is waiting, red when it is stopped.
enum Tone { good, warn, bad, quiet }

Tone toneOf(Object? status) {
  final s = '$status'.toUpperCase();
  if (const {
    'ACTIVE',
    'VERIFIED',
    'APPROVED',
    'COMPLETED',
    'LIVE',
    'RELEASED',
    'DONE',
    'FUNDED',
    'SUCCESS',
    'OK'
  }.contains(s)) {
    return Tone.good;
  }
  if (const {
    'PENDING',
    'IN_REVIEW',
    'UNDER_REVIEW',
    'RELEASING',
    'WAITING',
    'DOCUMENTS',
    'SUSPENDED',
    'REFUNDING',
    'WARNING',
    'DEACTIVATED',
    'LOCKED',
    'NOT_CHECKED'
  }.contains(s)) {
    return Tone.warn;
  }
  if (const {
    'BANNED',
    'REJECTED',
    'FAILED',
    'FROZEN',
    'ARCHIVED',
    'CANCELLED',
    'ERROR',
    'CRITICAL'
  }.contains(s)) {
    return Tone.bad;
  }
  return Tone.quiet;
}

Color toneColor(Tone t) {
  switch (t) {
    case Tone.good:
      return const Color(0xFF1E7F4B);
    case Tone.warn:
      return const Color(0xFFB7791F);
    case Tone.bad:
      return const Color(0xFFC62828);
    case Tone.quiet:
      return inkMuted;
  }
}

/// "idType" and "UNDER_REVIEW" become "Id type" and "Under review".
String nice(Object? key) {
  final raw = '$key';
  final spaced = raw
      .replaceAllMapped(
          RegExp(r'([a-z0-9])([A-Z])'), (m) => '${m[1]} ${m[2]}')
      .replaceAll('_', ' ')
      .trim();
  if (spaced.isEmpty) return raw;
  return spaced[0].toUpperCase() + spaced.substring(1).toLowerCase();
}

/// A small coloured label for a role, a status or a result.
class AdminTag extends StatelessWidget {
  const AdminTag(this.text, {super.key, this.tone});
  final String text;
  final Tone? tone;

  @override
  Widget build(BuildContext context) {
    final color = toneColor(tone ?? toneOf(text));
    final label = text == text.toUpperCase() ? nice(text) : text;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
          color: color.withValues(alpha: 0.13),
          borderRadius: BorderRadius.circular(20)),
      child: Text(label,
          style: TextStyle(
              fontSize: 11.5, fontWeight: FontWeight.w700, color: color)),
    );
  }
}

/// A round icon for cards that are about a thing and not a person.
class IconBadge extends StatelessWidget {
  const IconBadge(this.icon, {super.key, this.tone, this.size = 46});
  final IconData icon;
  final Tone? tone;
  final double size;

  @override
  Widget build(BuildContext context) {
    final t = tone;
    final color = t == null ? accent : toneColor(t);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
          shape: BoxShape.circle, color: color.withValues(alpha: 0.13)),
      child: Icon(icon, color: color, size: size * 0.5),
    );
  }
}

/// One card in an admin list. The whole card opens what it stands for.
class AdminCard extends StatelessWidget {
  const AdminCard({
    super.key,
    required this.title,
    this.subtitle,
    this.lines = const [],
    this.tags = const [],
    this.leading,
    this.trailing,
    this.onTap,
  });
  final String title;
  final String? subtitle;
  final List<String> lines;
  final List<Widget> tags;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tail = trailing ??
        (onTap == null
            ? null
            : Icon(Icons.chevron_right_rounded, color: inkMuted));
    return Material(
      color: surface,
      shape: softShape(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (leading != null) ...[leading!, const SizedBox(width: 14)],
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            color: strong)),
                    if ((subtitle ?? '').isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(subtitle!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 13.5, color: inkMuted)),
                      ),
                    for (final l in lines)
                      if (l.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(l,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style:
                                  TextStyle(fontSize: 13, color: inkMuted)),
                        ),
                    if (tags.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child:
                            Wrap(spacing: 6, runSpacing: 6, children: tags),
                      ),
                  ]),
            ),
            if (tail != null) ...[const SizedBox(width: 8), tail],
          ]),
        ),
      ),
    );
  }
}

/// Cards side by side when the window is wide, one under another when it is narrow.
class AdminGrid extends StatelessWidget {
  const AdminGrid({super.key, required this.children, this.minWidth = 340});
  final List<Widget> children;
  final double minWidth;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final cols = (box.maxWidth / minWidth).floor().clamp(1, 4).toInt();
        const gap = 12.0;
        final w = (box.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(spacing: gap, runSpacing: gap, children: [
          for (final k in children) SizedBox(width: w, child: k),
        ]);
      });
}

/// A figure with its label. Tap it when it stands for a filter.
class StatTile extends StatelessWidget {
  const StatTile(this.label, this.value,
      {super.key, this.onTap, this.tone, this.selected = false});
  final String label;
  final Object? value;
  final VoidCallback? onTap;
  final Tone? tone;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final t = tone;
    final color = t == null ? strong : toneColor(t);
    return Material(
      color: selected ? accent.withValues(alpha: 0.12) : surface,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: selected ? accent : inkLine)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${value ?? 0}',
                    style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: color)),
                Text(label, style: TextStyle(fontSize: 12.5, color: inkMuted)),
              ]),
        ),
      ),
    );
  }
}

/// A small heading above a group in a detail panel.
class AdminSection extends StatelessWidget {
  const AdminSection(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 22, bottom: 8),
        child: Text(text.toUpperCase(),
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
                color: inkMuted)),
      );
}

/// Label and value pairs, one under another, with the value selectable.
class Facts extends StatelessWidget {
  const Facts(this.rows, {super.key});
  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) => Column(children: [
        for (final r in rows)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 9),
            decoration:
                BoxDecoration(border: Border(bottom: BorderSide(color: inkLine))),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(
                  width: 124,
                  child: Text(r.$1,
                      style: TextStyle(fontSize: 13.5, color: inkMuted))),
              Expanded(
                  child: SelectableText(r.$2,
                      style: TextStyle(fontSize: 14.5, color: strong))),
            ]),
          ),
      ]);
}

String _plain(Object? v) {
  if (v is bool) return v ? 'Yes' : 'No';
  if (v is String) {
    final t = v.length >= 19 && v.contains('T') ? DateTime.tryParse(v) : null;
    if (t != null) return t.toLocal().toString().split('.').first;
    return v;
  }
  return '$v';
}

/// Every plain value of a record as a label and a text, in the order it came. Lists and nested records are left out.
List<(String, String)> factsOf(Map<String, dynamic> m,
    {Set<String> skip = const {}, String? Function(String key, Object? v)? format}) {
  final out = <(String, String)>[];
  for (final e in m.entries) {
    final v = e.value;
    if (v == null || skip.contains(e.key) || v is Map || v is List) continue;
    final s = format?.call(e.key, v) ?? _plain(v);
    if (s.isEmpty) continue;
    out.add((nice(e.key), s));
  }
  return out;
}

class ActionItem {
  const ActionItem(this.label, this.icon, this.onTap,
      {this.hint, this.danger = false});
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final String? hint;
  final bool danger;
}

/// A group of things you can do, each a full-width row.
class ActionList extends StatelessWidget {
  const ActionList(this.items, {super.key});
  final List<ActionItem> items;

  @override
  Widget build(BuildContext context) {
    final red = Theme.of(context).colorScheme.error;
    return Material(
      color: tint.withValues(alpha: 0.5),
      shape: softShape(18),
      clipBehavior: Clip.antiAlias,
      child: Column(children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) Divider(height: 1, color: inkLine),
          ListTile(
            leading: Icon(items[i].icon, color: items[i].danger ? red : strong),
            title: Text(items[i].label,
                style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: items[i].danger ? red : strong)),
            subtitle: items[i].hint == null ? null : Text(items[i].hint!),
            trailing: Icon(Icons.chevron_right_rounded, color: inkMuted),
            onTap: items[i].onTap,
          ),
        ],
      ]),
    );
  }
}

/// A full-size button for the main things in a detail panel.
Widget bigAction(String label, IconData icon, VoidCallback? onPressed,
    {bool primary = false, bool danger = false}) {
  const red = Color(0xFFC62828);
  if (primary) {
    return FilledButton.icon(
        style: danger ? FilledButton.styleFrom(backgroundColor: red) : null,
        onPressed: onPressed,
        icon: Icon(icon, size: 18),
        label: Text(label));
  }
  return OutlinedButton.icon(
      style: danger ? OutlinedButton.styleFrom(foregroundColor: red) : null,
      onPressed: onPressed,
      icon: Icon(icon, size: 18),
      label: Text(label));
}

/// Opens a record in a panel: what it is, everything known about it, and what can be done with it.
Future<void> openRecord(BuildContext context,
        {required String title,
        String? subtitle,
        IconData? icon,
        required List<Widget> Function(BuildContext panel) body,
        double maxWidth = 640}) =>
    showPanel<void>(context,
        title: title,
        subtitle: subtitle,
        icon: icon,
        maxWidth: maxWidth,
        builder: (c) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch, children: body(c)));

/// Runs an action from a panel. When it works the panel closes, the list is refreshed and [done] is shown.
Future<void> finish(BuildContext panel, BuildContext list,
    Future<dynamic> Function() action, VoidCallback reload,
    [String? done]) async {
  try {
    await action();
    if (panel.mounted) Navigator.pop(panel);
    if (done != null && list.mounted) toast(list, done);
    reload();
  } catch (e) {
    if (panel.mounted) toast(panel, Api.message(e));
  }
}

/// Space under a card in a list that stacks them.
Widget listGap(Widget card) =>
    Padding(padding: const EdgeInsets.only(bottom: 10), child: card);

/// Cents as dollars when a record holds an amount in cents, and nothing for other keys so they print as they are.
String? centsFormat(String key, Object? v) =>
    const {'target', 'raised', 'amount'}.contains(key) && v is num
        ? money(v)
        : null;
