import 'package:material_ui/material_ui.dart';
import '../api.dart';
import '../ui.dart';
import 'staff.dart';
import 'security.dart';

/// Each staff role sees only the tabs it can use. The services enforce the same rules.
class AdminScreen extends StatelessWidget {
  const AdminScreen({super.key});

  Widget decide(BuildContext c, String base, VoidCallback reload) =>
      Row(mainAxisSize: MainAxisSize.min, children: [
        for (final ok in [true, false])
          IconButton(
            icon: Icon(ok ? Icons.check : Icons.close,
                color: ok ? Colors.green : Colors.red),
            onPressed: () => attempt(c, () async {
              await Api.post('$base/decision', {'approve': ok});
              reload();
            }),
          ),
      ]);

  Widget kycQueue() => Loader(
        load: () async => await Api.get('$auth/admin/kyc') as List,
        item: (c, u, reload) => ListTile(
          title: Text('${u['name']}  (${u['idType']})'),
          subtitle: kycDocuments(c, u),
          trailing: decide(c, '$auth/admin/kyc/${u['id']}', reload),
        ),
      );

  Widget sponsorQueue() => Loader(
        load: () async => await Api.get('$auth/admin/sponsors') as List,
        item: (c, u, reload) => ListTile(
          title: Text(u['name'].toString()),
          subtitle: Text(u['email'].toString()),
          trailing: decide(c, '$auth/admin/sponsors/${u['id']}', reload),
        ),
      );

  Widget campaigns() => Loader(
        load: () async => await Api.get('$funding/admin/campaigns') as List,
        item: (c, x, reload) => ListTile(
          title: Text('${x['title']}  ${kes(x['target'] as num)}'),
          subtitle: Text(x['story'].toString()),
          trailing: decide(c, '$funding/admin/campaigns/${x['id']}', reload),
        ),
      );

  Widget milestones() => Loader(
        load: () async =>
            await Api.get('$funding/admin/campaigns?status=FUNDED') as List,
        item: (c, x, reload) {
          final ms = x['milestones'] as List;
          return Column(children: [
            for (var i = 0; i < ms.length; i++)
              if (['IN_REVIEW', 'RELEASING'].contains(ms[i]['status']))
                ListTile(
                  title: Text(
                      '${x['title']}: ${ms[i]['title']}  ${kes(ms[i]['amount'] as num)}'),
                  subtitle: SelectableText(ms[i]['evidence'].toString()),
                  trailing: FilledButton(
                    child: const Text('Release'),
                    onPressed: () => attempt(c, () async {
                      await Api.post(
                          '$funding/admin/campaigns/${x['id']}/milestones/$i/release',
                          {});
                      reload();
                    }),
                  ),
                ),
          ]);
        },
      );

  Widget withdrawals() => Loader(
        load: () async => await Api.get('$wallet/admin/withdrawals') as List,
        item: (c, w, reload) {
          final base =
              '$wallet/admin/withdrawals/${Uri.encodeComponent(w['id'].toString())}';
          return ListTile(
            title: Text('${kes(w['amount'] as num)} to ${w['phone']}'),
            subtitle: Text(w['status'].toString()),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              TextButton(
                  child: const Text('Paid'),
                  onPressed: () async {
                    final v =
                        await ask(c, 'Record payment', ['M-Pesa receipt number']);
                    if (v == null || !c.mounted) return;
                    await attempt(c, () async {
                      await Api.post('$base/paid', {'receipt': v[0]});
                      reload();
                    });
                  }),
              TextButton(
                  child: const Text('Return'),
                  onPressed: () => attempt(c, () async {
                        await Api.post('$base/failed', {});
                        reload();
                      })),
            ]),
          );
        },
      );

  Widget reports() => Loader(
        load: () async => await Api.get('$social/admin/reports') as List,
        item: (c, r, reload) => ListTile(
          title: Text('${r['targetType']}: ${r['reason']}'),
          subtitle: SelectableText(r['targetId'].toString()),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            if (r['targetType'].toString().toUpperCase() == 'POST')
              TextButton(
                  child: const Text('Take down'),
                  onPressed: () async {
                    if (!await sure(c, 'Take down this post?') || !c.mounted) {
                      return;
                    }
                    await attempt(c, () async {
                      await Api.delete('$social/admin/posts/${r['targetId']}');
                      await Api.delete('$social/admin/reports/${r['id']}');
                      reload();
                    });
                  }),
            TextButton(
                child: const Text('Dismiss'),
                onPressed: () => attempt(c, () async {
                      await Api.delete('$social/admin/reports/${r['id']}');
                      reload();
                    })),
          ]),
        ),
      );

  Widget auditLog() => Loader(
        load: () async => await Api.get('$auth/admin/audit') as List,
        item: (c, a, reload) => ListTile(
          title: Text(a['action'].toString()),
          subtitle: SelectableText(
              '${a['at']}\nBy ${a['actor']}  on ${a['target']}  from ${a['ip']}'),
        ),
      );

  @override
  Widget build(BuildContext context) {
    if (Api.user['mfaSetupRequired'] == true) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.shield_outlined, size: 56),
          const SizedBox(height: 12),
          const Text('Staff tools need two-factor authentication.'),
          const SizedBox(height: 16),
          FilledButton(
              onPressed: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const SecurityScreen())),
              child: const Text('Set it up')),
        ]),
      );
    }
    final role = Api.user['role'];
    bool can(List<String> roles) => role == 'ADMIN' || roles.contains(role);
    final tabs = <(String, Widget)>[
      if (can([])) ('Users', const UsersTab()),
      if (can(['COMPLIANCE'])) ...[
        ('KYC', kycQueue()),
        ('Sponsors', sponsorQueue()),
        ('Campaigns', campaigns()),
      ],
      if (can(['FINANCE'])) ...[
        ('Milestones', milestones()),
        ('Withdrawals', withdrawals()),
      ],
      if (can(['MODERATOR'])) ('Reports', reports()),
      if (can([])) ...[
        ('Settings', const SettingsTab()),
        ('Audit', auditLog()),
      ],
    ];
    return DefaultTabController(
      length: tabs.length,
      child: Column(children: [
        TabBar(isScrollable: true, tabs: [for (final t in tabs) Tab(text: t.$1)]),
        Expanded(child: TabBarView(children: [for (final t in tabs) t.$2])),
      ]),
    );
  }
}
