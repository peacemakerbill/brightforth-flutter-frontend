import 'package:material_ui/material_ui.dart';
import '../../../../core/ui/ui.dart';
import '../widgets/admin_cards.dart';

num fnum(Object? v) => v is num ? v : (num.tryParse('$v') ?? 0);

/// 12.5 and USD become "USD 12.50".
String cur(Object? amount, [Object? currency]) {
  final c = '${currency ?? 'USD'}'.trim();
  return '${c.isEmpty ? 'USD' : c} ${fnum(amount).toStringAsFixed(2)}';
}

String _two(int n) => n.toString().padLeft(2, '0');

/// A time from the server as "2026-12-26 14:05" in the person's own time.
String stamp(Object? at) {
  final t = DateTime.tryParse('$at')?.toLocal();
  if (t == null) return '';
  return '${t.year}-${_two(t.month)}-${_two(t.day)} ${_two(t.hour)}:${_two(t.minute)}';
}

String isoDay(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';

/// Providers as people write them: M-Pesa, PayPal, NOWPayments.
String providerName(Object? p) {
  const names = {
    'MPESA': 'M-Pesa',
    'PAYPAL': 'PayPal',
    'STRIPE': 'Stripe',
    'FLUTTERWAVE': 'Flutterwave',
    'NOWPAYMENTS': 'NOWPayments',
    'WALLET': 'Wallet',
  };
  final raw = '$p';
  return names[raw.toUpperCase()] ?? nice(raw);
}

/// A name from a report. Codes in capitals such as SUCCESS or MPESA are made readable. Anything already written for people is kept.
String label(String key) {
  if (key == key.toUpperCase() && RegExp(r'[A-Z]').hasMatch(key)) {
    return providerName(key);
  }
  return key;
}

Map<String, num> numbers(Object? m) => {
      for (final e in ((m as Map?) ?? const {}).entries) '${e.key}': fnum(e.value)
    };

/// Amounts of a record as two decimals. Counts, rates and identifiers print as they are.
String? money2(String key, Object? v) {
  if (v is! num) return null;
  if (key.contains('Count') || key.contains('Rate') || key.contains('rate')) {
    return null;
  }
  const words = ['mount', 'otal', 'ommission', 'evenue', 'alance'];
  return words.any(key.contains) ? v.toStringAsFixed(2) : null;
}

RoundedRectangleBorder _frame() => RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(10), side: BorderSide(color: inkLine));

/// One figure with its label. Tap it for more when it has more.
class Kpi extends StatelessWidget {
  const Kpi(this.label, this.value,
      {super.key, this.note, this.tone, this.onTap});
  final String label;
  final String value;
  final String? note;
  final Tone? tone;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: surface,
        shape: _frame(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Expanded(
                        child: Text(label,
                            style: TextStyle(fontSize: 13, color: inkMuted))),
                    if (onTap != null)
                      Icon(Icons.chevron_right, size: 18, color: inkMuted),
                  ]),
                  const SizedBox(height: 6),
                  Text(value,
                      style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: tone == null ? strong : toneColor(tone!))),
                  if (note != null) ...[
                    const SizedBox(height: 4),
                    Text(note!,
                        style: TextStyle(fontSize: 12.5, color: inkMuted)),
                  ],
                ]),
          ),
        ),
      );
}

/// A bordered box with a heading, for a group of related figures.
class FigureBox extends StatelessWidget {
  const FigureBox(this.title, this.child, {super.key, this.action});

  /// A small button beside the heading.
  final Widget? action;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: ShapeDecoration(color: surface, shape: _frame()),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
                child: Text(title,
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: strong))),
            if (action != null) action!,
          ]),
          const SizedBox(height: 12),
          child,
        ]),
      );
}

/// Labels with their values, one under another, in plain text.
class Lines extends StatelessWidget {
  const Lines(this.rows, {super.key, this.onTap});
  final List<(String, String)> rows;
  final void Function(int index)? onTap;

  @override
  Widget build(BuildContext context) => Column(children: [
        for (var i = 0; i < rows.length; i++)
          InkWell(
            onTap: onTap == null ? null : () => onTap!(i),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 9),
              decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: inkLine))),
              child:
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(
                    width: 112,
                    child: Text(rows[i].$1,
                        style: TextStyle(fontSize: 13.5, color: inkMuted))),
                Expanded(
                    child: Text(rows[i].$2,
                        style: TextStyle(fontSize: 14.5, color: strong))),
                if (onTap != null)
                  Icon(Icons.chevron_right, size: 18, color: inkMuted),
              ]),
            ),
          ),
      ]);
}

