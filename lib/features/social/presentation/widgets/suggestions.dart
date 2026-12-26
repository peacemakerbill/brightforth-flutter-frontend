// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'package:material_ui/material_ui.dart';
import '../../../../core/intents.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/ui.dart';
import '../../../../core/widgets/my_picture.dart';
import '../../data/repositories/social_repository.dart';
import '../screens/profile.dart';
import 'post_card.dart';

/// The column beside the feed on a wide window: who you are, and people you could follow.
class Suggestions extends StatefulWidget {
  const Suggestions({super.key});
  @override
  State<Suggestions> createState() => _SuggestionsState();
}

class _SuggestionsState extends State<Suggestions> {
  List<Map<String, dynamic>> people = [];
  final Set<String> followed = {};

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final already = {
        for (final id
            in await SocialRepository.getFollowsMeFollowing() as List)
          '$id'
      };
      final rows =
          await SocialRepository.getPeopleSuggested(limit: 30) as List;
      if (!mounted) return;
      setState(() => people = [
            for (final r in rows)
              if (!already.contains('${(r as Map)['id']}') &&
                  '${r['id']}' != '${Api.user['id']}')
                asMap(r)
          ].take(5).toList());
    } catch (_) {
      // The column is a bonus.
    }
  }

  Future<void> follow(String id) => attempt(context, () async {
        await SocialRepository.putFollowsById(id);
        if (mounted) setState(() => followed.add(id));
      });

  Widget person(Map<String, dynamic> p) {
    final id = '${p['id']}';
    final name = '${p['name'] ?? 'Member'}';
    final handle = '${p['username'] ?? ''}';
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 6),
      child: Row(children: [
        Initial(name, size: 36, url: p['avatarUrl']),
        SizedBox(width: 10),
        Expanded(
          child: InkWell(
            onTap: () => openProfile(context, id),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: strong)),
              if (handle.isNotEmpty)
                Text('@$handle',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: inkMuted)),
            ]),
          ),
        ),
        followed.contains(id)
            ? Text('Following',
                style: TextStyle(fontSize: 12.5, color: inkMuted))
            : TextButton(
                onPressed: () => follow(id),
                child: Text('Follow',
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: accent))),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        InkWell(
          onTap: () => openTab.value = 'Profile',
          child: Row(children: [
            const MyAvatar(radius: 24),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(myDisplayName(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontWeight: FontWeight.w700, color: strong)),
                    Text('View your profile',
                        style: TextStyle(fontSize: 12.5, color: inkMuted)),
                  ]),
            ),
          ]),
        ),
        if (people.isNotEmpty) ...[
          SizedBox(height: 22),
          Row(children: [
            Expanded(
                child: Text('Suggested for you',
                    style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: inkMuted))),
            TextButton(
                onPressed: () => openTab.value = 'Social',
                child: Text('See all',
                    style: TextStyle(fontSize: 12.5, color: strong))),
          ]),
          for (final p in people) person(p),
        ],
      ]);
}
