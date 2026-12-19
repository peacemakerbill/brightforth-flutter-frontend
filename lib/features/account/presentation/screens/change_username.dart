// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'dart:async';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/ui.dart';
import '../../../auth/data/repositories/auth_repository.dart';

const _green = Color(0xFF1B8F5A);

/// Opens the floating panel for picking a new username. Returns true once the username has been changed.
Future<bool> changeUsername(BuildContext context) async {
  final done = await showPanel<bool>(context,
      title: 'Change username',
      subtitle: 'This is how people find you, and you can sign in with it.',
      icon: Icons.alternate_email,
      builder: (c) => _UsernameBody());
  return done == true;
}

class _UsernameBody extends StatefulWidget {
  @override
  State<_UsernameBody> createState() => _UsernameBodyState();
}

class _UsernameBodyState extends State<_UsernameBody> {
  final box = TextEditingController();
  final String current = (Api.user['username'] ?? '').toString();
  Timer? timer;
  int ticket = 0;
  bool checking = false;
  bool saving = false;

  /// The name the server said is free.
  String? free;

  /// Why the name cannot be used, as the server or the quick check put it.
  String? problem;

  static final _shape = RegExp(r'^[a-z0-9]+([._][a-z0-9]+)*$');
  static final _letter = RegExp(r'[a-z]');

  @override
  void dispose() {
    timer?.cancel();
    box.dispose();
    super.dispose();
  }

  String get typedName => box.text.trim().toLowerCase();

  /// The same rules as the server, so most mistakes are caught without a call. Null means worth asking the server.
  String? quick(String n) {
    if (n.isEmpty) return null;
    if (n.length < 3) return 'Use at least 3 characters';
    if (n.length > 30) return 'Use 30 characters or fewer';
    if (!_shape.hasMatch(n)) {
      return 'Use letters, numbers, dots and underscores. Start and end with a letter or number and keep dots and underscores apart';
    }
    if (!_letter.hasMatch(n)) return 'Include at least one letter';
    if (n == current) return 'That is already your username';
    return null;
  }

  void typed(String _) {
    timer?.cancel();
    ticket++;
    final n = typedName;
    final early = quick(n);
    setState(() {
      free = null;
      problem = early;
      checking = n.isNotEmpty && early == null;
    });
    if (!checking) return;
    timer = Timer(Duration(milliseconds: 450), () => check(n));
  }

  Future<void> check(String n) async {
    final mine = ++ticket;
    Map<String, dynamic> r;
    try {
      r = Map<String, dynamic>.from(
          await AuthRepository.getUsernameCheck(n) as Map);
    } catch (e) {
      if (!mounted || mine != ticket) return;
      setState(() {
        checking = false;
        problem = Api.message(e);
      });
      return;
    }
    if (!mounted || mine != ticket) return;
    setState(() {
      checking = false;
      if (r['available'] == true) {
        free = n;
      } else {
        problem = (r['reason'] ?? 'That username cannot be used').toString();
      }
    });
  }

  bool get ready => free != null && free == typedName && !saving;

  Future<void> save() async {
    if (!ready) return;
    final n = typedName;
    setState(() => saving = true);
    try {
      final me = await AuthRepository.putUsername({'username': n});
      Api.user = Map<String, dynamic>.from(me as Map);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        saving = false;
        free = null;
        problem = Api.message(e);
      });
    }
  }

  Widget? status() {
    if (checking) {
      return Padding(
        padding: EdgeInsets.all(14),
        child: SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }
    if (free != null && free == typedName) {
      return Icon(Icons.check_circle, color: _green);
    }
    if (problem != null) {
      return Icon(Icons.error_outline,
          color: Theme.of(context).colorScheme.error);
    }
    return null;
  }

  Widget line() {
    final bad = Theme.of(context).colorScheme.error;
    if (checking) {
      return Text('Checking if it is available',
          style: TextStyle(color: inkMuted, height: 1.4));
    }
    if (free != null && free == typedName) {
      return Text('@$free is available',
          style: TextStyle(color: _green, fontWeight: FontWeight.w600));
    }
    if (problem != null) {
      return Text(problem!, style: TextStyle(color: bad, height: 1.4));
    }
    return Text(
        '3 to 30 characters. Letters, numbers, dots and underscores. Capitals are turned into small letters.',
        style: TextStyle(color: inkMuted, height: 1.4));
  }

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: EdgeInsets.only(left: 4, bottom: 6),
        child: Text('New username',
            style: TextStyle(
                fontSize: 13.5, fontWeight: FontWeight.w700, color: strong)),
      ),
      TextField(
        controller: box,
        autofocus: true,
        maxLength: 30,
        autocorrect: false,
        enableSuggestions: false,
        keyboardType: TextInputType.text,
        textInputAction: TextInputAction.done,
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9._]')),
          TextInputFormatter.withFunction(
              (old, now) => now.copyWith(text: now.text.toLowerCase())),
        ],
        onChanged: typed,
        onSubmitted: (_) => save(),
        decoration: InputDecoration(
          hintText: 'your.username',
          counterText: '',
          prefixIcon: Icon(Icons.alternate_email),
          suffixIcon: status(),
        ),
      ),
      SizedBox(height: 10),
      Padding(padding: EdgeInsets.symmetric(horizontal: 4), child: line()),
      SizedBox(height: 16),
      PanelNote(current.isEmpty
          ? 'You can change your username once a day.'
          : 'Your username is @$current now. After you change it, @$current can be taken by someone else. You can change it once a day.'),
      SizedBox(height: 18),
      PanelActions(
          onConfirm: ready ? save : null,
          confirm: 'Update username',
          busy: saving),
    ]);
  }
}
