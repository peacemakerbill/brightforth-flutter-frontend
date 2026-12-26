// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:file_selector/file_selector.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'canvas.dart';
import 'controls.dart';
import 'video_controls.dart';
import 'video_edit.dart';

/// What the editor hands back.
class Edited {
  const Edited(this.bytes, this.name, this.caption);
  final Uint8List bytes;
  final String name;
  final String caption;
}

/// Opens the editor over [source], or over a blank design when [source] is null. Null when the person backs out.
/// [shape] fixes the width to height ratio, for places such as a profile picture.
Future<Edited?> openPhotoEditor(BuildContext context,
    {Uint8List? source,
    String name = 'design.png',
    bool caption = false,
    double? shape,
    String done = 'Done',
    int mostBytes = 5 * 1024 * 1024}) async {
  ui.Image? image;
  if (source != null) {
    // A very large photo is read at a smaller size, which keeps drawing smooth.
    final codec = await ui.instantiateImageCodecWithSize(
        await ui.ImmutableBuffer.fromUint8List(source),
        getTargetSize: (w, h) => math.max(w, h) <= 2400
            ? ui.TargetImageSize(width: w, height: h)
            : w >= h
                ? const ui.TargetImageSize(width: 2400)
                : const ui.TargetImageSize(height: 2400));
    image = (await codec.getNextFrame()).image;
    codec.dispose();
  }
  if (!context.mounted) return null;
  return Navigator.of(context, rootNavigator: true).push<Edited>(
      MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) => PhotoEditor(
              image: image,
              name: name,
              caption: caption,
              shape: shape,
              done: done,
              mostBytes: mostBytes)));
}

class PhotoEditor extends StatefulWidget {
  const PhotoEditor(
      {super.key,
      required this.image,
      required this.name,
      required this.caption,
      required this.shape,
      required this.done,
      required this.mostBytes,
      this.clip});

  /// Set when a video is being edited rather than a picture.
  final Clip? clip;
  final ui.Image? image;
  final String name;
  final bool caption;
  final double? shape;
  final String done;
  final int mostBytes;
  @override
  State<PhotoEditor> createState() => _PhotoEditorState();
}

enum Mode { trim, clips, sound, crop, filters, adjust, colours, draw, text, stickers }

class _PhotoEditorState extends State<PhotoEditor> {
  Edit edit = Edit();
  final List<Edit> past = [];
  final List<Edit> future = [];
  Mode mode = Mode.filters;
  Item? selected;
  bool saving = false;
  final caption = TextEditingController();

  // Drawing settings.
  Tool tool = Tool.pen;
  Color ink = const Color(0xFFFF5A36);
  double width = 0.012;

  // The gesture in progress.
  Stroke? stroke;
  double startScale = 1, startAngle = 0;
  Offset lastFocal = Offset.zero;

  // Video preview: where playback is, in seconds of the original.
  double position = 0;
  Timer? player;

  Clip? clip;

  /// Set once pieces have been joined or cut, after which the original file is no longer the answer.
  bool rebuilt = false;
  bool joining = false;
  final sound = PreviewSound();
  final watch = Stopwatch();
  double playedFrom = 0;

  // The time window new drawing is given.
  double? drawFrom, drawTo;

  /// Whether something timed is on screen at the preview's position.
  bool shown(double? from, double? to) =>
      from == null || to == null || position >= from && position <= to;

  /// The picture being drawn: the photo, or the video frame at the current position.
  ui.Image? get picture {
    final c = clip;
    if (c == null) return widget.image;
    final at = (position / c.seconds * c.frames.length).floor();
    return c.frames[at.clamp(0, c.frames.length - 1)];
  }

  Size get source {
    final c = clip;
    if (c != null) return Size(c.width, c.height);
    final i = widget.image;
    return i == null
        ? const Size(1080, 1920)
        : Size(i.width.toDouble(), i.height.toDouble());
  }

  Size get oriented => turned(source, edit.quarters);
  double get aspect =>
      (oriented.width * edit.crop.width) /
      (oriented.height * edit.crop.height);

  @override
  void initState() {
    super.initState();
    clip = widget.clip;
    final c = clip;
    if (c != null) {
      mode = Mode.trim;
      edit.end = c.most;
    } else if (widget.image == null) {
      mode = Mode.colours;
      edit.wash = Wash(washes.first, opacity: 1, turn: 2);
    }
    if (widget.shape != null) {
      edit.crop = centred(widget.shape!);
      mode = Mode.crop;
    }
  }

