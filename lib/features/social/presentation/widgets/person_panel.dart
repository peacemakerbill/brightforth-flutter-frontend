// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import '../../../../core/ui/live_refresh.dart';
import 'package:material_ui/material_ui.dart';
import '../../../../core/network/api.dart';
import '../../../../core/network/media.dart';
import '../../../../core/ui/ui.dart';
import '../../../auth/data/repositories/auth_repository.dart';
import '../../../messenger/presentation/screens/chats.dart'
    show openPrivateChat;
import '../../data/repositories/social_repository.dart';
import '../screens/profile.dart' show openProfile;
import 'post_card.dart';
import 'profile_parts.dart';
import 'story_or_profile.dart';

/// A person's page in a small floating panel: cover and picture, name and username, the numbers, and the contact
/// details they have chosen to show. Buttons follow them, message them or open the full profile. [name] is the title
/// while the rest loads.
///
/// Someone with a story up is first asked about: their story or their profile.
Future<void> showPerson(BuildContext context, String userId,
    {String? name}) async {
  final story = await storyOf(userId);
  if (!context.mounted) return;
  if (story != null) {
    final choice = await askStoryOr(
        context, story, Icons.person_outline, 'View profile');
    if (choice == null || !context.mounted) return;
    if (choice == 'story') return openStory(context, story);
  }
  final shown = (name ?? '').trim();
  return showPanel<void>(context,
      title: shown.isEmpty ? 'Profile' : shown,
      icon: Icons.person_outline,
      maxWidth: 460,
      builder: (c) => _PersonPanel(
          userId: userId,
          onOpen: () {
            Navigator.pop(c);
            if (context.mounted) openProfile(context, userId);
          },
          onMessage: () {
            Navigator.pop(c);
            if (context.mounted) openPrivateChat(context, userId);
          }));
}

class _PersonPanel extends StatefulWidget {
  const _PersonPanel(
      {required this.userId, required this.onOpen, required this.onMessage});
  final String userId;
  final VoidCallback onOpen, onMessage;

  @override
  State<_PersonPanel> createState() => _PersonPanelState();
}

class _PersonPanelState extends State<_PersonPanel> with LiveRefresh {
  @override
  Duration get liveEvery => const Duration(seconds: 20);

  @override
  Future<void> liveReload() => load();

  Map<String, dynamic>? data;
  Map<String, dynamic> contact = const {};
  bool following = false;
  bool busy = false;
  String? problem;

  bool get mine => widget.userId == myId;

  Map<String, dynamic> get profile =>
      Map<String, dynamic>.from((data?['profile'] as Map?) ?? const {});

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final d = Map<String, dynamic>.from(
          await SocialRepository.getProfilesById(widget.userId) as Map);
      var details = <String, dynamic>{};
      try {
        details = Map<String, dynamic>.from(
            await AuthRepository.getPerson(widget.userId) as Map);
      } catch (_) {
        // The panel is still useful without the contact details.
      }
      var isFollowing = false;
      if (!mine) {
        try {
          final s = await SocialRepository.getFollowsStatus(widget.userId);
          isFollowing = s is Map && s['following'] == true;
        } catch (_) {
          // The button then starts as Follow.
        }
      }
      if (!mounted) return;
      setState(() {
        data = d;
        contact = details;
        following = isFollowing;
        problem = null;
      });
    } catch (e) {
      if (mounted) setState(() => problem = Api.message(e));
    }
  }

  Future<void> toggle() async {
    if (busy) return;
    setState(() => busy = true);
    await attempt(context, () async {
      await setFollowing(widget.userId, !following);
      await load();
    });
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
    if (d == null) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: 36),
        child: problem == null
            ? Center(child: BrandSpinner())
            : EmptyState(problem!, icon: Icons.cloud_off_outlined),
      );
    }
    final p = profile;
    final name = (d['name'] ?? 'Member').toString();
    final handle = (contact['username'] ?? d['username'] ?? '').toString();
    final headline = (p['headline'] ?? '').toString();
    final bio = (p['bio'] ?? '').toString();
    final cover = Media.avatar(p['coverUrl']);
    const face = 76.0;
    const ring = face + 10;
    final plain = ColoredBox(color: tint);
    final chips = contactChipsFor(contact);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SizedBox(
        height: 186,
        child: Stack(children: [
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: 120,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: cover == null
                  ? plain
                  : Image.network(cover,
                      fit: BoxFit.cover, errorBuilder: (_, __, ___) => plain),
            ),
          ),
          Positioned(
            left: 14,
            top: 120 - ring / 2,
            child: Container(
              padding: EdgeInsets.all(3),
              decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: surface,
                  border: Border.all(color: accent, width: 2)),
              child: Initial(name, size: face, url: p['avatarUrl']),
            ),
          ),
          Positioned(
            left: 14 + ring + 8,
            right: 0,
            top: 122,
            bottom: 0,
            child: Center(
              child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    ProfileStat(label: 'Posts', value: d['posts']),
                    ProfileStat(label: 'Followers', value: d['followers']),
                    ProfileStat(label: 'Following', value: d['following']),
                  ]),
            ),
          ),
        ]),
      ),
      SizedBox(height: 8),
      Text(name,
          style: TextStyle(
              fontSize: 19, fontWeight: FontWeight.w800, color: strong)),
      if (handle.isNotEmpty)
        Text('@$handle', style: TextStyle(color: inkMuted)),
      if (headline.isNotEmpty)
        Padding(
            padding: EdgeInsets.only(top: 4),
            child: Text(headline,
                style: TextStyle(fontWeight: FontWeight.w600, color: strong))),
      if (bio.isNotEmpty)
        Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text(bio, maxLines: 4, overflow: TextOverflow.ellipsis)),
      if (chips.isNotEmpty)
        Padding(
            padding: EdgeInsets.only(top: 12),
            child: Wrap(spacing: 8, runSpacing: 8, children: chips)),
      SizedBox(height: 18),
      if (!mine)
        Row(children: [
          Expanded(
              child: following
                  ? OutlinedButton(
                      onPressed: busy ? null : toggle, child: Text('Following'))
                  : FilledButton(
                      onPressed: busy ? null : toggle, child: Text('Follow'))),
          SizedBox(width: 10),
          Expanded(
              child: OutlinedButton(
                  onPressed: widget.onMessage, child: Text('Message'))),
        ]),
      if (!mine) SizedBox(height: 10),
      OutlinedButton(
          onPressed: widget.onOpen, child: Text('Open full profile')),
    ]);
  }
}
