// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'package:flutter/services.dart' show SystemMouseCursors;
import 'package:material_ui/material_ui.dart';
import '../../../../core/ui/ui.dart';
import 'mention_rules.dart';
import 'people.dart';

/// The words of a message, with each tagged person shown as a small pill with their picture.
/// Tapping a pill calls [onOpen] with the person's id and name. An @name nobody can be found for stays plain text.
Widget messageText(BuildContext context, String text, ChatPeople people,
    {required TextStyle style,
    required bool mine,
    required bool group,
    required void Function(String id, String name) onOpen}) {
  final spans = <InlineSpan>[];
  var at = 0;
  for (final t in tagsIn(text)) {
    final person = people.byHandle(t.handle);
    final everyone = group && t.handle.toLowerCase() == 'all';
    if (person == null && !everyone) continue;
    if (t.start > at) spans.add(TextSpan(text: text.substring(at, t.start)));
    if (person == null) {
      spans.add(TextSpan(
          text: '@${t.handle}', style: TextStyle(fontWeight: FontWeight.w800)));
    } else {
      final id = person['id'].toString();
      final name = person['name'].toString();
      spans.add(WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: () => onOpen(id, name),
            child: Container(
              padding: EdgeInsets.fromLTRB(3, 2, 8, 2),
              decoration: BoxDecoration(
                  color: mine
                      ? Colors.white.withValues(alpha: 0.22)
                      : accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                avatar(name, radius: 9, url: person['avatarUrl']),
                SizedBox(width: 5),
                Text('@${t.handle}',
                    style: style.copyWith(fontWeight: FontWeight.w700)),
              ]),
            ),
          ),
        ),
      ));
    }
    at = t.end;
  }
  if (at < text.length) spans.add(TextSpan(text: text.substring(at)));
  return Text.rich(TextSpan(style: style, children: spans));
}
