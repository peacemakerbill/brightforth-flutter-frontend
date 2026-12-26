import 'package:material_ui/material_ui.dart';
import '../../../../core/constants/dial_codes.dart';
import '../../../../core/ui/ui.dart';
import '../../data/repositories/finance_repository.dart';
import '../widgets/admin_cards.dart';
import 'finance_parts.dart';

int _whole(Object? v) => fnum(v).toInt();

/// Pending deposits and withdrawals checked with their payment providers, on a timer and whenever staff ask.
class ReconcileTab extends StatelessWidget {
  const ReconcileTab({super.key});

  Future<void> _run(BuildContext context, VoidCallback reload) async {
    final yes = await confirmStep(context,
        title: 'Check every pending payment now?',
        message:
            'Each deposit and withdrawal that is still pending is checked with its payment provider, and every wallet balance is compared with its transactions. A payment only changes when its provider says what happened.',
        confirm: 'Run now',
        icon: Icons.sync);
    if (!yes || !context.mounted) {
      return;
    }
    await attempt(context, () async {
      final r = await FinanceRepository.postRunReconciliation();
      final settled = _whole(r['depositsSettled']) + _whole(r['withdrawalsSettled']);
      if (context.mounted) {
        toast(
            context,
            settled == 0
                ? 'Checked. Nothing needed settling'
                : '$settled ${settled == 1 ? 'payment' : 'payments'} settled');
      }
      reload();
    });
  }

  @override
  Widget build(BuildContext context) => Loader(
        load: () async =>
            ((await FinanceRepository.getReconciliationRuns(size: 50))['content']
                as List?) ??
            [],
        empty: 'No run has had anything to check yet',
        header: (reload) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                color: surface,
                border: Border.all(color: inkLine),
                borderRadius: BorderRadius.circular(10)),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                      'Pending deposits and withdrawals are checked with their payment providers on their own every ten minutes. Run it by hand to check everyone now.',
                      style: TextStyle(fontSize: 14, height: 1.45, color: inkMuted)),
                  const SizedBox(height: 12),
                  bigAction('Run now', Icons.sync, () => _run(context, reload),
                      primary: true),
                ]),
          ),
        ),
        item: (c, r, reload) {
          final manual = r['source'] == 'MANUAL';
          final settled = _whole(r['depositsSettled']) + _whole(r['withdrawalsSettled']);
          final errors = _whole(r['errors']);
          final differences = _whole(r['ledgerMismatches']);
          final notes = [for (final n in (r['notes'] as List? ?? const [])) '$n'];
          final scope = '${r['scope'] ?? 'Everyone'}';
          return listGap(AdminCard(
            leading: IconBadge(manual ? Icons.touch_app_outlined : Icons.schedule,
                tone: errors > 0 ? Tone.warn : null),
            title: manual ? 'Run by staff' : 'Automatic run',
            subtitle: stamp(r['startedAt']),
            lines: [
              'Deposits: ${_whole(r['depositsLooked'])} checked, ${_whole(r['depositsSettled'])} settled',
              'Withdrawals: ${_whole(r['withdrawalsLooked'])} checked, ${_whole(r['withdrawalsSettled'])} settled',
              if (scope != 'Everyone') 'Only one person',
            ],
            tags: [
              if (settled > 0) AdminTag('$settled settled', tone: Tone.good),
              if (errors > 0)
                AdminTag('$errors could not be checked', tone: Tone.warn),
              if (differences > 0)
                AdminTag('$differences balance differences', tone: Tone.warn),
              if (settled == 0 && errors == 0 && differences == 0)
                const AdminTag('Nothing to settle', tone: Tone.quiet),
            ],
            onTap: () => openRecord(c,
                title: manual ? 'Run by staff' : 'Automatic run',
                subtitle: stamp(r['startedAt']),
                icon: Icons.sync,
                body: (p) => [
                      Facts([
                        ('Started', stamp(r['startedAt'])),
                        ('Finished', stamp(r['finishedAt'])),
                        ('Covered', scope == 'Everyone' ? 'Everyone' : 'One person'),
                        ('Deposits checked', '${_whole(r['depositsLooked'])}'),
                        ('Deposits settled', '${_whole(r['depositsSettled'])}'),
                        ('Withdrawals checked', '${_whole(r['withdrawalsLooked'])}'),
                        ('Withdrawals settled', '${_whole(r['withdrawalsSettled'])}'),
                        ('Still pending', '${_whole(r['stillPending'])}'),
                        if (r['ledgerMismatches'] != null)
                          ('Balance differences', '$differences'),
                      ]),
                      if (notes.isNotEmpty) ...[
                        const AdminSection('What happened'),
                        for (final n in notes)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text(n,
                                style: const TextStyle(height: 1.45)),
                          ),
                      ],
                    ]),
          ));
        },
      );
}

