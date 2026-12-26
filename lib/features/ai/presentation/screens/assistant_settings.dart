// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import '../../../../core/ui/live_refresh.dart';
import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/ui.dart';
import '../../../messenger/presentation/widgets/pills.dart';
import '../../data/repositories/assistant_repository.dart';
import '../widgets/artifacts.dart';

/// Everything a person can choose about the assistant.
class AssistantSettingsScreen extends StatefulWidget {
  const AssistantSettingsScreen({super.key, required this.themes});
  final List<DocTheme> themes;
  @override
  State<AssistantSettingsScreen> createState() =>
      _AssistantSettingsScreenState();
}

class _AssistantSettingsScreenState extends State<AssistantSettingsScreen> with LiveRefresh {
  @override
  Duration get liveEvery => const Duration(seconds: 30);

  @override
  Future<void> liveReload() async {
    // Only the list: reading the settings again would write over what is being typed.
    final list = await AssistantRepository.getSchedules() as List;
    if (mounted) setState(() => schedules = list);
  }

  Map<String, dynamic>? s;
  List schedules = [];
  String problem = '';
  final fields = <String, TextEditingController>{};
  static const texts = [
    'callMe',
    'instructions',
    'language',
    'letterhead',
    'emailTo',
    'signature'
  ];

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    for (final c in fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> load() async {
    try {
      final got = Map<String, dynamic>.from(
          await AssistantRepository.getSettings() as Map);
      final list = await AssistantRepository.getSchedules() as List;
      if (!mounted) return;
      setState(() {
        for (final k in texts) {
          (fields[k] ??= TextEditingController()).text = '${got[k] ?? ''}';
        }
        s = got;
        schedules = list;
      });
    } catch (e) {
      if (mounted) setState(() => problem = Api.message(e));
    }
  }

  Future<void> change(Map<String, dynamic> wanted, {String? done}) async {
    try {
      final got = Map<String, dynamic>.from(
          await AssistantRepository.putSettings(wanted) as Map);
      if (!mounted) return;
      setState(() => s = got);
      if (done != null) toast(context, done);
    } catch (e) {
      if (mounted) toast(context, Api.message(e));
    }
  }

  Widget section(String title, String note, List<Widget> children) => Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: inkLine)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(title,
              style: TextStyle(
                  fontSize: 17, fontWeight: FontWeight.w800, color: strong)),
          if (note.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(note,
                  style: TextStyle(fontSize: 13, height: 1.4, color: inkMuted)),
            ),
          const SizedBox(height: 10),
          ...children,
        ]),
      );

  Widget toggle(String key, String title, String note) => SwitchListTile(
        contentPadding: EdgeInsets.zero,
        value: s![key] == true,
        onChanged: (v) => change({key: v}),
        title: Text(title, style: TextStyle(color: strong)),
        subtitle:
            Text(note, style: TextStyle(fontSize: 12.5, color: inkMuted)),
      );

  Widget choice(String key, String title, Map<String, String> options) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: TextStyle(fontSize: 13, color: inkMuted)),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final o in options.entries)
              PillChip(o.value,
                  on: s![key] == o.key, onTap: () => change({key: o.key})),
          ]),
        ]),
      );

  Widget field(String key, String label, {int lines = 1, int? most}) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: fields[key],
          minLines: lines,
          maxLines: lines == 1 ? 1 : 8,
          maxLength: most,
          decoration: InputDecoration(labelText: label),
        ),
      );

  Widget save(List<String> keys) => Align(
        alignment: Alignment.centerRight,
        child: PillButton('Save',
            icon: Icons.check,
            onTap: () => change(
                {for (final k in keys) k: fields[k]!.text.trim()},
                done: 'Saved')),
      );

  Future<void> logo() async {
    final file = await openFile(acceptedTypeGroups: const [
      XTypeGroup(
          label: 'Pictures',
          extensions: ['png', 'jpg', 'jpeg', 'gif'],
          mimeTypes: ['image/png', 'image/jpeg', 'image/gif'],
          uniformTypeIdentifiers: ['public.image'])
    ]);
    if (file == null) return;
    try {
      await AssistantRepository.postLogo(await file.readAsBytes());
      await load();
      if (mounted) toast(context, 'Logo saved');
    } catch (e) {
      if (mounted) toast(context, Api.message(e));
    }
  }

  Future<void> addSchedule() async {
    var period = 'WEEKLY';
    var format = '${s!['format']}';
    final yes = await showPanel<bool>(context,
        title: 'Schedule a statement',
        subtitle:
            'Sent to your own email. Weekly on Mondays, monthly on the 1st.',
        icon: Icons.schedule,
        builder: (c) => StatefulBuilder(
            builder: (c, set) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Wrap(spacing: 8, children: [
                        for (final o in const {
                          'WEEKLY': 'Every week',
                          'MONTHLY': 'Every month'
                        }.entries)
                          PillChip(o.value,
                              on: period == o.key,
                              onTap: () => set(() => period = o.key)),
                      ]),
                      const SizedBox(height: 12),
                      Wrap(spacing: 8, children: [
                        for (final f in formatNames.entries)
                          PillChip(f.value,
                              on: format == f.key,
                              onTap: () => set(() => format = f.key)),
                      ]),
                      const SizedBox(height: 18),
                      PillButton('Schedule',
                          onTap: () => Navigator.pop(c, true)),
                    ])));
    if (yes != true) return;
    try {
      await AssistantRepository.postSchedule(
          {'period': period, 'format': format, 'theme': s!['theme']});
      await load();
    } catch (e) {
      if (mounted) toast(context, Api.message(e));
    }
  }

  List<Widget> sections() {
    final memory = [for (final m in (s!['memory'] as List? ?? [])) '$m'];
    return [
      section(
          'Privacy',
          'What the assistant may read to answer you. Whatever it reads is sent to the AI provider.',
          [
            toggle('readWallet', 'Wallet',
                'Balance, activity, payees and requests'),
            toggle('readFunding', 'Campaigns',
                'Yours, ones you backed and public ones'),
            toggle('readSocial', 'Social', 'Profile, posts and followers'),
            toggle('readAccount', 'Account and security',
                'Your details, devices and security events'),
            toggle('readChats', 'Chats and calls',
                'Includes messages other people wrote to you'),
          ]),
      section('Personalise', '', [
        field('callMe', 'What should it call you?', most: 40),
        field('instructions', 'How should it help you?', lines: 3, most: 1500),
        field('language', 'Reply language (empty follows yours)', most: 40),
        choice('tone', 'Tone', const {
          'balanced': 'Balanced',
          'friendly': 'Friendly',
          'professional': 'Professional',
          'direct': 'Direct'
        }),
        choice('length', 'Answer length', const {
          'short': 'Short',
          'normal': 'Normal',
          'detailed': 'Detailed'
        }),
        save(['callMe', 'instructions', 'language']),
        toggle('suggestions', 'Follow-up suggestions',
            'Ideas for what to ask next'),
        toggle('webSearch', 'Web search',
            'Used only when it is switched on for this server'),
      ]),
      section('Documents', 'Used when you do not say otherwise.', [
        ThemeChoices(
            themes: widget.themes,
            chosen: '${s!['theme']}',
            onPick: (v) => change({'theme': v})),
        const SizedBox(height: 12),
        choice('format', 'Format', formatNames),
        toggle('landscape', 'Landscape pages', 'Wider pages for big tables'),
        field('letterhead', 'Letterhead line, for example your organisation',
            most: 120),
        save(['letterhead']),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          PillButton(s!['hasLogo'] == true ? 'Change logo' : 'Add logo',
              icon: Icons.image_outlined, filled: false, onTap: logo),
          if (s!['hasLogo'] == true)
            PillButton('Remove logo', filled: false, onTap: () async {
              await AssistantRepository.deleteLogo();
              await load();
            }),
        ]),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text('The logo appears in PDF and Word files.',
              style: TextStyle(fontSize: 12.5, color: inkMuted)),
        ),
      ]),
      section('Email', '', [
        field('emailTo', 'Usual recipient (empty means you)', most: 254),
        field('signature', 'Signature', lines: 2, most: 400),
        save(['emailTo', 'signature']),
      ]),
      section('Memory', 'Facts you asked it to remember.', [
        toggle('memoryOn', 'Use memory', 'Off keeps the list but ignores it'),
        if (memory.isEmpty)
          Text('Nothing saved. Try saying "remember that ..." in a chat.',
              style: TextStyle(fontSize: 13, color: inkMuted)),
        for (final m in memory)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(m, style: TextStyle(fontSize: 14, color: strong)),
            trailing: IconButton(
                tooltip: 'Forget',
                icon: const Icon(Icons.delete_outline),
                onPressed: () => change({
                      'memory': [
                        for (final other in memory)
                          if (other != m) other
                      ]
                    })),
          ),
      ]),
      section('Scheduled reports', 'Wallet statements emailed to you.', [
        for (final x in schedules.cast<Map>())
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
                '${x['period'] == 'MONTHLY' ? 'Monthly' : 'Weekly'} ${formatNames[x['format']] ?? x['format']} to ${x['email']}',
                style: TextStyle(fontSize: 14, color: strong)),
            subtitle: Text(
                x['lastError'] != null
                    ? '${x['lastError']}'
                    : 'Next on ${'${x['nextRun']}'.split('T').first}',
                style: TextStyle(fontSize: 12.5, color: inkMuted)),
            trailing: IconButton(
                tooltip: 'Stop this report',
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  await AssistantRepository.deleteSchedule('${x['id']}');
                  await load();
                }),
          ),
        Align(
            alignment: Alignment.centerLeft,
            child: PillButton('Add a report',
                icon: Icons.add, filled: false, onTap: addSchedule)),
      ]),
      section('Saved chats', '', [
        Align(
          alignment: Alignment.centerLeft,
          child: PillButton('Delete all chats',
              icon: Icons.delete_outline, filled: false, onTap: () async {
            final yes = await confirmPanel(context,
                title: 'Delete all chats?',
                message: 'This cannot be undone.',
                confirm: 'Delete all',
                danger: true,
                icon: Icons.delete_outline);
            if (!yes) return;
            await AssistantRepository.deleteAllChats();
            if (mounted) toast(context, 'Chats deleted');
          }),
        ),
      ]),
    ];
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Assistant settings')),
        body: s == null
            ? Center(
                child: problem.isEmpty
                    ? BrandSpinner()
                    : Text(problem, style: TextStyle(color: inkMuted)))
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: ListView(
                      padding: const EdgeInsets.all(16), children: sections()),
                ),
              ),
      );
}
