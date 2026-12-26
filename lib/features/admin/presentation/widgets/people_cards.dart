import 'package:material_ui/material_ui.dart';
import '../../../../core/ui/live_refresh.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/ui.dart';
import '../../../messenger/presentation/widgets/people.dart' show avatar;
import '../../../social/data/repositories/social_repository.dart';
import '../../../social/presentation/screens/profile.dart' show openProfile;
import '../../../wallet/data/repositories/wallet_repository.dart';
import '../../data/repositories/admin_repository.dart';
import '../screens/staff.dart' show UserSheet;
import 'admin_cards.dart';

/// Who the people behind wallets and payments are: picture, name and profile.

const _batch = 60;
const _keep = Duration(minutes: 2);

final Map<String, (DateTime, Map<String, dynamic>)> _known = {};

/// Public profiles by user id. A lookup that fails leaves those people out, so money screens still work.
Future<Map<String, Map<String, dynamic>>> peopleFor(
    Iterable<Object?> userIds) async {
  final ids = {
    for (final id in userIds)
      if (id != null && '$id'.isNotEmpty) '$id'
  };
  final now = DateTime.now();
  final missing = [
    for (final id in ids)
      if (_known[id] == null || now.difference(_known[id]!.$1) > _keep) id
  ];
  for (var i = 0; i < missing.length; i += _batch * 4) {
    await Future.wait([
      for (var j = i; j < missing.length && j < i + _batch * 4; j += _batch)
        () async {
          try {
            final part = missing.sublist(
                j, j + _batch > missing.length ? missing.length : j + _batch);
            for (final p in await SocialRepository.getPeopleCards(part)) {
              _known['${p['id']}'] = (now, p);
            }
          } catch (_) {
            // Initials and email are shown instead.
          }
        }()
    ]);
  }
  return {
    for (final id in ids)
      if (_known[id] != null) id: _known[id]!.$2
  };
}

/// Every wallet with its owner's name and picture added, so lists can show them and search by them.
Future<List<Map<String, dynamic>>> walletsWithPeople() async {
  final wallets = [
    for (final w in await WalletRepository.getAllWallets())
      Map<String, dynamic>.from(w as Map)
  ];
  final people = await peopleFor(wallets.map((w) => w['userId']));
  for (final w in wallets) {
    final p = people['${w['userId']}'];
    if (p == null) continue;
    for (final k in const ['name', 'username', 'avatarUrl', 'headline']) {
      if (p[k] != null) w[k] = p[k];
    }
  }
  return wallets;
}

/// The profile fields added to a wallet, left out where the wallet's own facts are listed.
const profileKeys = {'name', 'username', 'avatarUrl', 'headline'};

String ownerName(Map w) {
  final name = '${w['name'] ?? ''}'.trim();
  return name.isEmpty ? '${w['accountNumber']}' : name;
}

Widget ownerFace(Map w, {double radius = 22}) =>
    avatar(ownerName(w), radius: radius, url: w['avatarUrl']);

/// The lines under an owner's name: email when the name is showing, then the username.
List<String> ownerLines(Map w) => [
      if (ownerName(w) != '${w['accountNumber']}') '${w['accountNumber']}',
      if ('${w['username'] ?? ''}'.isNotEmpty) '@${w['username']}',
    ];

/// The person at the top of a panel, with their profile and, for administrators, their account.
class PersonHeader extends StatefulWidget {
  const PersonHeader({super.key, required this.userId, this.email});
  final Object? userId;
  final String? email;

  @override
  State<PersonHeader> createState() => _PersonHeaderState();
}

class _PersonHeaderState extends State<PersonHeader> with LiveRefresh {
  @override
  Duration get liveEvery => const Duration(seconds: 30);

  @override
  Future<void> liveReload() => load();

  Map<String, dynamic> person = {};
  Map<String, dynamic> account = {};

