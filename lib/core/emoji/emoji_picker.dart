// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'package:flutter/services.dart' show TextEditingValue, TextSelection;
import 'package:material_ui/material_ui.dart';
import '../ui/ui.dart';
import 'emoji_data.dart';

class _Entry {
  const _Entry(this.char, this.words, this.tone);
  final String char, words;
  final bool tone;
}

List<List<_Entry>>? _loaded;

List<List<_Entry>> _groups() => _loaded ??= [
      for (final block in emojiGroupRows)
        [
          for (final line in block.split('\n'))
            if (line.contains('|')) _parse(line),
        ],
    ];

_Entry _parse(String line) {
  final p = line.split('|');
  return _Entry(p[0], p.length > 1 ? p[1].toLowerCase() : '',
      p.length > 2 && p[2].trim() == 't');
}

/// Emoji chosen lately, newest first, for the Recent tab.
final List<String> _recent = [];
int _tone = 0;

void _remember(String emoji) {
  _recent.remove(emoji);
  _recent.insert(0, emoji);
  if (_recent.length > 32) _recent.removeRange(32, _recent.length);
}

const _toneColors = [
  Color(0xFFFFCE45),
  Color(0xFFFAD8B9),
  Color(0xFFE9B98D),
  Color(0xFFC68E63),
  Color(0xFF9B6A45),
  Color(0xFF5E3B27),
];
const _toneNames = [
  'Default',
  'Light',
  'Medium light',
  'Medium',
  'Medium dark',
  'Dark',
];

/// Gives a person emoji a skin tone: the tone goes right after the first character.
String applyTone(String emoji, int tone) {
  if (tone <= 0 || tone > 5 || emoji.isEmpty) return emoji;
  final r = emoji.runes.toList();
  var rest = r.skip(1).toList();
  if (rest.isNotEmpty && rest.first == 0xFE0F) rest = rest.skip(1).toList();
  return String.fromCharCodes([r.first, 0x1F3FA + tone, ...rest]);
}

const _tabIcons = [
  Icons.history,
  Icons.emoji_emotions_outlined,
  Icons.emoji_people_outlined,
  Icons.emoji_nature_outlined,
  Icons.emoji_food_beverage_outlined,
  Icons.emoji_transportation_outlined,
  Icons.emoji_events_outlined,
  Icons.emoji_objects_outlined,
  Icons.emoji_symbols_outlined,
  Icons.emoji_flags_outlined,
  Icons.more_horiz,
];

/// Every emoji, by group, with a search box, a skin tone choice and the ones used lately.
class EmojiPicker extends StatefulWidget {
  const EmojiPicker({super.key, required this.onPick, this.height = 320});
  final ValueChanged<String> onPick;
  final double height;

  @override
  State<EmojiPicker> createState() => _EmojiPickerState();
}

class _EmojiPickerState extends State<EmojiPicker> {
  final search = TextEditingController();
  late int tab = _recent.isEmpty ? 1 : 0;

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  void pick(_Entry e) {
    final c = e.tone ? applyTone(e.char, _tone) : e.char;
    _remember(c);
    widget.onPick(c);
    if (tab == 0 && search.text.isEmpty) setState(() {});
  }

  Widget toneButton() => PopupMenuButton<int>(
        tooltip: 'Skin tone',
        initialValue: _tone,
        onSelected: (v) => setState(() => _tone = v),
        itemBuilder: (context) => [
          for (var i = 0; i < _toneColors.length; i++)
            PopupMenuItem<int>(
              value: i,
              child: Row(children: [
                Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                        shape: BoxShape.circle, color: _toneColors[i])),
                SizedBox(width: 10),
                Text(_toneNames[i]),
              ]),
            ),
        ],
        child: Padding(
          padding: EdgeInsets.all(6),
          child: Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _toneColors[_tone],
                  border: Border.all(color: inkLine))),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final groups = _groups();
    final q = search.text.trim().toLowerCase();
    final List<_Entry> shown;
    final String heading;
    if (q.isNotEmpty) {
      final terms = q.split(RegExp(r'\s+'));
      shown = [
        for (final g in groups)
          for (final e in g)
            if (terms.every(e.words.contains)) e,
      ];
      heading = shown.isEmpty ? 'Nothing found' : 'Results';
    } else if (tab == 0) {
      shown = [for (final c in _recent) _Entry(c, '', false)];
      heading = 'Recent';
    } else {
      shown = groups[tab - 1];
      heading = emojiGroupTitles[tab - 1];
    }
    return SizedBox(
      height: widget.height,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: TextField(
              controller: search,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                  hintText: 'Search emoji',
                  prefixIcon: Icon(Icons.search, size: 20),
                  isDense: true),
            ),
          ),
          SizedBox(width: 4),
          toneButton(),
        ]),
        SizedBox(height: 6),
        SizedBox(
          height: 42,
          child: Row(children: [
            for (var i = 0; i < _tabIcons.length; i++)
              Expanded(
                child: InkResponse(
                  onTap: () => setState(() {
                    tab = i;
                    search.clear();
                  }),
                  child: Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                        border: Border(
                            bottom: BorderSide(
                                width: 2.5,
                                color: tab == i && q.isEmpty
                                    ? accent
                                    : Colors.transparent))),
                    child: Icon(_tabIcons[i],
                        size: 21,
                        color: tab == i && q.isEmpty ? accent : inkMuted),
                  ),
                ),
              ),
          ]),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(4, 8, 4, 4),
          child: Text(heading,
              style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: inkMuted)),
        ),
        Expanded(
          child: shown.isEmpty
              ? Center(
                  child: Text(
                      q.isEmpty
                          ? 'Emoji you use will appear here.'
                          : 'Try another word.',
                      style: TextStyle(color: inkMuted)))
              : GridView.builder(
                  padding: EdgeInsets.zero,
                  gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 46),
                  itemCount: shown.length,
                  itemBuilder: (context, i) {
                    final e = shown[i];
                    return InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => pick(e),
                      child: Center(
                        child: Text(e.tone ? applyTone(e.char, _tone) : e.char,
                            style: TextStyle(fontSize: 26, height: 1.0)),
                      ),
                    );
                  },
                ),
        ),
      ]),
    );
  }
}

/// Puts an emoji into a text field where the cursor is, and leaves the cursor after it.
void insertEmoji(TextEditingController c, String emoji) {
  final t = c.text;
  final s = c.selection;
  final a = s.isValid ? s.start : t.length;
  final b = s.isValid ? s.end : t.length;
  c.value = TextEditingValue(
      text: t.replaceRange(a, b, emoji),
      selection: TextSelection.collapsed(offset: a + emoji.length));
}

/// Opens every emoji in a floating panel and answers the one chosen, or null.
Future<String?> pickEmoji(BuildContext context) => showPanel<String>(context,
    title: 'Emoji',
    icon: Icons.emoji_emotions_outlined,
    maxWidth: 440,
    builder: (c) =>
        EmojiPicker(height: 380, onPick: (e) => Navigator.pop(c, e)));

/// A small button that opens the emoji and puts the one chosen into [controller].
class EmojiButton extends StatelessWidget {
  const EmojiButton({super.key, required this.controller, this.onInserted});
  final TextEditingController controller;
  final VoidCallback? onInserted;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'Emoji',
        icon: Icon(Icons.emoji_emotions_outlined, size: 22, color: inkMuted),
        onPressed: () async {
          final e = await pickEmoji(context);
          if (e == null) return;
          insertEmoji(controller, e);
          onInserted?.call();
        },
      );
}
