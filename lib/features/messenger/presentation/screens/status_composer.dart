// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../../../../core/ui/status_backdrops.dart';
import '../../../../core/ui/ui.dart';

/// What the composer hands back: the words and the id of the background they sit on.
class NewStatus {
  const NewStatus(this.text, this.backdropId);
  final String text, backdropId;
}

/// Opens the full-screen composer for a text status. Null when the person closes it.
Future<NewStatus?> composeTextStatus(BuildContext context) =>
    Navigator.of(context, rootNavigator: true).push<NewStatus>(MaterialPageRoute(
            fullscreenDialog: true, builder: (_) => StatusComposer()));

class StatusComposer extends StatefulWidget {
  const StatusComposer({super.key});
  @override
  State<StatusComposer> createState() => _StatusComposerState();
}

class _StatusComposerState extends State<StatusComposer> {
  static const limit = 700;
  static const names = {
    StatusBackdropGroup.colours: 'Colours',
    StatusBackdropGroup.patterns: 'Patterns',
    StatusBackdropGroup.animated: 'Animated',
  };
  final box = TextEditingController();
  final random = math.Random();
  StatusBackdropGroup group = StatusBackdropGroup.colours;
  late StatusBackdrop backdrop =
      statusBackdrops(StatusBackdropGroup.colours)[1];

  @override
  void dispose() {
    box.dispose();
    super.dispose();
  }

  void choose(StatusBackdrop b) => setState(() {
        backdrop = b;
        group = b.group;
      });

  void surprise() {
    final all = allStatusBackdrops;
    var next = all[random.nextInt(all.length)];
    if (next.id == backdrop.id) {
      next = all[(all.indexOf(next) + 1) % all.length];
    }
    choose(next);
  }

  void post() {
    final words = box.text.trim();
    if (words.isEmpty) {
      toast(context, 'Write something first');
      return;
    }
    Navigator.pop(context, NewStatus(words, backdrop.id));
  }

  @override
  Widget build(BuildContext context) {
    final words = box.text;
    final ink = backdrop.text;
    final lightText = ink.computeLuminance() > 0.5;
    final used = words.runes.length;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(children: [
        Positioned.fill(child: StatusBackdropView(backdrop: backdrop)),
        SafeArea(
          child: Column(children: [
            Padding(
              padding: EdgeInsets.fromLTRB(8, 4, 16, 0),
              child: Row(children: [
                IconButton(
                    tooltip: 'Close',
                    color: ink,
                    icon: Icon(Icons.close),
                    onPressed: () => Navigator.maybePop(context)),
                Spacer(),
                IconButton(
                    tooltip: 'Try another background',
                    color: ink,
                    icon: Icon(Icons.shuffle),
                    onPressed: surprise),
                SizedBox(width: 6),
                Opacity(
                  opacity: words.trim().isEmpty ? 0.55 : 1,
                  child: Material(
                    color: lightText ? Colors.white : Color(0xFF111114),
                    shape: StadiumBorder(),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: words.trim().isEmpty ? null : post,
                      child: Padding(
                        padding:
                            EdgeInsets.symmetric(horizontal: 22, vertical: 10),
                        child: Text('Post',
                            style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                                color: lightText
                                    ? Color(0xFF111114)
                                    : Colors.white)),
                      ),
                    ),
                  ),
                ),
              ]),
            ),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(horizontal: 28, vertical: 12),
                  child: TextField(
                    controller: box,
                    autofocus: true,
                    maxLines: null,
                    maxLength: limit,
                    textAlign: TextAlign.center,
                    textCapitalization: TextCapitalization.sentences,
                    cursorColor: ink,
                    style: statusTextStyle(backdrop, words),
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      counterText: '',
                      hintText: 'Type a status',
                      hintStyle: statusTextStyle(backdrop, '').copyWith(
                          color: ink.withValues(alpha: 0.55), shadows: []),
                    ),
                  ),
                ),
              ),
            ),
            if (used > limit - 100)
              Padding(
                padding: EdgeInsets.only(bottom: 6),
                child: Text('$used / $limit',
                    style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: ink.withValues(alpha: 0.8))),
              ),
            _tray(context),
          ]),
        ),
      ]),
    );
  }

  /// The choices of background, over a dark veil so they read on any of the backgrounds.
  Widget _tray(BuildContext context) {
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
          colorScheme: theme.colorScheme.copyWith(primary: Colors.white)),
      child: Container(
        margin: EdgeInsets.fromLTRB(12, 0, 12, 12),
        padding: EdgeInsets.fromLTRB(12, 10, 12, 12),
        decoration: BoxDecoration(
            color: Color(0x99000000), borderRadius: BorderRadius.circular(26)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            for (final g in StatusBackdropGroup.values) ...[
              _GroupChip(
                  names[g]!, group == g, () => setState(() => group = g)),
              SizedBox(width: 8),
            ],
            Spacer(),
            Flexible(
              child: Text(backdrop.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Color(0xCCFFFFFF))),
            ),
          ]),
          SizedBox(height: 10),
          SizedBox(
            height: 50,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              for (final b in statusBackdrops(group))
                Padding(
                  padding: EdgeInsets.only(right: 8),
                  child: StatusBackdropSwatch(
                      backdrop: b,
                      selected: b.id == backdrop.id,
                      onTap: () => choose(b)),
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _GroupChip extends StatelessWidget {
  const _GroupChip(this.label, this.on, this.onTap);
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: on ? Colors.white : Colors.transparent,
        shape: StadiumBorder(side: BorderSide(color: Color(0x80FFFFFF))),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            child: Text(label,
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: on ? Color(0xFF111114) : Colors.white)),
          ),
        ),
      );
}
