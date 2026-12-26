import 'package:material_ui/material_ui.dart';
import '../../../../core/ui/live_refresh.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/ui.dart';
import '../../data/repositories/sponsor_repository.dart';

/// Where a normal user applies to become a sponsor, and follows the application.
class SponsorScreen extends StatefulWidget {
  const SponsorScreen({super.key});
  @override
  State<SponsorScreen> createState() => _SponsorScreenState();
}

class _SponsorScreenState extends State<SponsorScreen> with LiveRefresh {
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

  Future<void> apply() async {
    setState(() => busy = true);
    await attempt(context, () async {
      final r = await SponsorRepository.postSponsorApplications({});
      Api.user = Map<String, dynamic>.from(r);
      if (mounted) toast(context, 'Application sent');
    });
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final u = Api.user;
    final verified = u['kycStatus'] == 'VERIFIED';
    final sponsor = u['role'] == 'SPONSOR';
    final (IconData icon, Color color, String title, String text) =
        switch (sponsor ? 'APPROVED' : u['sponsorStatus']) {
      'APPROVED' => (
          Icons.verified,
          Colors.green,
          'You are a sponsor',
          'Your application was approved and your account is now a sponsor account.'
        ),
      'PENDING' => (
          Icons.hourglass_top,
          Colors.orange,
          'Application under review',
          'Our team is looking at your application. You will become a sponsor as soon as it is approved.'
        ),
      'REJECTED' => (
          Icons.info_outline,
          Colors.red,
          'Application not approved',
          'Your last application was not approved. You can apply again.'
        ),
      _ => (
          Icons.volunteer_activism,
          accent,
          'Become a sponsor',
          'Sponsors back the ideas people are building and help others clear their debts.'
        ),
    };
    return RefreshIndicator(
      onRefresh: reload,
      child: ListView(padding: const EdgeInsets.all(20), children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(children: [
                  Icon(icon, size: 64, color: color),
                  const SizedBox(height: 16),
                  Text(title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 24, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 10),
                  Text(text, textAlign: TextAlign.center),
                  const SizedBox(height: 22),
                  if (!sponsor && u['sponsorStatus'] != 'PENDING') ...[
                    if (!verified)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 14),
                        child: Text(
                            'First verify your identity from Profile, Verify my identity. You can apply once it is approved.',
                            textAlign: TextAlign.center),
                      ),
                    FilledButton(
                      onPressed: verified && !busy ? apply : null,
                      child: Text(u['sponsorStatus'] == 'REJECTED'
                          ? 'Apply again'
                          : 'Apply to be a sponsor'),
                    ),
                  ],
                  TextButton(
                      onPressed: reload, child: const Text('Check status')),
                ]),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}
