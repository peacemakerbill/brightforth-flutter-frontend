import 'package:material_ui/material_ui.dart';
import '../../../../core/services/sounds.dart';
import '../../../../core/services/tones.dart';
import '../../../../core/ui/ui.dart';
import '../widgets/chat_look.dart';
import '../widgets/rich.dart';
import 'extras.dart';
import 'safety.dart';

/// Message settings, grouped by what they are about. With a [chatId] the sound for that chat comes first.
class SoundSettingsScreen extends StatelessWidget {
  const SoundSettingsScreen({super.key, this.chatId, this.chatName});
  final String? chatId, chatName;

  Future<void> choose(BuildContext context, String title, String current,
          void Function(SoundPrefs, String?) set,
          {bool calls = false, bool standard = false}) =>
      showDialog<void>(
          context: context,
          builder: (_) => _TonePicker(
              title: title,
              current: current,
              set: set,
              calls: calls,
              standard: standard));

  void change(BuildContext context, void Function(SoundPrefs) edit) =>
      attempt(context, () => Sounds.save(edit));

  Widget card(IconData icon, String title, String about, List<Widget> rows) =>
      Container(
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: inkLine)),
        clipBehavior: Clip.antiAlias,
        child: Material(
          type: MaterialType.transparency,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Row(children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(11)),
                  child: Icon(icon, color: accent, size: 21),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title,
                            style: TextStyle(
                                color: strong,
                                fontSize: 16,
                                fontWeight: FontWeight.w700)),
                        Text(about,
                            style: TextStyle(color: inkMuted, fontSize: 12.5)),
                      ]),
                ),
              ]),
            ),
            ...rows,
            const SizedBox(height: 6),
          ]),
        ),
      );

  Widget row(String title, String value, VoidCallback onTap) => ListTile(
        title: Text(title),
        subtitle: Text(value, style: TextStyle(color: inkMuted)),
        trailing: Icon(Icons.chevron_right, color: inkMuted),
        onTap: onTap,
      );

  Widget toggle(BuildContext context, String title, String? about, bool value,
          void Function(SoundPrefs, bool) set) =>
      SwitchListTile(
        title: Text(title),
        subtitle: about == null
            ? null
            : Text(about, style: TextStyle(color: inkMuted, fontSize: 12.5)),
        value: value,
        onChanged: (v) => change(context, (n) => set(n, v)),
      );

  String clockOf(BuildContext context, int minutes) =>
      TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60).format(context);

  Future<void> pickTime(BuildContext context, int minutes,
      void Function(SoundPrefs, int) set) async {
    final picked = await showTimePicker(
        context: context,
        initialTime: TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60));
    if (picked == null || !context.mounted) return;
    change(context, (n) => set(n, picked.hour * 60 + picked.minute));
  }

  void open(BuildContext context, Widget screen) => Navigator.push(
      context, MaterialPageRoute<void>(builder: (_) => screen));

  List<Widget> cards(BuildContext context, SoundPrefs p) => [
        if (chatId != null)
          card(Icons.person_outline, chatName ?? 'This chat', 'Only for this conversation', [
            row(
                'Message sound',
                p.chatTones[chatId] == null
                    ? 'Same as other chats'
                    : p.nameOf(p.chatTones[chatId]!),
                () => choose(context, 'Sound for this chat', p.chatTones[chatId] ?? '',
                        (n, id) {
                      n.chatTones = {...n.chatTones};
                      if (id == null) {
                        n.chatTones.remove(chatId);
                      } else {
                        n.chatTones[chatId!] = id;
                      }
                    }, standard: true)),
          ]),
        card(Icons.notifications_none, 'Notifications', 'What tells you a message has arrived', [
          toggle(context, 'Message sounds', null, p.playInApp, (n, v) => n.playInApp = v),
          toggle(context, 'Pop-ups for new messages', 'Shown when you are not in that chat', p.popups, (n, v) => n.popups = v),
          if (p.popups)
            toggle(context, 'Show the message in the pop-up', 'Turn off to keep messages private on your screen', p.popupText, (n, v) => n.popupText = v),
          row('All notifications', 'Missed calls, mentions and more', () => open(context, const NotificationsScreen())),
        ]),
        card(Icons.do_not_disturb_on_outlined, 'Quiet hours', 'No message sounds or pop-ups at the times you choose', [
          toggle(context, 'Use quiet hours', null, p.quiet, (n, v) => n.quiet = v),
          if (p.quiet) ...[
            row('From', clockOf(context, p.quietFrom), () => pickTime(context, p.quietFrom, (n, v) => n.quietFrom = v)),
            row('Until', clockOf(context, p.quietTo), () => pickTime(context, p.quietTo, (n, v) => n.quietTo = v)),
            toggle(context, 'Still ring for calls', null, p.ringWhenQuiet, (n, v) => n.ringWhenQuiet = v),
          ],
        ]),
        card(Icons.music_note_outlined, 'Tones', 'Pick a built-in sound or add your own', [
          row('Ringtone', p.nameOf(p.ringtone), () => choose(context, 'Ringtone', p.ringtone, (n, id) => n.ringtone = id!, calls: true)),
          row('While I wait for an answer', p.nameOf(p.waitingTone), () => choose(context, 'Waiting tone', p.waitingTone, (n, id) => n.waitingTone = id!, calls: true)),
          row('Message', p.nameOf(p.messageTone), () => choose(context, 'Message sound', p.messageTone, (n, id) => n.messageTone = id!)),
          row('Group message', p.nameOf(p.groupTone), () => choose(context, 'Group message sound', p.groupTone, (n, id) => n.groupTone = id!)),
          row('Sent', p.nameOf(p.sentTone), () => choose(context, 'Sent sound', p.sentTone, (n, id) => n.sentTone = id!)),
          toggle(context, 'Play a sound when I send', null, p.playSent, (n, v) => n.playSent = v),
          ListTile(
            title: const Text('Volume'),
            subtitle: _Volume(value: p.volume, tone: p.messageTone),
          ),
        ]),
        card(Icons.call_outlined, 'Calls', 'How your calls start', [
          toggle(context, 'Ask before calling', 'Avoids calling someone by mistake', p.confirmCall, (n, v) => n.confirmCall = v),
          toggle(context, 'Join with microphone off', null, p.startMuted, (n, v) => n.startMuted = v),
          toggle(context, 'Join video calls with camera off', null, p.cameraOff, (n, v) => n.cameraOff = v),
        ]),
        card(Icons.chat_bubble_outline, 'Chats', 'Writing and reading messages', [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
            child: Row(children: [
              const Expanded(child: Text('Text size')),
              SegmentedButton<int>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 0, label: Text('Small')),
                  ButtonSegment(value: 1, label: Text('Medium')),
                  ButtonSegment(value: 2, label: Text('Large')),
                ],
                selected: {p.textSize},
                onSelectionChanged: (v) => change(context, (n) => n.textSize = v.first),
              ),
            ]),
          ),
          toggle(context, 'Enter key sends', 'Turn off to start a new line with Enter', p.enterSends, (n, v) => n.enterSends = v),
          toggle(context, 'Swipe a message to reply', null, p.swipeReply, (n, v) => n.swipeReply = v),
          toggle(context, 'Large animated emoji', 'For messages that are only emoji', p.bigEmoji, (n, v) => n.bigEmoji = v),
          toggle(context, '24-hour clock', null, p.clock24, (n, v) => n.clock24 = v),
        ]),
        card(Icons.palette_outlined, 'Appearance', 'Colours and background of conversations', [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
            child: Wrap(spacing: 12, runSpacing: 12, children: [
              for (final s in chatStyles)
                _StyleCard(style: s, chosen: s.id == p.chatStyle),
            ]),
          ),
          toggle(context, 'Pattern behind messages', null, p.wallpaper, (n, v) => n.wallpaper = v),
        ]),
        card(Icons.shield_outlined, 'Privacy and saved items', 'People you blocked and things you kept', [
          row('Blocked people', 'See and unblock', () => open(context, const BlockedScreen())),
          row('Starred messages', 'Messages you marked to find again', () => openStarred(context)),
          row('Past statuses', 'Statuses you posted before', () => open(context, const PastStatusesScreen())),
        ]),
        card(Icons.restart_alt, 'Reset', 'Go back to how these settings started', [
          ListTile(
            title: const Text('Reset message settings'),
            subtitle: Text('Sounds you added are kept', style: TextStyle(color: inkMuted)),
            onTap: () async {
              final yes = await confirmPanel(context,
                  title: 'Reset message settings?',
                  message: 'Tones, notifications, calls, chats and appearance go back to standard.',
                  confirm: 'Reset');
              if (yes != true || !context.mounted) return;
              await attempt(context, () async {
                await Sounds.reset();
                if (context.mounted) toast(context, 'Settings reset');
              });
            },
          ),
        ]),
      ];

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Look.p.bg,
        appBar: AppBar(title: const Text('Message settings')),
        body: ValueListenableBuilder<SoundPrefs>(
          valueListenable: Sounds.prefs,
          builder: (context, p, _) => LayoutBuilder(builder: (context, box) {
            final all = cards(context, p);
            final wide = box.maxWidth >= 900;
            // Two columns on a wide window, filled in turn so related groups stay near each other.
            final left = [for (var i = 0; i < all.length; i += 2) all[i]];
            final right = [for (var i = 1; i < all.length; i += 2) all[i]];
            return SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: wide ? 1040 : 620),
                  child: wide
                      ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Expanded(child: Column(children: left)),
                          const SizedBox(width: 16),
                          Expanded(child: Column(children: right)),
                        ])
                      : Column(children: all),
                ),
              ),
            );
          }),
        ),
      );
}