  bool get administrator => Api.user['role'] == 'ADMIN';
  String get id => '${widget.userId ?? ''}';

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    if (id.isEmpty) return;
    final found = await peopleFor([id]);
    if (mounted) setState(() => person = found[id] ?? {});
    // The account record holds private details, which only administrators may read.
    if (!administrator) return;
    try {
      final u = Map<String, dynamic>.from(
          await AdminRepository.getAdminUsersById(id) as Map);
      if (mounted) setState(() => account = u);
    } catch (_) {
      // The public profile above is still shown.
    }
  }

  void openAccount() => showPanel<void>(context,
      title: 'Account',
      icon: Icons.person_outline,
      maxWidth: 760,
      builder: (c) => UserSheet(user: account, onChanged: () {}));

  @override
  Widget build(BuildContext context) {
    if (id.isEmpty) return const SizedBox.shrink();
    final name =
        '${person['name'] ?? account['name'] ?? widget.email ?? 'Member'}';
    final username = '${person['username'] ?? account['username'] ?? ''}';
    final headline = '${person['headline'] ?? ''}';
    final followers = (person['followers'] as num?)?.toInt();
    final muted = TextStyle(fontSize: 13.5, color: inkMuted);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          avatar(name,
              radius: 34,
              url: person['avatarUrl'] ?? account['profilePictureUrl']),
          const SizedBox(width: 14),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name,
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: strong)),
              if (username.isNotEmpty) Text('@$username', style: muted),
              if (headline.isNotEmpty) Text(headline, style: muted),
              if (followers != null)
                Text('$followers ${followers == 1 ? 'follower' : 'followers'}',
                    style: muted),
            ]),
          ),
        ]),
        const SizedBox(height: 12),
        Wrap(spacing: 10, runSpacing: 10, children: [
          bigAction('Public profile', Icons.open_in_new,
              () => openProfile(context, id)),
          if (account.isNotEmpty)
            bigAction('Account and actions', Icons.manage_accounts_outlined,
                openAccount),
        ]),
        if (account.isNotEmpty) ...[
          const SizedBox(height: 8),
          Facts([
            for (final r in <(String, Object?)>[
              ('Phone', account['phone']),
              ('Country', account['country']),
              ('City', account['city']),
              ('Role', account['role'] == null ? null : nice(account['role'])),
              (
                'Account',
                account['status'] == null ? null : nice(account['status'])
              ),
              (
                'Identity',
                account['kycStatus'] == null
                    ? null
                    : nice(account['kycStatus'])
              ),
            ])
              if (r.$2 != null && '${r.$2}'.isNotEmpty) (r.$1, '${r.$2}')
          ]),
        ],
      ]),
    );
  }
}

/// The biggest wallets as people: picture, name, share of the biggest and balance.
class TopWallets extends StatelessWidget {
  const TopWallets(
      {super.key,
      required this.balances,
      required this.wallets,
      required this.onTap,
      required this.format});

  /// Balance by account email, biggest first.
  final Map<String, num> balances;
  final List<Map<String, dynamic>> wallets;
  final void Function(String email) onTap;
  final String Function(num value) format;

  @override
  Widget build(BuildContext context) {
    if (balances.isEmpty) {
      return Text('Nothing yet', style: TextStyle(color: inkMuted));
    }
    final byEmail = {for (final w in wallets) '${w['accountNumber']}': w};
    var top = balances.values.fold<num>(0, (a, e) => e > a ? e : a);
    if (top <= 0) top = 1;
    return Column(children: [
      for (final e in balances.entries)
        InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => onTap(e.key),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(children: [
              ownerFace(byEmail[e.key] ?? {'accountNumber': e.key}, radius: 17),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(ownerName(byEmail[e.key] ?? {'accountNumber': e.key}),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: strong)),
                      const SizedBox(height: 5),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: LinearProgressIndicator(
                            value: (e.value / top)
                                .toDouble()
                                .clamp(0.0, 1.0)
                                .toDouble(),
                            minHeight: 6,
                            backgroundColor: tint,
                            color: accent),
                      ),
                    ]),
              ),
              const SizedBox(width: 10),
              Text(format(e.value),
                  style: TextStyle(fontSize: 13.5, color: inkMuted)),
              Icon(Icons.chevron_right, size: 18, color: inkMuted),
            ]),
          ),
        ),
    ]);
  }
}
