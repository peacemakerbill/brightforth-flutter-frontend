// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'canvas.dart';

const editorAccent = Color(0xFFFF7A59);

final ThemeData editorTheme = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
        seedColor: editorAccent,
        brightness: Brightness.dark,
        primary: editorAccent,
        onPrimary: Colors.white));

const swatches = <Color>[
  Color(0xFFFFFFFF),
  Color(0xFF000000),
  Color(0xFFFF5A36),
  Color(0xFFEF4444),
  Color(0xFFF59E0B),
  Color(0xFFFACC15),
  Color(0xFF22C55E),
  Color(0xFF14B8A6),
  Color(0xFF38BDF8),
  Color(0xFF2563EB),
  Color(0xFF7C3AED),
  Color(0xFFEC4899),
  Color(0xFF92400E),
  Color(0xFF9CA3AF),
];

const washes = <List<Color>>[
  [Color(0xFFFF5A36), Color(0xFF7C3AED)],
  [Color(0xFFF59E0B), Color(0xFFEC4899)],
  [Color(0xFF14B8A6), Color(0xFF2563EB)],
  [Color(0xFF22C55E), Color(0xFF065F46)],
  [Color(0xFF38BDF8), Color(0xFF7C3AED)],
  [Color(0xFF0F172A), Color(0xFF334155)],
  [Color(0xFFEC4899), Color(0xFF8B5CF6), Color(0xFF38BDF8)],
  [Color(0xFFFDE68A), Color(0xFFFCA5A5), Color(0xFFC4B5FD)],
  [Color(0xFF000000), Color(0x00000000)],
  [Color(0x00000000), Color(0xFF000000)],
  [Color(0xFFFF0080), Color(0xFFFF8C00), Color(0xFF40E0D0)],
  [Color(0xFFFFFFFF), Color(0x00FFFFFF)],
];

const _stickers = [
  '😀', '😂', '🥹', '😍', '🥰', '😎', '🤩', '🥳', '😇', '🤔', '😭', '😡', //
  '👍', '👏', '🙌', '🙏', '💪', '🤝', '👀', '🫶', '❤️', '🧡', '💚', '💙', //
  '💜', '🖤', '💔', '💯', '🔥', '✨', '⭐', '🌟', '⚡', '🎉', '🎊', '🎁', //
  '🎂', '🏆', '🥇', '🎯', '🚀', '💡', '📌', '📣', '💰', '💸', '🌍', '🌱', //
  '🌸', '🌻', '🌈', '☀️', '🌙', '☕', '🍕', '⚽', '🎵', '📚', '🏠', '✅',
];

Future<bool> askDiscard(BuildContext context) async =>
    await showDialog<bool>(
        context: context,
        builder: (c) => Theme(
              data: editorTheme,
              child: AlertDialog(
                title: Text('Discard your changes?'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(c, false),
                      child: Text('Keep editing')),
                  FilledButton(
                      onPressed: () => Navigator.pop(c, true),
                      child: Text('Discard')),
                ],
              ),
            )) ??
    false;

/// Any colour at all, by hue, strength and light.
Future<Color?> pickColor(BuildContext context, Color from) {
  var hsv = HSVColor.fromColor(from);
  return showDialog<Color>(
      context: context,
      builder: (c) => Theme(
            data: editorTheme,
            child: StatefulBuilder(
              builder: (c, set) => AlertDialog(
                title: Text('Choose a colour'),
                content: SizedBox(
                  width: 320,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Container(
                        height: 48,
                        decoration: BoxDecoration(
                            color: hsv.toColor(),
                            borderRadius: BorderRadius.circular(12))),
                    Labelled('Hue', hsv.hue, 0, 360,
                        (v) => set(() => hsv = hsv.withHue(v))),
                    Labelled('Strength', hsv.saturation, 0, 1,
                        (v) => set(() => hsv = hsv.withSaturation(v))),
                    Labelled('Light', hsv.value, 0, 1,
                        (v) => set(() => hsv = hsv.withValue(v))),
                  ]),
                ),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(c),
                      child: Text('Cancel')),
                  FilledButton(
                      onPressed: () => Navigator.pop(c, hsv.toColor()),
                      child: Text('Use it')),
                ],
              ),
            ),
          ));
}