  @override
  void dispose() {
    player?.cancel();
    sound.dispose();
    for (final f in clip?.frames ?? const <ui.Image>[]) {
      f.dispose();
    }
    caption.dispose();
    widget.image?.dispose();
    super.dispose();
  }

  void stop() {
    if (player == null) return;
    player!.cancel();
    player = null;
    watch.stop();
    sound.stop();
  }

  /// Starts playing from [at], sound and all.
  void playFrom(double at) {
    playedFrom = at;
    position = at;
    watch
      ..reset()
      ..start();
    sound.start(clip!, edit, at);
  }

  void play() {
    if (player != null) {
      setState(stop);
      return;
    }
    setState(() {
      final inside = position > edit.start && position < edit.end - 0.2;
      playFrom(inside
          ? position
          : edit.reverse
              ? edit.end - 0.01
              : edit.start);
      player = Timer.periodic(const Duration(milliseconds: 80), (_) {
        setState(() {
          final gone = watch.elapsedMilliseconds / 1000 * edit.speed;
          final at = edit.reverse ? playedFrom - gone : playedFrom + gone;
          if (at >= edit.end || at < edit.start) {
            playFrom(edit.reverse ? edit.end - 0.01 : edit.start);
          } else {
            position = at;
          }
        });
      });
    });
  }

  String get timeLabel {
    final into =
        (position.clamp(edit.start, edit.end) - edit.start) / edit.speed;
    return '${clock(into)} of ${clock((edit.end - edit.start) / edit.speed)}';
  }

