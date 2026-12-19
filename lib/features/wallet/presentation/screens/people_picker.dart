// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'package:material_ui/material_ui.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/ui.dart';
import '../../../messenger/data/repositories/chat_repository.dart';
import '../../../messenger/presentation/widgets/people.dart';
import '../../../social/data/repositories/social_repository.dart';
import '../../data/repositories/wallet_repository.dart';

/// Someone money can be sent to, or asked of.
class WalletPerson {
  const WalletPerson(
      {this.userId,
      required this.name,
      this.username = '',
      this.avatarUrl,
      this.email = '',
      this.typed = false});

  /// Set for a person found in the directory. Money is then sent by this id, never by an email the app does not have.
  final String? userId;
  final String name;
  final String username;
  final Object? avatarUrl;

  /// A full email for a typed or saved one, the middle-hidden email for a person found in the directory.
  final String email;

  /// True when the email was typed or saved, and is what the money is addressed to.
  final bool typed;

  String get line => [
        if (username.isNotEmpty) '@$username',
        if (email.isNotEmpty) email,
      ].join(', ');

  String get key => userId ?? email;
}

/// Opens a panel with a search box. People appear as you type, with their picture, name, username and the start of their email,
/// and the ones who cannot receive money are shown but cannot be chosen. Returns the person picked.
Future<WalletPerson?> pickWalletPerson(BuildContext context,
    {String title = 'Send money to'}) {
  return showPanel<WalletPerson>(context,
      title: title,
      subtitle: 'Search by name, username or email.',
      icon: Icons.person_search_outlined,
      maxWidth: 520,
      builder: (c) => _PeopleBody());
}

class _Row {
  const _Row(this.person, {this.tag, this.enabled = true});
  final WalletPerson person;
  final String? tag;
  final bool enabled;
}

class _PeopleBody extends StatefulWidget {
  @override
  State<_PeopleBody> createState() => _PeopleBodyState();
}

class _PeopleBodyState extends State<_PeopleBody> {
  static final _email = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  List<_Row> suggestions = [];
  List<_Row> found = [];
  String query = '';
  bool loading = false;
  String? problem;
  int ticket = 0;

  @override
  void initState() {
    super.initState();
    suggest();
  }

  Future<T?> soft<T>(Future<T> f) async {
    try {
      return await f;
    } catch (_) {
      return null;
    }
  }

  /// The wallets the person has paid or saved, before anything is typed.
  Future<void> suggest() async {
    final out = <String, _Row>{};
    final saved = await soft(WalletRepository.getPayees());
    for (final p in saved ?? const []) {
      if (p is! Map || p['provider'] != 'WALLET') continue;
      final email = '${(p['details'] as Map?)?['email'] ?? ''}'.trim();
      if (!email.contains('@')) continue;
      out[email.toLowerCase()] = _Row(
          WalletPerson(name: '${p['name']}', email: email, typed: true),
          tag: 'Saved');
    }
    final sent = await soft(WalletRepository.getTransfers());
    for (final t in sent ?? const []) {
      if (t is! Map || t['direction'] != 'SENT') continue;
      final email = '${t['recipientEmail'] ?? ''}'.trim();
      if (!email.contains('@') || out.containsKey(email.toLowerCase())) {
        continue;
      }
      out[email.toLowerCase()] = _Row(
          WalletPerson(name: email, email: email, typed: true),
          tag: 'Recent');
      if (out.length >= 8) break;
    }
    if (mounted) setState(() => suggestions = out.values.take(8).toList());
  }

