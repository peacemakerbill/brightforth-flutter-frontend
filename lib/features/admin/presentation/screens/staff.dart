import 'package:material_ui/material_ui.dart';
import '../../../../core/ui/ui.dart';
import '../../../account/presentation/screens/protect.dart';
import '../../../messenger/presentation/widgets/people.dart' show avatar;
import '../../../social/data/repositories/social_repository.dart';
import '../../../social/presentation/screens/profile.dart' show openProfile;
import '../../../social/presentation/widgets/profile_parts.dart'
    show ProfileHeader, ProfileStat;
import '../../data/repositories/admin_repository.dart';
import '../widgets/admin_cards.dart';

const roles = [
  'USER',
  'SPONSOR',
  'MODERATOR',
  'COMPLIANCE',
  'FINANCE',
  'ADMIN'
];

Widget kycDocuments(BuildContext context, dynamic u) => Wrap(children: [
      TextButton(
          onPressed: () => viewKycFile(context, u['id'], 'document'),
          child: const Text('View document')),
      TextButton(
          onPressed: () => viewKycFile(context, u['id'], 'selfie'),
          child: const Text('View selfie')),
    ]);

Future<bool> sure(BuildContext context, String question) async =>
    await confirmPanel(context, title: question, confirm: 'Yes');

Future<String?> choose(
        BuildContext context, String title, List<String> options) =>
    pickOne<String>(
        context, title, [for (final o in options) PickOption<String>(o, o)]);

/// Everyone with an account: a card for each, filters on top, and a profile with every action behind each card.
class UsersTab extends StatefulWidget {
  const UsersTab({super.key});
  @override
  State<UsersTab> createState() => _UsersTabState();
}

class _UsersTabState extends State<UsersTab> {
  final search = TextEditingController();
  List items = [];
  int total = 0, page = 0;
  String role = '', status = '';
  bool loading = true;
  Map<String, dynamic>? stats;

  @override
  void initState() {
    super.initState();
    load();
    loadStats();
  }

  Future<void> loadStats() async {
    try {
      final s = Map<String, dynamic>.from(
          await AdminRepository.getAdminStats() as Map);
      if (mounted) setState(() => stats = s);
    } catch (_) {
      // The numbers are a summary. The list works without them.
    }
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  int _req = 0;

  Future<void> load() async {
    final mine = ++_req;
    setState(() => loading = true);
    await attempt(context, () async {
      final q = Uri(queryParameters: {
        'q': search.text.trim(),
        'role': role,
        'status': status,
        'page': '$page',
      }).query;
      final r = await AdminRepository.getAdminUsers(q);
      if (mine != _req) return;
      items = r['items'] as List;
      total = (r['total'] as num).toInt();
    });
    if (mounted && mine == _req) setState(() => loading = false);
    loadStats();
  }

  void only({String r = '', String s = ''}) {
    role = r;
    status = s;
    page = 0;
    load();
  }

  Widget statTiles() {
    final s = stats;
    if (s == null) return const SizedBox.shrink();
    final roleCounts = Map<String, dynamic>.from((s['roles'] as Map?) ?? {});
    final statusCounts =
        Map<String, dynamic>.from((s['statuses'] as Map?) ?? {});
    final tiles = <Widget>[
      StatTile('Everyone', s['total'],
          selected: role.isEmpty && status.isEmpty, onTap: only),
      StatTile('Sponsors', roleCounts['SPONSOR'],
          selected: role == 'SPONSOR', onTap: () => only(r: 'SPONSOR')),
      StatTile('Suspended', statusCounts['SUSPENDED'],
          tone: Tone.warn,
          selected: status == 'SUSPENDED',
          onTap: () => only(s: 'SUSPENDED')),
      StatTile('Banned', statusCounts['BANNED'],
          tone: Tone.bad,
          selected: status == 'BANNED',
          onTap: () => only(s: 'BANNED')),
      StatTile('Identity checks waiting', s['kycPending'], tone: Tone.warn),
      StatTile('Sponsor requests waiting', s['sponsorPending'],
          tone: Tone.warn),
    ];
    return SizedBox(
      height: 70,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: tiles.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (_, i) => tiles[i],
      ),
    );
  }

  Future<void> create() async {
    final v = await ask(context, 'Create an account', [
      'First name',
      'Last name',
      'Email',
      'Phone, with country code',
      'Country code, like KE',
      'Password (leave empty to email a code)',
    ]);
    if (v == null || !mounted) return;
    final r = await choose(context, 'Role', roles);
    if (r == null || !mounted) return;
    await attempt(context, () async {
      await AdminRepository.postAdminUsers({
        'firstName': v[0],
        'lastName': v[1],
        'email': v[2],
        'phone': v[3],
        'country': v[4].toUpperCase(),
        'password': v[5],
        'role': r,
      });
      if (mounted) toast(context, 'Account created');
    });
    if (mounted) await load();
  }

