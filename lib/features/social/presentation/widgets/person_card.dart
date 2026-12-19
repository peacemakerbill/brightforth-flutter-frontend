// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'package:material_ui/material_ui.dart';
import '../../../../core/network/media.dart';
import '../../../../core/ui/ui.dart';
import 'post_card.dart';
import 'profile_parts.dart' show compact;

double _between(double v, double low, double high) =>
    v < low ? low : (v > high ? high : v);

/// A square card for one person: their cover picture, profile picture, name and username, and a follow button.
/// Tapping the picture opens a small floating profile. Tapping anywhere else opens the full profile.
class PersonCard extends StatelessWidget {
  const PersonCard({
    super.key,
    required this.person,
    required this.size,
    required this.following,
    required this.onFollow,
    required this.onOpen,
    required this.onPicture,
    this.followsYou = false,
  });
  final Map<String, dynamic> person;
  final double size;
  final bool following, followsYou;
  final VoidCallback onFollow, onOpen, onPicture;

  @override
  Widget build(BuildContext context) {
    final name = (person['name'] ?? 'Member').toString();
    final handle = (person['username'] ?? '').toString();
    final place = (person['place'] ?? '').toString();
    final followers = person['followers'];
    final cover = Media.avatar(person['coverUrl']);
    final coverHeight = size * 0.30;
    final face = _between(size * 0.30, 44, 62);
    final ring = face + 6;
    final roomy = size >= 185;
    final plain = DecoratedBox(
        decoration: BoxDecoration(
            gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
          accent.withValues(alpha: 0.75),
          accent.withValues(alpha: 0.30),
        ])));
    final label =
        following ? 'Following' : (followsYou ? 'Follow back' : 'Follow');
    return SizedBox(
      width: size,
      height: size,
      child: Material(
        color: surface,
        shape: softShape(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpen,
          child: Stack(children: [
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: coverHeight,
              child: cover == null
                  ? plain
                  : Image.network(cover,
                      fit: BoxFit.cover, errorBuilder: (_, __, ___) => plain),
            ),
            if (place.isNotEmpty)
              Positioned(
                left: 8,
                top: 8,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: size - 16),
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(20)),
                    child: Text(place,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: Colors.white, fontSize: 11)),
                  ),
                ),
              ),
            Positioned(
              left: 0,
              right: 0,
              top: coverHeight - ring / 2,
              child: Center(
                child: GestureDetector(
                  onTap: onPicture,
                  child: Container(
                    padding: EdgeInsets.all(3),
                    decoration:
                        BoxDecoration(shape: BoxShape.circle, color: surface),
                    child: Initial(name, size: face, url: person['avatarUrl']),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 8,
              right: 8,
              top: coverHeight + ring / 2 + 3,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 14.5,
                        height: 1.2,
                        fontWeight: FontWeight.w700,
                        color: strong)),
                if (handle.isNotEmpty)
                  Text('@$handle',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 12.5, height: 1.2, color: inkMuted)),
                if (roomy && followers is num)
                  Padding(
                    padding: EdgeInsets.only(top: 3),
                    child: Text(
                        followers == 1
                            ? '1 follower'
                            : '${compact(followers)} followers',
                        style: TextStyle(fontSize: 12, color: inkMuted)),
                  ),
              ]),
            ),
            Positioned(
              left: 10,
              right: 10,
              bottom: 10,
              height: 30,
              child: Material(
                color: following ? Colors.transparent : mineBubble,
                shape: StadiumBorder(
                    side: following
                        ? BorderSide(color: inkLine)
                        : BorderSide.none),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onFollow,
                  child: Center(
                    child: Text(label,
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: following ? strong : Colors.white)),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
