import 'package:dio/dio.dart';
import '../../../../core/ui/live_refresh.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/ui.dart';
import 'extras.dart';
import '../../../social/presentation/widgets/person_panel.dart';
import '../widgets/people.dart';
import '../../data/repositories/group_repository.dart';

/// Members, roles, invite link and settings of one group. Pops with true after the person leaves.
class GroupInfoScreen extends StatefulWidget {
  const GroupInfoScreen({super.key, required this.groupId});
  final String groupId;
  @override
  State<GroupInfoScreen> createState() => _GroupInfoScreenState();
}

class _GroupInfoScreenState extends State<GroupInfoScreen> with LiveRefresh {
  @override
  Duration get liveEvery => const Duration(seconds: 15);

  @override
  Future<void> liveReload() => load();

  Map<String, dynamic>? group;
  String? problem;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final g = Map<String, dynamic>.from(
          await GroupRepository.getGroupsById(widget.groupId));
      if (mounted) {
        setState(() {
          group = g;
          problem = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => problem = Api.message(e));
    }
  }

  Future<void> change(Future<void> Function() action) =>
      attempt(context, () async {
        await action();
        await load();
      });

  List<Map<String, dynamic>> get members => [
        for (final m in (group?['members'] as List? ?? []))
          Map<String, dynamic>.from(m)
      ];

  String get myRole {
    for (final m in members) {
      if (m['id'] == Api.user['id']) return (m['role'] ?? 'MEMBER').toString();
    }
    return 'MEMBER';
  }

  Future<void> rename() async {
    final v = await ask(context, 'Rename group', ['New name']);
    if (v == null || v[0].isEmpty || !mounted) return;
    await change(() => GroupRepository.putGroupsName(
        widget.groupId, Uri.encodeQueryComponent(v[0])));
  }

  Future<void> describe() async {
    final v = await ask(context, 'Group description', ['Description']);
    if (v == null || v[0].isEmpty || !mounted) return;
    await change(() => GroupRepository.putGroupsDescription(
        widget.groupId, Uri.encodeQueryComponent(v[0])));
  }

  Future<void> photo() async {
    final file = await openFile(acceptedTypeGroups: const [
      XTypeGroup(label: 'Images', extensions: ['jpg', 'jpeg', 'png', 'webp'])
    ]);
    if (file == null || !mounted) return;
    await change(() async => GroupRepository.postGroupsPhoto(
        widget.groupId,
        FormData.fromMap({
          'file': MultipartFile.fromBytes(await file.readAsBytes(),
              filename: file.name),
        })));
  }

  Future<void> add() async {
    final picked = await pickPeople(context,
        title: 'Add people',
        many: true,
        exclude: {for (final m in members) m['id'].toString()});
    if (picked == null || picked.isEmpty || !mounted) return;
    await change(() => GroupRepository.postGroupsMembersBulk(
        widget.groupId, [for (final p in picked) p['id'].toString()]));
  }

  Future<void> invite() => attempt(context, () async {
        dynamic link;
        try {
          link = await GroupRepository.getGroupsInvite(widget.groupId);
        } catch (_) {
          link = await GroupRepository.postGroupsInvite(widget.groupId, {});
        }
        await Clipboard.setData(ClipboardData(text: link['link'].toString()));
        if (mounted) toast(context, 'Invite link copied');
      });

  Future<bool> sure(String title, String action) async =>
      await confirmPanel(context, title: title, confirm: action);

  Future<void> leave() async {
    String query = '';
    final others = [
      for (final m in members)
        if (m['id'] != Api.user['id']) m
    ];
    if (myRole == 'OWNER' && others.isNotEmpty) {
      final next = await pickOne<String>(
          context,
          'Choose the new owner',
          [
            for (final m in others)
              PickOption<String>(m['id'].toString(), personName(m),
                  leading: avatar(personName(m),
                      radius: 20, url: m['profilePictureUrl'])),
          ],
          subtitle: 'The group needs an owner before you can leave.',
          icon: Icons.admin_panel_settings_outlined);
      if (next == null) return;
      query = '?newOwnerId=${Uri.encodeQueryComponent(next)}';
    } else if (!await sure('Leave this group?', 'Leave')) {
      return;
    }
    if (!mounted) return;
    await attempt(context, () async {
      await GroupRepository.postGroupsLeave(widget.groupId, query, {});
      if (mounted) Navigator.pop(context, true);
    });
  }