class _Volume extends StatefulWidget {
  const _Volume({required this.value, required this.tone});
  final int value;
  final String tone;
  @override
  State<_Volume> createState() => _VolumeState();
}

class _VolumeState extends State<_Volume> {
  double? dragging;

  @override
  Widget build(BuildContext context) => Slider(
        value: dragging ?? widget.value.toDouble(),
        max: 100,
        divisions: 20,
        label: '${(dragging ?? widget.value).round()}',
        onChanged: (v) => setState(() => dragging = v),
        onChangeEnd: (v) => attempt(context, () async {
          await Sounds.save((n) => n.volume = v.round());
          await Sounds.play(widget.tone);
          if (mounted) setState(() => dragging = null);
        }),
      );
}

class _StyleCard extends StatelessWidget {
  const _StyleCard({required this.style, required this.chosen});
  final ChatStyle style;
  final bool chosen;

  Widget bar(Color color, Alignment side, double width) => Align(
        alignment: side,
        child: Container(
          width: width,
          height: 14,
          margin: const EdgeInsets.only(bottom: 6),
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(7)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final c = chatColors(style.id);
    return InkWell(
      onTap: () => attempt(context, () => Sounds.save((n) => n.chatStyle = style.id)),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: 140,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
            color: c.page,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: chosen ? c.accent : inkLine, width: chosen ? 2.5 : 1)),
        child: Column(children: [
          bar(c.theirs, Alignment.centerLeft, 70),
          bar(c.mine, Alignment.centerRight, 86),
          bar(c.theirs, Alignment.centerLeft, 50),
          Text(style.name, style: TextStyle(color: c.ink, fontSize: 12.5, fontWeight: FontWeight.w600)),
        ]),
      ),
    );
  }
}

