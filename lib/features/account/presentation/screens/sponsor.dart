import 'package:material_ui/material_ui.dart';
import '../../../../core/ui/live_refresh.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/ui.dart';
import '../../data/repositories/sponsor_repository.dart';
import 'verify_identity.dart';

enum _Step { done, now, waiting, blocked, later }

/// Where a person becomes a sponsor: the steps, where they are on them, and the button for the next one.
class SponsorScreen extends StatefulWidget {
  const SponsorScreen({super.key});
  @override
  State<SponsorScreen> createState() => _SponsorScreenState();
}

class _SponsorScreenState extends State<SponsorScreen> with LiveRefresh {
  static const green = Color(0xFF1B8F5A);
  static const amber = Color(0xFFB7791F);
  static const red = Color(0xFFC0392B);

  @override
  Duration get liveEvery => const Duration(seconds: 30);

  @override
  Future<void> liveReload() async {
    await Api.renew();
    if (mounted) setState(() {});
  }

  bool busy = false;

  @override
  void initState() {
    super.initState();
    reload();
  }

  /// New tokens carry the new role, so an approval takes effect without signing in again.
  Future<void> reload() async {
    await attempt(context, Api.renew);
    if (mounted) setState(() {});
  }

  Future<void> verify() async {
    await verifyIdentity(context);
    if (mounted) setState(() {});
  }

  Future<void> apply() async {
    setState(() => busy = true);
    await attempt(context, () async {
      final r = await SponsorRepository.postSponsorApplications({});
      Api.user = Map<String, dynamic>.from(r);
      if (mounted) toast(context, 'Application sent');
    });
    if (mounted) setState(() => busy = false);
  }

