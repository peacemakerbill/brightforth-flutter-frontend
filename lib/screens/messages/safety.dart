import 'package:material_ui/material_ui.dart';
import '../../api.dart';
import '../../ui.dart';
import 'people.dart';

Future<void> report(BuildContext context, String kind, String targetId) async {
  final v = await ask(context, 'Report', ['What is wrong?']);
  if (v == null || v[0].isEmpty || !context.mounted) return;
  await attempt(context, () async {
    await Api.post('$messenger/reports',
        {'kind': kind, 'targetId': targetId, 'reason': v[0]});
    if (context.mounted) toast(context, 'Thank you. A moderator will look at it.');
  });
}

/// The menu on a private chat: block or unblock the other person, or report them.
class ChatSafetyMenu extends StatelessWidget {
  const ChatSafetyMenu({super.key, required this.chatId});
  final String chatId;

  Future<void> run(BuildContext context, String action) =>
      attempt(context, () async {
        final info = await Api.get('$messenger/blocks/chat/$chatId');
        final other = info['otherUserId'].toString();
        if (!context.mounted) return;
        if (action == 'report') return report(context, 'USER', other);
        if (info['blocked'] == true) {
          await Api.delete('$messenger/blocks/$other');
          if (context.mounted) toast(context, 'Unblocked');
        } else {
          await Api.put('$messenger/blocks/$other', {});
          if (context.mounted) {
            toast(context, 'Blocked. You will not be able to reach each other.');
          }
        }
      });

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
        tooltip: 'Safety',
        onSelected: (v) => run(context, v),
        itemBuilder: (_) => const [
          PopupMenuItem(value: 'block', child: Text('Block or unblock')),
          PopupMenuItem(value: 'report', child: Text('Report this person')),
        ],
      );
}

class BlockedScreen extends StatelessWidget {
  const BlockedScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Blocked people')),
        body: Loader(
          empty: 'You have not blocked anyone',
          load: () async {
            final ids = await Api.get('$messenger/blocks') as List;
            return [
              for (final id in ids)
                {'id': id, 'person': await Api.get('$messenger/users/$id')}
            ];
          },
          item: (c, x, reload) => Card(
            child: ListTile(
              leading: avatar(personName(x['person'])),
              title: Text(personName(x['person'])),
              trailing: TextButton(
                  onPressed: () => attempt(c, () async {
                        await Api.delete('$messenger/blocks/${x['id']}');
                        reload();
                      }),
                  child: const Text('Unblock')),
            ),
          ),
        ),
      );
}

class ReportsScreen extends StatelessWidget {
  const ReportsScreen({super.key});

  Future<void> decide(BuildContext context, dynamic id, String action,
          VoidCallback reload) =>
      attempt(context, () async {
        await Api.post('$messenger/moderation/reports/$id', {'action': action});
        reload();
      });

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Reports')),
        body: Loader(
          empty: 'No open reports',
          load: () async => await Api.get('$messenger/moderation/reports') as List,
          item: (c, x, reload) => Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(x['kind'].toString(),
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                Text(x['reason'].toString()),
                if (x['snapshot'] != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(x['snapshot'].toString(),
                        style: const TextStyle(fontStyle: FontStyle.italic)),
                  ),
                const SizedBox(height: 8),
                Wrap(spacing: 8, children: [
                  OutlinedButton(
                      onPressed: () => decide(c, x['id'], 'DISMISS', reload),
                      child: const Text('Dismiss')),
                  if (x['kind'] != 'USER')
                    FilledButton(
                        onPressed: () => decide(c, x['id'], 'REMOVE', reload),
                        child: const Text('Remove it')),
                ]),
              ]),
            ),
          ),
        ),
      );
}
