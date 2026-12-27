// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'package:material_ui/material_ui.dart';
import '../widgets/phone_input.dart';
import 'look.dart';

/// Wide windows get a centred card, narrow ones a sheet that rises from the bottom.
bool _wide(BuildContext context) => MediaQuery.sizeOf(context).width >= 720;

/// Every popup in the app is built on this: a titled panel with a close button and a body that scrolls.
/// The body picks the answer with `Navigator.pop(context, value)` using the context it is given.
Future<T?> showPanel<T>(BuildContext context,
    {required String title,
    String? subtitle,
    IconData? icon,
    required Widget Function(BuildContext panel) builder,
    double maxWidth = 480}) {
  Widget frame(BuildContext c) => _PanelFrame(
      title: title, subtitle: subtitle, icon: icon, child: builder(c));
  if (_wide(context)) {
    return showDialog<T>(
      context: context,
      builder: (c) => Dialog(
        backgroundColor: Look.p.surface,
        insetPadding: EdgeInsets.all(24),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
            side: BorderSide(color: Look.p.line)),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth), child: frame(c)),
      ),
    );
  }
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (c) => AnimatedPadding(
      duration: Duration(milliseconds: 120),
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(c).bottom),
      child: SafeArea(top: false, child: frame(c)),
    ),
  );
}

class _PanelFrame extends StatelessWidget {
  const _PanelFrame(
      {required this.title, required this.child, this.subtitle, this.icon});
  final String title;
  final String? subtitle;
  final IconData? icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = Look.p;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(24, 10, 12, 0),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (icon != null)
              Padding(
                padding: EdgeInsets.only(right: 12, top: 4),
                child: CircleAvatar(
                    radius: 21,
                    backgroundColor: p.fill,
                    child: Icon(icon, size: 22, color: p.text)),
              ),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(top: 8),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w800,
                              height: 1.2,
                              color: p.text)),
                      if (subtitle != null)
                        Padding(
                          padding: EdgeInsets.only(top: 4),
                          child: Text(subtitle!,
                              style: TextStyle(
                                  fontSize: 14.5, height: 1.4, color: p.muted)),
                        ),
                    ]),
              ),
            ),
            IconButton(
                tooltip: 'Close',
                icon: Icon(Icons.close),
                onPressed: () => Navigator.maybePop(context)),
          ]),
        ),
        Flexible(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(24, 14, 24, 24),
            child: child,
          ),
        ),
      ],
    );
  }
}

/// Cancel and the main action, side by side as rounded buttons.
class PanelActions extends StatelessWidget {
  const PanelActions(
      {super.key,
      required this.onConfirm,
      this.confirm = 'Continue',
      this.cancel = 'Cancel',
      this.onCancel,
      this.busy = false,
      this.danger = false});
  final VoidCallback? onConfirm;
  final String confirm;
  final String? cancel;
  final VoidCallback? onCancel;
  final bool busy;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final red = Theme.of(context).colorScheme.error;
    return Row(children: [
      if (cancel != null) ...[
        Expanded(
          child: OutlinedButton(
              onPressed:
                  busy ? null : (onCancel ?? () => Navigator.pop(context)),
              child: Text(cancel!)),
        ),
        SizedBox(width: 12),
      ],
      Expanded(
        child: FilledButton(
          style: danger ? FilledButton.styleFrom(backgroundColor: red) : null,
          onPressed: busy ? null : onConfirm,
          child: busy
              ? SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                      strokeWidth: 2.4, color: Colors.white))
              : Text(confirm),
        ),
      ),
    ]);
  }
}

/// A tinted note for something worth reading before going on, or for what went wrong.
class PanelNote extends StatelessWidget {
  const PanelNote(this.text,
      {super.key, this.icon = Icons.info_outline, this.color});
  final String text;
  final IconData icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? Look.p.accent;
    return Container(
      padding: EdgeInsets.all(14),
      decoration: BoxDecoration(
          color: c.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(16)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 20, color: c),
        SizedBox(width: 10),
        Expanded(
            child:
                Text(text, style: TextStyle(height: 1.4, color: Look.p.text))),
      ]),
    );
  }
}

/// One text box in a form. The label sits above the box so a long label never gets cut off.
class PanelField {
  const PanelField(this.label,
      {this.hint,
      this.keyboard,
      this.icon,
      this.initial = '',
      this.obscure = false,
      this.lines = 1,
      this.capitalize = TextCapitalization.none,
      this.maxLength,
      this.dialCode,
      this.pick,
      this.preview});
  final String label;
  final String? hint;
  final TextInputType? keyboard;
  final IconData? icon;
  final String initial;
  final bool obscure;
  final int lines;
  final TextCapitalization capitalize;