/// Words to put on the picture, and how they look.
Future<Item?> editText(BuildContext context, Item? from) {
  final item = from?.copy() ?? Item(text: '');
  final words = TextEditingController(text: item.text);
  const families = {'Plain': null, 'Serif': 'serif', 'Mono': 'monospace'};
  const backings = ['Plain', 'Box', 'Shade', 'Outline', 'Glow'];
  return showDialog<Item>(
      context: context,
      builder: (c) => Theme(
            data: editorTheme,
            child: StatefulBuilder(
              builder: (c, set) => AlertDialog(
                title: Text(from == null ? 'Add text' : 'Edit text'),
                content: SizedBox(
                  width: 420,
                  child: SingleChildScrollView(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      TextField(
                          controller: words,
                          autofocus: true,
                          minLines: 1,
                          maxLines: 5,
                          maxLength: 300,
                          textAlign: item.align,
                          style: TextStyle(
                              fontFamily: item.family,
                              fontSize: 20,
                              fontWeight:
                                  item.bold ? FontWeight.w800 : FontWeight.w400,
                              fontStyle: item.italic
                                  ? FontStyle.italic
                                  : FontStyle.normal),
                          decoration:
                              InputDecoration(hintText: 'Type something')),
                      Swatches(
                          chosen: item.color,
                          onPick: (v) => set(() => item.color = v)),
                      SizedBox(height: 10),
                      Wrap(spacing: 6, runSpacing: 6, children: [
                        for (var i = 0; i < backings.length; i++)
                          ChoiceChip(
                              label: Text(backings[i]),
                              selected: item.backing == i,
                              onSelected: (_) => set(() => item.backing = i)),
                      ]),
                      SizedBox(height: 8),
                      Wrap(spacing: 6, runSpacing: 6, children: [
                        for (final f in families.entries)
                          ChoiceChip(
                              label: Text(f.key,
                                  style: TextStyle(fontFamily: f.value)),
                              selected: item.family == f.value,
                              onSelected: (_) =>
                                  set(() => item.family = f.value)),
                        FilterChip(
                            label: Text('Bold'),
                            selected: item.bold,
                            onSelected: (v) => set(() => item.bold = v)),
                        FilterChip(
                            label: Text('Italic'),
                            selected: item.italic,
                            onSelected: (v) => set(() => item.italic = v)),
                      ]),
                      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        for (final a in const [
                          (TextAlign.left, Icons.format_align_left),
                          (TextAlign.center, Icons.format_align_center),
                          (TextAlign.right, Icons.format_align_right),
                        ])
                          IconButton(
                              isSelected: item.align == a.$1,
                              color: item.align == a.$1 ? editorAccent : null,
                              onPressed: () => set(() => item.align = a.$1),
                              icon: Icon(a.$2)),
                      ]),
                    ]),
                  ),
                ),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(c),
                      child: Text('Cancel')),
                  FilledButton(
                      onPressed: () {
                        final t = words.text.trim();
                        if (t.isEmpty) return Navigator.pop(c);
                        item.text = t;
                        Navigator.pop(c, item);
                      },
                      child: Text('Done')),
                ],
              ),
            ),
          ));
}

/// A row of colours, ending with a button for any other.
class Swatches extends StatelessWidget {
  const Swatches({super.key, required this.chosen, required this.onPick});
  final Color chosen;
  final ValueChanged<Color> onPick;

  Widget dot(Color c) => InkWell(
        customBorder: CircleBorder(),
        onTap: () => onPick(c),
        child: Container(
          width: 28,
          height: 28,
          margin: EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
              color: c,
              shape: BoxShape.circle,
              border: Border.all(
                  color: c == chosen ? editorAccent : Colors.white38,
                  width: c == chosen ? 3 : 1)),
        ),
      );

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 34,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            IconButton(
                tooltip: 'Any colour',
                padding: EdgeInsets.zero,
                onPressed: () async {
                  final c = await pickColor(context, chosen);
                  if (c != null) onPick(c);
                },
                icon: Icon(Icons.colorize)),
            for (final c in swatches) dot(c),
          ]),
        ),
      );
}

class Labelled extends StatelessWidget {
  const Labelled(this.label, this.value, this.min, this.max, this.onChanged,
      {super.key, this.onStart});
  final String label;
  final double value, min, max;
  final ValueChanged<double> onChanged;
  final VoidCallback? onStart;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 36,
        child: Row(children: [
          SizedBox(
              width: 86,
              child: Text(label, style: TextStyle(fontSize: 12.5))),
          Expanded(
              child: Slider(
                  value: value.clamp(min, max),
                  min: min,
                  max: max,
                  onChangeStart: (_) => onStart?.call(),
                  onChanged: onChanged)),
        ]),
      );
}

Widget _strip(List<Widget> children) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: EdgeInsets.symmetric(horizontal: 10),
    child: Row(children: children));

class CropPanel extends StatelessWidget {
  const CropPanel(
      {super.key,
      required this.locked,
      required this.straighten,
      required this.onShape,
      required this.onTurn,
      required this.onMirror,
      required this.onStraightenStart,
      required this.onStraighten});
  final bool locked;
  final double straighten;
  final ValueChanged<double?> onShape;
  final VoidCallback onTurn, onMirror, onStraightenStart;
  final ValueChanged<double> onStraighten;

