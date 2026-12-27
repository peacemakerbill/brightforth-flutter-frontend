// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import '../../../../core/ui/live_refresh.dart';
import 'person_panel.dart';
import 'package:dio/dio.dart';
import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import '../../../../core/compress/compressor.dart';
import '../../../../core/editor/photo_editor.dart';
import '../../../../core/editor/status_form.dart';
import '../../../../core/editor/video_edit.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/soft_card.dart';
import '../../../../core/ui/ui.dart';
import '../../../../core/widgets/my_picture.dart';
import '../../../messenger/data/repositories/status_repository.dart';
import '../../../messenger/presentation/screens/status_composer.dart';
import '../../../messenger/presentation/screens/statuses.dart';
import '../../../messenger/presentation/widgets/people.dart';


/// The row of round pictures above the feed: your own status first, then the people you follow.
class Stories extends StatefulWidget {
  const Stories({super.key});
  @override
  State<Stories> createState() => _StoriesState();
}

class _StoriesState extends State<Stories> with LiveRefresh {
  @override
  Duration get liveEvery => const Duration(seconds: 15);

  @override
  Future<void> liveReload() => load();

  List<Map<String, dynamic>> mine = [];
  List<Map<String, dynamic>> groups = [];
  bool posting = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  static List<Map<String, dynamic>> _maps(dynamic rows) => [
        for (final r in (rows is List ? rows : const []))
          Map<String, dynamic>.from(r as Map)
      ];

  Future<void> load() async {
    try {
      final got = await Future.wait(
          [StatusRepository.getStatusMine(), StatusRepository.getStatusFeed()]);
      if (!mounted) return;
      final all = _maps(got[1]);
      setState(() {
        mine = _maps(got[0]);
        // New ones first.
        groups = [
          ...all.where((g) => ((g['unseenCount'] as num?) ?? 0) > 0),
          ...all.where((g) => ((g['unseenCount'] as num?) ?? 0) <= 0),
        ];
      });
    } catch (_) {
      // The feed works without the row.
    }
  }

  Future<void> view(String title, List<Map<String, dynamic>> items,
      {Object? photo}) async {
    if (items.isEmpty) return;
    await Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(
            builder: (_) =>
                StatusViewer(title: title, items: items, photo: photo)));
    load();
  }

  Future<void> add() async {
    final choice = await showPanel<String>(context,
        title: 'Add to your story',
        icon: Icons.add_circle_outline,
        builder: (c) => Column(mainAxisSize: MainAxisSize.min, children: [
              ListTile(
                  leading: Icon(Icons.text_fields, color: strong),
                  title: Text('Words', style: TextStyle(color: strong)),
                  onTap: () => Navigator.pop(c, 'text')),
              ListTile(
                  leading: Icon(Icons.photo_library_outlined, color: strong),
                  title: Text('Photo, video or audio',
                      style: TextStyle(color: strong)),
                  onTap: () => Navigator.pop(c, 'file')),
              ListTile(
                  leading: Icon(Icons.brush_outlined, color: strong),
                  title: Text('Design one', style: TextStyle(color: strong)),
                  subtitle: Text('Colours, drawing, words and stickers',
                      style: TextStyle(color: inkMuted)),
                  onTap: () => Navigator.pop(c, 'design')),
            ]));
    if (choice == null || !mounted) return;
    Object body;
    if (choice == 'text') {
      final v = await composeTextStatus(context);
      if (v == null) return;
      body = {'text': v.text, 'backgroundColor': v.backdropId};
    } else if (choice == 'design') {
      final made = await openPhotoEditor(context, caption: true, done: 'Post');
      if (made == null) return;
      body = pictureStatus(made);
    } else {
      final file = await openFile();
      if (file == null || !mounted) return;
      if (isEditablePicture(file.name)) {
        final bytes = await file.readAsBytes();
        if (!mounted) return;
        final made = await openPhotoEditor(context,
            source: bytes, name: file.name, caption: true, done: 'Post');
        if (made == null) return;
        return send(pictureStatus(made));
      }
      if (isEditableVideo(file.name)) {
        final most = await storySeconds();
        if (!mounted) return;
        return attempt(context, () async {
          final made = await openVideoEditor(context, file,
              caption: true, done: 'Post', mostSeconds: most);
          if (made != null) await send(pictureStatus(made));
        });
      }
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      final out = await fitForSending(context, bytes, file.name);
      if (out == null || !mounted) return;
      final caption = await askForm(
          context, 'New story', [PanelField('Caption (optional)')],
          confirm: 'Post');
      if (caption == null) return;
      body = FormData.fromMap({
        'file': MultipartFile.fromBytes(out.bytes, filename: out.name),
        if (caption[0].isNotEmpty) 'caption': caption[0],
      });
    }
    await send(body);
  }

  Future<void> send(Object body) async {
    if (!mounted) return;
    setState(() => posting = true);
    try {
      await StatusRepository.postStatus(body);
      await load();
      if (mounted) toast(context, 'Added to your story');
    } catch (e) {
      if (mounted) toast(context, Api.message(e));
    } finally {
      if (mounted) setState(() => posting = false);
    }
  }

  Widget bubble(
      {required String label,
      required Widget face,
      required bool ring,
      required bool fresh,
      required VoidCallback onTap,
      Widget? badge}) {
    return SizedBox(
      width: 88,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Stack(children: [
            Container(
              width: 74,
              height: 74,
              padding: EdgeInsets.all(2.5),
              decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: !ring
                      ? null
                      : fresh
                          ? accent
                          : inkLine),
              child: Container(
                padding: EdgeInsets.all(2.5),
                decoration:
                    BoxDecoration(shape: BoxShape.circle, color: surface),
                child: face,
              ),
            ),
            if (badge != null) Positioned(right: 0, bottom: 0, child: badge),
          ]),
          SizedBox(height: 6),
          Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 12, color: ring && fresh ? strong : inkMuted)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Container(
        height: 118,
        margin: EdgeInsets.only(bottom: 12),
        padding: EdgeInsets.symmetric(horizontal: 6),
        decoration: softCard(),
        child: HStrip(gap: 2, children: [
          bubble(
            label: 'Your story',
            ring: mine.isNotEmpty,
            fresh: true,
            face: ValueListenableBuilder<Object?>(
                valueListenable: MyPicture.url,
                builder: (_, url, __) =>
                    avatar(myDisplayName(), radius: 32, url: url)),
            onTap: mine.isEmpty ? add : () => view('My status', mine),
            badge: InkWell(
              onTap: posting ? null : add,
              customBorder: CircleBorder(),
              child: Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                    color: accent,
                    shape: BoxShape.circle,
                    border: Border.all(color: surface, width: 2)),
                child: posting
                    ? Padding(
                        padding: EdgeInsets.all(3),
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white))
                    : Icon(Icons.add, size: 14, color: Colors.white),
              ),
            ),
          ),
          for (final g in groups)
            bubble(
              label: personName(g['user']).split(' ').first,
              ring: true,
              fresh: ((g['unseenCount'] as num?) ?? 0) > 0,
              face: avatar(personName(g['user']),
                  radius: 32,
                  url: g['user'] is Map
                      ? (g['user'] as Map)['profilePictureUrl']
                      : null),
              onTap: () => g['user'] is Map
                  ? showPerson(context, '${(g['user'] as Map)['id']}',
                          name: personName(g['user']))
                      .then((_) => load())
                  : view(personName(g['user']), _maps(g['statuses'])),
            ),
        ]),
      );
}