  Widget playBar() => Padding(
        padding: EdgeInsets.symmetric(horizontal: 12),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          IconButton.filledTonal(
              tooltip: player == null ? 'Play the preview' : 'Pause',
              onPressed: play,
              icon: Icon(player == null ? Icons.play_arrow : Icons.pause)),
          SizedBox(width: 10),
          Text(timeLabel,
              style: TextStyle(fontSize: 12, color: Colors.white60)),
          SizedBox(width: 8),
          SizedBox(
              width: 200,
              child: Slider(
                  min: edit.start,
                  max: math.max(edit.start + 0.1, edit.end),
                  value: position.clamp(
                      edit.start, math.max(edit.start + 0.1, edit.end)),
                  onChanged: (v) => setState(() {
                        stop();
                        position = v;
                      }))),
        ]),
      );

  /// The largest part of the turned picture with this shape, in its middle.
  Rect centred(double ratio) {
    final a = oriented.width / oriented.height;
    final w = ratio > a ? 1.0 : ratio / a;
    final h = ratio > a ? a / ratio : 1.0;
    return Rect.fromLTWH((1 - w) / 2, (1 - h) / 2, w, h);
  }

  /// Keeps the state from before a change, for undo.
  void remember() {
    stop();
    past.add(edit.copy());
    if (past.length > 60) past.removeAt(0);
    future.clear();
  }

  void change(VoidCallback f) => setState(() {
        remember();
        f();
      });

  void step(List<Edit> from, List<Edit> to) {
    if (from.isEmpty) return;
    stop();
    setState(() {
      to.add(edit.copy());
      edit = from.removeLast();
      selected = null;
    });
  }

  Future<void> addText([Item? item]) async {
    final made = await editText(context, item);
    if (made == null || !mounted) return;
    change(() {
      if (item != null) {
        final at = edit.items.indexWhere((x) => identical(x, item));
        if (at >= 0) edit.items[at] = made;
      } else {
        edit.items.add(made);
      }
      selected = made;
    });
  }

  void addSticker(String s) => change(() {
        final item = Item(text: s, sticker: true);
        edit.items.add(item);
        selected = item;
      });

  Item? itemAt(Offset p, Size size) {
    for (final i in edit.items.reversed) {
      if (clip != null && !shown(i.from, i.to)) continue;
      if (i.hit(p, size)) return i;
    }
    return null;
  }

  Offset part(Offset p, Size size) =>
      Offset(p.dx / size.width, p.dy / size.height);

  void start(ScaleStartDetails d, Size size) {
    lastFocal = d.localFocalPoint;
    if (mode == Mode.draw) {
      if (d.pointerCount > 1) return;
      setState(() {
        remember();
        stroke = Stroke(tool, ink, width, [part(d.localFocalPoint, size)],
            from: drawFrom, to: drawTo);
        edit.strokes.add(stroke!);
      });
      return;
    }
    final hit = itemAt(d.localFocalPoint, size) ??
        (d.pointerCount > 1 ? selected : null);
    setState(() {
      if (hit != null) {
        remember();
        // The copy kept for undo must not move with the finger.
        startScale = hit.scale;
        startAngle = hit.angle;
      }
      selected = hit;
    });
  }

  void move(ScaleUpdateDetails d, Size size) {
    final delta = d.localFocalPoint - lastFocal;
    lastFocal = d.localFocalPoint;
    final s = stroke;
    if (s != null) {
      setState(() => s.points.add(part(d.localFocalPoint, size)));
      return;
    }
    final item = selected;
    if (item == null || mode == Mode.draw) return;
    setState(() {
      final at = item.at + part(delta, size);
      item.at = Offset(at.dx.clamp(0.0, 1.0), at.dy.clamp(0.0, 1.0));
      if (d.pointerCount > 1) {
        item.scale = (startScale * d.scale).clamp(0.3, 6.0);
        item.angle = startAngle + d.rotation;
      }
    });
  }

  void tap(Offset p, Size size) {
    if (mode == Mode.draw) return;
    final hit = itemAt(p, size);
    if (hit != null && identical(hit, selected) && !hit.sticker) {
      addText(hit);
    } else if (hit == null && selected == null && mode == Mode.text) {
      addText();
    } else {
      setState(() => selected = hit);
    }
  }

  Widget canvas() => LayoutBuilder(builder: (context, box) {
        var w = box.maxWidth - 24, h = w / aspect;
        if (h > box.maxHeight - 16) {
          h = box.maxHeight - 16;
          w = h * aspect;
        }
        final size = Size(math.max(1, w), math.max(1, h));
        return Center(
          child: Listener(
            onPointerSignal: (e) {
              // The mouse wheel resizes what is selected.
              if (e is PointerScrollEvent && selected != null) {
                setState(() => selected!.scale =
                    (selected!.scale * (e.scrollDelta.dy > 0 ? 0.93 : 1.07))
                        .clamp(0.3, 6.0));
              }
            },
            child: GestureDetector(
              onScaleStart: (d) => start(d, size),
              onScaleUpdate: (d) => move(d, size),
              onScaleEnd: (_) => stroke = null,
              onTapUp: (d) {
                if (mode == Mode.draw) {
                  change(() => edit.strokes.add(Stroke(
                      tool, ink, width, [part(d.localPosition, size)],
                      from: drawFrom, to: drawTo)));
                } else {
                  tap(d.localPosition, size);
                }
              },
              child: CustomPaint(
                  size: size,
                  painter: _Live(picture, edit, selected,
                      shows: clip == null ? null : shown)),
            ),
          ),
        );
      });

  // What a crop drag has hold of, and where it began.
  bool holdLeft = false,
      holdTop = false,
      holdRight = false,
      holdBottom = false;
  Offset grabbed = Offset.zero;
  Rect began = Rect.zero;
  MouseCursor cropCursor = SystemMouseCursors.basic;

  static const _edge = 24.0;

  /// The sides of the crop frame within reach of [at], a point on a picture drawn at [size].
  (bool, bool, bool, bool) sidesAt(Offset at, Size size) {
    final c = edit.crop;
    final r = Rect.fromLTRB(c.left * size.width, c.top * size.height,
        c.right * size.width, c.bottom * size.height);
    if (!r.inflate(_edge).contains(at)) return (false, false, false, false);
    // Never both of two opposite sides, however small the frame.
    final dl = (at.dx - r.left).abs(), dr = (at.dx - r.right).abs();
    final dt = (at.dy - r.top).abs(), db = (at.dy - r.bottom).abs();
    return (
      dl <= _edge && dl <= dr,
      dt <= _edge && dt <= db,
      dr <= _edge && dr < dl,
      db <= _edge && db < dt,
    );
  }

  MouseCursor cursorFor((bool, bool, bool, bool) s) {
    final (l, t, r, b) = s;
    if ((l && t) || (r && b)) return SystemMouseCursors.resizeUpLeftDownRight;
    if ((r && t) || (l && b)) return SystemMouseCursors.resizeUpRightDownLeft;
    if (l || r) return SystemMouseCursors.resizeLeftRight;
    if (t || b) return SystemMouseCursors.resizeUpDown;
    return SystemMouseCursors.move;
  }

  /// The whole turned picture with a frame whose sides and corners can each be dragged.
  Widget cropper() => LayoutBuilder(builder: (context, box) {
        final a = oriented.width / oriented.height;
        var w = box.maxWidth - 64, h = w / a;
        if (h > box.maxHeight - 76) {
          h = box.maxHeight - 76;
          w = h * a;
        }
        final size = Size(math.max(1, w), math.max(1, h));
        final whole = edit.copy()
          ..crop = const Rect.fromLTWH(0, 0, 1, 1)
          ..items = []
          ..strokes = [];
        const margin = Offset(_edge, _edge);
        final kept =
            '${(oriented.width * edit.crop.width).round()} x ${(oriented.height * edit.crop.height).round()}';
        return Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          MouseRegion(
            cursor: cropCursor,
            onHover: (e) {
              final next =
                  cursorFor(sidesAt(e.localPosition - margin, size));
              if (next != cropCursor) setState(() => cropCursor = next);
            },
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanDown: (d) {
                grabbed = d.localPosition - margin;
                final held = sidesAt(grabbed, size);
                holdLeft = held.$1;
                holdTop = held.$2;
                holdRight = held.$3;
                holdBottom = held.$4;
              },
              onPanStart: (_) {
                remember();
                began = edit.crop;
              },
              onPanUpdate: (d) {
                final moved = d.localPosition - margin - grabbed;
                setState(() => drag(
                    Offset(moved.dx / size.width, moved.dy / size.height)));
              },
              child: Padding(
                padding: const EdgeInsets.all(_edge),
                child: CustomPaint(
                    size: size,
                    painter: _Live(picture, whole, null, frame: edit.crop)),
              ),
            ),
          ),
          Text(kept, style: TextStyle(fontSize: 12, color: Colors.white54)),
        ]);
      });

  /// Moves what is held by [by], counted from where the drag began, in parts of the picture.
  void drag(Offset by) {
    final c = began;
    if (!holdLeft && !holdTop && !holdRight && !holdBottom) {
      edit.crop = Rect.fromLTWH((c.left + by.dx).clamp(0.0, 1 - c.width),
          (c.top + by.dy).clamp(0.0, 1 - c.height), c.width, c.height);
      return;
    }
    const least = 0.05;
    var l = c.left, t = c.top, r = c.right, b = c.bottom;
    if (holdLeft) l = (l + by.dx).clamp(0.0, math.max(0.0, r - least));
    if (holdRight) r = (r + by.dx).clamp(math.min(1.0, l + least), 1.0);
    if (holdTop) t = (t + by.dy).clamp(0.0, math.max(0.0, b - least));
    if (holdBottom) b = (b + by.dy).clamp(math.min(1.0, t + least), 1.0);
    if (widget.shape != null) {
      // The shape is fixed: height follows width, or width follows height.
      final per = (oriented.width / oriented.height) / widget.shape!;
      final upright = !holdLeft && !holdRight;
      var w = upright ? (b - t) / per : r - l;
      // How much room there is from the side that stays put.
      final double wide = holdLeft
          ? r
          : holdRight
              ? 1 - l
              : 2 * math.min(c.center.dx, 1 - c.center.dx);
      final double high = holdTop
          ? b
          : holdBottom
              ? 1 - t
              : 2 * math.min(c.center.dy, 1 - c.center.dy);
      w = math.min(w, math.min(wide, high / per));
      if (holdLeft) {
        l = r - w;
      } else if (holdRight) {
        r = l + w;
      } else {
        l = c.center.dx - w / 2;
        r = l + w;
      }
      if (holdTop) {
        t = b - w * per;
      } else if (holdBottom) {
        b = t + w * per;
      } else {
        t = c.center.dy - w * per / 2;
        b = t + w * per;
      }
    }
    edit.crop = Rect.fromLTRB(l, t, r, b);
  }

  Future<void> finish() async {
    setState(() {
      saving = true;
      selected = null;
      stop();
    });
    if (clip != null) return finishVideo(clip!);
    try {
      final w = oriented.width * edit.crop.width;
      final h = oriented.height * edit.crop.height;
      var longest = math.max(w, h).clamp(720.0, 1600.0);
      Uint8List bytes;
      while (true) {
        final k = longest / math.max(w, h);
        bytes = Uint8List.fromList(await renderPng(
            Size(w * k, h * k), widget.image, edit));
        if (bytes.length <= widget.mostBytes || longest < 500) break;
        longest *= 0.8;
      }
      if (!mounted) return;
      final dot = widget.name.lastIndexOf('.');
      final base = dot > 0 ? widget.name.substring(0, dot) : widget.name;
      Navigator.pop(context, Edited(bytes, '$base.png', caption.text.trim()));
    } catch (e) {
      if (!mounted) return;
      setState(() => saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('The picture could not be saved')));
    }
  }

  Future<void> finishVideo(Clip c) async {
    final words = caption.text.trim();
    if ((edit.end - edit.start) / edit.speed > c.limit + 0.5) {
      setState(() => saving = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
              'This can be up to ${clock(c.limit)} long. Trim it or change the speed.')));
      return;
    }
    // Nothing changed and nothing to cut: the video goes as it is.
    if (!rebuilt &&
        past.isEmpty &&
        c.seconds <= c.most + 0.5 &&
        c.original.length <= c.mostBytes) {
      Navigator.pop(context, Edited(c.original, c.name, words));
      return;
    }
    try {
      final w = oriented.width * edit.crop.width;
      final h = oriented.height * edit.crop.height;
      final k = math.min(1.0, 1280 / math.max(w, h));
      final size = Size(w * k, h * k);

      Uint8List? overlay;
      if (edit.wash != null ||
          edit.adjust.vignette > 0 ||
          edit.strokes.any((s) => s.from == null) ||
          edit.items.any((i) => i.from == null)) {
        overlay = Uint8List.fromList(await renderPng(size, null, edit,
            ground: false, shows: (from, to) => from == null));
      }

      // One picture for each different time window, timed against the finished video.
      final windows = <(double, double)>{
        for (final i in edit.items)
          if (i.from != null) (i.from!, i.to!),
        for (final s in edit.strokes)
          if (s.from != null && s.tool != Tool.eraser) (s.from!, s.to!),
      };
      final length = (edit.end - edit.start) / edit.speed;
      final layers = <Uint8List>[];
      final times = <String>[];
      for (final (from, to) in windows) {
        var a = ((from - edit.start) / edit.speed).clamp(0.0, length);
        var b = ((to - edit.start) / edit.speed).clamp(0.0, length);
        if (b - a < 0.05) continue;
        if (edit.reverse) (a, b) = (length - b, length - a);
        layers.add(Uint8List.fromList(await renderPng(size, null, edit,
            ground: false,
            base: false,
            shows: (f, t) => f == from && t == to)));
        times.add('${a.toStringAsFixed(3)}-${b.toStringAsFixed(3)}');
      }
      if (layers.length > 20) {
        if (!mounted) return;
        setState(() => saving = false);
        return say('Use up to 20 different times for words and drawings.');
      }

      final bytes = await c.render(edit, overlay, layers, times.join(';'));
      if (!mounted) return;
      final dot = c.name.lastIndexOf('.');
      final base = dot > 0 ? c.name.substring(0, dot) : c.name;
      Navigator.pop(context,
          Edited(bytes, '$base.${c.gif ? 'gif' : 'mp4'}', words));
    } catch (e) {
      if (!mounted) return;
      setState(() => saving = false);
      say(serverMessage(e));
    }
  }

  Future<void> leave() async {
    if (past.isNotEmpty || caption.text.isNotEmpty) {
      final yes = await askDiscard(context);
      if (!yes) return;
    }
    if (mounted) Navigator.pop(context);
  }

  Widget topBar() => Padding(
        padding: EdgeInsets.fromLTRB(6, 6, 12, 6),
        child: Row(children: [
          IconButton(
              tooltip: 'Close', onPressed: leave, icon: Icon(Icons.close)),
          IconButton(
              tooltip: 'Undo',
              onPressed: past.isEmpty ? null : () => step(past, future),
              icon: Icon(Icons.undo)),
          IconButton(
              tooltip: 'Redo',
              onPressed: future.isEmpty ? null : () => step(future, past),
              icon: Icon(Icons.redo)),
          IconButton(
              tooltip: 'Start again',
              onPressed: past.isEmpty
                  ? null
                  : () => change(() {
                        edit = Edit();
                        if (widget.shape != null) {
                          edit.crop = centred(widget.shape!);
                        }
                        final c = clip;
                        if (c != null) {
                          edit.end = c.most;
                        } else if (widget.image == null) {
                          edit.wash = Wash(washes.first, opacity: 1, turn: 2);
                        }
                        selected = null;
                      }),
              icon: Icon(Icons.restart_alt)),
          Spacer(),
          FilledButton(
              onPressed: saving || joining ? null : finish,
              child: saving
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(widget.done)),
        ]),
      );

  Future<void> timeItem(Item item) async {
    setState(stop);
    final w = await pickWindow(context,
        title: 'When it shows',
        start: edit.start,
        end: edit.end,
        from: item.from,
        to: item.to);
    if (w == null || !mounted) return;
    change(() {
      item
        ..from = w.$1
        ..to = w.$2;
      if (w.$1 != null) position = w.$1! + 0.01;
    });
  }

  Future<void> timeDrawing() async {
    setState(stop);
    final w = await pickWindow(context,
        title: 'When new drawing shows',
        start: edit.start,
        end: edit.end,
        from: drawFrom,
        to: drawTo);
    if (w == null || !mounted) return;
    setState(() {
      drawFrom = w.$1;
      drawTo = w.$2;
      if (drawFrom != null) position = drawFrom! + 0.01;
    });
  }

  /// Swaps in a joined or shortened video. [moved] says where a time in the old one now falls.
  void replace(Clip next, double Function(double) moved) {
    for (final f in clip!.frames) {
      f.dispose();
    }
    clip = next;
    rebuilt = true;
    position = 0;
    drawFrom = drawTo = null;
    past.clear();
    future.clear();
    selected = null;
    edit.start = 0;
    edit.end = next.most;
    for (final i in edit.items) {
      if (i.from != null) {
        i
          ..from = moved(i.from!)
          ..to = moved(i.to!);
      }
    }
    edit.strokes = [
      for (final s in edit.strokes)
        s.from == null
            ? s
            : Stroke(s.tool, s.color, s.width, s.points,
                from: moved(s.from!), to: moved(s.to!))
    ];
  }

  Future<void> joinWith(bool before) async {
    setState(stop);
    final file = await openFile(acceptedTypeGroups: const [
      XTypeGroup(label: 'Videos', extensions: ['mp4', 'mov', 'webm', 'm4v'])
    ]);
    if (file == null || !mounted) return;
    setState(() => joining = true);
    try {
      if (await file.length() > 500 * 1024 * 1024) {
        throw const TooBig('Each video can be up to 500 MB');
      }
      final now = clip!;
      final added = await now.open(await file.readAsBytes(), file.name);
      final extra = added.seconds;
      for (final f in added.frames) {
        f.dispose();
      }
      final mine = '${now.job}:0:0', theirs = '${added.job}:0:0';
      final joined =
          await now.assemble(before ? '$theirs;$mine' : '$mine;$theirs');
      if (!mounted) return;
      setState(() => replace(joined, (t) => before ? t + extra : t));
    } catch (e) {
      if (mounted) say(serverMessage(e));
    }
    if (mounted) setState(() => joining = false);
  }

  Future<void> cutOut() async {
    setState(stop);
    final now = clip!;
    final w = await pickWindow(context,
        title: 'Cut out this part',
        start: 0,
        end: now.seconds,
        from: now.seconds / 3,
        to: now.seconds * 2 / 3,
        whole: false);
    if (w == null || !mounted) return;
    final a = w.$1!, b = w.$2!;
    if (a < 0.1 && b > now.seconds - 0.1) return say('Something has to stay');
    setState(() => joining = true);
    try {
      final parts = [
        if (a >= 0.1) '${now.job}:0:$a',
        if (b < now.seconds - 0.1) '${now.job}:$b:0',
      ].join(';');
      final made = await now.assemble(parts);
      if (!mounted) return;
      setState(() => replace(
          made,
          (t) => t <= a
              ? t
              : t >= b
                  ? t - (b - a)
                  : a));
    } catch (e) {
      if (mounted) say(serverMessage(e));
    }
    if (mounted) setState(() => joining = false);
  }

  void say(String words) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(words)));

  Widget selectedBar() {
    final item = selected!;
    return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      if (clip != null)
        IconButton(
            tooltip: 'When it shows',
            color: item.from == null ? null : editorAccent,
            onPressed: () => timeItem(item),
            icon: Icon(Icons.schedule)),
      if (!item.sticker)
        IconButton(
            tooltip: 'Edit words',
            onPressed: () => addText(item),
            icon: Icon(Icons.edit_outlined)),
      IconButton(
          tooltip: 'Smaller',
          onPressed: () =>
              change(() => item.scale = math.max(0.3, item.scale / 1.15)),
          icon: Icon(Icons.remove_circle_outline)),
      IconButton(
          tooltip: 'Bigger',
          onPressed: () =>
              change(() => item.scale = math.min(6, item.scale * 1.15)),
          icon: Icon(Icons.add_circle_outline)),
      IconButton(
          tooltip: 'Turn left',
          onPressed: () => change(() => item.angle -= math.pi / 24),
          icon: Icon(Icons.rotate_left)),
      IconButton(
          tooltip: 'Turn right',
          onPressed: () => change(() => item.angle += math.pi / 24),
          icon: Icon(Icons.rotate_right)),
      IconButton(
          tooltip: 'Copy',
          onPressed: () => change(() {
                final twin = item.copy()
                  ..at = item.at + const Offset(0.05, 0.05);
                edit.items.add(twin);
                selected = twin;
              }),
          icon: Icon(Icons.copy)),
      IconButton(
          tooltip: 'Bring to front',
          onPressed: () => change(() {
                edit.items
                  ..remove(item)
                  ..add(item);
              }),
          icon: Icon(Icons.flip_to_front)),
      IconButton(
          tooltip: 'Delete',
          onPressed: () => change(() {
                edit.items.remove(item);
                selected = null;
              }),
          icon: Icon(Icons.delete_outline)),
    ]);
  }

  Widget options() => switch (mode) {
        Mode.trim => TrimPanel(
            clip: clip!,
            edit: edit,
            onStart: remember,
            onChange: (f, seek) => setState(() {
              f();
              position = seek ?? position.clamp(edit.start, edit.end);
            }),
          ),
        Mode.clips => ClipsPanel(
            seconds: clip!.seconds,
            busy: joining,
            onAdd: joinWith,
            onRemove: cutOut,
          ),
        Mode.sound => SoundPanel(
            sound: clip!.sound,
            edit: edit,
            onStart: remember,
            onChange: (f) => setState(f),
          ),
        Mode.crop => CropPanel(
            locked: widget.shape != null,
            straighten: edit.straighten,
            onShape: (r) => change(() => edit.crop =
                r == null ? const Rect.fromLTWH(0, 0, 1, 1) : centred(r)),
            onTurn: () => change(() {
                  edit.quarters = (edit.quarters + 1) % 4;
                  edit.crop = widget.shape == null
                      ? const Rect.fromLTWH(0, 0, 1, 1)
                      : centred(widget.shape!);
                }),
            onMirror: () => change(() => edit.mirrored = !edit.mirrored),
            onStraightenStart: remember,
            onStraighten: (v) => setState(() => edit.straighten = v),
          ),
        Mode.filters => FilterPanel(
            image: picture,
            chosen: edit.filter,
            strength: edit.strength,
            onChoose: (f) => change(() => edit.filter = f),
            onStrengthStart: remember,
            onStrength: (v) => setState(() => edit.strength = v),
          ),
        Mode.adjust => AdjustPanel(
            adjust: edit.adjust,
            onStart: remember,
            onChange: (f) => setState(f),
          ),
        Mode.colours => WashPanel(
            wash: edit.wash,
            onStart: remember,
            onChange: (w) => setState(() => edit.wash = w),
          ),
        Mode.draw => DrawPanel(
            tool: tool,
            color: ink,
            width: width,
            onTool: (t) => setState(() => tool = t),
            onColor: (c) => setState(() => ink = c),
            onWidth: (w) => setState(() => width = w),
            onClear: edit.strokes.isEmpty
                ? null
                : () => change(() => edit.strokes = []),
            when: clip == null
                ? null
                : drawFrom == null
                    ? 'Whole video'
                    : '${clock(drawFrom!)} to ${clock(drawTo!)}',
            onWhen: timeDrawing,
          ),
        Mode.text => TextPanel(onAdd: () => addText()),
        Mode.stickers => StickerPanel(onPick: addSticker),
      };

  static const _modes = <Mode, (IconData, String)>{
    Mode.trim: (Icons.content_cut, 'Trim'),
    Mode.clips: (Icons.video_library_outlined, 'Clips'),
    Mode.sound: (Icons.music_note_outlined, 'Sound'),
    Mode.crop: (Icons.crop, 'Crop'),
    Mode.filters: (Icons.auto_awesome_outlined, 'Filters'),
    Mode.adjust: (Icons.tune, 'Adjust'),
    Mode.colours: (Icons.gradient, 'Colours'),
    Mode.draw: (Icons.brush_outlined, 'Draw'),
    Mode.text: (Icons.title, 'Text'),
    Mode.stickers: (Icons.emoji_emotions_outlined, 'Stickers'),
  };

  Widget tabs() => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (final m in _modes.entries)
            if (m.key == Mode.trim
                ? clip != null
                : (m.key != Mode.clips && m.key != Mode.sound) ||
                    clip != null && !clip!.gif)
            InkWell(
              onTap: () => setState(() {
                mode = m.key;
                selected = null;
              }),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Column(children: [
                  Icon(m.value.$1,
                      color: mode == m.key ? editorAccent : Colors.white70),
                  SizedBox(height: 4),
                  Text(m.value.$2,
                      style: TextStyle(
                          fontSize: 12,
                          color:
                              mode == m.key ? editorAccent : Colors.white70)),
                ]),
              ),
            ),
        ]),
      );

  @override
  Widget build(BuildContext context) => Theme(
        data: editorTheme,
        child: PopScope(
          canPop: false,
          onPopInvokedWithResult: (popped, _) {
            if (!popped) leave();
          },
          child: Scaffold(
            backgroundColor: const Color(0xFF0B0D10),
            body: SafeArea(
              child: Column(children: [
                topBar(),
                Expanded(child: mode == Mode.crop ? cropper() : canvas()),
                if (selected != null && mode != Mode.crop) selectedBar(),
                if (clip != null && selected == null) playBar(),
                Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: 760),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      SizedBox(height: 136, child: options()),
                      if (widget.caption)
                        Padding(
                          padding: EdgeInsets.fromLTRB(14, 0, 14, 6),
                          child: TextField(
                            controller: caption,
                            maxLength: 500,
                            decoration: InputDecoration(
                                hintText: 'Add a caption',
                                isDense: true,
                                counterText: '',
                                filled: true,
                                fillColor: Colors.white10,
                                border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(30),
                                    borderSide: BorderSide.none)),
                          ),
                        ),
                      tabs(),
                    ]),
                  ),
                ),
              ]),
            ),
          ),
        ),
      );
}

