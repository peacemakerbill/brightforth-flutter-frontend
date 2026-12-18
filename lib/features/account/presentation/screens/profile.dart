// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'account_activity.dart';
import 'privacy.dart';
import 'protect.dart';
import 'security.dart';
import 'package:material_ui/material_ui.dart';
import '../../../../core/network/api.dart';
import '../../../../core/constants/countries.dart';
import '../../../../core/ui/ui.dart';
import 'appearance.dart';
import 'edit_details.dart';
import '../../../auth/presentation/screens/password.dart';
import '../../../funding/data/repositories/ai_repository.dart';
import '../../../auth/data/repositories/auth_repository.dart';
import '../../../social/data/repositories/social_repository.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.onSignedOut});
  final VoidCallback onSignedOut;
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh() => attempt(context, () async {
        final fresh = await AuthRepository.getMe();
        if (mounted) {
          setState(() => Api.user = Map<String, dynamic>.from(fresh));
        }
      });

  String value(String key) {
    final v = (Api.user[key] ?? '').toString();
    return v.isEmpty ? 'Not added yet' : v;
  }

  String get initials {
    final words = value('name').split(' ').where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) return '?';
    final first = String.fromCharCode(words.first.runes.first);
    if (words.length == 1) return first.toUpperCase();
    return (first + String.fromCharCode(words.last.runes.first)).toUpperCase();
  }

  Widget badge(IconData icon, String text) => Chip(
        avatar: Icon(icon, size: 18, color: ink),
        label: Text(text),
        backgroundColor: paper,
        side: BorderSide.none,
      );

  Widget section(String title, List<(IconData, String, String)> rows) => Card(
        color: surface,
        margin: const EdgeInsets.only(top: 16),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
              child: Text(title,
                  style: TextStyle(
                      color: strong,
                      fontWeight: FontWeight.w700,
                      fontSize: 16)),
            ),
            for (final (icon, label, text) in rows)
              ListTile(
                leading: Icon(icon, color: accent),
                title: Text(label,
                    style: TextStyle(fontSize: 12, color: inkMuted)),
                subtitle: SelectableText(text,
                    style: TextStyle(fontSize: 15, color: strong)),
              ),
          ]),
        ),
      );

  Widget action(IconData icon, String text, VoidCallback onTap) => Card(
        color: surface,
        margin: const EdgeInsets.only(top: 10),
        child: ListTile(
          leading: Icon(icon, color: strong),
          title: Text(text),
          trailing: const Icon(Icons.chevron_right),
          onTap: onTap,
        ),
      );

  Future<void> edit() async {
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => const EditDetailsScreen()));
    if (mounted) refresh();
  }

  Future<void> verify() async {
    final type = await showDialog<String>(
      context: context,
      builder: (c) =>
          SimpleDialog(title: const Text('Which document?'), children: [
        for (final t in ['NATIONAL_ID', 'PASSPORT', 'DRIVING_LICENCE'])
          SimpleDialogOption(
              onPressed: () => Navigator.pop(c, t),
              child: Text(t.replaceAll('_', ' '))),
      ]),
    );
    if (type == null || !mounted) return;
    await attempt(context, () async {
      await submitKyc(context, type);
      await refresh();
    });
  }

  Future<void> publicProfile() async {
    final v = await ask(context, 'Public profile',
        ['Headline', 'About you', 'Location', 'Skills, separated by commas']);
    if (v == null || !mounted) return;
    await attempt(context, () async {
      await SocialRepository.putProfilesMe({
        'headline': v[0],
        'bio': v[1],
        'location': v[2],
        'skills': v[3]
            .split(',')
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty)
            .toList(),
      });
      if (mounted) toast(context, 'Profile saved');
    });
  }

  Future<void> coach() async {
    final v =
        await ask(context, 'AI campaign coach', ['Paste your draft campaign']);
    if (v == null || !mounted) return;
    await attempt(context, () async {
      final r = await AiRepository.postCampaignCoach({'text': v[0]});
      if (!mounted) return;
      showDialog<void>(
          context: context,
          builder: (c) => AlertDialog(
              content: SingleChildScrollView(
                  child: SelectableText(r['answer'].toString()))));
    });
  }

  @override
  Widget build(BuildContext context) {
    final code = (Api.user['country'] ?? '').toString();
    return RefreshIndicator(
      onRefresh: refresh,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(28),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [ink, Color(0xFF2A2A33)],
                  ),
                ),
                child: Column(children: [
                  CircleAvatar(
                    radius: 48,
                    backgroundColor: accent,
                    child: Text(initials,
                        style: const TextStyle(
                            fontSize: 34,
                            fontWeight: FontWeight.w700,
                            color: ink)),
                  ),
                  const SizedBox(height: 14),
                  Text(value('name'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                          color: paper)),
                  if (Api.user['username'] != null)
                    SelectableText('@${Api.user['username']}',
                        style: TextStyle(color: accent, fontSize: 16)),
                  const SizedBox(height: 14),
                  Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: [
                        badge(Icons.verified_user_outlined,
                            'Identity: ${value('kycStatus')}'),
                        badge(Icons.volunteer_activism_outlined,
                            'Sponsor: ${value('sponsorStatus')}'),
                      ]),
                ]),
              ),
              section('Personal details', [
                (Icons.person_outline, 'First name', value('firstName')),
                (Icons.person_outline, 'Middle name', value('middleName')),
                (Icons.person_outline, 'Last name', value('lastName')),
                (Icons.cake_outlined, 'Date of birth', value('dateOfBirth')),
              ]),
              section('Contact', [
                (Icons.mail_outline, 'Email', value('email')),
                (Icons.phone_outlined, 'Phone', value('phone')),
              ]),
              section('Location', [
                (Icons.public, 'Country', countries[code] ?? value('country')),
                (Icons.home_outlined, 'Address line 1', value('address1')),
                (Icons.apartment_outlined, 'Address line 2', value('address2')),
                (Icons.location_city_outlined, 'City or town', value('city')),
                (
                  Icons.map_outlined,
                  'County, state or province',
                  value('region')
                ),
                (
                  Icons.markunread_mailbox_outlined,
                  'Postal code',
                  value('postalCode')
                ),
              ]),
              section('Account', [
                (
                  Icons.fingerprint,
                  'User ID (share this to start a chat)',
                  value('id')
                ),
              ]),
              const SizedBox(height: 8),
              action(
                  Icons.palette_outlined,
                  'Appearance',
                  () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const AppearanceScreen()))),
              action(Icons.edit_outlined, 'Edit my details', edit),
              action(Icons.badge_outlined, 'Verify my identity', verify),
              action(Icons.public, 'Edit public profile', publicProfile),
              action(Icons.auto_awesome_outlined, 'AI campaign coach', coach),
              if (Api.user['activationRequired'] == true)
                Card(
                  child: Column(children: [
                    const ListTile(
                      leading: Icon(Icons.mark_email_unread_outlined),
                      title: Text('Activate your account'),
                      subtitle: Text(
                          'Open the link we emailed you. Until then you cannot post, start a campaign or withdraw.'),
                    ),
                    OverflowBar(children: [
                      TextButton(
                        onPressed: () => attempt(context, () async {
                          final r = await AuthRepository.postActivationResend(
                              {'email': Api.user['email']});
                          if (context.mounted) {
                            toast(context, r['message'].toString());
                          }
                        }),
                        child: const Text('Resend link'),
                      ),
                      TextButton(
                        onPressed: () => attempt(context, () async {
                          await Api.renew();
                          if (mounted) setState(() {});
                        }),
                        child: const Text('I have activated it'),
                      ),
                    ]),
                  ]),
                ),
              Card(
                child: SwitchListTile(
                  secondary: const Icon(Icons.sms_outlined),
                  title: const Text('OTP when I sign in'),
                  subtitle: const Text(
                      'Ask for a one-time code when I sign in with my password. Not used for Google, Facebook, GitHub or Apple.'),
                  value: Api.user['loginCode'] == true,
                  onChanged: (v) => attempt(context, () async {
                    await confirmed(context, () async {
                      await AuthRepository.putSecurity({'loginCode': v});
                    });
                    Api.user['loginCode'] = v;
                    if (mounted) setState(() {});
                  }),
                ),
              ),
              Card(
                child: Column(children: [
                  ListTile(
                    leading: const Icon(Icons.alternate_email),
                    title: const Text('Change email address'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => changeEmail(context, () {
                      if (mounted) setState(() {});
                    }),
                  ),
                  ListTile(
                    leading: const Icon(Icons.history),
                    title: const Text('Recent security activity'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const ActivityScreen())),
                  ),
                ]),
              ),
              action(
                  Icons.shield_outlined,
                  'Security',
                  () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const SecurityScreen()))),
              action(
                  Icons.password,
                  'Change password',
                  () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const ChangePasswordScreen()))),
              action(
                  Icons.privacy_tip_outlined,
                  'Privacy and my data',
                  () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const PrivacyScreen()))),
              action(Icons.logout, 'Sign out', () async {
                await Api.logout();
                widget.onSignedOut();
              }),
              const SizedBox(height: 32),
            ]),
          ),
        ),
      ]),
    );
  }
}