  Future<void> openUser(Map<String, dynamic> u) async {
    await showPanel<void>(context,
        title: 'Account',
        icon: Icons.person_outline,
        maxWidth: 760,
        builder: (c) => UserSheet(user: u, onChanged: load));
    if (mounted) await load();
  }

  Widget userCard(Map<String, dynamic> u) {
    final name = '${u['name'] ?? ''}'.trim();
    final st = '${u['status'] ?? 'ACTIVE'}';
    final kyc = '${u['kycStatus'] ?? 'NONE'}';
    final phone = '${u['phone'] ?? ''}';
    final username = '${u['username'] ?? ''}';
    return AdminCard(
      leading: avatar(name, radius: 27, url: u['profilePictureUrl']),
      title: name.isEmpty ? 'Unnamed account' : name,
      subtitle: '${u['email'] ?? ''}',
      lines: [
        if (username.isNotEmpty) '@$username',
        if (phone.isNotEmpty) phone,
      ],
      tags: [
        AdminTag('${u['role'] ?? 'USER'}', tone: Tone.quiet),
        if (st != 'ACTIVE') AdminTag(st),
        if (kyc == 'VERIFIED')
          const AdminTag('ID verified', tone: Tone.good)
        else if (kyc == 'PENDING')
          const AdminTag('ID pending', tone: Tone.warn),
      ],
      onTap: () => openUser(u),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        floatingActionButton: FloatingActionButton.extended(
            onPressed: create,
            icon: const Icon(Icons.person_add_alt),
            label: const Text('New user')),
        body: RefreshIndicator(
          onRefresh: load,
          child: ListView(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
              children: [
                statTiles(),
                const SizedBox(height: 12),
                Wrap(
                    spacing: 12,
                    runSpacing: 10,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SizedBox(
                        width: 340,
                        child: LiveSearch(
                            controller: search,
                            hint: 'Name, email, phone or username',
                            onQuery: (_) {
                              page = 0;
                              load();
                            }),
                      ),
                      FilterPill<String>(
                        label: 'Role',
                        value: role,
                        options: {'': 'All roles', for (final r in roles) r: r},
                        onChanged: (v) {
                          role = v;
                          page = 0;
                          load();
                        },
                      ),
                      FilterPill<String>(
                        label: 'Status',
                        value: status,
                        options: {
                          '': 'All statuses',
                          for (final s in const [
                            'ACTIVE',
                            'DEACTIVATED',
                            'SUSPENDED',
                            'BANNED',
                            'ARCHIVED'
                          ])
                            s: s
                        },
                        onChanged: (v) {
                          status = v;
                          page = 0;
                          load();
                        },
                      ),
                    ]),
                if (loading)
                  const Padding(
                      padding: EdgeInsets.only(top: 12),
                      child: LinearProgressIndicator()),
                const SizedBox(height: 12),
                if (!loading && items.isEmpty)
                  const EmptyState('No account matches',
                      icon: Icons.search_off)
                else
                  AdminGrid(children: [
                    for (final u in items)
                      userCard(Map<String, dynamic>.from(u as Map)),
                  ]),
                const SizedBox(height: 8),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  IconButton(
                      icon: const Icon(Icons.chevron_left),
                      onPressed: page == 0
                          ? null
                          : () {
                              page--;
                              load();
                            }),
                  Text('Page ${page + 1}   $total accounts'),
                  IconButton(
                      icon: const Icon(Icons.chevron_right),
                      onPressed: (page + 1) * 25 >= total
                          ? null
                          : () {
                              page++;
                              load();
                            }),
                ]),
              ]),
        ),
      );
}

/// One account in full: the person as others see them, what the account holds, and everything staff can do to it.
class UserSheet extends StatefulWidget {
  const UserSheet({super.key, required this.user, required this.onChanged});
  final Map<String, dynamic> user;
  final VoidCallback onChanged;

  @override
  State<UserSheet> createState() => _UserSheetState();
}

class _UserSheetState extends State<UserSheet> {
  late Map<String, dynamic> u = Map<String, dynamic>.from(widget.user);
  Map<String, dynamic>? social;

  dynamic get id => u['id'];
  String get name {
    final n = '${u['name'] ?? ''}'.trim();
    return n.isEmpty ? 'this account' : n;
  }

  @override
  void initState() {
    super.initState();
    Future.microtask(reload);
  }

