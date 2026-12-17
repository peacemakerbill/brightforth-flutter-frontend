import 'package:material_ui/material_ui.dart';
import '../../../../core/ui/ui.dart';
import 'calls.dart';
import 'chats.dart';
import 'statuses.dart';

/// The Messages section: chats, statuses and calls.
class MessagesHome extends StatelessWidget {
  const MessagesHome({super.key});

  @override
  Widget build(BuildContext context) => const DefaultTabController(
        length: 3,
        child: Column(children: [
          Material(
            color: Colors.white,
            child: TabBar(
              labelColor: ink,
              indicatorColor: coral,
              tabs: [
                Tab(text: 'Chats'),
                Tab(text: 'Statuses'),
                Tab(text: 'Calls'),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
                children: [ChatsScreen(), StatusesTab(), CallsTab()]),
          ),
        ]),
      );
}
