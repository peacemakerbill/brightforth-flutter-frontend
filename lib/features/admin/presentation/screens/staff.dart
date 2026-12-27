import '../../../messenger/data/repositories/chat_list_repository.dart';
import 'package:material_ui/material_ui.dart';
import '../../../../core/ui/live_refresh.dart';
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

class _UsersTabState extends State<UsersTab> with LiveRefresh {
  @override
  Duration get liveEvery => const Duration(seconds: 15);

  @override
  Future<void> liveReload() async {
    if (loading) return;
    final mine = _req;
    final q = Uri(queryParameters: {
      'q': search.text.trim(),
      'role': role,
      'status': status,
      'page': '$page',
    }).query;
    final r = await AdminRepository.getAdminUsers(q);
    if (!mounted || mine != _req) return;
    setState(() {
      items = r['items'] as List;
      total = (r['total'] as num).toInt();
    });
    await loadStats();
  }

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
    return SizedBox(height: 70, child: HStrip(children: tiles));
  }

  Future<void> create() async {
    final v = await ask(context, 'Create an account', [
      'First name',
      'Last name',
      'Email',
      'Phone number',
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
        'phone': v[3].isEmpty || v[3].startsWith('+') ? v[3] : '+${v[3]}',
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
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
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
                      AdminFilter<String>(
                        label: 'Role',
                        value: role,
                        options: {'': 'All roles', for (final r in roles) r: r},
                        onChanged: (v) {
                          role = v;
                          page = 0;
                          load();
                        },
                      ),
                      AdminFilter<String>(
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

class _UserSheetState extends State<UserSheet> with LiveRefresh {
  @override
  Duration get liveEvery => const Duration(seconds: 20);

  @override
  Future<void> liveReload() => reload();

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
      ('phone', 'Phone', null),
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
      body[key] = key == 'country'
          ? now.toUpperCase()
          : (key == 'phone' && !now.startsWith('+') ? '+$now' : now);
    }
    if (body.isEmpty) {
      toast(context, 'Nothing was changed');
      return;
    }
    await run(() => AdminRepository.putAdminUsersById(id, body),
        done: 'Details saved');
  }

  /// One question with a clear name on the button that goes ahead.
  Future<bool> go(String title,
          {String? message,
          String confirm = 'Confirm',
          bool danger = false}) async =>
      await confirmStep(context,
          title: title, message: message, confirm: confirm, danger: danger) &&
      mounted;

  String words(Object? v) => switch ('$v'.toUpperCase()) {
        'NONE' || 'NULL' || '' => 'Not submitted',
        'PENDING' => 'Waiting for review',
        'VERIFIED' => 'Verified',
        'APPROVED' => 'Approved',
        'REJECTED' => 'Rejected',
        _ => nice(v),
      };

  Future<void> changeRole() async {
    final r = await choose(context, 'New role for $name', roles);
    if (r == null || !mounted) return;
    if (!await go('Change role to ${nice(r)}?',
        message: 'This changes what $name can see and do in Brightforth.',
        confirm: 'Change role')) {
      return;
    }
    await run(() => AdminRepository.putAdminUsersRole(id, {'role': r}),
        done: 'Role changed');
  }

  Future<void> makeActive() async {
    if (!await go('Activate $name?',
        message: 'They will be able to sign in again.',
        confirm: 'Activate account')) {
      return;
    }
    await run(
        () => AdminRepository.putAdminUsersStatus(id, {'status': 'ACTIVE'}),
        done: 'The account is active again');
  }

  Future<void> suspend() async {
    final v = await askForm(
        context,
        'Suspend $name',
        [
          PanelField('Reason',
              hint: 'Shown to the person', lines: 3),
          PanelField('Days',
              hint: 'Leave empty to suspend until you lift it',
              keyboard: TextInputType.number),
        ],
        subtitle: 'They cannot sign in while the suspension lasts.',
        confirm: 'Suspend account',
        icon: Icons.pause_circle_outline);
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
    final v = await askForm(
        context,
        '$what $name',
        [PanelField('Reason', hint: 'Shown to the person', lines: 3)],
        subtitle: switch (to) {
          'BANNED' => 'They cannot sign in until you lift the ban.',
          'ARCHIVED' => 'The account is closed and its records are kept.',
          _ => 'The account is switched off.',
        },
        confirm: '$what account',
        icon: to == 'BANNED' ? Icons.block : Icons.person_off_outlined);
    if (v == null) return;
    await run(
        () => AdminRepository.putAdminUsersStatus(
            id, {'status': to, 'reason': v[0]}),
        done: 'Done');
  }

  Future<void> setIdentity() async {
    final s = await pickOne<String>(context, 'Identity verification', [
      for (final o in const ['NONE', 'PENDING', 'VERIFIED', 'REJECTED'])
        PickOption<String>(o, words(o)),
    ]);
    if (s == null || !mounted) return;
    if (!await go('Mark identity as ${words(s).toLowerCase()}?',
        message: 'This is the identity status $name will have from now on.',
        confirm: 'Update identity')) {
      return;
    }
    await run(
        () => AdminRepository.putAdminUsersVerification(id, {'kycStatus': s}),
        done: 'Identity status set');
  }

  Future<void> setSponsor() async {
    final s = await pickOne<String>(context, 'Sponsor approval', [
      for (final o in const ['NONE', 'PENDING', 'APPROVED', 'REJECTED'])
        PickOption<String>(o, o == 'NONE' ? 'Not requested' : words(o)),
    ]);
    if (s == null || !mounted) return;
    if (!await go('Mark sponsor approval as ${words(s).toLowerCase()}?',
        message: 'This is the sponsor status $name will have from now on.',
        confirm: 'Update sponsor status')) {
      return;
    }
    await run(
        () =>
            AdminRepository.putAdminUsersVerification(id, {'sponsorStatus': s}),
        done: 'Sponsor status set');
  }

  Future<void> newPassword() async {
    final v = await askForm(
        context,
        'New password for $name',
        [PanelField('New password', hint: '10 characters or more', obscure: true)],
        subtitle: 'It replaces their current password straight away.',
        confirm: 'Set password',
        icon: Icons.password_outlined);
    if (v == null) return;
    await run(() => AdminRepository.putAdminUsersPassword(id, {'password': v[0]}),
        done: 'Password changed');
  }

  Future<void> resetCode() async {
    if (!await go('Send a password reset code to $name?',
        message: 'They get a code and choose a new password themselves.',
        confirm: 'Send code')) {
      return;
    }
    await run(() => AdminRepository.postAdminUsersPasswordReset(id, {}),
        done: 'A reset code was sent');
  }

  Future<void> signOutEverywhere() async {
    if (!await go('End all sessions for $name?',
        message:
            'They are signed out on every device and need to sign in again.',
        confirm: 'End all sessions')) {
      return;
    }
    await run(() => AdminRepository.postAdminUsersLogout(id, {}),
        done: 'Signed out on every device');
  }

  Future<void> resetTwoFactor() async {
    if (!await go('Turn off two-step verification for $name?',
        message:
            'Use this when they have lost their authenticator. They can set it up again after they sign in.',
        confirm: 'Turn it off',
        danger: true)) {
      return;
    }
    await run(() => AdminRepository.deleteAdminUsers2fa(id),
        done: 'Two-factor is off');
  }

  Future<void> setChannel() async {
    final c = await pickOne<String>(context, 'Send their codes by', const [
      PickOption<String>('EMAIL', 'Email'),
      PickOption<String>('SMS', 'Text message'),
    ]);
    if (c == null || !mounted) return;
    if (!await go('Send codes to $name by ${c == 'SMS' ? 'text message' : 'email'}?',
        message: 'Sign-in and security codes will arrive this way.',
        confirm: 'Use ${c == 'SMS' ? 'text message' : 'email'}')) {
      return;
    }
    await run(() => AdminRepository.putAdminUsersOtpChannel(id, {'channel': c}),
        done: 'Code channel set');
  }

  Future<void> remove() async {
    if (!await go('Delete $name permanently?',
        message:
            'Their wallet and campaigns are not moved. Banning or archiving is usually safer, and it can be undone.',
        confirm: 'Delete permanently',
        danger: true)) {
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
      ('Identity', words(kyc)),
      ('Sponsor', sponsor == 'NONE' ? 'Not requested' : words(sponsor)),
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
        actionsBelow: true,
        actions: Wrap(spacing: 10, runSpacing: 10, children: [
          bigAction('Edit details', Icons.edit_outlined, edit, primary: true),
          bigAction('Change role', Icons.badge_outlined, changeRole),
          if (active)
            bigAction('Suspend account', Icons.pause_circle_outline, suspend)
          else
            bigAction('Activate account', Icons.check_circle_outline, makeActive,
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
          ActionItem('Suspend account', Icons.pause_circle_outline, suspend,
              hint: 'For a number of days, or until you lift it'),
          ActionItem('Ban account', Icons.block, () => restrict('Ban', 'BANNED'),
              hint: 'They cannot sign in until you lift the ban', danger: true),
          ActionItem('Deactivate account', Icons.person_off_outlined,
              () => restrict('Deactivate', 'DEACTIVATED'),
              hint: 'Switch the account off'),
          ActionItem('Archive account', Icons.archive_outlined,
              () => restrict('Archive', 'ARCHIVED'),
              hint: 'Close the account and keep its records'),
        ] else
          ActionItem('Activate account', Icons.check_circle_outline, makeActive,
              hint: 'Let them sign in again'),
      ]),
      const AdminSection('Verification'),
      ActionList([
        ActionItem('Identity verification', Icons.verified_user_outlined,
            setIdentity,
            hint: 'Now: ${words(kyc)}'),
        ActionItem('Sponsor approval', Icons.volunteer_activism_outlined,
            setSponsor,
            hint: sponsor == 'NONE'
                ? 'Now: Not requested'
                : 'Now: ${words(sponsor)}'),
      ]),
      const AdminSection('Security'),
      ActionList([
        ActionItem('Set a new password', Icons.password_outlined, newPassword,
            hint: 'Replaces their current password'),
        ActionItem('Send password reset code', Icons.mark_email_read_outlined,
            resetCode,
            hint: 'They choose a new password themselves'),
        ActionItem('End all sessions', Icons.logout, signOutEverywhere,
            hint: 'Signs them out on every device'),
        ActionItem('Turn off two-step verification',
            Icons.phonelink_lock_outlined, resetTwoFactor,
            hint: 'For someone who lost their authenticator'),
        ActionItem('How codes are sent', Icons.sms_outlined, setChannel,
            hint: 'By email or by text message'),
      ]),
      const AdminSection('Danger zone'),
      ActionList([
        ActionItem('Delete account permanently', Icons.delete_outline, remove,
            hint: 'This cannot be undone. Banning or archiving is usually safer.',
            danger: true),
      ]),
    ]);
  }
}

class SettingsTab extends StatefulWidget {
  const SettingsTab({super.key});
  @override
  State<SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends State<SettingsTab> with LiveRefresh {
  @override
  Duration get liveEvery => const Duration(seconds: 30);

  @override
  Future<void> liveReload() async =>
      show(await AdminRepository.getAdminSettings());

  List items = [];

  /// How many chats one person may pin. The messenger keeps this one.
  int? maxPins;

  Future<void> loadPins() async {
    try {
      final n = await ChatListRepository.maxPins();
      if (mounted) setState(() => maxPins = n);
    } catch (_) {
      // The messenger may be down. The other settings still work.
    }
  }

  Future<void> editPins() async {
    final v = await ask(context, 'Pinned chats per person', ['From 0 to 50']);
    if (v == null || !mounted) return;
    final n = int.tryParse(v[0]);
    if (n == null || n < 0 || n > 50) {
      toast(context, 'Enter a number from 0 to 50');
      return;
    }
    await attempt(context, () async {
      await ChatListRepository.setMaxPins(n);
      await loadPins();
      if (mounted) toast(context, 'Saved');
    });
  }

  @override
  void initState() {
    super.initState();
    loadPins();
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
              AdminCard(
                leading: const IconBadge(Icons.push_pin_outlined),
                title: 'Most chats a person can pin',
                subtitle: 'Messages',
                trailing: AdminTag('${maxPins ?? '...'}', tone: Tone.quiet),
                onTap: editPins,
              ),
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