class _Live extends CustomPainter {
  _Live(this.image, this.edit, this.selected, {this.frame, this.shows});
  final bool Function(double?, double?)? shows;
  final ui.Image? image;
  final Edit edit;
  final Item? selected;

  /// The crop frame, while cropping.
  final Rect? frame;

  @override
  void paint(Canvas canvas, Size size) {
    paintEdit(canvas, size, image, edit, shows: shows);
    final f = frame;
    if (f != null) {
      final r = Rect.fromLTWH(f.left * size.width, f.top * size.height,
          f.width * size.width, f.height * size.height);
      canvas.drawPath(
          Path.combine(PathOperation.difference,
              Path()..addRect(Offset.zero & size), Path()..addRect(r)),
          Paint()..color = Colors.black54);
      final line = Paint()
        ..style = PaintingStyle.stroke
        ..color = Colors.white
        ..strokeWidth = 1.5;
      canvas.drawRect(r, line);
      for (var i = 1; i < 3; i++) {
        final thin = Paint()
          ..color = Colors.white38
          ..strokeWidth = 1;
        final x = r.left + r.width * i / 3, y = r.top + r.height * i / 3;
        canvas.drawLine(Offset(x, r.top), Offset(x, r.bottom), thin);
        canvas.drawLine(Offset(r.left, y), Offset(r.right, y), thin);
      }
      for (final c in [r.topLeft, r.topRight, r.bottomLeft, r.bottomRight]) {
        canvas.drawCircle(c, 9, Paint()..color = Colors.white);
      }
      // A grip in the middle of each side.
      final grip = Paint()
        ..color = Colors.white
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round;
      for (final x in [r.left, r.right]) {
        canvas.drawLine(
            Offset(x, r.center.dy - 14), Offset(x, r.center.dy + 14), grip);
      }
      for (final y in [r.top, r.bottom]) {
        canvas.drawLine(
            Offset(r.center.dx - 14, y), Offset(r.center.dx + 14, y), grip);
      }
    }
    final s = selected;
    if (s != null) {
      final p = s.painter(size.width);
      canvas.save();
      canvas.translate(s.at.dx * size.width, s.at.dy * size.height);
      canvas.rotate(s.angle);
      canvas.drawRect(
          Rect.fromCenter(
              center: Offset.zero,
              width: p.width + size.width * 0.06,
              height: p.height + size.width * 0.04),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2
            ..color = Colors.white70);
      canvas.restore();
    }
  }

  // The edit is changed in place, so there is nothing to compare.
  @override
  bool shouldRepaint(_Live old) => true;
}