  Widget? actions(Map<String, dynamic> m) {
    final role = (m['role'] ?? 'MEMBER').toString();
    final manager = myRole == 'OWNER' || myRole == 'ADMIN';
    if (!manager || role == 'OWNER' || m['id'] == Api.user['id']) return null;
    final id = m['id'].toString();
    return PopupMenuButton<String>(
      onSelected: (v) async {
        switch (v) {
          case 'promote':
            await change(() =>
                GroupRepository.postGroupsAdminsBulk(widget.groupId, [id]));
          case 'demote':
            await change(() =>
                GroupRepository.deleteGroupsAdminsById(widget.groupId, id));
          case 'owner':
            if (await sure('Make ${personName(m)} the owner?', 'Transfer') &&
                mounted) {
              await change(() => GroupRepository.postGroupsTransferAdmin(
                  widget.groupId, Uri.encodeQueryComponent(id), {}));
            }
          case 'remove':
            if (await sure('Remove ${personName(m)}?', 'Remove') && mounted) {
              await change(() =>
                  GroupRepository.deleteGroupsMembersById(widget.groupId, id));
            }
        }
      },
      itemBuilder: (_) => [
        if (role == 'MEMBER')
          const PopupMenuItem(value: 'promote', child: Text('Make admin')),
        if (role == 'ADMIN')
          const PopupMenuItem(value: 'demote', child: Text('Remove as admin')),
        if (myRole == 'OWNER')
          const PopupMenuItem(value: 'owner', child: Text('Make owner')),
        const PopupMenuItem(value: 'remove', child: Text('Remove from group')),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final g = group;
    final manager = myRole == 'OWNER' || myRole == 'ADMIN';
    return Scaffold(
      appBar: AppBar(title: const Text('Group info')),
      body: g == null
          ? Center(
              child: problem == null ? const BrandSpinner() : Text(problem!))
          : ListView(padding: const EdgeInsets.all(16), children: [
              Center(
                  child: (g['groupPhotoUrl'] ?? '').toString().isEmpty
                      ? avatar('', group: true, radius: 44)
                      : CircleAvatar(
                          radius: 44,
                          backgroundImage:
                              NetworkImage(g['groupPhotoUrl'].toString()))),
              const SizedBox(height: 12),
              Text((g['name'] ?? 'Group').toString(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 22, fontWeight: FontWeight.w700)),
              if ((g['description'] ?? '').toString().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(g['description'].toString(),
                      textAlign: TextAlign.center),
                ),
              const SizedBox(height: 16),
              if (manager)
                Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                          onPressed: add,
                          icon: const Icon(Icons.person_add_alt),
                          label: const Text('Add people')),
                      OutlinedButton.icon(
                          onPressed: invite,
                          icon: const Icon(Icons.link),
                          label: const Text('Copy invite link')),
                      OutlinedButton.icon(
                          onPressed: () =>
                              showInviteQr(context, widget.groupId),
                          icon: const Icon(Icons.qr_code),
                          label: const Text('QR code')),
                      OutlinedButton.icon(
                          onPressed: photo,
                          icon: const Icon(Icons.photo_camera_outlined),
                          label: const Text('Photo')),
                      OutlinedButton.icon(
                          onPressed: describe,
                          icon: const Icon(Icons.notes),
                          label: const Text('Description')),
                      OutlinedButton.icon(
                          onPressed: rename,
                          icon: const Icon(Icons.edit_outlined),
                          label: const Text('Rename')),
                    ]),
              const SizedBox(height: 16),
              Text('${members.length} members',
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              for (final m in members)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: GestureDetector(
                    onTap: () => showPerson(context, m['id'].toString(),
                        name: personName(m)),
                    child: avatar(personName(m), url: m['profilePictureUrl']),
                  ),
                  title:
                      Text(m['id'] == Api.user['id'] ? 'You' : personName(m)),
                  subtitle: m['role'] == 'MEMBER'
                      ? null
                      : Text(m['role'] == 'OWNER' ? 'Owner' : 'Admin'),
                  trailing: actions(m),
                ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                  onPressed: leave,
                  icon: const Icon(Icons.logout),
                  label: const Text('Leave group')),
            ]),
    );
  }
}
