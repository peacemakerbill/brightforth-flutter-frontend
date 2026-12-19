// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'package:material_ui/material_ui.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/ui.dart';
import '../../data/repositories/chat_repository.dart';
import 'people.dart';

const _most = 10;

/// Lets the person pick up to ten chats and sends a copy of [message] to each.
Future<void> forwardMessage(
    BuildContext context, Map<String, dynamic> message) async {
  final n = await showPanel<int>(context,
      title: 'Forward message',
      subtitle: 'Choose up to $_most chats to send a copy to.',
      icon: Icons.shortcut,
      maxWidth: 460,
      builder: (c) => _ForwardForm(message: message));
  if (n != null && context.mounted) {
    toast(context,
        n == 1 ? 'Message forwarded' : 'Message forwarded to $n chats');
  }
}

class _ForwardForm extends StatefulWidget {
  const _ForwardForm({required this.message});
  final Map<String, dynamic> message;

  @override
  State<_ForwardForm> createState() => _ForwardFormState();
}

class _ForwardFormState extends State<_ForwardForm> {
  List<Map<String, dynamic>>? chats;
  String? problem;
  String query = '';
  final Set<String> chosen = {};
  bool busy = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final rows = await ChatRepository.getChats() as List;
      final list = [for (final r in rows) Map<String, dynamic>.from(r as Map)];
      list.sort((a, b) => (b['lastMessageAt'] ?? '')
          .toString()
          .compareTo((a['lastMessageAt'] ?? '').toString()));
      if (mounted) setState(() => chats = list);
    } catch (e) {
      if (mounted) setState(() => problem = Api.message(e));
    }
  }

  bool isGroup(Map<String, dynamic> c) => c['chatType'] == 'GROUP';

  String title(Map<String, dynamic> c) => isGroup(c)
      ? (c['groupName'] ?? 'Group').toString()
      : personName(c['otherUser']);

  Object? photo(Map<String, dynamic> c) {
    if (isGroup(c)) return c['groupPhotoUrl'];
    final o = c['otherUser'];
    return o is Map ? o['profilePictureUrl'] : null;
  }

  Future<void> send() async {
    setState(() => busy = true);
    try {
      await ChatRepository.postMessagesForward(
          widget.message['id'], {'chatIds': chosen.toList()});
      if (mounted) Navigator.pop(context, chosen.length);
    } catch (e) {
      if (mounted) {
        setState(() => busy = false);
        toast(context, Api.message(e));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final all = chats;
    final q = query.trim().toLowerCase();
    final shown = all == null
        ? <Map<String, dynamic>>[]
        : [
            for (final c in all)
              if (q.isEmpty || title(c).toLowerCase().contains(q)) c,
          ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TextField(
        onChanged: (v) => setState(() => query = v),
        decoration: InputDecoration(
            hintText: 'Search your chats',
            prefixIcon: Icon(Icons.search, size: 20),
            isDense: true),
      ),
      SizedBox(height: 10),
      SizedBox(
        height: 300,
        child: all == null
            ? Center(
                child: problem == null
                    ? BrandSpinner()
                    : Text(problem!, textAlign: TextAlign.center))
            : shown.isEmpty
                ? Center(
                    child: Text(
                        q.isEmpty
                            ? 'You have no chats yet.'
                            : 'No chat matches.',
                        style: TextStyle(color: inkMuted)))
                : ListView.builder(
                    itemCount: shown.length,
                    itemBuilder: (context, i) {
                      final c = shown[i];
                      final id = c['id'].toString();
                      final on = chosen.contains(id);
                      final name = title(c);
                      return InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => setState(() {
                          if (on) {
                            chosen.remove(id);
                          } else if (chosen.length >= _most) {
                            toast(context, 'You can pick up to $_most chats');
                          } else {
                            chosen.add(id);
                          }
                        }),
                        child: Padding(
                          padding:
                              EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                          child: Row(children: [
                            avatar(name,
                                group: isGroup(c), radius: 22, url: photo(c)),
                            SizedBox(width: 12),
                            Expanded(
                              child: Text(name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w600,
                                      color: strong)),
                            ),
                            Icon(
                                on
                                    ? Icons.check_circle
                                    : Icons.radio_button_unchecked,
                                color: on ? accent : inkLine),
                          ]),
                        ),
                      );
                    },
                  ),
      ),
      SizedBox(height: 12),
      PanelActions(
          confirm: chosen.isEmpty ? 'Forward' : 'Forward to ${chosen.length}',
          busy: busy,
          onConfirm: chosen.isEmpty || busy ? null : send),
    ]);
  }
}