/// Money M-Pesa received that no wallet could be found for, so nobody has been credited with it.
class UnmatchedTab extends StatelessWidget {
  const UnmatchedTab({super.key});

  @override
  Widget build(BuildContext context) => Loader(
        load: () => FinanceRepository.getAllUnmatchedPayments(),
        searchHint: 'Find a receipt, number or account',
        empty: 'Every M-Pesa payment has found its wallet',
        item: (c, r, reload) => listGap(AdminCard(
          leading: const IconBadge(Icons.help_outline, tone: Tone.warn),
          title: 'KES ${r['amount']}',
          subtitle: '${r['transactionId']}',
          lines: ['Account given: ${r['billReference'] ?? 'none'}'],
          onTap: () => openRecord(c,
              title: 'KES ${r['amount']}',
              subtitle: 'Not credited to anyone',
              icon: Icons.help_outline,
              body: (p) => [
                    Facts([
                      ('M-Pesa receipt', '${r['transactionId']}'),
                      ('Amount', 'KES ${r['amount']}'),
                      ('Account given', '${r['billReference'] ?? 'none'}'),
                      ('Paid from', '${r['msisdn'] ?? 'not given'}'),
                      ('Paid at', '${r['paidAt'] ?? 'not given'}'),
                      ('First seen', stamp(r['firstSeenAt'])),
                    ]),
                    const SizedBox(height: 12),
                    Text(
                        'It is credited on its own if a wallet with this phone number or email appears while M-Pesa still lists the payment, which is 48 hours.',
                        style: TextStyle(fontSize: 13, color: inkMuted)),
                  ]),
        )),
      );
}

/// The names M-Pesa gave for phone numbers, tills and paybills that were checked before money was sent or a number was saved.
class NameChecksTab extends StatelessWidget {
  const NameChecksTab({super.key});

  static String _kind(Object? k) => switch ('$k') {
        'PHONE' => 'Phone',
        'TILL' => 'Till',
        'PAYBILL' => 'Paybill',
        _ => '$k',
      };

  static String _number(Object? kind, Object? n) {
    final s = '$n';
    if ('$kind' != 'PHONE' || s.length < 9) {
      return s;
    }
    return '${s.substring(0, 6)}***${s.substring(s.length - 3)}';
  }

  @override
  Widget build(BuildContext context) => Loader(
        load: () => FinanceRepository.getAllNameChecks(),
        searchHint: 'Find a name or number',
        empty: 'No name has been checked yet',
        item: (c, r, reload) {
          final phone = r['kind'] == 'PHONE';
          return listGap(AdminCard(
            leading: phone
                ? flagFor(countryOfNumber('${r['number']}'), code: 'TEL')
                : const IconBadge(Icons.storefront_outlined),
            title: '${r['displayName']}',
            subtitle: '${_kind(r['kind'])} ${_number(r['kind'], r['number'])}',
            lines: [
              'Checked ${_whole(r['checks'])} ${_whole(r['checks']) == 1 ? 'time' : 'times'}, last ${stamp(r['lastCheckedAt'])}',
            ],
            onTap: () => openRecord(c,
                title: '${r['displayName']}',
                subtitle: '${_kind(r['kind'])} name check',
                icon: phone ? Icons.phone_outlined : Icons.storefront_outlined,
                body: (p) => [
                      Facts([
                        ('Registered name', '${r['displayName']}'),
                        ('Type', _kind(r['kind'])),
                        ('Number', '${r['number']}'),
                        ('Asked M-Pesa', '${_whole(r['checks'])} ${_whole(r['checks']) == 1 ? 'time' : 'times'}'),
                        ('First checked', stamp(r['firstCheckedAt'])),
                        ('Last checked', stamp(r['lastCheckedAt'])),
                      ]),
                      if (phone) ...[
                        const SizedBox(height: 12),
                        Text(
                            'M-Pesa hides most of the middle and last names of a person, so they are kept as it sent them.',
                            style: TextStyle(fontSize: 13, color: inkMuted)),
                      ],
                    ]),
          ));
        },
      );
}