  @override
  Widget build(BuildContext context) =>
      Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        _strip([
          OutlinedButton.icon(
              onPressed: onTurn,
              icon: Icon(Icons.rotate_90_degrees_cw_outlined),
              label: Text('Rotate')),
          SizedBox(width: 8),
          OutlinedButton.icon(
              onPressed: onMirror,
              icon: Icon(Icons.flip),
              label: Text('Flip')),
          if (!locked)
            for (final s in const <(String, double?)>[
              ('Whole', null),
              ('Square', 1),
              ('4:5', 4 / 5),
              ('3:4', 3 / 4),
              ('4:3', 4 / 3),
              ('16:9', 16 / 9),
              ('Story 9:16', 9 / 16),
              ('Banner 3:1', 3),
            ])
              Padding(
                  padding: EdgeInsets.only(left: 8),
                  child: ActionChip(
                      label: Text(s.$1), onPressed: () => onShape(s.$2))),
        ]),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 14),
          child: Labelled('Straighten', straighten, -20, 20, onStraighten,
              onStart: onStraightenStart),
        ),
        Text('Drag any side or corner, or the middle to move',
            style: TextStyle(fontSize: 12, color: Colors.white54)),
      ]);
}

class FilterPanel extends StatelessWidget {
  const FilterPanel(
      {super.key,
      required this.image,
      required this.chosen,
      required this.strength,
      required this.onChoose,
      required this.onStrengthStart,
      required this.onStrength});
  final ui.Image? image;
  final String chosen;
  final double strength;
  final ValueChanged<String> onChoose;
  final VoidCallback onStrengthStart;
  final ValueChanged<double> onStrength;

  @override
  Widget build(BuildContext context) => Column(children: [
        SizedBox(
          height: 92,
          child: ListView(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.symmetric(horizontal: 10),
              children: [
                for (final f in filters.entries)
                  InkWell(
                    onTap: () => onChoose(f.key),
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 4),
                      child: Column(children: [
                        Container(
                          width: 64,
                          height: 64,
                          clipBehavior: Clip.antiAlias,
                          decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                  color: chosen == f.key
                                      ? editorAccent
                                      : Colors.transparent,
                                  width: 2.5)),
                          child: ColorFiltered(
                            colorFilter: ColorFilter.matrix(f.value),
                            child: image != null
                                ? RawImage(image: image, fit: BoxFit.cover)
                                : DecoratedBox(
                                    decoration: BoxDecoration(
                                        gradient:
                                            LinearGradient(colors: washes[1]))),
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(f.key, style: TextStyle(fontSize: 11.5)),
                      ]),
                    ),
                  ),
              ]),
        ),
        if (chosen != 'Original')
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 14),
            child: Labelled('Strength', strength, 0, 1, onStrength,
                onStart: onStrengthStart),
          ),
      ]);
}

class AdjustPanel extends StatelessWidget {
  const AdjustPanel(
      {super.key,
      required this.adjust,
      required this.onStart,
      required this.onChange});
  final Adjust adjust;
  final VoidCallback onStart;
  final void Function(VoidCallback) onChange;

  @override
  Widget build(BuildContext context) {
    final a = adjust;
    Widget row(String label, double v, double min, void Function(double) set) =>
        Labelled(label, v, min, 1, (x) => onChange(() => set(x)),
            onStart: onStart);
    return ListView(padding: EdgeInsets.symmetric(horizontal: 14), children: [
      row('Brightness', a.brightness, -1, (v) => a.brightness = v),
      row('Contrast', a.contrast, -1, (v) => a.contrast = v),
      row('Saturation', a.saturation, -1, (v) => a.saturation = v),
      row('Warmth', a.warmth, -1, (v) => a.warmth = v),
      row('Tint', a.tint, -1, (v) => a.tint = v),
      row('Fade', a.fade, 0, (v) => a.fade = v),
      row('Vignette', a.vignette, 0, (v) => a.vignette = v),
      row('Blur', a.blur, 0, (v) => a.blur = v),
    ]);
  }
}

class WashPanel extends StatelessWidget {
  const WashPanel(
      {super.key,
      required this.wash,
      required this.onStart,
      required this.onChange});
  final Wash? wash;
  final VoidCallback onStart;
  final ValueChanged<Wash?> onChange;

  void set(Wash? w) {
    onStart();
    onChange(w);
  }