  Future<void> reload() async {
    try {
      final fresh = Map<String, dynamic>.from(
          await AdminRepository.getAdminUsersById(id) as Map);
      if (mounted) setState(() => u = {...u, ...fresh});
    } catch (_) {
      // What the list already showed stays on screen.
    }
    try {
      final s = Map<String, dynamic>.from(
          await SocialRepository.getProfilesById(id) as Map);
      if (mounted) setState(() => social = s);
    } catch (_) {
      // Not everyone has a profile page yet.
    }
  }

  Future<void> run(Future<dynamic> Function() action,
      {String done = 'Done'}) async {
    await attempt(context, () async {
      await action();
      if (mounted) toast(context, done);
    });
    if (!mounted) return;
    await reload();
    widget.onChanged();
  }

  Future<void> edit() async {
    const fields = <(String, String, String?)>[
      ('firstName', 'First name', null),
      ('middleName', 'Middle name', null),
      ('lastName', 'Last name', null),
      ('email', 'Email', null),
      ('phone', 'Phone', 'With country code'),
      ('country', 'Country code', 'Two letters, like KE'),
      ('city', 'City', null),
      ('region', 'Region', null),
      ('address1', 'Address line 1', null),
      ('address2', 'Address line 2', null),
      ('postalCode', 'Postal code', null),
      ('dateOfBirth', 'Date of birth', 'Like 1998-07-24'),
    ];
    final v = await askForm(
        context,
        'Edit $name',
        [
          for (final f in fields)
            PanelField(f.$2,
                hint: f.$3,
                initial: '${u[f.$1] ?? ''}',
                keyboard: f.$1 == 'email'
                    ? TextInputType.emailAddress
                    : (f.$1 == 'phone' ? TextInputType.phone : null)),
        ],
        subtitle: 'Change what you need. Whatever you leave alone stays as it is.',
        confirm: 'Save',
        icon: Icons.edit_outlined);
    if (v == null || !mounted) return;
    final body = <String, Object>{};
    for (var i = 0; i < fields.length; i++) {
      final key = fields[i].$1;
      final now = v[i].trim();
      final before = '${u[key] ?? ''}';
      if (now == before) continue;
      if (now.isEmpty && key != 'middleName' && key != 'address2') continue;
      body[key] = key == 'country' ? now.toUpperCase() : now;
    }
    if (body.isEmpty) {
      toast(context, 'Nothing was changed');
      return;
    }
    await run(() => AdminRepository.putAdminUsersById(id, body),
        done: 'Details saved');
  }

  Future<void> changeRole() async {
    final r = await choose(context, 'New role for $name', roles);
    if (r == null) return;
    await run(() => AdminRepository.putAdminUsersRole(id, {'role': r}),
        done: 'Role changed');
  }

  Future<void> makeActive() => run(
      () => AdminRepository.putAdminUsersStatus(id, {'status': 'ACTIVE'}),
      done: 'The account is active again');

  Future<void> suspend() async {
    final v = await ask(context, 'Suspend $name', [
      'Reason, shown to the user',
      'Days (empty means until you lift it)'
    ]);
    if (v == null) return;
    await run(
        () => AdminRepository.putAdminUsersStatus(id, {
              'status': 'SUSPENDED',
              'reason': v[0],
              'days': int.tryParse(v[1]),
            }),
        done: 'Account suspended');
  }

  Future<void> restrict(String what, String to) async {
    final v = await ask(context, '$what $name', ['Reason, shown to the user']);
    if (v == null) return;
    await run(
        () => AdminRepository.putAdminUsersStatus(
            id, {'status': to, 'reason': v[0]}),
        done: 'Done');
  }

  Future<void> setIdentity() async {
    final s = await choose(context, 'Identity status',
        ['NONE', 'PENDING', 'VERIFIED', 'REJECTED']);
    if (s == null) return;
    await run(
        () => AdminRepository.putAdminUsersVerification(id, {'kycStatus': s}),
        done: 'Identity status set');
  }

  Future<void> setSponsor() async {
    final s = await choose(
        context, 'Sponsor status', ['NONE', 'PENDING', 'APPROVED', 'REJECTED']);
    if (s == null) return;
    await run(
        () =>
            AdminRepository.putAdminUsersVerification(id, {'sponsorStatus': s}),
        done: 'Sponsor status set');
  }

  Future<void> newPassword() async {
    final v =
        await ask(context, 'New password for $name', ['10 characters or more']);
    if (v == null) return;
    await run(() => AdminRepository.putAdminUsersPassword(id, {'password': v[0]}),
        done: 'Password changed');
  }

