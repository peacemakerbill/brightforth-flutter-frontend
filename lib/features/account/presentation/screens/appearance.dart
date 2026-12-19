import 'package:material_ui/material_ui.dart';
import '../../../../core/ui/ui.dart';

/// Where people choose the style, the font, light or dark, and the text size.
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
        padding: const EdgeInsets.fromLTRB(4, 26, 4, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title,
              style: TextStyle(
                  color: strong, fontSize: 18, fontWeight: FontWeight.w700)),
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

  Widget bar(double w, double h, Color c) => Container(
      width: w,
      height: h,
      decoration:
          BoxDecoration(color: c, borderRadius: BorderRadius.circular(h)));

  /// A small picture of one style: its top bar, a card, a button and its bottom bar.
  Widget mini(UiStyle st, Palette pal) {
    final barColor = st.id == 'stream' ? pal.bg : pal.surface;
    Widget tab(bool on) => Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: st.navPill && on ? 22 : 8,
            height: st.navPill && on ? 10 : 8,
            decoration: BoxDecoration(
              color: st.navPill && on
                  ? pal.primary.withValues(alpha: 0.25)
                  : (on ? pal.text : pal.muted),
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          if (st.navLabels) ...[
            const SizedBox(height: 2),
            bar(12, 3, on ? pal.text : pal.muted),
          ],
        ]);
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: 156,
        color: pal.bg,
        child: Column(children: [
          Container(
            height: 24,
            color: barColor,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            alignment: st.centerTitle ? Alignment.center : Alignment.centerLeft,
            child: bar(34, 7, pal.text),
          ),
          Container(height: 1, color: pal.line),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: pal.surface,
                  borderRadius: BorderRadius.circular(st.cardRadius / 1.6),
                  border: st.cardBorder ? Border.all(color: pal.line) : null,
                ),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Container(
                            width: 16,
                            height: 16,
                            decoration: BoxDecoration(
                                color: pal.fill, shape: BoxShape.circle)),
                        const SizedBox(width: 6),
                        Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              bar(42, 5, pal.text),
                              const SizedBox(height: 3),
                              bar(28, 4, pal.muted),
                            ]),
                      ]),
                      const SizedBox(height: 8),
                      bar(double.infinity, 5, pal.fill),
                      const SizedBox(height: 4),
                      bar(60, 5, pal.fill),
                      const Spacer(),
                      bar(64, 16, pal.primary),
                    ]),
              ),
            ),
          ),
          Container(height: 1, color: pal.line),
          Container(
            height: 28,
            color: barColor,
            child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [tab(true), tab(false), tab(false), tab(false)]),
          ),
        ]),
      ),
    );
  }

  Widget styleTile(UiStyle st, double width) {
    final pal = Look.dark ? st.dark : st.light;
    final chosen = st.id == appearance.styleId;
    return SizedBox(
      width: width,
      child: Card(
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(
                color: chosen ? accent : inkLine, width: chosen ? 2 : 1)),
        child: InkWell(
          onTap: () => change(() => appearance.setStyle(st.id)),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              mini(st, pal),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                    child: Text(st.name,
                        style: TextStyle(
                            color: strong,
                            fontSize: 16,
                            fontWeight: FontWeight.w700))),
                Icon(chosen ? Icons.check_circle : Icons.circle_outlined,
                    color: chosen ? accent : inkMuted, size: 22),
              ]),
              const SizedBox(height: 2),
              Text(st.note,
                  style:
                      TextStyle(color: inkMuted, fontSize: 13, height: 1.35)),
              const SizedBox(height: 4),
            ]),
          ),
        ),
      ),
    );
  }

  Widget styleGrid() => LayoutBuilder(builder: (context, box) {
        final columns = box.maxWidth >= 760 ? 4 : 2;
        const gap = 12.0;
        final width = (box.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(spacing: gap, runSpacing: gap, children: [
          for (final st in uiStyles) styleTile(st, width),
        ]);
      });

  Widget fontRow(AppFont font) {
    final chosen = font.id == appearance.fontId;
    return ListTile(
      onTap: () => change(() => appearance.setFont(font.id)),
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
          padding: const EdgeInsets.all(18),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              CircleAvatar(
                  backgroundColor: Look.p.primary,
                  foregroundColor: Colors.white,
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
            const SizedBox(height: 16),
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
                    heading('Style',
                        'Four ways for the whole app to look and feel. Each one has a light and a dark version.'),
                    styleGrid(),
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
                    const SizedBox(height: 28),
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
