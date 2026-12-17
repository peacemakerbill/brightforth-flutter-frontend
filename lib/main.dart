import 'package:material_ui/material_ui.dart';
import 'services/api.dart';
import 'utils/ui.dart';
import 'views/widgets/brand.dart';
import 'views/widgets/prompt_watcher.dart';
import 'views/admin/admin.dart';
import 'views/funding/campaigns.dart';
import 'views/messenger/calls.dart';
import 'views/messenger/home.dart';
import 'views/social/feed.dart';
import 'views/auth/login.dart';
import 'views/account/profile.dart';
import 'views/wallet/wallet.dart';
import 'views/account/sponsor.dart';

void main() => runApp(const Brightforth());

class Brightforth extends StatefulWidget {
  const Brightforth({super.key});
  @override
  State<Brightforth> createState() => _BrightforthState();
}

class _BrightforthState extends State<Brightforth> {
  late Future<bool> session = Api.restore();

  @override
  void initState() {
    super.initState();
    Api.onSessionEnded = () {
      if (mounted) changed();
    };
  }

  void changed() => setState(() {
        session = Future.value(Api.token != null);
      });

  @override
  Widget build(BuildContext context) => MaterialApp(
        key: ValueKey(Api.token != null),
        title: 'Brightforth',
        debugShowCheckedModeBanner: false,
        theme: brightforthTheme(),
        home: FutureBuilder<bool>(
          future: session,
          builder: (c, s) {
            if (s.connectionState != ConnectionState.done) {
              return const Scaffold(
                  backgroundColor: ink,
                  body: Center(child: BrandLogo(height: 64)));
            }
            return s.data == true
                ? PromptWatcher(
                    child: IncomingCalls(child: Home(onChanged: changed)))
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
    final admin = const ['MODERATOR', 'COMPLIANCE', 'FINANCE', 'ADMIN']
        .contains(Api.user['role']);
    final items = <(IconData, IconData, String, Widget)>[
      (Icons.home_outlined, Icons.home, 'Home', const FeedScreen()),
      (
        Icons.volunteer_activism_outlined,
        Icons.volunteer_activism,
        'Fund',
        const CampaignsScreen()
      ),
      (
        Icons.chat_bubble_outline,
        Icons.chat_bubble,
        'Messages',
        const MessagesHome()
      ),
      (
        Icons.account_balance_wallet_outlined,
        Icons.account_balance_wallet,
        'Wallet',
        const WalletScreen()
      ),
      (
        Icons.person_outline,
        Icons.person,
        'Profile',
        ProfileScreen(onSignedOut: widget.onChanged)
      ),
      if (['USER', 'SPONSOR'].contains(Api.user['role']))
        (
          Icons.workspace_premium_outlined,
          Icons.workspace_premium,
          'Sponsor',
          const SponsorScreen()
        ),
      if (admin)
        (Icons.shield_outlined, Icons.shield, 'Admin', const AdminScreen()),
    ];
    final wide = MediaQuery.sizeOf(context).width >= 900;
    void select(int i) => setState(() => index = i);
    return Scaffold(
      appBar: AppBar(
        title: Row(children: [
          const BrandMark(size: 30),
          const SizedBox(width: 10),
          Text('Brightforth  /  ${items[index].$3}'),
        ]),
      ),
      body: wide
          ? Row(children: [
              NavigationRail(
                backgroundColor: Colors.white,
                selectedIndex: index,
                onDestinationSelected: select,
                labelType: NavigationRailLabelType.all,
                destinations: [
                  for (final x in items)
                    NavigationRailDestination(
                        icon: Icon(x.$1),
                        selectedIcon: Icon(x.$2),
                        label: Text(x.$3)),
                ],
              ),
              const VerticalDivider(width: 1),
              Expanded(child: items[index].$4),
            ])
          : items[index].$4,
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: index,
              onDestinationSelected: select,
              destinations: [
                for (final x in items)
                  NavigationDestination(
                      icon: Icon(x.$1), selectedIcon: Icon(x.$2), label: x.$3),
              ],
            ),
    );
  }
}
