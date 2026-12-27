import 'package:material_ui/material_ui.dart';
import '../../../../core/services/sounds.dart';
import '../../../../core/services/tones.dart';
import '../../../../core/ui/ui.dart';
import '../widgets/chat_look.dart';

/// Ringtones, notification sounds and the look of conversations. With a [chatId] it also sets a sound for that chat.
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

  Widget head(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 6),
        child: Text(text,
            style: TextStyle(
                color: accent, fontSize: 13, fontWeight: FontWeight.w700)),
      );

  Widget row(BuildContext context, IconData icon, String title, String value,
          VoidCallback onTap) =>
      ListTile(
        leading: Icon(icon, color: inkMuted),
        title: Text(title),
        subtitle: Text(value, style: TextStyle(color: inkMuted)),
        trailing: Icon(Icons.chevron_right, color: inkMuted),
        onTap: onTap,
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Look.p.bg,
        appBar: AppBar(title: const Text('Sounds and chat style')),
        body: ValueListenableBuilder<SoundPrefs>(
          valueListenable: Sounds.prefs,
          builder: (context, p, _) => Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: ListView(padding: const EdgeInsets.only(bottom: 32), children: [
                if (chatId != null) ...[
                  head(chatName ?? 'This chat'),
                  row(
                      context,
                      Icons.person_outline,
                      'Message sound for this chat',
                      p.chatTones[chatId] == null
                          ? 'Same as other chats'
                          : p.nameOf(p.chatTones[chatId]!),
                      () => choose(context, 'Sound for this chat',
                              p.chatTones[chatId] ?? '', (n, id) {
                            n.chatTones = {...n.chatTones};
                            if (id == null) {
                              n.chatTones.remove(chatId);
                            } else {
                              n.chatTones[chatId!] = id;
                            }
                          }, standard: true)),
                ],
                head('Calls'),
                row(context, Icons.ring_volume_outlined, 'Ringtone',
                    p.nameOf(p.ringtone), () => choose(context, 'Ringtone', p.ringtone, (n, id) => n.ringtone = id!, calls: true)),
                head('Messages'),
                row(context, Icons.chat_bubble_outline, 'Message sound',
                    p.nameOf(p.messageTone), () => choose(context, 'Message sound', p.messageTone, (n, id) => n.messageTone = id!)),
                row(context, Icons.group_outlined, 'Group message sound',
                    p.nameOf(p.groupTone), () => choose(context, 'Group message sound', p.groupTone, (n, id) => n.groupTone = id!)),
                row(context, Icons.send_outlined, 'Sent sound', p.nameOf(p.sentTone),
                    () => choose(context, 'Sent sound', p.sentTone, (n, id) => n.sentTone = id!)),
                SwitchListTile(
                  title: const Text('Play message sounds'),
                  value: p.playInApp,
                  onChanged: (v) => attempt(context, () => Sounds.save((n) => n.playInApp = v)),
                ),
                SwitchListTile(
                  title: const Text('Play a sound when I send'),
                  value: p.playSent,
                  onChanged: (v) => attempt(context, () => Sounds.save((n) => n.playSent = v)),
                ),
                ListTile(
                  leading: Icon(Icons.volume_up_outlined, color: inkMuted),
                  title: const Text('Volume'),
                  subtitle: _Volume(value: p.volume, tone: p.messageTone),
                ),
                head('Chat style'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Wrap(spacing: 12, runSpacing: 12, children: [
                    for (final s in chatStyles)
                      _StyleCard(style: s, chosen: s.id == p.chatStyle),
                  ]),
                ),
                SwitchListTile(
                  title: const Text('Pattern behind messages'),
                  value: p.wallpaper,
                  onChanged: (v) => attempt(context, () => Sounds.save((n) => n.wallpaper = v)),
                ),
              ]),
            ),
          ),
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
