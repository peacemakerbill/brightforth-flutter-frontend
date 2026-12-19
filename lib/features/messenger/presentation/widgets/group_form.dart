// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'package:material_ui/material_ui.dart';
import '../../../../core/ui/ui.dart';
import 'people.dart';
import 'pills.dart';

/// What the person filled in to start a group.
class NewGroup {
  const NewGroup(this.name, this.description, this.members);
  final String name, description;
  final List<Map<String, dynamic>> members;
}

/// A floating form in the middle of the screen: the name, an optional description and the people to add.
/// The button that creates the group only shows once a name has been typed.
Future<NewGroup?> askNewGroup(BuildContext context) =>
    showPanel<NewGroup>(context,
        title: 'New group',
        subtitle: 'Give the group a name, then add people.',
        icon: Icons.groups_outlined,
        maxWidth: 480,
        builder: (c) => _GroupForm());

class _GroupForm extends StatefulWidget {
  @override
  State<_GroupForm> createState() => _GroupFormState();
}

class _GroupFormState extends State<_GroupForm> {
  final name = TextEditingController();
  final about = TextEditingController();
  final Map<String, Map<String, dynamic>> members = {};
  bool tried = false;

  bool get valid => name.text.trim().isNotEmpty;

  @override
  void dispose() {
    name.dispose();
    about.dispose();
    super.dispose();
  }

  void create() {
    final n = name.text.trim();
    if (n.isEmpty) {
      setState(() => tried = true);
      return;
    }
    Navigator.pop(
        context, NewGroup(n, about.text.trim(), members.values.toList()));
  }

  Future<void> add() async {
    final picked = await pickPeople(context,
        title: 'Add people', many: true, exclude: {...members.keys});
    if (picked == null || !mounted) return;
    setState(() {
      for (final p in picked) {
        members[p['id'].toString()] = p;
      }
    });
  }

  Widget label(String text) => Padding(
        padding: EdgeInsets.only(bottom: 6),
        child: Text(text,
            style: TextStyle(
                fontSize: 13.5, fontWeight: FontWeight.w700, color: strong)),
      );

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        label('Group name'),
        TextField(
          controller: name,
          autofocus: true,
          maxLength: 60,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.next,
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => create(),
          decoration: InputDecoration(
              hintText: 'For example, Weekend hikers',
              counterText: '',
              errorText:
                  tried && !valid ? 'Enter a group name to continue' : null),
        ),
        SizedBox(height: 14),
        label('Description'),
        TextField(
          controller: about,
          maxLength: 200,
          minLines: 2,
          maxLines: 3,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(hintText: 'Optional', counterText: ''),
        ),
        SizedBox(height: 14),
        Row(children: [
          Expanded(child: label('People')),
          PillButton(members.isEmpty ? 'Add people' : 'Add more',
              icon: Icons.person_add_alt_1_outlined, filled: false, onTap: add),
        ]),
        if (members.isEmpty)
          Text('You can also add people after the group is created.',
              style: TextStyle(fontSize: 13.5, height: 1.4, color: inkMuted))
        else
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final p in members.values)
              InputChip(
                  avatar: avatar(personName(p),
                      radius: 12, url: p['profilePictureUrl']),
                  label: Text(personName(p)),
                  onDeleted: () =>
                      setState(() => members.remove(p['id'].toString()))),
          ]),
        SizedBox(height: 20),
        if (valid)
          PanelActions(
              onConfirm: create,
              confirm: members.isEmpty
                  ? 'Create group'
                  : 'Create with ${members.length}')
        else ...[
          Text('Type a name to create the group.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13.5, color: inkMuted)),
          SizedBox(height: 10),
          OutlinedButton(
              onPressed: () => Navigator.pop(context), child: Text('Cancel')),
        ],
      ]);
}
