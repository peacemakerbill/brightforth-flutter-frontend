import 'package:material_ui/material_ui.dart';
import '../screens/profile.dart' show openProfile;
import 'story_or_profile.dart';

/// Opens a person's profile beside the menu. Someone with a story up is first asked about: their story or their
/// profile.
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
  await openProfile(context, userId);
}
