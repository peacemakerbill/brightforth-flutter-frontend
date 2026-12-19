import '../../../account/presentation/screens/protect.dart';
import 'package:material_ui/material_ui.dart';
import '../../../../core/ui/ui.dart';
import '../../data/repositories/admin_repository.dart';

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
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(question),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Yes')),
        ],
      ),
    ) ??
    false;

Future<String?> choose(
        BuildContext context, String title, List<String> options) =>
    showDialog<String>(
      context: context,
      builder: (c) => SimpleDialog(title: Text(title), children: [
        for (final o in options)
          SimpleDialogOption(
              onPressed: () => Navigator.pop(c, o), child: Text(o)),
      ]),
    );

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

  Widget statsStrip() {
    final s = stats;
    if (s == null) return const SizedBox.shrink();
    final roleCounts = Map<String, dynamic>.from((s['roles'] as Map?) ?? {});
    final statusCounts =
        Map<String, dynamic>.from((s['statuses'] as Map?) ?? {});
    Widget chip(String label, Object? n) =>
        Chip(label: Text('$label  ${n ?? 0}'));
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      child: Wrap(spacing: 8, runSpacing: 8, children: [
        chip('Everyone', s['total']),
        for (final e in roleCounts.entries)
          if ((e.value as num) > 0) chip(e.key, e.value),
        for (final e in statusCounts.entries)
          if (e.key != 'ACTIVE' && (e.value as num) > 0) chip(e.key, e.value),
        chip('Identity checks waiting', s['kycPending']),
        chip('Sponsor requests waiting', s['sponsorPending']),
      ]),
    );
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
  }

  Future<void> run(Future<dynamic> Function() action) async {
    await attempt(context, () async {
      await action();
      if (mounted) toast(context, 'Done');
    });
    if (mounted) await load();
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
    await run(() => AdminRepository.postAdminUsers({
          'firstName': v[0],
          'lastName': v[1],
          'email': v[2],
          'phone': v[3],
          'country': v[4].toUpperCase(),
          'password': v[5],
          'role': r,
        }));
  }

  Future<void> act(dynamic u, String what) async {
    final name = u['name'];
    switch (what) {
      case 'Edit details':
        final v =
            await ask(context, 'Edit $name. Empty fields stay as they are', [
          'First name',
          'Last name',
          'Email',
          'Phone',
          'Country code',
          'City',
          'Address line 1',
        ]);
        if (v == null) return;
        const keys = [
          'firstName',
          'lastName',
          'email',
          'phone',
          'country',
          'city',
          'address1'
        ];
        await run(() => AdminRepository.putAdminUsersById(u['id'], {
              for (var i = 0; i < keys.length; i++)
                if (v[i].isNotEmpty) keys[i]: v[i],
            }));
      case 'Change role':
        final r = await choose(context, 'New role for $name', roles);
        if (r == null) return;
        await run(
            () => AdminRepository.putAdminUsersRole(u['id'], {'role': r}));
      case 'Activate':
        await run(() =>
            AdminRepository.putAdminUsersStatus(u['id'], {'status': 'ACTIVE'}));
      case 'Suspend':
        final v = await ask(context, 'Suspend $name', [
          'Reason, shown to the user',
          'Days (empty means until you lift it)'
        ]);
        if (v == null) return;
        await run(() => AdminRepository.putAdminUsersStatus(u['id'], {
              'status': 'SUSPENDED',
              'reason': v[0],
              'days': int.tryParse(v[1]),
            }));
      case 'Ban' || 'Deactivate' || 'Archive':
        final v =
            await ask(context, '$what $name', ['Reason, shown to the user']);
        if (v == null) return;
        const to = {
          'Ban': 'BANNED',
          'Deactivate': 'DEACTIVATED',
          'Archive': 'ARCHIVED'
        };
        await run(() => AdminRepository.putAdminUsersStatus(
            u['id'], {'status': to[what], 'reason': v[0]}));
      case 'Set identity status':
        final s = await choose(context, 'Identity status',
            ['NONE', 'PENDING', 'VERIFIED', 'REJECTED']);
        if (s == null) return;
        await run(() => AdminRepository.putAdminUsersVerification(
            u['id'], {'kycStatus': s}));
      case 'Set sponsor status':
        final s = await choose(context, 'Sponsor status',
            ['NONE', 'PENDING', 'APPROVED', 'REJECTED']);
        if (s == null) return;
        await run(() => AdminRepository.putAdminUsersVerification(
            u['id'], {'sponsorStatus': s}));
      case 'Set a new password':
        final v = await ask(
            context, 'New password for $name', ['10 characters or more']);
        if (v == null) return;
        await run(() =>
            AdminRepository.putAdminUsersPassword(u['id'], {'password': v[0]}));
      case 'Send a reset code':
        await run(
            () => AdminRepository.postAdminUsersPasswordReset(u['id'], {}));
      case 'Sign out everywhere':
        await run(() => AdminRepository.postAdminUsersLogout(u['id'], {}));
      case 'Reset two-factor':
        if (!await sure(context, 'Turn off two-factor for $name?')) return;
        await run(() => AdminRepository.deleteAdminUsers2fa(u['id']));
      case 'Set code channel':
        final c =
            await choose(context, 'Send their codes by', ['EMAIL', 'SMS']);
        if (c == null) return;
        await run(() =>
            AdminRepository.putAdminUsersOtpChannel(u['id'], {'channel': c}));
      case 'Delete':
        if (!await sure(context,
            'Delete $name for good? Their wallet and campaigns are not moved. Ban or archive is usually safer.')) {
          return;
        }
        await run(() => AdminRepository.deleteAdminUsersById(u['id']));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        floatingActionButton: FloatingActionButton.extended(
            onPressed: create,
            icon: const Icon(Icons.person_add_alt),
            label: const Text('New user')),
        body: Column(children: [
          statsStrip(),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Wrap(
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
          ),
          if (loading) const LinearProgressIndicator(),
          Expanded(
            child:
                ListView(padding: const EdgeInsets.only(bottom: 88), children: [
              for (final u in items)
                ListTile(
                  leading: CircleAvatar(
                      child: Text(u['name'].toString().isEmpty
                          ? '?'
                          : u['name'].toString()[0].toUpperCase())),
                  title: Text('${u['name']}   ${u['role']}   ${u['status']}'),
                  subtitle: Text('${u['email']}  ${u['phone']}'),
                  trailing: PopupMenuButton<String>(
                    onSelected: (w) => act(u, w),
                    itemBuilder: (_) => [
                      for (final w in [
                        'Edit details',
                        'Change role',
                        if (u['status'] == 'ACTIVE') ...[
                          'Suspend',
                          'Ban',
                          'Deactivate',
                          'Archive'
                        ] else
                          'Activate',
                        'Set identity status',
                        'Set sponsor status',
                        'Set a new password',
                        'Send a reset code',
                        'Sign out everywhere',
                        'Reset two-factor',
                        'Set code channel',
                        'Delete',
                      ])
                        PopupMenuItem(value: w, child: Text(w)),
                    ],
                  ),
                ),
            ]),
          ),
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
      );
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
        return TextButton(
          child: Text(s['value'].toString()),
          onPressed: () async {
            final v = await ask(context, s['label'].toString(), ['New value']);
            if (v == null) return;
            final Object? value =
                s['type'] == 'number' ? int.tryParse(v[0]) : v[0];
            if (value != null) await save(s, value);
          },
        );
    }
  }

  @override
  Widget build(BuildContext context) =>
      ListView(padding: const EdgeInsets.all(12), children: [
        for (final s in items)
          ListTile(
            title: Text(s['label'].toString()),
            subtitle: Text(s['key'].toString()),
            trailing: control(s),
          ),
      ]);
}