  Future<void> resetCode() => run(
      () => AdminRepository.postAdminUsersPasswordReset(id, {}),
      done: 'A reset code was sent');

  Future<void> signOutEverywhere() => run(
      () => AdminRepository.postAdminUsersLogout(id, {}),
      done: 'Signed out everywhere');

  Future<void> resetTwoFactor() async {
    if (!await sure(context, 'Turn off two-factor for $name?') || !mounted) {
      return;
    }
    await run(() => AdminRepository.deleteAdminUsers2fa(id),
        done: 'Two-factor is off');
  }

  Future<void> setChannel() async {
    final c = await choose(context, 'Send their codes by', ['EMAIL', 'SMS']);
    if (c == null) return;
    await run(() => AdminRepository.putAdminUsersOtpChannel(id, {'channel': c}),
        done: 'Code channel set');
  }

  Future<void> remove() async {
    if (!await sure(context,
            'Delete $name for good? Their wallet and campaigns are not moved. Ban or archive is usually safer.') ||
        !mounted) {
      return;
    }
    var deleted = false;
    await attempt(context, () async {
      await AdminRepository.deleteAdminUsersById(id);
      deleted = true;
    });
    if (!deleted || !mounted) return;
    widget.onChanged();
    toast(context, 'Account deleted');
    Navigator.pop(context);
  }

  List<(String, String)> rows(String status, String kyc, String sponsor) {
    String v(String k) => '${u[k] ?? ''}';
    final address = [
      v('address1'),
      v('address2'),
      v('city'),
      v('region'),
      v('postalCode')
    ].where((e) => e.isNotEmpty).join(', ');
    final all = <(String, String)>[
      ('Email', v('email')),
      ('Phone', v('phone')),
      ('Country', v('country')),
      ('Address', address),
      ('Date of birth', v('dateOfBirth')),
      ('Role', nice(v('role'))),
      ('Account', nice(status)),
      ('Identity', nice(kyc)),
      ('Sponsor', nice(sponsor)),
      ('User id', v('id')),
    ];
    return [
      for (final r in all)
        if (r.$2.isNotEmpty) r
    ];
  }

