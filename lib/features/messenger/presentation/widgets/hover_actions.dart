// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'package:material_ui/material_ui.dart';

/// Shows a small button at the corner of a message while the pointer is over it. The button opens the message menu,
/// so reacting, replying, forwarding, editing and deleting can be found without a long press.
class HoverActions extends StatefulWidget {
  const HoverActions(
      {super.key,
      required this.child,
      required this.onMore,
      required this.fg,
      required this.tint});
  final Widget child;
  final void Function(Offset at) onMore;
  final Color fg, tint;

  @override
  State<HoverActions> createState() => _HoverActionsState();
}

class _HoverActionsState extends State<HoverActions> {
  bool over = false;

  @override
  Widget build(BuildContext context) => MouseRegion(
        onEnter: (_) => setState(() => over = true),
        onExit: (_) => setState(() => over = false),
        child: Stack(children: [
          widget.child,
          if (over)
            Positioned(
              top: 5,
              right: 7,
              child: GestureDetector(
                onTapUp: (d) => widget.onMore(d.globalPosition),
                child: Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: widget.tint.withValues(alpha: 0.94)),
                  child: Icon(Icons.keyboard_arrow_down_rounded,
                      size: 20, color: widget.fg),
                ),
              ),
            ),
        ]),
      );
}
