import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'core/network/api.dart';
import 'core/ui/ui.dart';
import 'core/widgets/brand.dart';
import 'core/widgets/my_picture.dart';
import 'features/account/presentation/screens/security.dart';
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
  void initState() {
    super.initState();
    MyPicture.load();
  }

  Widget navIcon((IconData, IconData, String, Widget) x, bool selected) {
    if (x.$3 != 'Profile') return Icon(selected ? x.$2 : x.$1);
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
              width: 2, color: selected ? accent : Colors.transparent)),
      child: const MyAvatar(radius: 11),
    );
  }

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
          const SizedBox(width: 4),
          _AccountMenu(
              onProfile: () =>
                  select(items.indexWhere((x) => x.$3 == 'Profile')),
              onSignedOut: widget.onChanged),
          const SizedBox(width: 14),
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
                        icon: navIcon(x, false),
                        selectedIcon: navIcon(x, true),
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
                        icon: navIcon(x, false),
                        selectedIcon: navIcon(x, true),
                        label: x.$3),
                ],
              ),
            ),
    );
  }
}

/// The round picture at the right of the top bar. It opens a menu with the person's name, their profile, security and Sign out.
class _AccountMenu extends StatelessWidget {
  const _AccountMenu({required this.onProfile, required this.onSignedOut});
  final VoidCallback onProfile, onSignedOut;

  Future<void> _signOut(BuildContext context) async {
    final yes = await confirmPanel(context,
        title: 'Sign out of Brightforth?',
        message:
            'You will need to sign in again to use your account on this device.',
        confirm: 'Sign out',
        danger: true,
        icon: Icons.logout);
    if (!yes) return;
    await Api.logout();
    onSignedOut();
  }

  static PopupMenuItem<String> _item(String value, IconData icon, String label,
          {bool danger = false}) =>
      PopupMenuItem<String>(
        value: value,
        child: Row(children: [
          Icon(icon, size: 20, color: danger ? coral : inkMuted),
          const SizedBox(width: 12),
          Text(label,
              style: TextStyle(
                  fontWeight: FontWeight.w600, color: danger ? coral : strong)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final email = (Api.user['email'] ?? '').toString();
    final username = (Api.user['username'] ?? '').toString();
    final line = email.isNotEmpty
        ? email
        : username.isNotEmpty
            ? '@$username'
            : '';
    return PopupMenuButton<String>(
      tooltip: 'Your account',
      offset: const Offset(0, 46),
      onSelected: (v) async {
        switch (v) {
          case 'profile':
            onProfile();
          case 'security':
            await Navigator.push(context,
                MaterialPageRoute(builder: (_) => const SecurityScreen()));
          case 'out':
            await _signOut(context);
        }
      },
      itemBuilder: (c) => [
        PopupMenuItem<String>(
          enabled: false,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: SizedBox(
            width: 240,
            child: Row(children: [
              const MyAvatar(radius: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(myDisplayName(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                              color: strong)),
                      if (line.isNotEmpty)
                        Text(line,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12.5, color: inkMuted)),
                    ]),
              ),
            ]),
          ),
        ),
        const PopupMenuDivider(),
        _item('profile', Icons.person_outline, 'Your profile'),
        _item('security', Icons.shield_outlined, 'Security'),
        const PopupMenuDivider(),
        _item('out', Icons.logout, 'Sign out', danger: true),
      ],
      child: Container(
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: inkLine, width: 1.5)),
        child: const MyAvatar(radius: 16),
      ),
    );
  }
}
