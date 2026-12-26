// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'dart:typed_data';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/panels.dart';
import '../../../../core/ui/ui.dart';
import '../../../messenger/presentation/widgets/pills.dart';
import '../../data/repositories/assistant_repository.dart';

/// A document theme as the service describes it.
class DocTheme {
  DocTheme(Map m)
      : id = '${m['id']}',
        name = '${m['name']}',
        primary = _hex(m['primary']),
        accent = _hex(m['accent']);
  final String id, name;
  final Color primary, accent;

  static Color _hex(Object? v) =>
      Color(0xFF000000 | (int.tryParse('$v', radix: 16) ?? 0x101014));
}

const formatNames = {
  'pdf': 'PDF',
  'docx': 'Word',
  'xlsx': 'Excel',
  'csv': 'CSV'
};

IconData _formatIcon(String f) => switch (f) {
      'docx' => Icons.description_outlined,
      'xlsx' => Icons.grid_on_outlined,
      'csv' => Icons.table_rows_outlined,
      _ => Icons.picture_as_pdf_outlined,
    };

String _size(Object? bytes) {
  final n = bytes is num ? bytes.toInt() : 0;
  if (n >= 1024 * 1024) return '${(n / 1048576).toStringAsFixed(1)} MB';
  return '${(n / 1024).ceil()} KB';
}

/// A row of theme swatches. The chosen one has a ring.
class ThemeChoices extends StatelessWidget {
  const ThemeChoices(
      {super.key,
      required this.themes,
      required this.chosen,
      required this.onPick});
  final List<DocTheme> themes;
  final String chosen;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) => Wrap(spacing: 8, runSpacing: 8, children: [
        for (final t in themes)
          InkWell(
            onTap: () => onPick(t.id),
            borderRadius: BorderRadius.circular(22),
            child: Container(
              padding: const EdgeInsets.fromLTRB(6, 5, 12, 5),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                    color: t.id == chosen ? accent : inkLine,
                    width: t.id == chosen ? 2 : 1),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                        colors: [t.primary, t.primary, t.accent, t.accent],
                        stops: const [0, 0.55, 0.55, 1],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight),
                  ),
                ),
                const SizedBox(width: 7),
                Text(t.name, style: TextStyle(fontSize: 13, color: strong)),
              ]),
            ),
          ),
      ]);
}

/// Saves a file where the person chooses: a download on the web, a save dialog on a computer.
Future<void> saveFile(BuildContext context, Map file) async {
  final name = '${file['name']}';
  try {
    final data = XFile.fromData(
        Uint8List.fromList(await AssistantRepository.getFile('${file['id']}')),
        name: name);
    if (kIsWeb) {
      await data.saveTo(name);
    } else if (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS) {
      final folder = await getApplicationDocumentsDirectory();
      await data.saveTo('${folder.path}/$name');
    } else {
      final place = await getSaveLocation(suggestedName: name);
      if (place == null) return;
      await data.saveTo(place.path);
    }
    if (context.mounted) toast(context, 'Saved $name');
  } catch (e) {
    if (context.mounted) toast(context, Api.message(e));
  }
}

/// Shows the message for a last look. Nothing is sent until Send is pressed. Returns the address it went to.
Future<String?> sendEmailPanel(BuildContext context,
        {String to = '',
        String subject = '',
        String message = '',
        List<String> fileIds = const [],
        List<String> fileNames = const []}) =>
    showPanel<String>(context,
        title: 'Send email',
        icon: Icons.mail_outline,
        maxWidth: 560,
        builder: (c) => _EmailForm(to, subject, message, fileIds, fileNames));

class _EmailForm extends StatefulWidget {
  const _EmailForm(
      this.to, this.subject, this.message, this.fileIds, this.fileNames);
  final String to, subject, message;
  final List<String> fileIds, fileNames;
  @override
  State<_EmailForm> createState() => _EmailFormState();
}

class _EmailFormState extends State<_EmailForm> {
  late final to = TextEditingController(
      text: widget.to.isEmpty ? '${Api.user['email'] ?? ''}' : widget.to);
  late final subject = TextEditingController(text: widget.subject);
  late final message = TextEditingController(text: widget.message);
  bool busy = false;
  String error = '';

  @override
  void dispose() {
    to.dispose();
    subject.dispose();
    message.dispose();
    super.dispose();
  }

  Future<void> send() async {
    if (subject.text.trim().isEmpty || message.text.trim().isEmpty) {
      setState(() => error = 'Write a subject and a message.');
      return;
    }
    setState(() {
      busy = true;
      error = '';
    });
    try {
      final r = await AssistantRepository.postEmail({
        'to': to.text.trim(),
        'subject': subject.text.trim(),
        'message': message.text.trim(),
        'fileIds': widget.fileIds,
      });
      if (mounted) Navigator.pop(context, '${(r as Map)['sentTo']}');
    } catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = Api.message(e);
        });
      }
    }
  }

  Widget field(TextEditingController c, String label, {int lines = 1}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: c,
          minLines: lines,
          maxLines: lines == 1 ? 1 : 10,
          decoration: InputDecoration(labelText: label),
        ),
      );

  @override
  Widget build(BuildContext context) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              field(to, 'To'),
              field(subject, 'Subject'),
              field(message, 'Message', lines: 4),
              for (final n in widget.fileNames)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(children: [
                    Icon(Icons.attach_file, size: 16, color: inkMuted),
                    const SizedBox(width: 6),
                    Expanded(child: Text(n, style: TextStyle(color: strong))),
                  ]),
                ),
              if (error.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(error, style: TextStyle(color: coral)),
                ),
              Align(
                alignment: Alignment.centerRight,
                child: PillButton(busy ? 'Sending' : 'Send',
                    icon: Icons.send_outlined, onTap: busy ? null : send),
              ),
            ]);
}

