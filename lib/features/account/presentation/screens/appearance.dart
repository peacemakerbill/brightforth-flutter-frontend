import 'package:material_ui/material_ui.dart';
import '../../../../core/ui/ui.dart';

/// Where people choose the theme, the font, light or dark, and how the background behaves.
class AppearanceScreen extends StatefulWidget {
  const AppearanceScreen({super.key});

  @override
  State<AppearanceScreen> createState() => _AppearanceScreenState();
}

class _AppearanceScreenState extends State<AppearanceScreen> {
  void change(VoidCallback action) {
    action();
    if (mounted) setState(() {});
  }

  Widget heading(String title, String note) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 24, 4, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title,
              style: TextStyle(
                  color: strong, fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text(note, style: TextStyle(color: inkMuted, height: 1.4)),
        ]),
      );

  Widget modePicker() => SegmentedButton<ThemeMode>(
        showSelectedIcon: false,
        segments: const [
          ButtonSegment(
              value: ThemeMode.system,
              icon: Icon(Icons.brightness_auto_outlined),
              label: Text('Device')),
          ButtonSegment(
              value: ThemeMode.light,
              icon: Icon(Icons.light_mode_outlined),
              label: Text('Light')),
          ButtonSegment(
              value: ThemeMode.dark,
              icon: Icon(Icons.dark_mode_outlined),
              label: Text('Dark')),
        ],
        selected: {appearance.mode},
        onSelectionChanged: (s) => change(() => appearance.setMode(s.first)),
      );

  Widget themeTile(ThemeSpec spec, double width) {
    final pal = Look.dark ? spec.dark : spec.light;
    final chosen = spec.id == appearance.themeId;
    return SizedBox(
      width: width,
      child: Semantics(
        button: true,
        selected: chosen,
        label: '${spec.name} theme',
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => change(() => appearance.setTheme(spec.id)),
          child: Container(
            decoration: BoxDecoration(
              color: pal.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                  color: chosen ? pal.accent : Look.p.line,
                  width: chosen ? 2.4 : 1),
            ),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ClipRRect(
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(12)),
                child: SizedBox(
                  height: 92,
                  width: double.infinity,
                  child: CustomPaint(
                    painter: BackdropPainter(
                        spec.style, pal, Look.dark, BackdropPainter.still),
                    child: Align(
                      alignment: Alignment.bottomLeft,
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          for (final c in [pal.deep, pal.accent, pal.surface])
                            Container(
                              width: 16,
                              height: 16,
                              margin: const EdgeInsets.only(right: 4),
                              decoration: BoxDecoration(
                                color: c,
                                shape: BoxShape.circle,
                                border: Border.all(
                                    color: pal.text.withValues(alpha: 0.2)),
                              ),
                            ),
                        ]),
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 10, 12),
                child: Row(children: [
                  Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(spec.name,
                              style: TextStyle(
                                  color: pal.text,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15)),
                          const SizedBox(height: 2),
                          Text(spec.note,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  color: pal.muted, fontSize: 12, height: 1.3)),
                        ]),
                  ),
                  if (chosen) Icon(Icons.check_circle, color: pal.accent),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget themeGrid() => LayoutBuilder(builder: (context, box) {
        const gap = 12.0;
        final columns = box.maxWidth >= 760
            ? 4
            : box.maxWidth >= 520
                ? 3
                : 2;
        final width = (box.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(spacing: gap, runSpacing: gap, children: [
          for (final spec in themes) themeTile(spec, width),
        ]);
      });

  Widget fontRow(AppFont font) {
    final chosen = font.id == appearance.fontId;
    return ListTile(
      onTap: () => change(() => appearance.setFont(font.id)),
      selected: chosen,
      selectedColor: strong,
      title: Text(font.label,
          style: TextStyle(
              fontFamily: font.family,
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: strong)),
      subtitle: Text('${font.note}. Brightforth connects people and projects.',
          style: TextStyle(
              fontFamily: font.family, color: inkMuted, fontSize: 13.5)),
      trailing: chosen
          ? Icon(Icons.check_circle, color: accent)
          : Icon(Icons.circle_outlined, color: inkMuted.withValues(alpha: 0.5)),
    );
  }

  Widget sizePicker() => SegmentedButton<double>(
        showSelectedIcon: false,
        segments: [
          for (final (name, value) in textSizes)
            ButtonSegment(value: value, label: Text(name)),
        ],
        selected: {appearance.scale},
        onSelectionChanged: (s) => change(() => appearance.setScale(s.first)),
      );

  Widget sample() => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              CircleAvatar(
                  backgroundColor: accent,
                  foregroundColor: Look.dark ? Look.p.bg : Colors.white,
                  child: const Icon(Icons.person_outline)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Amina Wanjiru',
                          style: TextStyle(
                              color: strong, fontWeight: FontWeight.w700)),
                      Text('2 hours ago',
                          style: TextStyle(color: inkMuted, fontSize: 12)),
                    ]),
              ),
            ]),
            const SizedBox(height: 12),
            Text(
                'Our borehole is finished. Thank you to everyone who gave, and to the crew who worked through the rains.',
                style: TextStyle(color: strong, height: 1.45)),
            const SizedBox(height: 14),
            Row(children: [
              FilledButton(onPressed: () {}, child: const Text('Support')),
              const SizedBox(width: 10),
              OutlinedButton(onPressed: () {}, child: const Text('Share')),
              const Spacer(),
              Icon(Icons.favorite, color: accent),
            ]),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Appearance')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 860),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    sample(),
                    heading('Light or dark',
                        'Device follows the setting on your phone or computer.'),
                    modePicker(),
                    heading('Theme',
                        'Each theme has its own colours and its own background pattern.'),
                    themeGrid(),
                    heading('Font', 'Used everywhere in the app.'),
                    Card(
                      child: Column(children: [
                        for (var i = 0; i < fonts.length; i++) ...[
                          if (i > 0) const Divider(height: 1),
                          fontRow(fonts[i]),
                        ],
                      ]),
                    ),
                    heading('Text size', 'Makes everything larger or smaller.'),
                    sizePicker(),
                    heading('Background', 'The pattern behind every screen.'),
                    Card(
                      child: SwitchListTile(
                        value: appearance.animated,
                        onChanged: (v) =>
                            change(() => appearance.setAnimated(v)),
                        title: const Text('Animate the background'),
                        subtitle: const Text(
                            'It stays still when your device asks to reduce motion.'),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.restart_alt),
                        label: const Text('Back to the defaults'),
                        onPressed: () => change(appearance.reset),
                      ),
                    ),
                    const SizedBox(height: 24),
                  ]),
            ),
          ),
        ]),
      );
}
