import 'package:flutter/material.dart';
import 'api.dart';
import 'ui.dart';
import 'screens/admin.dart';
import 'screens/campaigns.dart';
import 'screens/chat.dart';
import 'screens/feed.dart';
import 'screens/login.dart';
import 'screens/profile.dart';
import 'screens/wallet.dart';

void main() => runApp(const Brightforth());

class Brightforth extends StatefulWidget {
  const Brightforth({super.key});
  @override
  State<Brightforth> createState() => _BrightforthState();
}

class _BrightforthState extends State<Brightforth> {
  late Future<bool> session = Api.restore();

  void changed() => setState(() {
        session = Future.value(Api.token != null);
      });

  @override
  Widget build(BuildContext context) => MaterialApp(
        key: ValueKey(Api.token),
        title: 'Brightforth',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
              seedColor: forest, primary: forest, secondary: gold),
          scaffoldBackgroundColor: cream,
        ),
        home: FutureBuilder<bool>(
          future: session,
          builder: (c, s) {
            if (s.connectionState != ConnectionState.done) {
              return const Scaffold(
                  body: Center(child: CircularProgressIndicator()));
            }
            return s.data == true
                ? Home(onChanged: changed)
                : LoginScreen(onSignedIn: changed);
          },
        ),
      );
}

class Home extends StatefulWidget {
  const Home({super.key, required this.onChanged});
  final VoidCallback onChanged;
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int index = 0;

  @override
  Widget build(BuildContext context) {
    final admin = Api.user['role'] == 'ADMIN';
    final pages = <Widget>[
      const FeedScreen(),
      const CampaignsScreen(),
      const ConversationsScreen(),
      const WalletScreen(),
      ProfileScreen(onSignedOut: widget.onChanged),
      if (admin) const AdminScreen(),
    ];
    return Scaffold(
      appBar: AppBar(
          title: const Text('Brightforth'),
          backgroundColor: forest,
          foregroundColor: cream),
      body: pages[index],
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (i) => setState(() => index = i),
        destinations: [
          const NavigationDestination(
              icon: Icon(Icons.home_outlined), label: 'Home'),
          const NavigationDestination(
              icon: Icon(Icons.volunteer_activism_outlined), label: 'Fund'),
          const NavigationDestination(
              icon: Icon(Icons.chat_bubble_outline), label: 'Messages'),
          const NavigationDestination(
              icon: Icon(Icons.account_balance_wallet_outlined),
              label: 'Wallet'),
          const NavigationDestination(
              icon: Icon(Icons.person_outline), label: 'Profile'),
          if (admin)
            const NavigationDestination(
                icon: Icon(Icons.shield_outlined), label: 'Admin'),
        ],
      ),
    );
  }
}
