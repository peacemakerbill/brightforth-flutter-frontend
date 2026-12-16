import 'package:material_ui/material_ui.dart';
import '../api.dart';
import '../ui.dart';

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

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 4,
        child: Column(children: [
          const TabBar(isScrollable: true, tabs: [
            Tab(text: 'KYC'),
            Tab(text: 'Campaigns'),
            Tab(text: 'Milestones'),
            Tab(text: 'Withdrawals')
          ]),
          Expanded(
            child: TabBarView(children: [
              Loader(
                load: () async => await Api.get('$auth/admin/kyc') as List,
                item: (c, u, reload) => ListTile(
                  title: Text('${u['name']}  (${u['idType']})'),
                  subtitle:
                      SelectableText('${u['documentUrl']}\n${u['selfieUrl']}'),
                  trailing: decide(c, '$auth/admin/kyc/${u['id']}', reload),
                ),
              ),
              Loader(
                load: () async =>
                    await Api.get('$funding/admin/campaigns') as List,
                item: (c, x, reload) => ListTile(
                  title: Text('${x['title']}  ${kes(x['target'] as num)}'),
                  subtitle: Text(x['story'].toString()),
                  trailing:
                      decide(c, '$funding/admin/campaigns/${x['id']}', reload),
                ),
              ),
              Loader(
                load: () async =>
                    await Api.get('$funding/admin/campaigns?status=FUNDED')
                        as List,
                item: (c, x, reload) {
                  final ms = x['milestones'] as List;
                  return Column(children: [
                    for (var i = 0; i < ms.length; i++)
                      if (['IN_REVIEW', 'RELEASING'].contains(ms[i]['status']))
                        ListTile(
                          title: Text(
                              '${x['title']}: ${ms[i]['title']}  ${kes(ms[i]['amount'] as num)}'),
                          subtitle:
                              SelectableText(ms[i]['evidence'].toString()),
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
              ),
              Loader(
                load: () async =>
                    await Api.get('$wallet/admin/withdrawals') as List,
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
                            final v = await ask(
                                c, 'Record payment', ['M-Pesa receipt number']);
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
              ),
            ]),
          ),
        ]),
      );
}
