// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/ui/ui.dart';

void openLink(String url) {
  final uri = Uri.tryParse(url);
  if (uri != null && (uri.scheme == 'https' || uri.scheme == 'http')) {
    launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}

/// The parts of Markdown the assistant uses: headings, lists, quotes, tables, code blocks, bold, italic, inline code
/// and links.
class Markdown extends StatefulWidget {
  const Markdown(this.text, {super.key, required this.color});
  final String text;
  final Color color;
  @override
  State<Markdown> createState() => _MarkdownState();
}

class _MarkdownState extends State<Markdown> {
  final taps = <TapGestureRecognizer>[];

  void forget() {
    for (final t in taps) {
      t.dispose();
    }
    taps.clear();
  }

  @override
  void dispose() {
    forget();
    super.dispose();
  }

  TextStyle get base =>
      TextStyle(fontSize: 15, height: 1.5, color: widget.color);

  static final _inline = RegExp(
      r'\*\*(.+?)\*\*|`([^`]+)`|\[([^\]]+)\]\((https?://[^)\s]+)\)|\*([^*\s][^*]*)\*|(https?://[^\s)]+)');

  List<InlineSpan> spans(String s, TextStyle style) {
    final out = <InlineSpan>[];
    var at = 0;
    InlineSpan link(String label, String url) {
      final tap = TapGestureRecognizer()..onTap = () => openLink(url);
      taps.add(tap);
      return TextSpan(
          text: label,
          recognizer: tap,
          style: style.copyWith(
              color: accent, decoration: TextDecoration.underline));
    }

    for (final m in _inline.allMatches(s)) {
      if (m.start > at) {
        out.add(TextSpan(text: s.substring(at, m.start), style: style));
      }
      if (m[1] != null) {
        out.addAll(spans(m[1]!, style.copyWith(fontWeight: FontWeight.w700)));
      } else if (m[2] != null) {
        out.add(TextSpan(
            text: m[2],
            style: style.copyWith(
                fontFamily: 'monospace', backgroundColor: tint)));
      } else if (m[3] != null) {
        out.add(link(m[3]!, m[4]!));
      } else if (m[5] != null) {
        out.add(TextSpan(
            text: m[5], style: style.copyWith(fontStyle: FontStyle.italic)));
      } else {
        out.add(link(m[6]!, m[6]!));
      }
      at = m.end;
    }
    if (at < s.length) {
      out.add(TextSpan(text: s.substring(at), style: style));
    }
    return out;
  }

  Widget line(String s, TextStyle style) =>
      SelectableText.rich(TextSpan(children: spans(s, style), style: style));

  Widget code(String language, String body) => Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(
            color: const Color(0xFF16161A),
            borderRadius: BorderRadius.circular(12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 4, 0),
            child: Row(children: [
              Expanded(
                  child: Text(language.isEmpty ? 'code' : language,
                      style: const TextStyle(
                          fontSize: 12, color: Color(0xFFA1A1AA)))),
              IconButton(
                tooltip: 'Copy code',
                iconSize: 16,
                color: const Color(0xFFA1A1AA),
                icon: const Icon(Icons.copy),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: body));
                  toast(context, 'Copied');
                },
              ),
            ]),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            child: SelectableText(body,
                style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 13,
                    height: 1.45,
                    color: Color(0xFFF4F4F5))),
          ),
        ]),
      );

  Widget table(List<String> rows) {
    List<String> cells(String row) {
      var r = row.trim();
      if (r.startsWith('|')) r = r.substring(1);
      if (r.endsWith('|')) r = r.substring(0, r.length - 1);
      return [for (final c in r.split('|')) c.trim()];
    }

    final head = cells(rows.first);
    final body = [
      for (final r in rows.skip(1))
        if (!RegExp(r'^[\s|:-]+$').hasMatch(r)) cells(r)
    ];
    Widget cell(String s, bool bold) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Text.rich(TextSpan(
              children: spans(
                  s,
                  base.copyWith(
                      fontSize: 13.5,
                      fontWeight: bold ? FontWeight.w700 : null)))),
        );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Table(
          defaultColumnWidth: const IntrinsicColumnWidth(),
          border: TableBorder.all(
              color: inkLine, borderRadius: BorderRadius.circular(10)),
          children: [
            TableRow(children: [for (final h in head) cell(h, true)]),
            for (final r in body)
              TableRow(children: [
                for (var i = 0; i < head.length; i++)
                  cell(i < r.length ? r[i] : '', false)
              ]),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    forget();
    final out = <Widget>[];
    final lines = widget.text.split('\n');
    var i = 0;
    while (i < lines.length) {
      final l = lines[i];
      if (l.trimLeft().startsWith('```')) {
        final language = l.trim().substring(3).trim();
        final body = <String>[];
        i++;
        while (i < lines.length && !lines[i].trimLeft().startsWith('```')) {
          body.add(lines[i++]);
        }
        i++;
        out.add(code(language, body.join('\n')));
        continue;
      }
      if (l.trimLeft().startsWith('|') &&
          i + 1 < lines.length &&
          RegExp(r'^\s*\|[\s|:-]+$').hasMatch(lines[i + 1])) {
        final rows = <String>[];
        while (i < lines.length && lines[i].trimLeft().startsWith('|')) {
          rows.add(lines[i++]);
        }
        out.add(table(rows));
        continue;
      }
      final heading = RegExp(r'^(#{1,6})\s+').firstMatch(l);
      final bullet = RegExp(r'^(\s*)([-*]|\d+\.)\s+').firstMatch(l);
      if (heading != null) {
        out.add(Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 4),
          child: line(
              l.substring(heading.end),
              base.copyWith(
                  fontSize: heading[1]!.length < 3 ? 18 : 16,
                  fontWeight: FontWeight.w800)),
        ));
      } else if (bullet != null) {
        final mark = bullet[2]!;
        out.add(Padding(
          padding: EdgeInsets.only(
              left: bullet[1]!.length * 8.0 + 2, top: 1, bottom: 1),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(
                width: 22,
                child: Text(mark.length == 1 ? '\u2022' : mark, style: base)),
            Expanded(child: line(l.substring(bullet.end), base)),
          ]),
        ));
      } else if (l.startsWith('>')) {
        out.add(Container(
          padding: const EdgeInsets.only(left: 12),
          margin: const EdgeInsets.symmetric(vertical: 4),
          decoration: BoxDecoration(
              border: Border(left: BorderSide(color: accent, width: 3))),
          child: line(l.substring(1).trim(), base),
        ));
      } else if (l.trim().isEmpty) {
        out.add(const SizedBox(height: 8));
      } else {
        out.add(line(l, base));
      }
      i++;
    }
    return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: out);
  }
}
