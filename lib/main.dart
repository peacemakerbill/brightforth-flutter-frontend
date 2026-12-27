import 'core/ui/nav.dart';
import 'core/intents.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'core/network/api.dart';
import 'core/ui/ui.dart';
import 'core/widgets/brand.dart';
import 'core/widgets/my_picture.dart';
import 'core/widgets/sign_out.dart';
import 'features/account/presentation/screens/security.dart';
import 'features/account/presentation/screens/appearance.dart';
import 'features/auth/presentation/widgets/prompt_watcher.dart';
import 'features/admin/presentation/screens/admin.dart';
import 'features/admin/presentation/screens/finance_hub.dart';
import 'features/ai/presentation/screens/assistant.dart';
import 'features/funding/presentation/screens/campaigns.dart';
import 'features/messenger/presentation/screens/calls.dart';
import 'features/messenger/presentation/screens/home.dart';
import 'features/social/presentation/screens/explore.dart';
import 'features/social/presentation/screens/feed.dart';
import 'features/auth/presentation/screens/login.dart';
import 'features/account/presentation/screens/profile.dart';
import 'features/wallet/presentation/screens/wallet.dart';
import 'features/account/presentation/screens/sponsor.dart';
import 'core/launch.dart';
import 'core/ui/scrolling.dart';

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  Launch.read(args);
  await appearance.load();
  runApp(const BrightSist());
}

class BrightSist extends StatefulWidget {
  const BrightSist({super.key});
  @override
  State<BrightSist> createState() => _BrightSistState();
}

class _BrightSistState extends State<BrightSist> with WidgetsBindingObserver {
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
        title: 'BrightSist',
        debugShowCheckedModeBanner: false,
        scrollBehavior: const AppScroll(),
        theme: brightsistTheme(),
        builder: (context, child) {
          final media = MediaQuery.of(context);
          return MediaQuery(
            data: media.copyWith(
                textScaler: TextScaler.linear(
                    media.textScaler.scale(1) * appearance.scale)),
            child: Stack(fit: StackFit.expand, children: [
              child ?? const SizedBox.shrink(),
              const ToastLayer(),
            ]),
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

  /// A tab asked for by a button elsewhere in the app.
  String? wanted;

  void _wanted() {
    final name = openTab.value;
    if (name == null) return;
    openTab.value = null;
    if (!closeScreens(contentNav)) return;
    setState(() => wanted = name);
  }

  @override
  void initState() {
    super.initState();
    openTab.addListener(_wanted);
    MyPicture.load();
  }

  @override
  void dispose() {
    openTab.removeListener(_wanted);
    super.dispose();
  }

  static const _hints = <String, String>{
    'Home': 'Posts and updates from the people you follow',
    'Fund': 'Browse campaigns, back them or start your own',
    'Social': 'Find people and follow what they share',
    'Messages': 'Chats, groups, statuses and calls',
    'AI': 'Ask the BrightSist assistant',
    'Wallet': 'Balance, deposits, transfers and withdrawals',
    'Finance': 'Money in and out, approvals, gateways, rates and finance settings',
    'Profile': 'Your profile, posts and details',
    'Sponsor': 'Your sponsor status and requests',
    'Admin': 'Staff tools for accounts, reviews, payments and reports',
  };

  String tip((IconData, IconData, String, Widget) x) =>
      _hints[x.$3] == null ? x.$3 : '${x.$3}\n${_hints[x.$3]}';

  Widget tipped((IconData, IconData, String, Widget) x, Widget child) =>
      Tooltip(
          message: tip(x),
          waitDuration: const Duration(milliseconds: 350),
          child: child);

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
    final role = Api.user['role'];
    final staff = const ['ADMIN', 'FINANCE'].contains(role);
    final admin = const ['MODERATOR', 'COMPLIANCE', 'ADMIN'].contains(role);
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
        Icons.auto_awesome_outlined,
        Icons.auto_awesome,
        'AI',
        const AssistantScreen()
      ),
      if (staff)
        (
          Icons.account_balance_outlined,
          Icons.account_balance,
          'Finance',
          const FinanceScreen()
        )
      else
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
      if (['USER', 'SPONSOR'].contains(role))
        (
          Icons.workspace_premium_outlined,
          Icons.workspace_premium,
          'Sponsor',
          const SponsorScreen()
        ),
      if (admin)
        (Icons.shield_outlined, Icons.shield, 'Admin', const AdminScreen()),
    ];
    if (wanted != null) {
      final at = items.indexWhere((x) => x.$3 == wanted);
      if (at >= 0) index = at;
      // Staff have no wallet tab.
      if (at < 0) walletIntent.value = null;
      wanted = null;
    }
    final wide = MediaQuery.sizeOf(context).width >= 900;
    void select(int i) {
      if (closeScreens(contentNav)) setState(() => index = i);
    }

