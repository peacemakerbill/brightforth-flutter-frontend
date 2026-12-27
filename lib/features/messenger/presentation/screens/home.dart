// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import '../../../../core/ui/nav.dart';
import 'package:material_ui/material_ui.dart';
import '../../../../core/ui/ui.dart';
import '../widgets/pills.dart';
import 'calls.dart';
import 'chats.dart';
import 'conversation.dart';
import 'sound_settings.dart';
import 'statuses.dart';

/// The Messages section: chats, statuses and calls. On a wide window the chat list sits beside the open conversation.
class MessagesHome extends StatefulWidget {
  const MessagesHome({super.key});
  @override
  State<MessagesHome> createState() => _MessagesHomeState();
}

class _MessagesHomeState extends State<MessagesHome> {
  static const wideFrom = 900.0;
  int tab = 0;
  final Set<int> opened = {0};
  ChatTarget? current;

  final pane = GlobalKey<NavigatorState>();
  bool wideNow = false;

  void pick(int i) {
    if (!closeScreens(pane)) return;
    setState(() {
      tab = i;
      opened.add(i);
    });
  }

  void show(ChatTarget? t) {
    if (!closeScreens(pane)) return;
    setState(() => current = t);
  }

  /// A chat asked for from somewhere else in the app.
  void asked() {
    final t = chatIntent.value;
    if (t == null || !mounted) return;
    chatIntent.value = null;
    if (!closeScreens(pane)) return;
    setState(() {
      tab = 0;
      current = t;
    });
    if (!wideNow) {
      contentNav.currentState?.push(MaterialPageRoute<void>(
          builder: (_) => conversation(t, onClose: null)));
    }
  }

  @override
  void initState() {
    super.initState();
    chatIntent.addListener(asked);
    WidgetsBinding.instance.addPostFrameCallback((_) => asked());
  }

  @override
  void dispose() {
    chatIntent.removeListener(asked);
    super.dispose();
  }

  Widget list(bool wide) => Container(
        color: surface,
        child: Column(children: [
          Padding(
            padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Row(children: [
              Expanded(
                child: SegmentedPills(
                    value: tab,
                    options: const ['Chats', 'Statuses', 'Calls'],
                    onChanged: pick),
              ),
              Builder(
                  builder: (inside) => IconButton(
                      tooltip: 'Message settings',
                      icon: Icon(Icons.settings_outlined, color: inkMuted),
                      onPressed: () =>
                          openScreen(inside, SoundSettingsScreen()))),
            ]),
          ),
          Expanded(
            child: IndexedStack(index: tab, children: [
              TickerMode(
                  enabled: tab == 0,
                  child: ChatsScreen(
                      selectedId: wide ? current?.chatId : null,
                      onOpen: wide ? show : null)),
              TickerMode(
                  enabled: tab == 1,
                  child:
                      opened.contains(1) ? StatusesTab() : SizedBox.shrink()),
              TickerMode(
                  enabled: tab == 2,
                  child: opened.contains(2) ? CallsTab() : SizedBox.shrink()),
            ]),
          ),
        ]),
      );

  Widget conversation(ChatTarget t, {required VoidCallback? onClose}) =>
      ConversationScreen(
        key: ValueKey(t.chatId),
        chatId: t.chatId,
        title: t.title,
        groupId: t.groupId,
        peerId: t.peerId,
        photo: t.photo,
        online: t.online,
        lastSeen: t.lastSeen,
        onClose: onClose,
      );

  Widget right() {
    final t = current;
    if (tab != 0 || t == null) return _Idle(tab: tab);
    return conversation(t, onClose: () => show(null));
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final wide = box.maxWidth >= wideFrom;
        wideNow = wide;
        if (!wide) return list(false);
        return PaneScope(
          pane: pane,
          child: Row(children: [
            SizedBox(width: 380, child: Builder(builder: (_) => list(true))),
            Container(width: 1, color: inkLine),
            Expanded(child: AreaNavigator(nav: pane, child: right())),
          ]),
        );
      });
}

class _Idle extends StatelessWidget {
  const _Idle({required this.tab});
  final int tab;

  @override
  Widget build(BuildContext context) {
    final (icon, title, body) = switch (tab) {
      1 => (
          Icons.auto_awesome_motion_outlined,
          'Statuses',
          'Updates from the people you follow appear in the list. Choose one to watch it.'
        ),
      2 => (
          Icons.call_outlined,
          'Calls',
          'Start a call from any conversation, or create a link and share it.'
        ),
      _ => (
          Icons.chat_bubble_outline,
          'Your messages',
          'Choose a conversation from the list, or start a new one.'
        ),
    };
    return Container(
      color: Look.p.bg,
      alignment: Alignment.center,
      padding: EdgeInsets.all(32),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 360),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
                shape: BoxShape.circle, color: accent.withValues(alpha: 0.12)),
            child: Icon(icon, size: 38, color: accent),
          ),
          SizedBox(height: 18),
          Text(title,
              style: TextStyle(
                  fontSize: 20, fontWeight: FontWeight.w700, color: strong)),
          SizedBox(height: 8),
          Text(body,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14.5, height: 1.4, color: inkMuted)),
        ]),
      ),
    );
  }
}
