// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import '../../../../core/ui/live_refresh.dart';
import 'package:material_ui/material_ui.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/ui.dart';
import '../../../auth/data/repositories/auth_repository.dart';

/// A floating panel with a switch for each part of the profile other people can see.
Future<void> editVisibility(BuildContext context) => showPanel<void>(context,
    title: 'What people see on my profile',
    subtitle:
        'Everyone who opens your profile sees these until you switch them off. Your username always shows.',
    icon: Icons.visibility_outlined,
    builder: (c) => _VisibilityBody());

class _VisibilityBody extends StatefulWidget {
  @override
  State<_VisibilityBody> createState() => _VisibilityBodyState();
}

class _VisibilityBodyState extends State<_VisibilityBody> with LiveRefresh {
  @override
  Duration get liveEvery => const Duration(seconds: 30);

  @override
  Future<void> liveReload() => load();

  static const _parts = [
    (
      'email',
      'Email address',
      'The email you signed up with',
      Icons.mail_outline
    ),
    (
      'phone',
      'Phone number',
      'The number on your account',
      Icons.phone_outlined
    ),
    (
      'location',
      'Where I live',
      'Your country, region and city, and the nearest first order in Discover',
      Icons.place_outlined
    ),
  ];

  Map<String, bool>? shown;
  String? problem;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final m = Map<String, dynamic>.from(
          await AuthRepository.getVisibility() as Map);
      if (!mounted) return;
      setState(() => shown = {for (final p in _parts) p.$1: m[p.$1] != false});
    } catch (e) {
      if (mounted) setState(() => problem = Api.message(e));
    }
  }

  Future<void> flip(String part, bool value) async {
    final before = shown![part] ?? true;
    setState(() => shown![part] = value);
    try {
      await AuthRepository.putVisibility({part: value});
    } catch (e) {
      if (!mounted) return;
      setState(() => shown![part] = before);
      toast(context, Api.message(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (problem != null) {
      return EmptyState(problem!, icon: Icons.cloud_off_outlined);
    }
    final now = shown;
    if (now == null) {
      return Padding(
          padding: EdgeInsets.symmetric(vertical: 36),
          child: Center(child: BrandSpinner()));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final p in _parts)
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          secondary: Icon(p.$4, color: accent),
          title: Text(p.$2, style: TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(p.$3, style: TextStyle(color: inkMuted)),
          value: now[p.$1] ?? true,
          onChanged: (v) => flip(p.$1, v),
        ),
      SizedBox(height: 12),
      PanelActions(
          onConfirm: () => Navigator.pop(context),
          confirm: 'Done',
          cancel: null),
    ]);
  }
}
