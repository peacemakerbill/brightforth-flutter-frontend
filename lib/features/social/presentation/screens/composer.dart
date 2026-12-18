// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'package:material_ui/material_ui.dart';
import '../../../../core/network/api.dart';
import '../../../../core/network/media.dart';
import '../../../../core/ui/backgrounds.dart';
import '../../../../core/ui/ui.dart';
import '../../data/repositories/social_repository.dart';
import '../widgets/post_card.dart';

/// Opens the screen for writing a post. With [quote] it is a share with the person's own words added.
/// Returns the post that was made, or null.
Future<Map<String, dynamic>?> openComposer(BuildContext context,
        {Map<String, dynamic>? quote}) =>
    Navigator.push<Map<String, dynamic>>(
        context,
        MaterialPageRoute(
            fullscreenDialog: true,
            builder: (_) => ComposerScreen(quote: quote)));

/// Asks for new words for a post that was already made. Returns them, or null.
Future<String?> editText(BuildContext context,
    {required String title, required String text, int most = 10000}) {
  final controller = TextEditingController(text: text);
  return showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: SizedBox(
        width: 460,
        child: TextField(
            controller: controller,
            autofocus: true,
            minLines: 3,
            maxLines: 10,
            maxLength: most),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: Text('Cancel')),
        FilledButton(
            onPressed: () => Navigator.pop(c, controller.text.trim()),
            child: Text('Save')),
      ],
    ),
  );
}

class ComposerScreen extends StatefulWidget {
  const ComposerScreen({super.key, this.quote});
  final Map<String, dynamic>? quote;

  @override
  State<ComposerScreen> createState() => _ComposerScreenState();
}

class _ComposerScreenState extends State<ComposerScreen> {
  static const _backgroundLimit = 300;
  final text = TextEditingController();
  final focus = FocusNode();
  final List<Uploaded> files = [];
  PostBackground? background;
  bool uploading = false;
  bool posting = false;

  bool get quoting => widget.quote != null;
  bool get hasVideo => files.any((f) => f.kind == 'video');
  int get pictures => files.where((f) => f.kind != 'video').length;
  int get letters => text.text.runes.length;
  bool get dirty => text.text.trim().isNotEmpty || files.isNotEmpty;
  bool get canBackground => files.isEmpty && !quoting;
  bool get tooLongForBackground =>
      background != null && letters > _backgroundLimit;
  bool get ready =>
      !posting &&
      !uploading &&
      !tooLongForBackground &&
      (text.text.trim().isNotEmpty || files.isNotEmpty);

  @override
  void initState() {
    super.initState();
    text.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    text.dispose();
    focus.dispose();
    super.dispose();
  }

  Future<void> add(Future<Uploaded?> Function() pick) async {
    setState(() => uploading = true);
    try {
      final got = await pick();
      if (got != null && mounted) {
        setState(() {
          files.add(got);
          background = null;
        });
      }
    } catch (e) {
      if (mounted) toast(context, Api.message(e));
    }
    if (mounted) setState(() => uploading = false);
  }

  Future<void> publish() async {
    setState(() => posting = true);
    try {
      final made = await SocialRepository.postPosts({
        'text': text.text.trim(),
        'media': [for (final f in files) f.id],
        if (background != null) 'background': background!.id,
        if (quoting) 'repostOf': widget.quote!['id'],
      }, key: Api.newKey());
      if (mounted) Navigator.pop(context, asMap(made));
    } catch (e) {
      if (mounted) {
        setState(() => posting = false);
        toast(context, Api.message(e));
      }
    }
  }

  Widget editor() {
    final b = background;
    if (b != null) {
      final style = backgroundTextStyle(b, text.text);
      return BackgroundCanvas(
        background: b,
        minHeight: 280,
        child: TextField(
          controller: text,
          focusNode: focus,
          autofocus: true,
          textAlign: TextAlign.center,
          minLines: 1,
          maxLines: 8,
          maxLength: _backgroundLimit,
          buildCounter: (c,
                  {required currentLength, required isFocused, maxLength}) =>
              null,
          cursorColor: b.text,
          style: style,
          decoration: InputDecoration(
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              filled: false,
              hintText: 'Start typing',
              hintStyle: style.copyWith(color: b.text.withValues(alpha: 0.55))),
        ),
      );
    }
    return TextField(
      controller: text,
      focusNode: focus,
      autofocus: true,
      minLines: quoting ? 3 : 5,
      maxLines: 14,
      maxLength: 10000,
      buildCounter:
          (c, {required currentLength, required isFocused, maxLength}) => null,
      style: TextStyle(fontSize: 17, height: 1.4),
      decoration: InputDecoration(
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          filled: false,
          hintText: quoting ? 'Add your thoughts' : 'What are you working on?'),
    );
  }