  /// The most characters the box takes. A counter shows when this is set.
  final int? maxLength;

  /// For a phone box: a dialling code that cannot be changed.
  final String? dialCode;

  /// Makes the box a chooser. It is given what is chosen now and returns the new value, or null to keep it.
  final Future<String?> Function(BuildContext context, String current)? pick;

  /// How a chosen value looks inside a chooser box.
  final Widget Function(String value)? preview;
}

/// Asks for some text in a panel. Returns what was typed, in order, or null if it was closed.
Future<List<String>?> askForm(
    BuildContext context, String title, List<PanelField> fields,
    {String? subtitle, String confirm = 'Continue', IconData? icon}) {
  return showPanel<List<String>>(context,
      title: title,
      subtitle: subtitle,
      icon: icon,
      builder: (c) => _FormBody(fields: fields, confirm: confirm));
}

class _FormBody extends StatefulWidget {
  const _FormBody({required this.fields, required this.confirm});
  final List<PanelField> fields;
  final String confirm;
  @override
  State<_FormBody> createState() => _FormBodyState();
}

class _FormBodyState extends State<_FormBody> {
  late final List<TextEditingController> boxes = [
    for (final f in widget.fields) TextEditingController(text: f.initial),
  ];

  @override
  void dispose() {
    for (final b in boxes) {
      b.dispose();
    }
    super.dispose();
  }

  void submit() =>
      Navigator.pop(context, [for (final b in boxes) b.text.trim()]);

  @override
  Widget build(BuildContext context) {
    final p = Look.p;
    final last = widget.fields.length - 1;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (var i = 0; i < widget.fields.length; i++) ...[
        Padding(
          padding: EdgeInsets.only(left: 4, bottom: 6),
          child: Text(widget.fields[i].label,
              style: TextStyle(
                  fontSize: 13.5, fontWeight: FontWeight.w700, color: p.text)),
        ),
        if (widget.fields[i].pick != null)
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () async {
              final chosen = await widget.fields[i].pick!(context, boxes[i].text);
              if (chosen != null && mounted) setState(() => boxes[i].text = chosen);
            },
            child: InputDecorator(
              decoration: InputDecoration(suffixIcon: Icon(Icons.expand_more)),
              child: boxes[i].text.isEmpty
                  ? Text(widget.fields[i].hint ?? 'Choose', style: TextStyle(color: p.muted))
                  : widget.fields[i].preview?.call(boxes[i].text) ?? Text(boxes[i].text),
            ),
          )
        else if (widget.fields[i].keyboard == TextInputType.phone)
          PhoneInput(
            controller: boxes[i],
            fixedCode: widget.fields[i].dialCode,
            autofocus: i == 0,
            action: i == last ? TextInputAction.done : TextInputAction.next,
            onSubmitted: () {
              if (i == last) submit();
            },
          )
        else
          TextField(
          controller: boxes[i],
          autofocus: i == 0,
          obscureText: widget.fields[i].obscure,
          keyboardType: widget.fields[i].keyboard,
          minLines: 1,
          maxLines: widget.fields[i].obscure ? 1 : widget.fields[i].lines,
          textCapitalization: widget.fields[i].capitalize,
          maxLength: widget.fields[i].maxLength,
          textInputAction:
              i == last ? TextInputAction.done : TextInputAction.next,
          onSubmitted: (_) {
            if (i == last) submit();
          },
          decoration: InputDecoration(
            hintText: widget.fields[i].hint,
            prefixIcon: widget.fields[i].icon == null
                ? null
                : Icon(widget.fields[i].icon),
          ),
        ),
        SizedBox(height: 14),
      ],
      SizedBox(height: 4),
      PanelActions(onConfirm: submit, confirm: widget.confirm),
    ]);
  }
}

/// One choice in a list of choices.
class PickOption<T> {
  const PickOption(this.value, this.label,
      {this.subtitle,
      this.icon,
      this.leading,
      this.enabled = true,
      this.note,
      this.danger = false});
  final T value;
  final String label;
  final String? subtitle;
  final IconData? icon;

  /// Replaces the icon, for a flag or a picture.
  final Widget? leading;
  final bool enabled;

  /// Shown instead of the check mark when the choice cannot be used.
  final String? note;
  final bool danger;
}