  @override
  Widget build(BuildContext context) {
    final p = Map<String, dynamic>.from((social?['profile'] as Map?) ?? {});
    final status = '${u['status'] ?? 'ACTIVE'}';
    final active = status == 'ACTIVE';
    final kyc = '${u['kycStatus'] ?? 'NONE'}';
    final sponsor = '${u['sponsorStatus'] ?? 'NONE'}';
    final reason = '${u['statusReason'] ?? ''}';
    final until = DateTime.tryParse('${u['suspendedUntil'] ?? ''}')?.toLocal();
    String text(String k) => '${p[k] ?? ''}';
    final place = ['${u['city'] ?? ''}', '${u['country'] ?? ''}']
        .where((e) => e.isNotEmpty)
        .join(', ');
    final username = '${social?['username'] ?? u['username'] ?? ''}';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ProfileHeader(
        name: '${social?['name'] ?? u['name'] ?? 'Member'}',
        username: username,
        headline: text('headline'),
        bio: text('bio'),
        location: text('location').isEmpty ? place : text('location'),
        avatarUrl: p['avatarUrl'] ?? u['profilePictureUrl'],
        coverUrl: p['coverUrl'],
        skills: [for (final s in (p['skills'] as List?) ?? const []) '$s'],
        stats: [
          ProfileStat(label: 'Posts', value: social?['posts']),
          ProfileStat(label: 'Followers', value: social?['followers']),
          ProfileStat(label: 'Following', value: social?['following']),
        ],
        badges: [
          AdminTag('${u['role'] ?? 'USER'}', tone: Tone.quiet),
          AdminTag(status),
          if (kyc == 'VERIFIED')
            const AdminTag('ID verified', tone: Tone.good)
          else if (kyc == 'PENDING')
            const AdminTag('ID pending', tone: Tone.warn),
          if (sponsor == 'APPROVED')
            const AdminTag('Sponsor', tone: Tone.good)
          else if (sponsor == 'PENDING')
            const AdminTag('Sponsor request waiting', tone: Tone.warn),
        ],
        actions: Wrap(spacing: 10, runSpacing: 10, children: [
          bigAction('Edit details', Icons.edit_outlined, edit, primary: true),
          bigAction('Change role', Icons.badge_outlined, changeRole),
          if (active)
            bigAction('Suspend', Icons.pause_circle_outline, suspend)
          else
            bigAction('Activate', Icons.check_circle_outline, makeActive,
                primary: true),
          bigAction('Public profile', Icons.open_in_new,
              () => openProfile(context, '$id')),
        ]),
      ),
      if (!active)
        Padding(
          padding: const EdgeInsets.only(top: 16),
          child: PanelNote(
              '${nice(status)}${until == null ? '' : ' until ${until.toString().split('.').first}'}${reason.isEmpty ? '' : '. Reason: $reason'}',
              icon: Icons.block,
              color: toneColor(Tone.bad)),
        ),
      const AdminSection('Account details'),
      Facts(rows(status, kyc, sponsor)),
      const AdminSection('Account'),
      ActionList([
        ActionItem('Edit details', Icons.edit_outlined, edit,
            hint: 'Name, email, phone, address and date of birth'),
        ActionItem('Change role', Icons.badge_outlined, changeRole,
            hint: 'Currently ${nice(u['role'])}'),
      ]),
      const AdminSection('Access'),
      ActionList([
        if (active) ...[
          ActionItem('Suspend', Icons.pause_circle_outline, suspend,
              hint: 'For a number of days, or until you lift it'),
          ActionItem('Ban', Icons.block, () => restrict('Ban', 'BANNED'),
              hint: 'They cannot sign in', danger: true),
          ActionItem('Deactivate', Icons.person_off_outlined,
              () => restrict('Deactivate', 'DEACTIVATED')),
          ActionItem('Archive', Icons.archive_outlined,
              () => restrict('Archive', 'ARCHIVED')),
        ] else
          ActionItem('Activate', Icons.check_circle_outline, makeActive,
              hint: 'Let them sign in again'),
      ]),
      const AdminSection('Verification'),
      ActionList([
        ActionItem('Set identity status', Icons.verified_user_outlined,
            setIdentity,
            hint: 'Currently ${nice(kyc)}'),
        ActionItem('Set sponsor status', Icons.volunteer_activism_outlined,
            setSponsor,
            hint: 'Currently ${nice(sponsor)}'),
      ]),
      const AdminSection('Security'),
      ActionList([
        ActionItem('Set a new password', Icons.password_outlined, newPassword),
        ActionItem('Send a reset code', Icons.mark_email_read_outlined,
            resetCode,
            hint: 'They choose their own password'),
        ActionItem('Sign out everywhere', Icons.logout, signOutEverywhere),
        ActionItem('Reset two-factor', Icons.phonelink_lock_outlined,
            resetTwoFactor,
            hint: 'For someone who lost their authenticator'),
        ActionItem('Set code channel', Icons.sms_outlined, setChannel,
            hint: 'Email or text message'),
      ]),
      const AdminSection('Danger zone'),
      ActionList([
        ActionItem('Delete account', Icons.delete_outline, remove,
            hint: 'Permanent. Ban or archive is usually safer.', danger: true),
      ]),
    ]);
  }
}

class SettingsTab extends StatefulWidget {
  const SettingsTab({super.key});
  @override
  State<SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends State<SettingsTab> {
  List items = [];

  @override
  void initState() {
    super.initState();
    attempt(
        context, () async => show(await AdminRepository.getAdminSettings()));
  }

  void show(dynamic list) {
    if (mounted) setState(() => items = list as List);
  }

  Future<void> save(dynamic s, Object value) => attempt(context, () async {
        show(await AdminRepository.putAdminSettingsById(
            s['key'], {'value': value}));
      });

  Future<void> editValue(dynamic s) async {
    final v = await ask(context, s['label'].toString(), ['New value']);
    if (v == null) return;
    final Object? value = s['type'] == 'number' ? int.tryParse(v[0]) : v[0];
    if (value != null) await save(s, value);
  }

  Widget control(dynamic s) {
    switch (s['type']) {
      case 'boolean':
        return Switch(value: s['value'] == true, onChanged: (v) => save(s, v));
      case 'choice':
        return DropdownButton<String>(
          value: s['value'].toString(),
          items: [
            for (final o in s['options'] as List)
              DropdownMenuItem(value: o.toString(), child: Text(o.toString())),
          ],
          onChanged: (v) {
            if (v != null) save(s, v);
          },
        );
      default:
        return AdminTag('${s['value']}', tone: Tone.quiet);
    }
  }

  @override
  Widget build(BuildContext context) => ListView(
          padding: const EdgeInsets.all(12),
          children: [
            AdminGrid(minWidth: 420, children: [
              for (final s in items)
                AdminCard(
                  leading: const IconBadge(Icons.tune),
                  title: s['label'].toString(),
                  subtitle: s['key'].toString(),
                  trailing: control(s),
                  onTap: s['type'] == 'boolean' || s['type'] == 'choice'
                      ? null
                      : () => editValue(s),
                ),
            ]),
          ]);
}