  Widget thumb(Uploaded f) => Stack(children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            width: 112,
            height: 112,
            child: f.kind == 'video'
                ? Container(
                    color: Colors.black,
                    child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.play_circle_outline,
                              color: Colors.white, size: 36),
                          SizedBox(height: 4),
                          Text('Video',
                              style: TextStyle(
                                  color: Colors.white70, fontSize: 12)),
                        ]))
                : Image.network(Media.url(f.id),
                    fit: BoxFit.cover,
                    errorBuilder: (x, e, s) => Container(color: tint)),
          ),
        ),
        Positioned(
            top: 4,
            right: 4,
            child: GestureDetector(
              onTap: () => setState(() => files.remove(f)),
              child: Container(
                  padding: EdgeInsets.all(3),
                  decoration: BoxDecoration(
                      color: Colors.black54, shape: BoxShape.circle),
                  child: Icon(Icons.close, size: 16, color: Colors.white)),
            )),
        if (f.kind == 'gif')
          Positioned(
              left: 6,
              bottom: 6,
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(6)),
                child: Text('GIF',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w700)),
              )),
      ]);

  Widget chooser() =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Background',
            style: TextStyle(
                color: inkMuted, fontSize: 12, fontWeight: FontWeight.w600)),
        SizedBox(height: 6),
        SizedBox(
          height: 54,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            BackgroundSwatch(
                background: null,
                selected: background == null,
                onTap: () => setState(() => background = null)),
            for (final b in postBackgrounds)
              Padding(
                padding: EdgeInsets.only(left: 6),
                child: BackgroundSwatch(
                    background: b,
                    selected: background?.id == b.id,
                    onTap: () => setState(() => background = b)),
              ),
          ]),
        ),
        if (tooLongForBackground)
          Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text(
                  'A background holds up to $_backgroundLimit characters. This is $letters.',
                  style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                      fontSize: 13))),
      ]);

  Future<void> leave(bool didPop) async {
    if (didPop || !mounted) return;
    final sure = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Discard this post?'),
        content: Text('What you wrote and added will be lost.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text('Keep writing')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true), child: Text('Discard')),
        ],
      ),
    );
    if (sure == true && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !dirty || posting,
        onPopInvokedWithResult: (didPop, result) => leave(didPop),
        child: Scaffold(
          appBar: AppBar(
            title: Text(quoting ? 'Quote' : 'New post'),
            actions: [
              Padding(
                padding: EdgeInsets.only(right: 12),
                child: Center(
                  child: FilledButton(
                      onPressed: ready ? publish : null,
                      child: Text(posting ? 'Posting...' : 'Post')),
                ),
              ),
            ],
          ),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: 640),
                child: ListView(padding: EdgeInsets.all(16), children: [
                  editor(),
                  if (background == null)
                    Align(
                        alignment: Alignment.centerRight,
                        child: Text('$letters',
                            style: TextStyle(color: inkMuted, fontSize: 12))),
                  if (files.isNotEmpty) ...[
                    SizedBox(height: 8),
                    Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [for (final f in files) thumb(f)]),
                  ],
                  if (quoting) ...[
                    SizedBox(height: 12),
                    QuotedPost(original: widget.quote!),
                  ],
                  SizedBox(height: 14),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    OutlinedButton.icon(
                        icon: Icon(Icons.image_outlined),
                        label: Text('Photo or GIF'),
                        onPressed: uploading || hasVideo || pictures >= 4
                            ? null
                            : () => add(Media.pickPicture)),
                    OutlinedButton.icon(
                        icon: Icon(Icons.videocam_outlined),
                        label: Text('Video'),
                        onPressed: uploading || files.isNotEmpty
                            ? null
                            : () => add(Media.pickVideo)),
                    if (uploading)
                      Padding(
                          padding:
                              EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            SizedBox(
                                width: 16,
                                height: 16,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2)),
                            SizedBox(width: 8),
                            Text('Uploading',
                                style: TextStyle(color: inkMuted)),
                          ])),
                  ]),
                  SizedBox(height: 6),
                  Text(
                      'Up to 4 pictures or GIFs, or one video (MP4, MOV or WebM, up to 60 MB).',
                      style: TextStyle(color: inkMuted, fontSize: 12)),
                  if (canBackground) ...[SizedBox(height: 16), chooser()],
                ]),
              ),
            ),
          ),
        ),
      );
}
