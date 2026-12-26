// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import '../../../../core/ui/live_refresh.dart';
import 'account_activity.dart';
import 'privacy.dart';
import 'protect.dart';
import 'security.dart';
import 'package:material_ui/material_ui.dart';
import '../../../../core/network/api.dart';
import '../../../../core/constants/countries.dart';
import '../../../../core/ui/ui.dart';
import 'appearance.dart';
import 'change_username.dart';
import 'visibility.dart';
import 'edit_details.dart';
import 'sponsor.dart';
import '../../../../core/widgets/my_picture.dart';
import '../../../../core/widgets/sign_out.dart';
import '../../../auth/presentation/screens/password.dart';
import '../../../funding/data/repositories/ai_repository.dart';
import '../../../auth/data/repositories/auth_repository.dart';
import '../../../social/data/repositories/social_repository.dart';
import '../../../social/presentation/screens/connections.dart';
import '../../../social/presentation/screens/post_detail.dart';
import '../../../social/presentation/widgets/profile_parts.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.onSignedOut});
  final VoidCallback onSignedOut;
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> with LiveRefresh {
  @override
  Duration get liveEvery => const Duration(seconds: 15);

  @override
  Future<void> liveReload() => loadSocial();

  Map<String, dynamic> social = const {};
  final List<Map<String, dynamic>> myPosts = [];
  num? rating;
  int reviewCount = 0;
  String tab = 'posts';

  Map<String, dynamic> get socialProfile =>
      Map<String, dynamic>.from((social['profile'] as Map?) ?? const {});

  @override
  void initState() {
    super.initState();
    refresh();
    loadSocial();
  }

  /// The public side of the account: counts, picture, headline and the person's own posts.
  Future<void> loadSocial() async {
    try {
      final id = Api.user['id'].toString();
      final d = Map<String, dynamic>.from(
          await SocialRepository.getProfilesById(id) as Map);
      final rows = await SocialRepository.getUsersPosts(id, 0) as List;
      final stars = <num>[];
      try {
        for (final r in await SocialRepository.getReviewsById(id) as List) {
          stars.add((r['stars'] as num?) ?? 0);
        }
      } catch (_) {
        // The profile is still useful without its reviews.
      }
      if (!mounted) return;
      MyPicture.set((d['profile'] as Map?)?['avatarUrl']);
      MyPicture.cover.value = (d['profile'] as Map?)?['coverUrl'];
      setState(() {
        social = d;
        myPosts
          ..clear()
          ..addAll([
            for (final r in rows) Map<String, dynamic>.from(r as Map),
          ]);
        reviewCount = stars.length;
        rating = stars.isEmpty
            ? null
            : stars.fold<num>(0, (a, b) => a + b) / stars.length;
      });
    } catch (e) {
      if (mounted) toast(context, Api.message(e));
    }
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

  /// The less used things, out of the way behind one round button.
  Widget more() => PopupMenuButton<String>(
        tooltip: 'More',
        position: PopupMenuPosition.under,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        onSelected: (v) {
          switch (v) {
            case 'username':
              renameUser();
            case 'visibility':
              editVisibility(context);
            case 'out':
              confirmSignOut(context, widget.onSignedOut);
          }
        },
        itemBuilder: (_) => [
          menuRow('username', Icons.alternate_email, 'Change username'),
          menuRow('visibility', Icons.visibility_outlined,
              'What people see on my profile'),
          const PopupMenuDivider(),
          menuRow('out', Icons.logout, 'Sign out', color: Colors.red),
        ],
        child: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(shape: BoxShape.circle, color: tint),
          child: Icon(Icons.more_horiz, color: strong),
        ),
      );

  PopupMenuItem<String> menuRow(String key, IconData icon, String text,
          {Color? color}) =>
      PopupMenuItem<String>(
        value: key,
        child: Row(children: [
          Icon(icon, size: 20, color: color ?? strong),
          const SizedBox(width: 12),
          Text(text, style: TextStyle(color: color ?? strong)),
        ]),
      );

  Widget statusCard(
          IconData icon, String title, String text, bool done, VoidCallback? go) =>
      Material(
        color: surface,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: inkLine)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: go,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(children: [
              Icon(icon, color: done ? const Color(0xFF1B8F5A) : accent),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: TextStyle(
                              fontWeight: FontWeight.w700, color: strong)),
                      Text(text,
                          style: TextStyle(fontSize: 12.5, color: inkMuted)),
                    ]),
              ),
              if (go != null) Icon(Icons.chevron_right, color: inkMuted),
            ]),
          ),
        ),
      );

  /// Where the account stands, each as a card that leads to the next step.
  Widget statusCards() {
    final kyc = (Api.user['kycStatus'] ?? 'NONE').toString();
    final role = (Api.user['role'] ?? '').toString();
    final sponsor = role == 'SPONSOR'
        ? 'APPROVED'
        : (Api.user['sponsorStatus'] ?? 'NONE').toString();
    final email = (Api.user['email'] ?? '').toString();
    final cards = <Widget>[
      statusCard(
          Icons.verified_user_outlined,
          switch (kyc) {
            'VERIFIED' => 'Identity verified',
            'PENDING' => 'Identity in review',
            'REJECTED' => 'Identity not accepted',
            _ => 'Verify your identity',
          },
          switch (kyc) {
            'VERIFIED' => 'Your document was accepted',
            'PENDING' => 'We are checking your document',
            'REJECTED' => 'Send a clearer document',
            _ => 'Needed to raise money',
          },
          kyc == 'VERIFIED',
          kyc == 'VERIFIED' || kyc == 'PENDING' ? null : verify),
      if (['USER', 'SPONSOR'].contains(role))
        statusCard(
            Icons.workspace_premium_outlined,
            switch (sponsor) {
              'APPROVED' => 'Sponsor',
              'PENDING' => 'Sponsor request in review',
              _ => 'Become a sponsor',
            },
            switch (sponsor) {
              'APPROVED' => 'You can back campaigns as a sponsor',
              'PENDING' => 'Our team is looking at it',
              'REJECTED' => 'You can apply again',
              _ => 'Back ideas and clear debts',
            },
            sponsor == 'APPROVED',
            () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => Scaffold(
                            appBar: AppBar(title: const Text('Sponsor')),
                            body: const SponsorScreen())))
                .then((_) => refresh())),
      if (Api.user['activationRequired'] == true)
        statusCard(Icons.mark_email_unread_outlined, 'Activate your account',
            'Open the link we emailed you', false, () {
          setState(() => tab = 'settings');
        }),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      LayoutBuilder(builder: (context, c) {
        final two = c.maxWidth >= 560 && cards.length > 1;
        final width = two ? (c.maxWidth - 10) / 2 : c.maxWidth;
        return Wrap(spacing: 10, runSpacing: 10, children: [
          for (final w in cards) SizedBox(width: width, child: w),
        ]);
      }),
      if (email.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 10, left: 2),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.lock_outline, size: 14, color: inkMuted),
            const SizedBox(width: 6),
            Flexible(
                child: Text('$email  (only you see this)',
                    style: TextStyle(fontSize: 12.5, color: inkMuted))),
          ]),
        ),
    ]);
  }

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
    final type = await pickOne<String>(
        context,
        'Which document?',
        [
          for (final t in const {
            'NATIONAL_ID': 'National ID',
            'PASSPORT': 'Passport',
            'DRIVING_LICENCE': 'Driving licence',
          }.entries)
            PickOption<String>(t.key, t.value, icon: Icons.badge_outlined)
        ],
        subtitle: 'Choose the one you will photograph.',
        icon: Icons.verified_user_outlined);
    if (type == null || !mounted) return;
    await attempt(context, () async {
      await submitKyc(context, type);
      await refresh();
    });
  }

  Future<void> renameUser() async {
    if (await changeUsername(context) && mounted) {
      setState(() {});
      toast(context, 'Your username is now @${Api.user['username']}');
    }
  }

  Future<void> publicProfile() async {
    if (await editPublicProfile(context, socialProfile)) await loadSocial();
  }

  Future<void> coach() async {
    final v =
        await ask(context, 'AI campaign coach', ['Paste your draft campaign']);
    if (v == null || !mounted) return;
    await attempt(context, () async {
      final r = await AiRepository.postCampaignCoach({'text': v[0]});
      if (!mounted) return;
      showPanel<void>(context,
          title: 'Coach feedback',
          icon: Icons.auto_awesome_outlined,
          maxWidth: 560,
          builder: (c) => SelectableText(r['answer'].toString(),
              style: TextStyle(fontSize: 15, height: 1.5, color: strong)));
    });
  }

  @override
  Widget build(BuildContext context) {
    final code = (Api.user['country'] ?? '').toString();
    return RefreshIndicator(
      onRefresh: () async {
        await refresh();
        await loadSocial();
      },
      child: ListView(padding: const EdgeInsets.all(16), children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(children: [
              ProfileHeader(
                name: value('name'),
                username: (Api.user['username'] ?? '').toString(),
                headline: (socialProfile['headline'] ?? '').toString(),
                bio: (socialProfile['bio'] ?? '').toString(),
                location: (socialProfile['location'] ?? '').toString(),
                avatarUrl: socialProfile['avatarUrl'],
                coverUrl: socialProfile['coverUrl'],
                onCoverTap: () async {
                  if (await changeCoverPhoto(context)) await loadSocial();
                },
                skills: [
                  for (final s
                      in (socialProfile['skills'] as List?) ?? const [])
                    s.toString(),
                ],
                rating: rating,
                reviews: reviewCount,
                onAvatarTap: () async {
                  if (await changeProfilePicture(context, socialProfile)) {
                    await loadSocial();
                  }
                },
                stats: [
                  ProfileStat(label: 'Posts', value: social['posts']),
                  ProfileStat(
                      label: 'Followers',
                      value: social['followers'],
                      onTap: () => openConnections(context, followers: true)
                          .then((_) => loadSocial())),
                  ProfileStat(
                      label: 'Following',
                      value: social['following'],
                      onTap: () => openConnections(context, followers: false)
                          .then((_) => loadSocial())),
                  ProfileStat(label: 'Likes', value: social['likes']),
                ],
                actions: ProfileButtons(main: [
                  FilledButton.icon(
                      style: ProfileButtons.filled,
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: buttonText('Edit profile'),
                      onPressed: publicProfile),
                  FilledButton.icon(
                      style: ProfileButtons.quiet,
                      icon: const Icon(Icons.badge_outlined, size: 18),
                      label: buttonText('My details'),
                      onPressed: edit),
                ], round: [
                  more()
                ]),
              ),
              const SizedBox(height: 12),
              statusCards(),
              const SizedBox(height: 16),
              PillTabs<String>(
                value: tab,
                options: const {
                  'posts': 'Posts',
                  'about': 'About',
                  'settings': 'Settings',
                },
                onChanged: (v) => setState(() => tab = v),
              ),
              const SizedBox(height: 12),
              if (tab == 'posts')
                (myPosts.isEmpty
                    ? const EmptyState(
                        'Your posts will show here. Share what you are working on from the Home tab.',
                        icon: Icons.grid_view_rounded)
                    : PostGrid(
                        posts: myPosts,
                        onOpen: (p) => openPostById(context, p['id'])
                            .then((_) => loadSocial()))),
              if (tab == 'about') ...[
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
                  (
                    Icons.public,
                    'Country',
                    countries[code] ?? value('country')
                  ),
                  (Icons.home_outlined, 'Address line 1', value('address1')),
                  (
                    Icons.apartment_outlined,
                    'Address line 2',
                    value('address2')
                  ),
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
                  (Icons.alternate_email, 'Username', value('username')),
                  (
                    Icons.fingerprint,
                    'User ID (share this to start a chat)',
                    value('id')
                  ),
                ]),
              ],
              if (tab == 'settings') ...[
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
                action(
                    Icons.visibility_outlined,
                    'What people see on my profile',
                    () => editVisibility(context)),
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
                        'Ask for a one-time code when I sign in with my password. Not used for Google, Facebook or GitHub.'),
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
                action(Icons.logout, 'Sign out',
                    () => confirmSignOut(context, widget.onSignedOut)),
              ],
              const SizedBox(height: 32),
            ]),
          ),
        ),
      ]),
    );
  }
}
