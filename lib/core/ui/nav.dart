import 'package:material_ui/material_ui.dart';

/// The area beside the menu. Screens open inside it, so the menu stays where it is.
final contentNav = GlobalKey<NavigatorState>();

/// A section with a list on the left and what it opens on the right. Screens opened from the list go to the right.
class PaneScope extends InheritedWidget {
  const PaneScope({super.key, required this.pane, required super.child});
  final GlobalKey<NavigatorState> pane;

  static NavigatorState? of(BuildContext context) => context
      .getInheritedWidgetOfExactType<PaneScope>()
      ?.pane
      .currentState;

  @override
  bool updateShouldNotify(PaneScope old) => pane != old.pane;
}

/// Opens [screen] in the section's right side when there is one, and otherwise in the area beside the menu. A panel
/// that is in the way is closed first.
Future<T?> openScreen<T>(BuildContext context, Widget screen) {
  final route = MaterialPageRoute<T>(builder: (_) => screen);
  final root = Navigator.of(context, rootNavigator: true);
  final here = Navigator.of(context);
  if (here != root) return (PaneScope.of(context) ?? here).push(route);
  final area = contentNav.currentState;
  if (area == null) return here.push(route);
  root.popUntil((r) => r.isFirst);
  return area.push(route);
}

/// Closes what is open on top of a section. A screen with unsaved work stays and asks first, and the answer is false.
bool closeScreens(GlobalKey<NavigatorState> key) {
  final nav = key.currentState;
  if (nav == null) return true;
  var held = false;
  nav.popUntil((r) {
    if (r.isFirst) return true;
    return held = r.popDisposition == RoutePopDisposition.doNotPop;
  });
  if (held) nav.maybePop();
  return !held;
}

/// Holds the pages of one area, and lets the system's back button close them.
class AreaNavigator extends StatelessWidget {
  const AreaNavigator({super.key, required this.nav, required this.child});
  final GlobalKey<NavigatorState> nav;

  /// What shows when nothing is open on top.
  final Widget child;

  @override
  Widget build(BuildContext context) => NavigatorPopHandler(
        onPopWithResult: (_) => nav.currentState?.maybePop(),
        child: Navigator(
          key: nav,
          pages: [
            MaterialPage<void>(key: const ValueKey('area'), child: child)
          ],
          onDidRemovePage: (_) {},
        ),
      );
}