    final area = AreaNavigator(
        nav: contentNav,
        child: KeyedSubtree(key: ValueKey(items[index].$3), child: items[index].$4));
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
            onPressed: () => openScreen(context, const AppearanceScreen()),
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
              LayoutBuilder(
                builder: (context, box) {
                  final roomy = MediaQuery.sizeOf(context).width >= 1200;
                  return SingleChildScrollView(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: box.maxHeight),
                      child: IntrinsicHeight(
                        child: NavigationRail(
                          selectedIndex: index,
                          onDestinationSelected: select,
                          extended: roomy,
                          minExtendedWidth: 200,
                          labelType: roomy
                              ? NavigationRailLabelType.none
                              : NavigationRailLabelType.all,
                          destinations: [
                            for (final x in items)
                              NavigationRailDestination(
                                  icon: tipped(x, navIcon(x, false)),
                                  selectedIcon: tipped(x, navIcon(x, true)),
                                  label: tipped(x, Text(x.$3))),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
              const VerticalDivider(width: 1),
              Expanded(child: area),
            ])
          : area,
      bottomNavigationBar: wide
          ? null
          : _BottomNav(
              selected: index,
              onSelect: select,
              items: [
                for (final x in items)
                  (navIcon(x, false), navIcon(x, true), x.$3, tip(x)),
              ],
            ),
    );
  }
}

/// The bar at the bottom on a narrow window. Every item shows its name, and the bar scrolls sideways when the items do not all fit.
class _BottomNav extends StatefulWidget {
  const _BottomNav(
      {required this.selected, required this.onSelect, required this.items});
  final int selected;
  final ValueChanged<int> onSelect;

  /// Icon, icon when selected, name, and the longer text shown on hover or long press.
  final List<(Widget, Widget, String, String)> items;

  @override
  State<_BottomNav> createState() => _BottomNavState();
}

class _BottomNavState extends State<_BottomNav> {
  late final List<GlobalKey> keys = [for (final _ in widget.items) GlobalKey()];

  @override
  void didUpdateWidget(covariant _BottomNav old) {
    super.didUpdateWidget(old);
    if (old.selected != widget.selected && widget.selected < keys.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final at = keys[widget.selected].currentContext;
        if (at != null && at.mounted) {
          Scrollable.ensureVisible(at,
              alignment: 0.5, duration: const Duration(milliseconds: 200));
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final fill = Theme.of(context).navigationBarTheme.backgroundColor;
    final on = Look.style.navPill ? accent : strong;
    return DecoratedBox(
      decoration: BoxDecoration(
          color: fill ?? surface,
          border: Border(top: BorderSide(color: inkLine))),
      child: SafeArea(
        top: false,
        child: LayoutBuilder(builder: (context, box) {
          final each = box.maxWidth / widget.items.length;
          final w = each < 76 ? 76.0 : each;
          return SizedBox(
            height: 64,
            child: HStrip(gap: 0, children: [
              for (var i = 0; i < widget.items.length; i++)
                SizedBox(
                  key: keys[i],
                  width: w,
                  child: Tooltip(
                    message: widget.items[i].$4,
                    waitDuration: const Duration(milliseconds: 350),
                    child: InkWell(
                      onTap: () => widget.onSelect(i),
                      child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                                height: 3,
                                width: 28,
                                margin: const EdgeInsets.only(bottom: 5),
                                color: i == widget.selected
                                    ? accent
                                    : Colors.transparent),
                            i == widget.selected
                                ? IconTheme(
                                    data: IconThemeData(color: on, size: 24),
                                    child: widget.items[i].$2)
                                : IconTheme(
                                    data:
                                        IconThemeData(color: inkMuted, size: 24),
                                    child: widget.items[i].$1),
                            const SizedBox(height: 3),
                            Text(widget.items[i].$3,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: i == widget.selected
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: i == widget.selected
                                        ? on
                                        : inkMuted)),
                          ]),
                    ),
                  ),
                ),
            ]),
          );
        }),
      ),
    );
  }
}

/// The round picture at the right of the top bar. It opens a menu with the person's name, their profile, security and Sign out.
class _AccountMenu extends StatelessWidget {
  const _AccountMenu({required this.onProfile, required this.onSignedOut});
  final VoidCallback onProfile, onSignedOut;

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
            await openScreen(context, const SecurityScreen());
          case 'out':
            await confirmSignOut(context, onSignedOut);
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
