// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'package:material_ui/material_ui.dart';
import '../../../../core/ui/ui.dart';

/// A rounded button. Filled for the main action, outlined for the others.
class PillButton extends StatelessWidget {
  const PillButton(this.label,
      {super.key, this.icon, this.onTap, this.filled = true});
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final fg = filled ? Colors.white : strong;
    return Opacity(
      opacity: onTap == null ? 0.5 : 1,
      child: Material(
        color: filled ? mineBubble : Colors.transparent,
        shape: StadiumBorder(
            side: filled ? BorderSide.none : BorderSide(color: inkLine)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 9),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (icon != null) ...[
                Icon(icon, size: 18, color: fg),
                SizedBox(width: 6),
              ],
              Text(label,
                  style: TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 14, color: fg)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// A small rounded filter, lit when it is on.
class PillChip extends StatelessWidget {
  const PillChip(this.label,
      {super.key, required this.on, required this.onTap});
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: on ? accent.withValues(alpha: 0.14) : Colors.transparent,
        shape: StadiumBorder(side: BorderSide(color: on ? accent : inkLine)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            child: Text(label,
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: on ? strong : inkMuted)),
          ),
        ),
      );
}

/// A row of options in one rounded track. The chosen one sits raised on it.
class SegmentedPills extends StatelessWidget {
  const SegmentedPills(
      {super.key,
      required this.value,
      required this.options,
      required this.onChanged});
  final int value;
  final List<String> options;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.all(4),
        decoration:
            BoxDecoration(color: tint, borderRadius: BorderRadius.circular(30)),
        child: Row(children: [
          for (var i = 0; i < options.length; i++)
            Expanded(
              child: Material(
                color: i == value ? surface : Colors.transparent,
                shape: StadiumBorder(
                    side: i == value
                        ? BorderSide(color: inkLine)
                        : BorderSide.none),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => onChanged(i),
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 9),
                    child: Center(
                      child: Text(options[i],
                          style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                              color: i == value ? strong : inkMuted)),
                    ),
                  ),
                ),
              ),
            ),
        ]),
      );
}

/// A round icon button on a quiet fill.
class RoundIcon extends StatelessWidget {
  const RoundIcon(this.icon, {super.key, required this.tooltip, this.onTap});
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(right: 6),
        child: Material(
          color: tint,
          shape: CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: IconButton(
              tooltip: tooltip,
              icon: Icon(icon, size: 20, color: strong),
              onPressed: onTap),
        ),
      );
}