Widget _card(Widget child) => Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      constraints: const BoxConstraints(maxWidth: 520),
      decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: inkLine)),
      child: child,
    );

/// A document the assistant made: save it, email it, or make it again in another style or format.
class FileCard extends StatelessWidget {
  const FileCard(
      {super.key,
      required this.file,
      required this.themes,
      required this.onMade});
  final Map file;
  final List<DocTheme> themes;
  final ValueChanged<Map> onMade;

  Future<void> restyle(BuildContext context) async {
    var theme = '${file['theme']}';
    var format = '${file['format']}';
    final picked = await showPanel<bool>(context,
        title: 'Change the style',
        icon: Icons.palette_outlined,
        maxWidth: 560,
        builder: (c) => StatefulBuilder(
              builder: (c, set) => Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ThemeChoices(
                          themes: themes,
                          chosen: theme,
                          onPick: (v) => set(() => theme = v)),
                      const SizedBox(height: 16),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        for (final f in formatNames.entries)
                          PillChip(f.value,
                              on: format == f.key,
                              onTap: () => set(() => format = f.key)),
                      ]),
                      const SizedBox(height: 18),
                      Align(
                        alignment: Alignment.centerRight,
                        child: PillButton('Make it',
                            onTap: () => Navigator.pop(c, true)),
                      ),
                    ]),
            ));
    if (picked != true) return;
    try {
      final made = await AssistantRepository.postRestyle(
          '${file['id']}', {'format': format, 'theme': theme});
      onMade(made as Map);
    } catch (e) {
      if (context.mounted) toast(context, Api.message(e));
    }
  }

  Future<void> email(BuildContext context) async {
    final name = '${file['name']}';
    final sent = await sendEmailPanel(context,
        subject: name,
        message: 'Please find the attached document.',
        fileIds: ['${file['id']}'],
        fileNames: [name]);
    if (sent != null && context.mounted) toast(context, 'Sent to $sent');
  }

  @override
  Widget build(BuildContext context) {
    final format = '${file['format']}';
    return _card(
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        CircleAvatar(
            radius: 20,
            backgroundColor: tint,
            child: Icon(_formatIcon(format), color: strong, size: 20)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${file['name']}',
                style: TextStyle(fontWeight: FontWeight.w700, color: strong)),
            Text('${formatNames[format] ?? format}, ${_size(file['size'])}',
                style: TextStyle(fontSize: 12.5, color: inkMuted)),
          ]),
        ),
      ]),
      const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 8, children: [
        PillButton('Save',
            icon: Icons.download_outlined, onTap: () => saveFile(context, file)),
        PillButton('Email',
            icon: Icons.mail_outline,
            filled: false,
            onTap: () => email(context)),
        if (themes.isNotEmpty)
          PillButton('Style',
              icon: Icons.palette_outlined,
              filled: false,
              onTap: () => restyle(context)),
      ]),
    ]));
  }
}

/// An email the assistant prepared. It stays a draft until the person sends it.
class EmailCard extends StatelessWidget {
  const EmailCard({super.key, required this.draft, required this.onSent});
  final Map draft;
  final VoidCallback onSent;

  List<String> list(Object? v) => [for (final x in (v as List? ?? [])) '$x'];

  @override
  Widget build(BuildContext context) {
    final sent = draft['sentTo'];
    final to = '${draft['to'] ?? ''}';
    final names = list(draft['fileNames']);
    return _card(
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('${draft['subject']}',
          style: TextStyle(fontWeight: FontWeight.w700, color: strong)),
      Text('To ${to.isEmpty ? 'your own email address' : to}',
          style: TextStyle(fontSize: 12.5, color: inkMuted)),
      const SizedBox(height: 8),
      Text('${draft['message']}',
          maxLines: 4,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(height: 1.4, color: strong)),
      if (names.isNotEmpty) ...[
        const SizedBox(height: 8),
        Text('Attached: ${names.join(', ')}',
            style: TextStyle(fontSize: 12.5, color: inkMuted)),
      ],
      const SizedBox(height: 12),
      if (sent != null)
        Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.check_circle_outline, size: 18, color: accent),
          const SizedBox(width: 6),
          Flexible(child: Text('Sent to $sent', style: TextStyle(color: strong))),
        ])
      else
        PillButton('Review and send', icon: Icons.send_outlined,
            onTap: () async {
          final went = await sendEmailPanel(context,
              to: to,
              subject: '${draft['subject']}',
              message: '${draft['message']}',
              fileIds: list(draft['fileIds']),
              fileNames: names);
          if (went == null) return;
          draft['sentTo'] = went;
          onSent();
        }),
    ]));
  }
}