/// Every sound to choose from. Tapping one plays it and chooses it.
class _TonePicker extends StatefulWidget {
  const _TonePicker(
      {required this.title,
      required this.current,
      required this.set,
      required this.calls,
      required this.standard});
  final String title, current;
  final void Function(SoundPrefs, String?) set;
  final bool calls, standard;
  @override
  State<_TonePicker> createState() => _TonePickerState();
}

class _TonePickerState extends State<_TonePicker> {
  late String current = widget.current;
  bool busy = false;

  Future<void> pick(String id) => attempt(context, () async {
        setState(() => current = id);
        if (id.isNotEmpty) Sounds.play(id);
        await Sounds.save((n) => widget.set(n, id.isEmpty ? null : id));
      });

  Widget option(String id, String name, {VoidCallback? remove}) => ListTile(
        dense: true,
        leading: Icon(
            current == id ? Icons.radio_button_checked : Icons.radio_button_off,
            color: current == id ? accent : inkMuted),
        title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: remove == null
            ? null
            : IconButton(
                tooltip: 'Delete this sound',
                icon: const Icon(Icons.delete_outline, size: 20),
                onPressed: remove),
        onTap: () => pick(id),
      );

  Widget part(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Text(text,
            style: TextStyle(color: inkMuted, fontSize: 12.5, fontWeight: FontWeight.w700)),
      );

  @override
  Widget build(BuildContext context) {
    // Ringtones are listed first when choosing for calls, short sounds first otherwise.
    final first = [for (final t in builtInTones) if (t.short != widget.calls) t];
    final rest = [for (final t in builtInTones) if (t.short == widget.calls) t];
    return AlertDialog(
      title: Text(widget.title),
      contentPadding: const EdgeInsets.symmetric(vertical: 8),
      content: SizedBox(
        width: 380,
        height: 460,
        child: ValueListenableBuilder<SoundPrefs>(
          valueListenable: Sounds.prefs,
          builder: (context, p, _) => ListView(children: [
            if (widget.standard) option('', 'Same as other chats'),
            option('none', 'Silent'),
            part('Your own'),
            for (final (id, name) in p.own)
              option(id, name, remove: () async {
                final yes = await confirmPanel(context,
                    title: 'Delete this sound?',
                    message: '$name will be removed from your sounds.',
                    confirm: 'Delete');
                if (yes != true || !context.mounted) return;
                await attempt(context, () async {
                  await Sounds.remove(id);
                  if (context.mounted) toast(context, 'Sound deleted');
                });
              }),
            ListTile(
              dense: true,
              leading: busy
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : Icon(Icons.upload_file_outlined, color: accent),
              title: const Text('Add a sound from this device'),
              subtitle: const Text('MP3, WAV, OGG, M4A or FLAC, up to 3 MB'),
              onTap: busy
                  ? null
                  : () async {
                      setState(() => busy = true);
                      await attempt(context, () async {
                        final added = await Sounds.upload();
                        if (added && context.mounted) toast(context, 'Sound added');
                      });
                      if (mounted) setState(() => busy = false);
                    },
            ),
            part(widget.calls ? 'Ringtones' : 'Short sounds'),
            for (final t in first) option(t.id, t.name),
            part(widget.calls ? 'Short sounds' : 'Ringtones'),
            for (final t in rest) option(t.id, t.name),
          ]),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () {
              Sounds.stopRinging();
              Navigator.pop(context);
            },
            child: const Text('Done')),
      ],
    );
  }
}
