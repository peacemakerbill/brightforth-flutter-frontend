// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import '../../../../core/ui/live_refresh.dart';
import '../../../../core/network/media.dart';
import 'person_panel.dart';
import 'package:material_ui/material_ui.dart';
import '../../../../core/compress/compressor.dart';
import '../../../../core/intents.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/soft_card.dart';
import '../../../../core/ui/ui.dart';
import '../../../../core/widgets/my_picture.dart';
import '../../../funding/data/repositories/campaign_repository.dart';
import '../../../funding/presentation/screens/campaign_detail.dart';
import '../../../funding/presentation/widgets/campaign_parts.dart';
import '../../data/repositories/social_repository.dart';
import '../screens/profile.dart';
import 'post_card.dart';

/// A titled box in a side column.
class SideCard extends StatelessWidget {
  const SideCard(
      {super.key, this.title, this.more, this.onMore, required this.children});
  final String? title;
  final String? more;
  final VoidCallback? onMore;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
        margin: EdgeInsets.only(bottom: 12),
        padding: EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: softCard(),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (title != null)
            Padding(
              padding: EdgeInsets.only(bottom: 6),
              child: Row(children: [
                Expanded(
                    child: Text(title!,
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: strong))),
                if (more != null)
                  InkWell(
                      onTap: onMore,
                      child: Padding(
                          padding: EdgeInsets.all(4),
                          child: Text(more!,
                              style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: accent)))),
              ]),
            ),
          ...children,
        ]),
      );
}

/// Who you are, leading to your profile.
class MeCard extends StatelessWidget {
  const MeCard({super.key});

  @override
  Widget build(BuildContext context) => Container(
        margin: EdgeInsets.only(bottom: 12),
        clipBehavior: Clip.antiAlias,
        decoration: softCard(),
        child: InkWell(
          onTap: () => openTab.value = 'Profile',
          child: Stack(children: [
            ValueListenableBuilder<Object?>(
                valueListenable: MyPicture.cover,
                builder: (_, stored, __) {
                  final url = Media.avatar(stored);
                  final plain = Container(height: 78, color: tint);
                  return url == null
                      ? plain
                      : Image.network(url,
                          height: 78,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => plain);
                }),
            Padding(
              padding: EdgeInsets.fromLTRB(14, 46, 14, 14),
              child:
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  padding: EdgeInsets.all(3),
                  decoration:
                      BoxDecoration(shape: BoxShape.circle, color: surface),
                  child: GestureDetector(
                      onTap: () => showPerson(context, '${Api.user['id']}'),
                      child: const MyAvatar(radius: 28)),
                ),
                SizedBox(height: 8),
                Text(myDisplayName(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: strong)),
                Text('View your profile',
                    style: TextStyle(fontSize: 12.5, color: inkMuted)),
              ]),
            ),
          ]),
        ),
      );
}

/// The things people come here to do, one tap each.
class QuickTiles extends StatelessWidget {
  const QuickTiles({super.key, required this.onPost});
  final VoidCallback onPost;

  Widget tile(IconData icon, String label, VoidCallback onTap) => Expanded(
        child: Padding(
          padding: EdgeInsets.all(3),
          child: Material(
            color: tint,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: onTap,
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Column(children: [
                  Icon(icon, size: 22, color: accent),
                  SizedBox(height: 6),
                  Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: strong)),
                ]),
              ),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final staff = const ['ADMIN', 'FINANCE'].contains(Api.user['role']);
    return SideCard(title: 'Quick actions', children: [
      Row(children: [
        tile(Icons.edit_outlined, 'New post', onPost),
        tile(Icons.volunteer_activism_outlined, 'Fund',
            () => openTab.value = 'Fund'),
        tile(
            staff
                ? Icons.account_balance_outlined
                : Icons.account_balance_wallet_outlined,
            staff ? 'Finance' : 'Wallet',
            () => openTab.value = staff ? 'Finance' : 'Wallet'),
      ]),
      Row(children: [
        tile(Icons.chat_bubble_outline, 'Messages',
            () => openTab.value = 'Messages'),
        tile(Icons.auto_awesome_outlined, 'Ask AI',
            () => openTab.value = 'AI'),
        tile(Icons.groups_outlined, 'People', () => openTab.value = 'Social'),
      ]),
      Row(children: [
        tile(Icons.compress, 'Compress a file', () => pickAndCompress(context)),
      ]),
    ]);
  }
}

