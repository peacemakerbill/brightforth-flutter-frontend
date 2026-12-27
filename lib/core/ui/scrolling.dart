import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

/// How everything in the app scrolls. A row that runs past the screen shows a thin bar by itself, and can be
/// dragged with the mouse or moved with the mouse wheel, so nothing is out of reach on a computer.
class AppScroll extends MaterialScrollBehavior {
  const AppScroll();

  @override
  Widget buildScrollbar(
      BuildContext context, Widget child, ScrollableDetails details) {
    final controller = details.controller;
    if (axisDirectionToAxis(details.direction) == Axis.vertical) {
      // Computers already show this one while scrolling. Phones get it here.
      return switch (getPlatform(context)) {
        TargetPlatform.android ||
        TargetPlatform.iOS ||
        TargetPlatform.fuchsia =>
          Scrollbar(controller: controller, child: child),
        _ => super.buildScrollbar(context, child, details),
      };
    }
    // Swiped pages, such as the pictures of a post, have their own arrows and dots.
    if (controller == null || controller is PageController) return child;
    return _Sideways(
        controller: controller,
        reversed: details.direction == AxisDirection.left,
        child: child);
  }
}

class _Sideways extends StatelessWidget {
  const _Sideways(
      {required this.controller, required this.reversed, required this.child});
  final ScrollController controller;
  final bool reversed;
  final Widget child;

  ScrollPosition? get _position => controller.positions.length == 1
      ? controller.positions.single
      : null;

  /// Where a move of [delta] pixels would end up, or null when the row cannot move that way.
  double? _target(double delta) {
    final p = _position;
    if (p == null || !p.hasContentDimensions) return null;
    final to = (p.pixels + (reversed ? -delta : delta))
        .clamp(p.minScrollExtent, p.maxScrollExtent)
        .toDouble();
    return to == p.pixels ? null : to;
  }

  void _wheel(PointerSignalEvent event) {
    // A sideways wheel or touchpad already works. This is for the ordinary up and down wheel.
    if (event is! PointerScrollEvent || event.scrollDelta.dx != 0) return;
    final to = _target(event.scrollDelta.dy);
    if (to == null) return; // at the end, so the page behind can scroll
    GestureBinding.instance.pointerSignalResolver
        .register(event, (_) => _position?.jumpTo(to));
  }

  @override
  Widget build(BuildContext context) => Listener(
        onPointerSignal: _wheel,
        child: GestureDetector(
          supportedDevices: const {PointerDeviceKind.mouse},
          onHorizontalDragUpdate: (d) {
            final to = _target(-d.delta.dx);
            if (to != null) _position?.jumpTo(to);
          },
          child: RawScrollbar(
            controller: controller,
            thumbVisibility: _position != null || controller.positions.isEmpty,
            thickness: 4,
            radius: const Radius.circular(4),
            // A grey that shows on both the light screens and the dark editors.
            thumbColor: const Color(0x998A8A93),
            child: child,
          ),
        ),
      );
}
