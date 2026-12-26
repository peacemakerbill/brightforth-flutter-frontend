// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'dart:typed_data';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:material_ui/material_ui.dart';
import '../../../../core/ui/panels.dart';
import '../../../../core/ui/ui.dart';
import '../../../messenger/presentation/widgets/pills.dart';

/// Opens the camera and returns the photo as PNG bytes, or null when closed without one.
Future<Uint8List?> takePhoto(BuildContext context) =>
    showPanel<Uint8List>(context,
        title: 'Take a photo',
        icon: Icons.photo_camera_outlined,
        maxWidth: 640,
        builder: (c) => const _Camera());

class _Camera extends StatefulWidget {
  const _Camera();
  @override
  State<_Camera> createState() => _CameraState();
}

class _CameraState extends State<_Camera> {
  final view = RTCVideoRenderer();
  MediaStream? stream;
  Uint8List? shot;
  bool ready = false, busy = false, viewReady = false, front = false;
  String error = '';

  @override
  void initState() {
    super.initState();
    open();
  }

  Future<void> open() async {
    try {
      if (!viewReady) {
        await view.initialize();
        viewReady = true;
      }
      final got = await navigator.mediaDevices.getUserMedia({
        'audio': false,
        'video': {
          'facingMode': front ? 'user' : 'environment',
          'width': 1280,
          'height': 720,
        },
      });
      if (!mounted) {
        await close(got);
        return;
      }
      stream = got;
      view.srcObject = got;
      setState(() => ready = true);
    } catch (_) {
      if (mounted) {
        setState(() => error =
            'The camera could not be opened. Check that one is connected, that no other app is using it and that this app may use it.');
      }
    }
  }

  Future<void> close(MediaStream? s) async {
    if (s == null) return;
    for (final track in s.getTracks()) {
      await track.stop();
    }
    await s.dispose();
  }

  Future<void> flip() async {
    setState(() {
      ready = false;
      front = !front;
    });
    final old = stream;
    stream = null;
    view.srcObject = null;
    await close(old);
    await open();
  }

  Future<void> capture() async {
    final tracks = stream?.getVideoTracks() ?? [];
    if (tracks.isEmpty || busy) return;
    setState(() => busy = true);
    try {
      final frame = await tracks.first.captureFrame();
      if (mounted) setState(() => shot = frame.asUint8List());
    } catch (_) {
      if (mounted) {
        setState(() => error =
            'The photo could not be taken here. Attach a picture instead.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    view.srcObject = null;
    close(stream);
    if (viewReady) view.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final taken = shot;
    return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: ColoredBox(
                color: Colors.black,
                child: taken != null
                    ? Image.memory(taken, fit: BoxFit.contain)
                    : ready
                        ? RTCVideoView(view,
                            objectFit: RTCVideoViewObjectFit
                                .RTCVideoViewObjectFitContain)
                        : Center(child: BrandSpinner()),
              ),
            ),
          ),
          if (error.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(error, style: TextStyle(color: coral)),
            ),
          const SizedBox(height: 14),
          Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 8,
              children: taken != null
                  ? [
                      PillButton('Retake',
                          icon: Icons.refresh,
                          filled: false,
                          onTap: () => setState(() => shot = null)),
                      PillButton('Use photo',
                          icon: Icons.check,
                          onTap: () => Navigator.pop(context, taken)),
                    ]
                  : [
                      PillButton('Switch camera',
                          icon: Icons.cameraswitch_outlined,
                          filled: false,
                          onTap: ready ? flip : null),
                      PillButton('Take photo',
                          icon: Icons.photo_camera_outlined,
                          onTap: ready && !busy ? capture : null),
                    ]),
        ]);
  }
}