  Widget box(Widget child) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: inkLine)),
        child: child,
      );

  Widget button(IconData icon, String text, VoidCallback? onPressed) =>
      Padding(
        padding: const EdgeInsets.only(top: 12),
        child: FilledButton.icon(
          style: FilledButton.styleFrom(
              minimumSize: const Size(0, 44),
              padding: const EdgeInsets.symmetric(horizontal: 20),
              shape: const StadiumBorder()),
          icon: Icon(icon, size: 18),
          label: Text(text),
          onPressed: onPressed,
        ),
      );

  Widget pill(String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(20)),
        child: Text(text,
            style: TextStyle(
                color: color, fontWeight: FontWeight.w700, fontSize: 12.5)),
      );

  /// One step on the line: its mark, the line down to the next one, its words and its button.
  Widget step(int number, _Step state, String title, String text,
      {Widget? action, bool last = false}) {
    final color = switch (state) {
      _Step.done => green,
      _Step.now => accent,
      _Step.waiting => amber,
      _Step.blocked => red,
      _Step.later => inkMuted,
    };
    final mark = switch (state) {
      _Step.done => const Icon(Icons.check_rounded, size: 18, color: green),
      _Step.waiting =>
        const Icon(Icons.hourglass_top_rounded, size: 16, color: amber),
      _Step.blocked =>
        const Icon(Icons.priority_high_rounded, size: 18, color: red),
      _ => Text('$number',
          style: TextStyle(color: color, fontWeight: FontWeight.w800)),
    };
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Column(children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color.withValues(alpha: 0.10),
                border: Border.all(color: color, width: 1.5)),
            child: mark,
          ),
          if (!last)
            Expanded(
                child: Container(
                    width: 2, color: state == _Step.done ? green : inkLine)),
        ]),
        const SizedBox(width: 14),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(top: 6, bottom: last ? 0 : 22),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title,
                  style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                      color: state == _Step.later ? inkMuted : strong)),
              const SizedBox(height: 3),
              Text(text,
                  style:
                      TextStyle(color: inkMuted, fontSize: 13, height: 1.4)),
              if (action != null) action,
            ]),
          ),
        ),
      ]),
    );
  }

  Widget fact(IconData icon, String title, String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          CircleAvatar(
              radius: 20,
              backgroundColor: tint,
              child: Icon(icon, size: 20, color: accent)),
          const SizedBox(width: 14),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title,
                  style:
                      TextStyle(fontWeight: FontWeight.w700, color: strong)),
              const SizedBox(height: 2),
              Text(text,
                  style:
                      TextStyle(color: inkMuted, fontSize: 13, height: 1.4)),
            ]),
          ),
        ]),
      );

  Widget question(String q, String a) => ExpansionTile(
        title: Text(q,
            style: TextStyle(
                fontSize: 14, fontWeight: FontWeight.w700, color: strong)),
        shape: const Border(),
        collapsedShape: const Border(),
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: 12),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [Text(a, style: TextStyle(color: inkMuted, height: 1.45))],
      );

  @override
  Widget build(BuildContext context) {
    final u = Api.user;
    final kyc = (u['kycStatus'] ?? 'NONE').toString();
    final status = u['role'] == 'SPONSOR'
        ? 'APPROVED'
        : (u['sponsorStatus'] ?? 'NONE').toString();
    final verified = kyc == 'VERIFIED';
    final sponsor = status == 'APPROVED';
    final pending = status == 'PENDING';
    final refused = status == 'REJECTED';
    final applied = sponsor || pending;

    final (String label, Color tone) = sponsor
        ? ('You are a sponsor', green)
        : pending
            ? ('Application in review', amber)
            : refused
                ? ('Not approved this time', red)
                : kyc == 'PENDING'
                    ? ('Identity in review', amber)
                    : verified
                        ? ('Ready to apply', accent)
                        : ('Start with your identity', accent);
    final done = [verified || sponsor, applied, sponsor]
        .where((x) => x)
        .length;

    final hero = box(Column(children: [
      CircleAvatar(
          radius: 36,
          backgroundColor: tint,
          child: Icon(
              sponsor ? Icons.verified_rounded : Icons.volunteer_activism,
              size: 36,
              color: sponsor ? green : accent)),
      const SizedBox(height: 14),
      Text(sponsor ? 'You are a sponsor' : 'Become a sponsor',
          textAlign: TextAlign.center,
          style: TextStyle(
              fontSize: 24, fontWeight: FontWeight.w800, color: strong)),
      const SizedBox(height: 8),
      Text(
          sponsor
              ? 'Your application was approved. Thank you for backing people and their ideas.'
              : 'Sponsors back the ideas people are building and help others clear their debts.',
          textAlign: TextAlign.center,
          style: TextStyle(color: inkMuted, height: 1.45)),
      const SizedBox(height: 14),
      pill(label, tone),
    ]));

    final steps =
        box(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(
            child: Text('Your progress',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: strong))),
        Text('$done of 3 done',
            style: TextStyle(color: inkMuted, fontSize: 13)),
      ]),
      const SizedBox(height: 10),
      ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: LinearProgressIndicator(
            value: done / 3,
            minHeight: 6,
            backgroundColor: tint,
            color: sponsor ? green : accent),
      ),
      const SizedBox(height: 20),
      if (verified || sponsor)
        step(1, _Step.done, 'Identity verified', 'Your document was accepted.')
      else if (kyc == 'PENDING')
        step(1, _Step.waiting, 'Identity in review',
            'Our team is checking your document. This page updates by itself.')
      else
        step(
            1,
            kyc == 'REJECTED' ? _Step.blocked : _Step.now,
            kyc == 'REJECTED'
                ? 'Identity not accepted'
                : 'Verify your identity',
            kyc == 'REJECTED'
                ? 'Send a clearer picture of your document and a new selfie.'
                : 'Have your national ID, passport or driving licence ready. You will also add a selfie.',
            action: button(
                Icons.verified_user_outlined,
                kyc == 'REJECTED' ? 'Try again' : 'Verify my identity',
                verify)),
      if (applied)
        step(2, _Step.done, 'Application sent', 'We have your request.')
      else
        step(
            2,
            refused
                ? _Step.blocked
                : verified
                    ? _Step.now
                    : _Step.later,
            refused ? 'Application not approved' : 'Apply to be a sponsor',
            refused
                ? 'You can apply again.'
                : verified
                    ? 'One tap. There is no form to fill in.'
                    : 'Opens once your identity is verified.',
            action: verified
                ? button(Icons.send_rounded,
                    refused ? 'Apply again' : 'Apply now', busy ? null : apply)
                : null),
      step(
          3,
          sponsor
              ? _Step.done
              : pending
                  ? _Step.waiting
                  : _Step.later,
          sponsor ? 'Approved' : 'Review by our team',
          sponsor
              ? 'Your account is now a sponsor account.'
              : pending
                  ? 'Our team is looking at your application. This page updates by itself.'
                  : 'We look at your application and decide.',
          last: true),
    ]));

    final about =
        box(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Backing people on Brightforth',
          style: TextStyle(
              fontSize: 16, fontWeight: FontWeight.w800, color: strong)),
      const SizedBox(height: 6),
      fact(Icons.lightbulb_outline_rounded, 'Ideas and debt relief',
          'Support projects people are building, or help someone clear what they owe.'),
      fact(Icons.lock_clock_outlined, 'Money released in stages',
          'What you give is held in escrow and released as each milestone is proven.'),
      fact(Icons.visibility_off_outlined, 'Give quietly if you like',
          'You can support a campaign without showing your name.'),
    ]));

    final questions =
        box(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Common questions',
          style: TextStyle(
              fontSize: 16, fontWeight: FontWeight.w800, color: strong)),
      question('Must I be a sponsor to support a campaign?',
          'No. You can support a campaign from its page without applying.'),
      question('Why do you need my identity?',
          'So that people raising money and people giving it know each account belongs to a real person.'),
      question('What if my application is not approved?',
          'You can apply again from this page.'),
    ]));

    return RefreshIndicator(
      onRefresh: reload,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              hero,
              const SizedBox(height: 14),
              steps,
              const SizedBox(height: 14),
              about,
              const SizedBox(height: 14),
              questions,
              const SizedBox(height: 32),
            ]),
          ),
        ),
      ]),
    );
  }
}
