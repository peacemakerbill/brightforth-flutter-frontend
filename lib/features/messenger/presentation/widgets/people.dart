import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../../../../core/network/api.dart';
import '../../../../core/network/media.dart';
import '../../../../core/ui/ui.dart';
import '../../data/repositories/chat_repository.dart';

String personName(dynamic p) {
  if (p is! Map) return 'Someone';
  final display = (p['displayName'] ?? '').toString().trim();
  if (display.isNotEmpty) return display;
  final full = '${p['firstName'] ?? ''} ${p['lastName'] ?? ''}'.trim();
  if (full.isNotEmpty) return full;
  return (p['username'] ?? 'Someone').toString();
}

const _avatarColors = [
  Color(0xFF3F6FA6),
  Color(0xFF2E8B7E),
  Color(0xFF8559A5),
  Color(0xFFB0643A),
  Color(0xFF5E8138),
  Color(0xFFA64D68),
  Color(0xFF4D62A6),
  Color(0xFF8C7A2B),
];

/// A steady colour for a name, so the same person always looks the same.
Color nameColor(String name) {
  var h = 0;
  for (final r in name.runes) {
    h = (h * 31 + r) & 0x7fffffff;
  }
  return _avatarColors[h % _avatarColors.length];
}

/// A round picture, or the first letter of the name on the person's own colour. A group shows an icon.
Widget avatar(String name,
    {bool group = false, double radius = 22, Object? url}) {
  final picture = Media.avatar(url);
  final letter = name.trim().isEmpty
      ? '?'
      : String.fromCharCodes(name.trim().runes.take(1)).toUpperCase();
  return CircleAvatar(
    radius: radius,
    backgroundColor: group ? accent : nameColor(name),
    foregroundColor: Colors.white,
    foregroundImage: picture == null ? null : NetworkImage(picture),
    onForegroundImageError: picture == null ? null : (e, s) {},
    child: group
        ? Icon(Icons.groups, size: radius * 1.05)
        : Text(letter,
            style: TextStyle(
                fontWeight: FontWeight.w700, fontSize: radius * 0.85)),
  );
}

/// Search for people by name or username. Returns the chosen people, or null if cancelled.
Future<List<Map<String, dynamic>>?> pickPeople(BuildContext context,
        {required String title,
        bool many = false,
        Set<String> exclude = const {}}) =>
    Navigator.push<List<Map<String, dynamic>>>(
        context,
        MaterialPageRoute(
            builder: (_) =>
                _PeoplePicker(title: title, many: many, exclude: exclude)));

class _PeoplePicker extends StatefulWidget {
  const _PeoplePicker(
      {required this.title, required this.many, required this.exclude});
  final String title;
  final bool many;
  final Set<String> exclude;
  @override
  State<_PeoplePicker> createState() => _PeoplePickerState();
}

class _PeoplePickerState extends State<_PeoplePicker> {
  Timer? debounce;
  int request = 0;
  List<Map<String, dynamic>> results = [];
  final Map<String, Map<String, dynamic>> chosen = {};
  String? problem;

  void search(String text) {
    debounce?.cancel();
    debounce = Timer(const Duration(milliseconds: 350), () async {
      final mine = ++request;
      final q = text.trim();
      if (q.length < 2) {
        setState(() => results = []);
        return;
      }
      try {
        final rows =
            await ChatRepository.getUsersSearch(Uri.encodeQueryComponent(q))
                as List;
        if (!mounted || mine != request) return;
        setState(() {
          problem = null;
          results = [
            for (final r in rows)
              if (!widget.exclude.contains(r['id'].toString()) &&
                  r['id'] != Api.user['id'])
                Map<String, dynamic>.from(r)
          ];
        });
      } catch (e) {
        if (mounted && mine == request) {
          setState(() => problem = Api.message(e));
        }
      }
    });
  }

  @override
  void dispose() {
    debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.title)),
        floatingActionButton: widget.many && chosen.isNotEmpty
            ? FloatingActionButton.extended(
                icon: const Icon(Icons.check),
                label: Text('Done (${chosen.length})'),
                onPressed: () => Navigator.pop(context, chosen.values.toList()),
              )
            : null,
        body: Column(children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              autofocus: true,
              onChanged: search,
              decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Search by name or username'),
            ),
          ),
          if (problem != null)
            Padding(padding: const EdgeInsets.all(12), child: Text(problem!)),
          if (widget.many && chosen.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Wrap(spacing: 6, children: [
                for (final p in chosen.values)
                  InputChip(
                      label: Text(personName(p)),
                      onDeleted: () =>
                          setState(() => chosen.remove(p['id'].toString()))),
              ]),
            ),
          Expanded(
            child: ListView(children: [
              for (final p in results)
                ListTile(
                  leading: avatar(personName(p)),
                  title: Text(personName(p)),
                  subtitle:
                      p['username'] == null ? null : Text('@${p['username']}'),
                  trailing: widget.many
                      ? Icon(chosen.containsKey(p['id'].toString())
                          ? Icons.check_circle
                          : Icons.circle_outlined)
                      : null,
                  onTap: () {
                    if (!widget.many) {
                      Navigator.pop(context, [p]);
                      return;
                    }
                    setState(() {
                      final id = p['id'].toString();
                      if (chosen.remove(id) == null) chosen[id] = p;
                    });
                  },
                ),
            ]),
          ),
        ]),
      );
}
