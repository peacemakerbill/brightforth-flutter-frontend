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

/// "@username", with the email address added when that is what the search matched.
String? personLine(Map p, String query) {
  final user = (p['username'] ?? '').toString();
  final email = (p['email'] ?? '').toString();
  final q = query.trim().toLowerCase();
  final byMail =
      email.isNotEmpty && q.length >= 2 && email.toLowerCase().startsWith(q);
  final parts = [if (user.isNotEmpty) '@$user', if (byMail) email];
  return parts.isEmpty ? null : parts.join(', ');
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

/// Search for people by name, username or email in a floating panel in the middle of the screen.
/// Returns the chosen people, or null when the panel is closed.
Future<List<Map<String, dynamic>>?> pickPeople(BuildContext context,
        {required String title,
        bool many = false,
        Set<String> exclude = const {}}) =>
    showPanel<List<Map<String, dynamic>>>(context,
        title: title,
        subtitle: many
            ? 'Search, then tap people to add them.'
            : 'Search by name, username or email.',
        icon: Icons.person_search_outlined,
        maxWidth: 440,
        builder: (c) => _PeoplePicker(
            many: many,
            exclude: exclude,
            onDone: (rows) => Navigator.pop(c, rows)));

class _PeoplePicker extends StatefulWidget {
  const _PeoplePicker(
      {required this.many, required this.exclude, required this.onDone});
  final bool many;
  final Set<String> exclude;
  final void Function(List<Map<String, dynamic>> chosen) onDone;
  @override
  State<_PeoplePicker> createState() => _PeoplePickerState();
}

class _PeoplePickerState extends State<_PeoplePicker> {
  Timer? debounce;
  int request = 0;
  String query = '';
  bool searching = false;
  List<Map<String, dynamic>> results = [];
  final Map<String, Map<String, dynamic>> chosen = {};
  String? problem;
  List<Map<String, dynamic>> directory = [];

  @override
  void initState() {
    super.initState();
    loadDirectory();
  }

  /// The people the list starts with, before anything is typed.
  Future<void> loadDirectory() async {
    setState(() => searching = true);
    try {
      final rows = await ChatRepository.getUsers() as List;
      if (!mounted) return;
      directory = [
        for (final r in rows)
          if (r is Map &&
              !widget.exclude.contains(r['id'].toString()) &&
              r['id'] != Api.user['id'])
            Map<String, dynamic>.from(r)
      ];
      setState(() {
        searching = false;
        if (query.isEmpty) results = directory;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        searching = false;
        problem = Api.message(e);
      });
    }
  }

  void search(String text) {
    debounce?.cancel();
    final q = text.trim();
    request++;
    if (q.isEmpty) {
      setState(() {
        query = q;
        results = directory;
        searching = false;
        problem = null;
      });
      return;
    }
    setState(() {
      query = q;
      results = [
        for (final r in directory)
          if (matchesSearch(r, q)) r
      ];
    });
    debounce = Timer(const Duration(milliseconds: 300), () async {
      final mine = ++request;
      if (mounted) setState(() => searching = true);
      try {
        final rows =
            await ChatRepository.getUsersSearch(Uri.encodeQueryComponent(q))
                as List;
        if (!mounted || mine != request) return;
        setState(() {
          problem = null;
          searching = false;
          results = [
            for (final r in rows)
              if (!widget.exclude.contains(r['id'].toString()) &&
                  r['id'] != Api.user['id'])
                Map<String, dynamic>.from(r)
          ];
        });
      } catch (e) {
        if (mounted && mine == request) {
          setState(() {
            searching = false;
            problem = Api.message(e);
          });
        }
      }
    });
  }

  @override
  void dispose() {
    debounce?.cancel();
    super.dispose();
  }

  void pick(Map<String, dynamic> p) {
    if (!widget.many) {
      widget.onDone([p]);
      return;
    }
    setState(() {
      final id = p['id'].toString();
      if (chosen.remove(id) == null) chosen[id] = p;
    });
  }

  Widget message(IconData icon, String text) => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 34, color: inkMuted),
          const SizedBox(height: 10),
          Text(text,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14.5, height: 1.4, color: inkMuted)),
        ]),
      );

  Widget list() {
    if (problem != null) return message(Icons.error_outline, problem!);
    if (searching && results.isEmpty)
      return const Center(child: CircularProgressIndicator());
    if (results.isEmpty)
      return message(Icons.person_off_outlined,
          query.isEmpty ? 'There is no one to show yet.' : 'No one found for "$query".');
    return ListView(children: [
      for (final p in results)
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
          leading: avatar(personName(p), url: p['profilePictureUrl']),
          title: Text(personName(p),
              style: TextStyle(fontWeight: FontWeight.w600, color: strong)),
          subtitle:
              personLine(p, query) == null ? null : Text(personLine(p, query)!),
          trailing: widget.many
              ? Icon(
                  chosen.containsKey(p['id'].toString())
                      ? Icons.check_circle
                      : Icons.circle_outlined,
                  color: chosen.containsKey(p['id'].toString())
                      ? accent
                      : inkMuted)
              : null,
          onTap: () => pick(p),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TextField(
          autofocus: true,
          onChanged: search,
          decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Search by name, username or email'),
        ),
        if (widget.many && chosen.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Wrap(spacing: 6, runSpacing: 6, children: [
              for (final p in chosen.values)
                InputChip(
                    avatar: avatar(personName(p),
                        radius: 12, url: p['profilePictureUrl']),
                    label: Text(personName(p)),
                    onDeleted: () =>
                        setState(() => chosen.remove(p['id'].toString()))),
            ]),
          ),
        const SizedBox(height: 10),
        SizedBox(height: 300, child: list()),
        if (widget.many) ...[
          const SizedBox(height: 12),
          PanelActions(
              onConfirm: chosen.isEmpty
                  ? null
                  : () => widget.onDone(chosen.values.toList()),
              confirm: chosen.isEmpty ? 'Add' : 'Add ${chosen.length}'),
        ],
      ]);
}
