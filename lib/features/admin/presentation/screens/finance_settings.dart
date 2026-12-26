import 'package:material_ui/material_ui.dart';
import '../../../../core/ui/live_refresh.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/ui.dart';
import '../../data/repositories/finance_repository.dart';
import '../widgets/admin_cards.dart';
import 'finance_parts.dart';

/// Fees, limits, provider switches and feature switches of the wallet, changed here without editing a file.
class FinanceSettings extends StatefulWidget {
  const FinanceSettings({super.key});

  @override
  State<FinanceSettings> createState() => _FinanceSettingsState();
}

class _FinanceSettingsState extends State<FinanceSettings> with LiveRefresh {
  @override
  Duration get liveEvery => const Duration(seconds: 30);

  @override
  Future<void> liveReload() => load(quiet: true);

  Map<String, dynamic>? info;
  List<Map<String, dynamic>> all = [];
  Object? failed;
  bool busy = true;
  String find = '';

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load({bool quiet = false}) async {
    if (!quiet) {
      setState(() {
        busy = true;
        failed = null;
      });
    }
    try {
      final r = await FinanceRepository.getSettings();
      if (!mounted) return;
      setState(() {
        info = Map<String, dynamic>.from((r['service'] as Map?) ?? const {});
        all = [
          for (final e in (r['settings'] as List?) ?? const [])
            Map<String, dynamic>.from(e as Map)
        ];
        busy = false;
      });
    } catch (e) {
      if (!mounted || quiet) return;
      setState(() {
        failed = e;
        busy = false;
      });
    }
  }

  bool get administrator => Api.user['role'] == 'ADMIN';

  /// Switches show Yes or No, secrets only whether they are set, everything else as it is.
  String shown(Map<String, dynamic> s) {
    final kind = '${s['kind']}';
    if (kind == 'secret') return s['isSet'] == true ? 'Set' : 'Not set';
    final v = s['value'];
    if (kind == 'switch') return '$v' == 'true' ? 'On' : 'Off';
    if (v == null || '$v'.isEmpty) return 'Not set';
    return '$v';
  }

  Future<void> save(BuildContext panel, BuildContext list,
      Map<String, dynamic> s, String value) async {
    final restart = s['restart'] == true;
    await finish(panel, list, () async {
      await FinanceRepository.putSetting('${s['key']}', value);
    }, load,
        restart
            ? '${s['label']} saved. It takes effect after the wallet service restarts.'
            : '${s['label']} saved');
  }

  Future<void> change(
      BuildContext panel, BuildContext list, Map<String, dynamic> s) async {
    final kind = '${s['kind']}';
    String? value;
    if (kind == 'choice') {
      value = await pickOne<String>(
          panel,
          s['label'] as String,
          [
            for (final c in (s['choices'] as List?) ?? const [])
              PickOption<String>('$c', nice(c))
          ],
          selected: s['value'] == null ? null : '${s['value']}');
    } else {
      final v = await askForm(
          panel,
          s['label'] as String,
          [
            PanelField(kind == 'secret' ? 'New value' : 'Value',
                hint: kind == 'url' ? 'https://' : null,
                initial: kind == 'secret' ? '' : '${s['value'] ?? ''}',
                obscure: kind == 'secret')
          ],
          subtitle: '${s['description'] ?? ''}',
          confirm: 'Save',
          icon: Icons.tune);
      value = v?[0].trim();
    }
    if (value == null || !panel.mounted || !list.mounted) return;
    if (kind == 'secret' && value.isEmpty) {
      toast(panel, 'Type the new value first');
      return;
    }
    await save(panel, list, s, value);
  }

  Future<void> toggle(BuildContext list, Map<String, dynamic> s) async {
    final turnOn = '${s['value']}' != 'true';
    final label = '${s['label']}';
    if (!await confirmStep(list,
        title: turnOn ? 'Turn on $label?' : 'Turn off $label?',
        message: turnOn
            ? 'It starts working straight away.'
            : 'It stops working straight away. People will see that it is switched off.',
        confirm: turnOn ? 'Turn on' : 'Turn off',
        danger: !turnOn)) {
      return;
    }
    if (!list.mounted) return;
    await attempt(list, () async {
      await FinanceRepository.putSetting('${s['key']}', turnOn ? 'true' : 'false');
      if (!list.mounted) return;
      toast(list, '$label is now ${turnOn ? 'on' : 'off'}');
      await load();
    });
  }

  bool editable(Map<String, dynamic> s) {
    if (s['locked'] == true) return false;
    if ('${s['kind']}' == 'secret' && !administrator) return false;
    return true;
  }

