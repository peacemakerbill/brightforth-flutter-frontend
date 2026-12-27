import 'package:material_ui/material_ui.dart';
import '../../../../core/network/media.dart';
import '../../../../core/ui/ui.dart';
import '../../../../core/widgets/my_picture.dart';
import '../../../messenger/data/repositories/status_repository.dart';
import '../../../messenger/presentation/screens/statuses.dart';
import '../../../messenger/presentation/widgets/people.dart';
import 'profile_parts.dart' show myId;

/// The stories someone has up now.
class Story {
  const Story(this.name, this.items, this.photo);
  final String name;
  final List<Map<String, dynamic>> items;
  final Object? photo;
}

List<Map<String, dynamic>> _maps(dynamic rows) => [
      for (final r in (rows is List ? rows : const []))
        Map<String, dynamic>.from(r as Map)
    ];

/// What [userId] has up that you are allowed to see, or null. It never holds a tap up for long.
Future<Story?> storyOf(String userId) async {
  try {
    if (userId == myId) {
      final mine = _maps(await StatusRepository.getStatusMine()
          .timeout(const Duration(seconds: 3)));
      return mine.isEmpty
          ? null
          : Story(myDisplayName(), mine, MyPicture.url.value);
    }
    final feed = _maps(await StatusRepository.getStatusFeed()
        .timeout(const Duration(seconds: 3)));
    for (final g in feed) {
      final user = g['user'];
      if (user is! Map || '${user['id']}' != userId) continue;
      final items = _maps(g['statuses']);
      return items.isEmpty
          ? null
          : Story(personName(user), items, user['profilePictureUrl']);
    }
  } catch (_) {
    // The profile can still be shown.
  }
  return null;
}

Future<void> openStory(BuildContext context, Story story) => Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(
        builder: (_) => StatusViewer(
            title: story.name, items: story.items, photo: story.photo)));

/// Asks which to see: the story or [other]. Returns 'story', 'other', or null when closed.
Future<String?> askStoryOr(
        BuildContext context, Story story, IconData icon, String other) =>
    showPanel<String>(context,
        title: story.name,
        icon: Icons.person_outline,
        maxWidth: 360,
        builder: (c) => Column(mainAxisSize: MainAxisSize.min, children: [
              ListTile(
                  leading: Icon(Icons.amp_stories_outlined, color: strong),
                  title: Text('View story', style: TextStyle(color: strong)),
                  onTap: () => Navigator.pop(c, 'story')),
              ListTile(
                  leading: Icon(icon, color: strong),
                  title: Text(other, style: TextStyle(color: strong)),
                  onTap: () => Navigator.pop(c, 'other')),
            ]));

/// The picture on a profile page: the story when there is one, or the picture at full size.
Future<void> viewFace(
    BuildContext context, String userId, Object? stored) async {
  final story = await storyOf(userId);
  if (!context.mounted) return;
  final url = Media.avatar(stored);
  if (story != null) {
    final choice = url == null
        ? 'story'
        : await askStoryOr(
            context, story, Icons.image_outlined, 'View picture');
    if (choice == null || !context.mounted) return;
    if (choice == 'story') return openStory(context, story);
  }
  if (url == null) return;
  await showDialog<void>(
      context: context,
      builder: (c) => Dialog(
            clipBehavior: Clip.antiAlias,
            child: ConstrainedBox(
              constraints:
                  const BoxConstraints(maxWidth: 520, maxHeight: 520),
              child: InteractiveViewer(child: Image.network(url)),
            ),
          ));
}