  Widget end(BuildContext context, int i, String label) => Padding(
        padding: EdgeInsets.only(right: 6),
        child: ActionChip(
          avatar: CircleAvatar(
              backgroundColor: i == 0 ? wash!.colors.first : wash!.colors.last),
          label: Text(label),
          onPressed: () async {
            final w = wash!;
            final c = await pickColor(
                context, i == 0 ? w.colors.first : w.colors.last);
            if (c == null) return;
            set(w.copy(
                colors: i == 0 ? [c, w.colors.last] : [w.colors.first, c]));
          },
        ),
      );

  @override
  Widget build(BuildContext context) {
    final w = wash;
    return Column(children: [
      SizedBox(
        height: 48,
        child: _strip([
          ActionChip(label: Text('None'), onPressed: () => set(null)),
          for (final g in washes)
            InkWell(
              customBorder: CircleBorder(),
              onTap: () => set(
                  Wash(g, opacity: w?.opacity ?? 0.45, turn: w?.turn ?? 2)),
              child: Container(
                width: 36,
                height: 36,
                margin: EdgeInsets.only(left: 8),
                decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white30),
                    gradient: LinearGradient(colors: g)),
              ),
            ),
        ]),
      ),
      if (w != null) ...[
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 14),
          child: Labelled(
              'Amount', w.opacity, 0, 1, (v) => onChange(w.copy(opacity: v)),
              onStart: onStart),
        ),
        _strip([
          end(context, 0, 'First colour'),
          end(context, 1, 'Last colour'),
          for (final (i, n) in const [
            'Across',
            'Down',
            'Corner',
            'Other corner',
            'Middle'
          ].indexed)
            Padding(
              padding: EdgeInsets.only(right: 6),
              child: ChoiceChip(
                  label: Text(n),
                  selected: w.turn == i,
                  onSelected: (_) => set(w.copy(turn: i))),
            ),
        ]),
      ],
    ]);
  }
}

class DrawPanel extends StatelessWidget {
  const DrawPanel(
      {super.key,
      required this.tool,
      required this.color,
      required this.width,
      required this.onTool,
      required this.onColor,
      required this.onWidth,
      required this.onClear,
      this.when,
      this.onWhen});

  /// For a video, the time new drawing is given.
  final String? when;
  final VoidCallback? onWhen;
  final Tool tool;
  final Color color;
  final double width;
  final ValueChanged<Tool> onTool;
  final ValueChanged<Color> onColor;
  final ValueChanged<double> onWidth;
  final VoidCallback? onClear;

  static const _tools = <Tool, (IconData, String)>{
    Tool.pen: (Icons.edit, 'Pen'),
    Tool.marker: (Icons.format_color_fill, 'Highlighter'),
    Tool.neon: (Icons.flare, 'Neon'),
    Tool.eraser: (Icons.auto_fix_normal, 'Eraser'),
    Tool.line: (Icons.horizontal_rule, 'Line'),
    Tool.arrow: (Icons.north_east, 'Arrow'),
    Tool.box: (Icons.crop_square, 'Box'),
    Tool.oval: (Icons.circle_outlined, 'Circle'),
  };

  @override
  Widget build(BuildContext context) => Column(children: [
        SizedBox(
          height: 44,
          child: _strip([
            for (final t in _tools.entries)
              IconButton(
                  tooltip: t.value.$2,
                  color: tool == t.key ? editorAccent : Colors.white,
                  onPressed: () => onTool(t.key),
                  icon: Icon(t.value.$1)),
            TextButton(onPressed: onClear, child: Text('Clear')),
            if (when != null)
              TextButton.icon(
                  onPressed: onWhen,
                  icon: Icon(Icons.schedule, size: 18),
                  label: Text(when!)),
          ]),
        ),
        Swatches(chosen: color, onPick: onColor),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 14),
          child: Labelled('Size', width, 0.003, 0.08,
              (v) => onWidth(math.max(0.003, v))),
        ),
      ]);
}

class TextPanel extends StatelessWidget {
  const TextPanel({super.key, required this.onAdd});
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) =>
      Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        FilledButton.icon(
            onPressed: onAdd, icon: Icon(Icons.add), label: Text('Add text')),
        SizedBox(height: 10),
        Text(
            'Drag to move. Pinch or use the mouse wheel to resize. Tap again to edit.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: Colors.white54)),
      ]);
}

class StickerPanel extends StatelessWidget {
  const StickerPanel({super.key, required this.onPick});
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) => GridView.extent(
          maxCrossAxisExtent: 46,
          padding: EdgeInsets.symmetric(horizontal: 10),
          children: [
            for (final s in _stickers)
              InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => onPick(s),
                  child: Center(
                      child: Text(s, style: TextStyle(fontSize: 26)))),
          ]);
}
