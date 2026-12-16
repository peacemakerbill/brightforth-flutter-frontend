import 'package:material_ui/material_ui.dart';
import '../api.dart';
import '../ui.dart';
import 'messages/chats.dart';

class FeedScreen extends StatelessWidget {
  const FeedScreen({super.key});

  Future<void> comments(BuildContext context, String id) async {
    await attempt(context, () async {
      final rows = await Api.get('$social/posts/$id/comments') as List;
      if (!context.mounted) return;
      final add = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Comments'),
          content: SizedBox(
            width: 400,
            child: ListView(shrinkWrap: true, children: [
              for (final r in rows) ListTile(title: Text(r['text'].toString())),
              if (rows.isEmpty) const Text('No comments yet'),
            ]),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(c), child: const Text('Close')),
            FilledButton(
                onPressed: () => Navigator.pop(c, true),
                child: const Text('Add')),
          ],
        ),
      );
      if (add != true || !context.mounted) return;
      final v = await ask(context, 'Add a comment', ['Comment']);
      if (v == null || v[0].isEmpty) return;
      await Api.post('$social/posts/$id/comments', {'text': v[0]});
    });
  }

  @override
  Widget build(BuildContext context) => Loader(
        load: () async => await Api.get('$social/feed') as List,
        empty: 'No posts yet. Share your work.',
        header: (reload) => Align(
          alignment: Alignment.centerRight,
          child: FilledButton.icon(
            icon: const Icon(Icons.add),
            label: const Text('New post'),
            onPressed: () async {
              final v =
                  await ask(context, 'New post', ['What are you working on?']);
              if (v == null || v[0].isEmpty || !context.mounted) return;
              await attempt(context, () async {
                await Api.post('$social/posts', {'text': v[0]});
                reload();
              });
            },
          ),
        ),
        item: (c, p, reload) => Card(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ListTile(title: Text(p['text'].toString())),
            OverflowBar(children: [
              TextButton.icon(
                icon: Icon(p['liked'] == true
                    ? Icons.favorite
                    : Icons.favorite_border),
                label: Text('${p['likes']}'),
                onPressed: () => attempt(c, () async {
                  final url = '$social/posts/${p['id']}/like';
                  p['liked'] == true
                      ? await Api.delete(url)
                      : await Api.put(url);
                  reload();
                }),
              ),
              TextButton.icon(
                icon: const Icon(Icons.mode_comment_outlined),
                label: Text('${p['comments']}'),
                onPressed: () async {
                  await comments(c, p['id'].toString());
                  reload();
                },
              ),
              if (p['authorId'] != Api.user['id'])
                TextButton(
                  onPressed: () => attempt(
                      c, () => Api.put('$social/follows/${p['authorId']}')),
                  child: const Text('Follow'),
                ),
              if (p['authorId'] != Api.user['id'])
                TextButton(
                  onPressed: () => openPrivateChat(c, p['authorId'].toString()),
                  child: const Text('Message'),
                ),
            ]),
          ]),
        ),
      );
}
