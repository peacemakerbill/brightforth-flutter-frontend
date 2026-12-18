// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'package:material_ui/material_ui.dart';
import '../../../../core/ui/ui.dart';
import 'calls.dart';
import 'chats.dart';
import 'statuses.dart';

/// The Messages section: chats, statuses and calls.
class MessagesHome extends StatelessWidget {
  const MessagesHome({super.key});

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 3,
        child: Column(children: [
          Material(
            color: surface,
            child: TabBar(
              labelColor: strong,
              indicatorColor: accent,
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