  void open(BuildContext c, Map<String, dynamic> s) {
    final can = editable(s);
    openRecord(c,
        title: '${s['label']}',
        subtitle: nice(s['group']),
        icon: Icons.tune,
        body: (p) => [
              if ((s['description'] ?? '').toString().isNotEmpty)
                Text('${s['description']}',
                    style: TextStyle(height: 1.5, color: inkMuted)),
              const AdminSection('Now'),
              Facts([
                ('Value', shown(s)),
                ('Where from', s['overridden'] == true ? 'Changed here' : 'The .env file'),
                if (s['overridden'] == true && s['updatedBy'] != null)
                  ('Changed by', '${s['updatedBy']}'),
                if (s['overridden'] == true && s['updatedAt'] != null)
                  ('Changed at', stamp(s['updatedAt'])),
                if ('${s['kind']}' != 'secret' && s['envValue'] != null)
                  ('In the .env file', '${s['envValue']}'),
                if (s['envName'] != null) ('Name in .env', '${s['envName']}'),
              ]),
              if (s['pendingRestart'] == true) ...[
                const AdminSection('Waiting for a restart'),
                Text(
                    'This was changed after the wallet service started. It takes effect after the next restart.',
                    style: TextStyle(height: 1.5, color: inkMuted)),
              ],
              const AdminSection('What to do'),
              if (s['locked'] == true)
                Text(
                    'This one is set in the .env file only, because the service needs it before it can reach the database. Change it there and restart.',
                    style: TextStyle(height: 1.5, color: inkMuted))
              else if (!can)
                Text('Only an administrator can change a key or a password.',
                    style: TextStyle(height: 1.5, color: inkMuted))
              else
                Wrap(spacing: 10, runSpacing: 10, children: [
                  if ('${s['kind']}' == 'switch')
                    bigAction(
                        '${s['value']}' == 'true' ? 'Turn off' : 'Turn on',
                        Icons.power_settings_new, () async {
                      Navigator.pop(p);
                      await toggle(c, s);
                    }, primary: true, danger: '${s['value']}' == 'true')
                  else
                    bigAction('Change the value', Icons.edit_outlined,
                        () => change(p, c, s),
                        primary: true),
                  if (s['overridden'] == true)
                    bigAction('Go back to the .env value', Icons.restore,
                        () async {
                      if (!await confirmStep(p,
                              title: 'Go back to the .env value?',
                              message:
                                  'Your change is removed and the value from the .env file is used again.',
                              confirm: 'Go back') ||
                          !p.mounted ||
                          !c.mounted) {
                        return;
                      }
                      await finish(p, c, () async {
                        await FinanceRepository.deleteSetting('${s['key']}');
                      }, load, '${s['label']} is back to its .env value');
                    }),
                ]),
            ]);
  }

  Widget row(BuildContext c, Map<String, dynamic> s) {
    final kind = '${s['kind']}';
    final tags = <Widget>[
      if (s['locked'] == true) const AdminTag('.env only', tone: Tone.quiet),
      if (s['overridden'] == true) const AdminTag('Changed here', tone: Tone.good),
      if (s['pendingRestart'] == true)
        const AdminTag('Restart needed', tone: Tone.warn)
      else if (s['restart'] == true && s['locked'] != true)
        const AdminTag('Applies after a restart', tone: Tone.quiet),
    ];
    return listGap(AdminCard(
      leading: IconBadge(kind == 'switch' ? Icons.toggle_on_outlined : Icons.tune),
      title: '${s['label']}',
      subtitle: '${s['description'] ?? ''}',
      lines: [if (kind != 'switch') shown(s)],
      tags: tags,
      trailing: kind == 'switch'
          ? Switch(
              value: '${s['value']}' == 'true',
              onChanged: editable(s) ? (_) => toggle(c, s) : null)
          : null,
      onTap: () => open(c, s),
    ));
  }

  @override
  Widget build(BuildContext context) {
    if (busy && all.isEmpty) return const Center(child: BrandSpinner());
    final groups = <String, List<Map<String, dynamic>>>{};
    for (final s in all) {
      if (find.isNotEmpty && !matchesSearch(s, find)) continue;
      groups.putIfAbsent('${s['group']}', () => []).add(s);
    }
    final waiting = ((info?['pendingRestart'] as List?) ?? const []).length;
    return RefreshIndicator(
      onRefresh: load,
      child: ListView(padding: const EdgeInsets.all(12), children: [
        if (info != null)
          AdminGrid(minWidth: 220, children: [
            Kpi('Service', '${info!['service'] ?? 'wallet'}',
                note: 'Running Java ${info!['javaVersion'] ?? ''}'),
            Kpi('Changed here', '${info!['savedCount'] ?? 0}',
                note: 'Settings that differ from the .env file'),
            Kpi('Waiting for a restart', '$waiting',
                tone: waiting > 0 ? Tone.warn : null,
                note: waiting > 0
                    ? 'Restart the wallet service to apply them'
                    : 'Everything is applied'),
            Kpi('Keys and passwords',
                info!['encryptionReady'] == true ? 'Protected' : 'Not protected',
                tone: info!['encryptionReady'] == true ? Tone.good : Tone.bad,
                note: info!['encryptionReady'] == true
                    ? 'Saved encrypted'
                    : 'No encryption secret is configured'),
          ]),
        const SizedBox(height: 14),
        if (all.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: LiveSearch(
                hint: 'Search settings',
                initial: find,
                delay: const Duration(milliseconds: 150),
                onQuery: (v) => setState(() => find = v)),
          ),
        if (failed != null)
          EmptyState(Api.message(failed!), icon: Icons.cloud_off_outlined),
        if (failed == null && all.isNotEmpty && groups.isEmpty)
          EmptyState('Nothing matches "$find"', icon: Icons.search_off),
        for (final g in groups.entries) ...[
          AdminSection('${nice(g.key)} (${g.value.length})'),
          for (final s in g.value) row(context, s),
        ],
      ]),
    );
  }
}