/// Each name with its share of the biggest as a bar, and its figure at the end.
class ShareBars extends StatelessWidget {
  const ShareBars(this.data,
      {super.key, this.format, this.onTap, this.keepOrder = false});
  final Map<String, num> data;
  final String Function(num value)? format;
  final void Function(String key)? onTap;

  /// Keeps the order given, for days and ranges. Otherwise the biggest comes first.
  final bool keepOrder;

  @override
  Widget build(BuildContext context) {
    if (data.isEmpty) {
      return Text('Nothing yet', style: TextStyle(color: inkMuted));
    }
    final rows = data.entries.toList();
    if (!keepOrder) rows.sort((a, b) => b.value.compareTo(a.value));
    var top = rows.fold<num>(0, (a, e) => e.value > a ? e.value : a);
    if (top <= 0) top = 1;
    return Column(children: [
      for (final e in rows)
        InkWell(
          onTap: onTap == null ? null : () => onTap!(e.key),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(children: [
              SizedBox(
                  width: 112,
                  child: Text(label(e.key),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13.5, color: strong))),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                      value:
                          (e.value / top).toDouble().clamp(0.0, 1.0).toDouble(),
                      minHeight: 8,
                      backgroundColor: tint,
                      color: accent),
                ),
              ),
              const SizedBox(width: 10),
              Text(format == null ? '${e.value}' : format!(e.value),
                  style: TextStyle(fontSize: 13.5, color: inkMuted)),
              if (onTap != null)
                Icon(Icons.chevron_right, size: 18, color: inkMuted),
            ]),
          ),
        ),
    ]);
  }
}

/// Money in and money out for each day as two bars. Tap a day to open its report.
class DayBars extends StatelessWidget {
  const DayBars({super.key, required this.days, required this.onTap});
  final List<(DateTime, num, num)> days;
  final void Function(int index) onTap;

  static const _names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  @override
  Widget build(BuildContext context) {
    num top = 1;
    for (final d in days) {
      if (d.$2 > top) top = d.$2;
      if (d.$3 > top) top = d.$3;
    }
    const room = 120.0;
    Widget bar(num v, Color color) => Container(
        width: 14,
        height: (room * v / top).toDouble().clamp(2.0, room).toDouble(),
        decoration: BoxDecoration(
            color: color, borderRadius: BorderRadius.circular(2)));
    return Row(children: [
      for (var i = 0; i < days.length; i++)
        Expanded(
          child: Tooltip(
            message:
                '${_names[days[i].$1.weekday - 1]} ${days[i].$1.day}\nIn ${cur(days[i].$2)}\nOut ${cur(days[i].$3)}',
            child: InkWell(
              onTap: () => onTap(i),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(children: [
                  SizedBox(
                    height: room,
                    child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          bar(days[i].$2, toneColor(Tone.good)),
                          const SizedBox(width: 4),
                          bar(days[i].$3, accent),
                        ]),
                  ),
                  const SizedBox(height: 6),
                  Text(_names[days[i].$1.weekday - 1],
                      style: TextStyle(fontSize: 12.5, color: inkMuted)),
                  Text('${days[i].$1.day}',
                      style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: strong)),
                ]),
              ),
            ),
          ),
        ),
    ]);
  }
}

/// A date to filter by, with a way to clear it.
class DateBox extends StatelessWidget {
  const DateBox(
      {super.key,
      required this.label,
      required this.value,
      required this.onPick,
      required this.onClear});
  final String label;
  final DateTime? value;
  final ValueChanged<DateTime> onPick;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () async {
          final now = DateTime.now();
          final d = await showDatePicker(
              context: context,
              initialDate: value ?? now,
              firstDate: DateTime(2020),
              lastDate: DateTime(now.year + 1));
          if (d != null) onPick(d);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
              color: surface,
              border: Border.all(color: inkLine),
              borderRadius: BorderRadius.circular(8)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text('$label: ', style: TextStyle(fontSize: 13.5, color: inkMuted)),
            Text(value == null ? 'Any day' : isoDay(value!),
                style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: strong)),
            const SizedBox(width: 8),
            value == null
                ? Icon(Icons.calendar_today_outlined,
                    size: 16, color: inkMuted)
                : InkWell(
                    onTap: onClear,
                    child: Icon(Icons.close, size: 16, color: inkMuted)),
          ]),
        ),
      );
}