  Future<void> search(String text) async {
    final q = text.trim();
    final mine = ++ticket;
    if (q.length < 2) {
      setState(() {
        query = q;
        found = [];
        loading = false;
        problem = null;
      });
      return;
    }
    setState(() {
      query = q;
      loading = true;
      problem = null;
    });
    try {
      final raw =
          await ChatRepository.getUsersSearch(Uri.encodeQueryComponent(q))
              as List;
      final people = [
        for (final r in raw)
          if (r is Map && '${r['id']}' != '${Api.user['id']}')
            Map<String, dynamic>.from(r),
      ];
      final ids = [for (final p in people) '${p['id']}'];
      final extra = ids.isEmpty
          ? <Object?>[null, null]
          : await Future.wait<Object?>([
              soft(SocialRepository.getAvatars(ids)),
              soft(WalletRepository.postPeopleResolve(ids)),
            ]);
      if (!mounted || mine != ticket) return;
      final pictures = (extra[0] as Map<String, dynamic>?) ?? const {};
      final wallets = <String, Map<String, dynamic>>{
        for (final w in (extra[1] as List<dynamic>?) ?? const [])
          if (w is Map) '${w['userId']}': Map<String, dynamic>.from(w),
      };
      final rows = <_Row>[];
      for (final p in people) {
        final id = '${p['id']}';
        final w = wallets[id];
        final hasWallet = w?['hasWallet'] == true;
        final frozen = w?['frozen'] == true;
        rows.add(_Row(
            WalletPerson(
                userId: id,
                name: personName(p),
                username: '${p['username'] ?? ''}',
                avatarUrl: pictures[id] ?? p['profilePictureUrl'],
                email: '${w?['email'] ?? ''}'),
            enabled: hasWallet && !frozen,
            tag: !hasWallet
                ? 'No wallet yet'
                : (frozen ? 'Wallet frozen' : null)));
      }
      rows.sort((a, b) => (b.enabled ? 1 : 0) - (a.enabled ? 1 : 0));
      setState(() {
        found = rows;
        loading = false;
      });
    } catch (e) {
      if (!mounted || mine != ticket) return;
      setState(() {
        problem = Api.message(e);
        loading = false;
      });
    }
  }

  Widget row(_Row r) {
    final p = r.person;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: r.enabled ? () => Navigator.pop(context, p) : null,
      child: Opacity(
        opacity: r.enabled ? 1 : 0.5,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 6, vertical: 9),
          child: Row(children: [
            avatar(p.name, radius: 22, url: p.avatarUrl),
            SizedBox(width: 14),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            color: strong)),
                    if (p.line.isNotEmpty)
                      Padding(
                        padding: EdgeInsets.only(top: 1),
                        child: Text(p.line,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 13, color: inkMuted)),
                      ),
                  ]),
            ),
            if (r.tag != null) ...[
              SizedBox(width: 10),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration:
                    ShapeDecoration(color: tint, shape: StadiumBorder()),
                child: Text(r.tag!,
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: inkMuted)),
              ),
            ],
          ]),
        ),
      ),
    );
  }

  Widget heading(String text) => Padding(
        padding: EdgeInsets.fromLTRB(6, 14, 6, 4),
        child: Text(text,
            style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.3,
                color: inkMuted)),
      );

  @override
  Widget build(BuildContext context) {
    final searching = query.length >= 2;
    final typedEmail = _email.hasMatch(query);
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: 320),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        LiveSearch(
            hint: 'Start typing a name, username or email',
            autofocus: true,
            delay: Duration(milliseconds: 220),
            onQuery: search),
        if (loading)
          Padding(
              padding: EdgeInsets.only(top: 14),
              child: LinearProgressIndicator(minHeight: 2)),
        if (problem != null)
          Padding(
              padding: EdgeInsets.only(top: 14),
              child: PanelNote(problem!,
                  icon: Icons.error_outline,
                  color: Theme.of(context).colorScheme.error)),
        if (!searching) ...[
          if (suggestions.isNotEmpty) heading('SAVED AND RECENT'),
          for (final r in suggestions) row(r),
          if (suggestions.isEmpty)
            Padding(
              padding: EdgeInsets.symmetric(vertical: 40, horizontal: 12),
              child: Text(
                  'Type at least two letters of a name or username. You can also type a full email address.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: inkMuted, height: 1.45)),
            ),
        ] else ...[
          if (typedEmail) ...[
            heading('THIS EMAIL'),
            row(_Row(WalletPerson(name: query, email: query, typed: true),
                tag: 'Use it')),
          ],
          if (found.isNotEmpty) heading('PEOPLE'),
          for (final r in found) row(r),
          if (!loading && found.isEmpty && !typedEmail && problem == null)
            Padding(
              padding: EdgeInsets.symmetric(vertical: 40, horizontal: 12),
              child: Text('No one found for "$query".',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: inkMuted)),
            ),
        ],
      ]),
    );
  }
}
