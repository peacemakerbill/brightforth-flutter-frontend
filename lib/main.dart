import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'core/network/api.dart';
import 'core/ui/ui.dart';
import 'core/widgets/brand.dart';
import 'features/account/presentation/screens/appearance.dart';
import 'features/auth/presentation/widgets/prompt_watcher.dart';
import 'features/admin/presentation/screens/admin.dart';
import 'features/funding/presentation/screens/campaigns.dart';
import 'features/messenger/presentation/screens/calls.dart';
import 'features/messenger/presentation/screens/home.dart';
import 'features/social/presentation/screens/explore.dart';
import 'features/social/presentation/screens/feed.dart';
import 'features/auth/presentation/screens/login.dart';
import 'features/account/presentation/screens/profile.dart';
import 'features/wallet/presentation/screens/wallet.dart';
import 'features/account/presentation/screens/sponsor.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await appearance.load();
  runApp(const Brightforth());
}

class Brightforth extends StatefulWidget {
  const Brightforth({super.key});
  @override
  State<Brightforth> createState() => _BrightforthState();
}

class _BrightforthState extends State<Brightforth> with WidgetsBindingObserver {
  late Future<bool> session = Api.restore();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    appearance.addListener(_restyle);
    Api.onSessionEnded = () {
      if (mounted) changed();
    };
  }

  @override
  void dispose() {
    appearance.removeListener(_restyle);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _restyle() {
    if (mounted) setState(() {});
  }

  @override
  void didChangePlatformBrightness() => appearance.deviceChanged();

  void changed() => setState(() {
        session = Future.value(Api.token != null);
      });

  @override
  Widget build(BuildContext context) => MaterialApp(
        key: ValueKey(Api.token != null),
        title: 'Brightforth',
        debugShowCheckedModeBanner: false,
        theme: brightforthTheme(),
        builder: (context, child) {
          final media = MediaQuery.of(context);
          return MediaQuery(
            data: media.copyWith(
                textScaler: TextScaler.linear(
                    media.textScaler.scale(1) * appearance.scale)),
            child: child ?? const SizedBox.shrink(),
          );
        },
        home: FutureBuilder<bool>(
          future: session,
          builder: (c, s) {
            if (s.connectionState != ConnectionState.done) {
              return const Scaffold(
                  backgroundColor: ink,
                  body: Center(child: BrandLogo(height: 64, animate: !kIsWeb)));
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
      (Icons.groups_outlined, Icons.groups, 'Social', const SocialScreen()),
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
        title: Row(mainAxisSize: MainAxisSize.min, children: [
          BrandLogo(height: 30, onDark: Look.dark),
          if (wide) ...[
            const SizedBox(width: 18),
            Container(width: 1, height: 20, color: inkLine),
            const SizedBox(width: 18),
            Text(items[index].$3,
                style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                    color: inkMuted)),
          ],
        ]),
        actions: [
          IconButton(
            icon: const Icon(Icons.palette_outlined),
            tooltip: 'Appearance',
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const AppearanceScreen())),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: wide
          ? Row(children: [
              NavigationRail(
                selectedIndex: index,
                onDestinationSelected: select,
                labelType: Look.style.navLabels
                    ? NavigationRailLabelType.all
                    : NavigationRailLabelType.none,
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
          : DecoratedBox(
              decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: inkLine))),
              child: NavigationBar(
                selectedIndex: index,
                onDestinationSelected: select,
                destinations: [
                  for (final x in items)
                    NavigationDestination(
                        icon: Icon(x.$1),
                        selectedIcon: Icon(x.$2),
                        label: x.$3),
                ],
              ),
            ),
    );
  }
}