/// Live campaigns that close soonest.
class ClosingSoon extends StatefulWidget {
  const ClosingSoon({super.key});
  @override
  State<ClosingSoon> createState() => _ClosingSoonState();
}

class _ClosingSoonState extends State<ClosingSoon> with LiveRefresh {
  @override
  Duration get liveEvery => const Duration(seconds: 60);

  @override
  Future<void> liveReload() => load();

  List<Map<String, dynamic>>? rows;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final list =
          await CampaignRepository.getCampaigns('?sort=ending') as List;
      if (!mounted) return;
      setState(() => rows = [for (final r in list.take(3)) asMap(r)]);
    } catch (_) {
      // The column does without it.
    }
  }

  Widget campaign(Map<String, dynamic> c) {
    final raised = (c['raised'] as num?) ?? 0;
    final target = (c['target'] as num?) ?? 0;
    final part = target > 0 ? (raised / target).clamp(0.0, 1.0).toDouble() : 0.0;
    return InkWell(
      onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) =>
                  CampaignDetailScreen(id: '${c['id']}'))).then((_) => load()),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('${c['title'] ?? 'Campaign'}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: strong)),
          SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
                value: part,
                minHeight: 6,
                color: accent,
                backgroundColor: inkLine),
          ),
          SizedBox(height: 4),
          Text('${shortMoney(raised)} of ${shortMoney(target)}',
              style: TextStyle(fontSize: 12, color: inkMuted)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = rows;
    if (list == null) return SizedBox.shrink();
    return SideCard(
        title: 'Closing soon',
        more: 'See all',
        onMore: () => openTab.value = 'Fund',
        children: [
          if (list.isEmpty)
            Text('No campaign is running right now.',
                style: TextStyle(fontSize: 13, color: inkMuted)),
          for (final c in list) campaign(c),
        ]);
  }
}

/// People on Brightforth, the ones you do not follow yet first.
class Suggestions extends StatefulWidget {
  const Suggestions({super.key});
  @override
  State<Suggestions> createState() => _SuggestionsState();
}

class _SuggestionsState extends State<Suggestions> with LiveRefresh {
  @override
  Duration get liveEvery => const Duration(seconds: 45);

  @override
  Future<void> liveReload() => load();

  List<Map<String, dynamic>>? people;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final rows =
          await SocialRepository.getPeopleSuggested(limit: 30) as List;
      if (!mounted) return;
      final all = [
        for (final r in rows)
          if ('${(r as Map)['id']}' != '${Api.user['id']}') asMap(r)
      ];
      setState(() => people = [
            ...all.where((p) => p['following'] != true),
            ...all.where((p) => p['following'] == true),
          ].take(6).toList());
    } catch (_) {
      // The column does without it.
    }
  }

  Future<void> follow(Map<String, dynamic> p) => attempt(context, () async {
        await SocialRepository.putFollowsById('${p['id']}');
        if (mounted) setState(() => p['following'] = true);
      });

  Widget person(Map<String, dynamic> p) {
    final id = '${p['id']}';
    final name = '${p['name'] ?? 'Member'}';
    final handle = '${p['username'] ?? ''}';
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 6),
      child: Row(children: [
        GestureDetector(
            onTap: () => showPerson(context, id, name: name),
            child: Initial(name, size: 36, url: p['avatarUrl'])),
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
        p['following'] == true
            ? Text('Following',
                style: TextStyle(fontSize: 12.5, color: inkMuted))
            : TextButton(
                onPressed: () => follow(p),
                child: Text('Follow',
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: accent))),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = people;
    if (list == null || list.isEmpty) return SizedBox.shrink();
    return SideCard(
        title: 'People on Brightforth',
        more: 'See all',
        onMore: () => openTab.value = 'Social',
        children: [for (final p in list) person(p)]);
  }
}
