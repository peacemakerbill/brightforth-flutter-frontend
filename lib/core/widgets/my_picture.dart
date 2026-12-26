import 'package:material_ui/material_ui.dart';
import '../../features/messenger/presentation/widgets/people.dart';
import '../../features/social/data/repositories/social_repository.dart';
import '../network/api.dart';

/// The signed-in person's own profile picture. It is kept in one place so the top bar,
/// the Profile tab and the status row all show the same picture and change together.
class MyPicture {
  static final ValueNotifier<Object?> url = ValueNotifier<Object?>(null);
  static String? _owner;

  /// The cover picture on your profile.
  static final ValueNotifier<Object?> cover = ValueNotifier<Object?>(null);

  /// Reads the picture from the public profile. Safe to call again after the person signs in as someone else.
  static Future<void> load() async {
    final id = Api.user['id']?.toString();
    if (id == null) return;
    if (_owner != id) {
      _owner = id;
      url.value = Api.user['profilePictureUrl'];
      cover.value = null;
    }
    try {
      final d = await SocialRepository.getProfilesById(id);
      final profile = d is Map ? d['profile'] : null;
      if (profile is Map && _owner == id) {
        url.value = profile['avatarUrl'];
        cover.value = profile['coverUrl'];
      }
    } catch (_) {
      // The letter on a colour stands in until the picture can be read.
    }
  }

  /// Called when the person changes their picture, or when their profile was just read.
  static void set(Object? stored) => url.value = stored;
}

/// The name to show for the signed-in person.
String myDisplayName() {
  final n = (Api.user['name'] ?? '').toString().trim();
  return n.isNotEmpty ? n : personName(Api.user);
}

/// The signed-in person's own picture, round, or their first letter when they have not added one.
class MyAvatar extends StatelessWidget {
  const MyAvatar({super.key, this.radius = 16});
  final double radius;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Object?>(
        valueListenable: MyPicture.url,
        builder: (context, stored, _) =>
            avatar(myDisplayName(), radius: radius, url: stored),
      );
}