/// Lists choices in a panel and returns the one picked. Long lists get a search box that narrows them as you type.
Future<T?> pickOne<T>(
    BuildContext context, String title, List<PickOption<T>> options,
    {String? subtitle,
    T? selected,
    bool search = false,
    String searchHint = 'Search',
    IconData? icon}) {
  return showPanel<T>(context,
      title: title,
      subtitle: subtitle,
      icon: icon,
      builder: (c) => _PickBody<T>(
          options: options,
          selected: selected,
          search: search || options.length > 10,
          hint: searchHint));
}

class _PickBody<T> extends StatefulWidget {
  const _PickBody(
      {required this.options,
      required this.selected,
      required this.search,
      required this.hint});
  final List<PickOption<T>> options;
  final T? selected;
  final bool search;
  final String hint;
  @override
  State<_PickBody<T>> createState() => _PickBodyState<T>();
}

class _PickBodyState<T> extends State<_PickBody<T>> {
  String query = '';

  List<PickOption<T>> get shown {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return widget.options;
    return [
      for (final o in widget.options)
        if ('${o.label} ${o.subtitle ?? ''} ${o.note ?? ''}'
            .toLowerCase()
            .contains(q))
          o,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final rows = shown;
    final tall = widget.options.length > 7;
    final box = (MediaQuery.sizeOf(context).height * 0.5)
        .clamp(260.0, 460.0)
        .toDouble();
    Widget row(PickOption<T> o) => _PickRow(
        option: o,
        selected: widget.selected != null && widget.selected == o.value,
        onTap: o.enabled ? () => Navigator.pop(context, o.value) : null);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (widget.search)
        Padding(
          padding: EdgeInsets.only(bottom: 10),
          child: TextField(
            autofocus: true,
            onChanged: (v) => setState(() => query = v),
            decoration: InputDecoration(
                hintText: widget.hint, prefixIcon: Icon(Icons.search)),
          ),
        ),
      if (rows.isEmpty)
        Padding(
          padding: EdgeInsets.symmetric(vertical: 28),
          child: Center(
              child: Text('Nothing matches that',
                  style: TextStyle(color: Look.p.muted))),
        )
      else if (tall)
        SizedBox(
          height: box,
          child: ListView.builder(
              itemCount: rows.length, itemBuilder: (c, i) => row(rows[i])),
        )
      else
        Column(children: [for (final o in rows) row(o)]),
    ]);
  }
}

class _PickRow<T> extends StatelessWidget {
  const _PickRow(
      {required this.option, required this.selected, required this.onTap});
  final PickOption<T> option;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = Look.p;
    final red = Theme.of(context).colorScheme.error;
    final color = option.danger ? red : p.text;
    return Opacity(
      opacity: option.enabled ? 1 : 0.5,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 6, vertical: 10),
          child: Row(children: [
            option.leading ??
                (option.icon == null
                    ? SizedBox(width: 4)
                    : CircleAvatar(
                        radius: 20,
                        backgroundColor: p.fill,
                        child: Icon(option.icon, size: 21, color: color))),
            SizedBox(
                width: option.leading == null && option.icon == null ? 6 : 14),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(option.label,
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: color)),
                    if (option.subtitle != null)
                      Padding(
                        padding: EdgeInsets.only(top: 2),
                        child: Text(option.subtitle!,
                            style: TextStyle(
                                fontSize: 13.5, height: 1.3, color: p.muted)),
                      ),
                  ]),
            ),
            if (option.note != null)
              Padding(
                padding: EdgeInsets.only(left: 8),
                child: Text(option.note!,
                    style: TextStyle(fontSize: 12.5, color: p.muted)),
              )
            else if (selected)
              Icon(Icons.check_circle, color: p.accent, size: 22),
          ]),
        ),
      ),
    );
  }
}

/// A question with two answers. Returns true only for the main one.
Future<bool> confirmPanel(BuildContext context,
    {required String title,
    String? message,
    String confirm = 'Confirm',
    String cancel = 'Cancel',
    bool danger = false,
    IconData? icon,
    Widget? body}) async {
  final yes = await showPanel<bool>(context,
      title: title,
      icon: icon,
      builder: (c) =>
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (message != null)
              Padding(
                padding: EdgeInsets.only(bottom: 18),
                child: Text(message,
                    style: TextStyle(
                        fontSize: 15.5, height: 1.45, color: Look.p.text)),
              ),
            if (body != null)
              Padding(padding: EdgeInsets.only(bottom: 18), child: body),
            PanelActions(
                onConfirm: () => Navigator.pop(c, true),
                confirm: confirm,
                cancel: cancel,
                danger: danger),
          ]));
  return yes == true;
}
