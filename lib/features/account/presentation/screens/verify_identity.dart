import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/ui.dart';
import '../../../auth/data/repositories/auth_repository.dart';
import '../../data/repositories/kyc_repository.dart';

/// Opens the identity check. True when the documents were sent for review.
Future<bool> verifyIdentity(BuildContext context) async =>
    await Navigator.push<bool>(context,
        MaterialPageRoute(builder: (_) => const VerifyIdentityScreen())) ??
    false;

class _Upload {
  String? id, name;
  bool busy = false;
}

/// The whole identity check on one page: the kind of document, its number, a picture of it and a selfie.
class VerifyIdentityScreen extends StatefulWidget {
  const VerifyIdentityScreen({super.key});
  @override
  State<VerifyIdentityScreen> createState() => _VerifyIdentityScreenState();
}

class _VerifyIdentityScreenState extends State<VerifyIdentityScreen> {
  static const types = [
    ('NATIONAL_ID', 'National ID', Icons.badge_outlined),
    ('PASSPORT', 'Passport', Icons.menu_book_outlined),
    ('DRIVING_LICENCE', 'Driving licence', Icons.directions_car_outlined),
  ];

  final number = TextEditingController();
  final document = _Upload(), selfie = _Upload();
  String type = 'NATIONAL_ID';
  bool sending = false;

  @override
  void dispose() {
    number.dispose();
    super.dispose();
  }

  bool get ready =>
      number.text.trim().isNotEmpty && document.id != null && selfie.id != null;

  Future<void> pick(_Upload slot) async {
    final file = await openFile(acceptedTypeGroups: const [
      XTypeGroup(
        label: 'Picture or PDF',
        extensions: ['jpg', 'jpeg', 'png', 'pdf'],
        mimeTypes: ['image/jpeg', 'image/png', 'application/pdf'],
        uniformTypeIdentifiers: [
          'public.jpeg',
          'public.png',
          'com.adobe.pdf'
        ],
      ),
    ]);
    if (file == null || !mounted) return;
    setState(() => slot.busy = true);
    await attempt(context, () async {
      final bytes = await file.readAsBytes();
      if (bytes.length > 8 * 1024 * 1024) {
        throw Exception('The file must be 8 MB or smaller');
      }
      slot.id = await KycRepository.uploadKycDocuments(bytes);
      slot.name = file.name;
    });
    if (mounted) setState(() => slot.busy = false);
  }

  Future<void> send() async {
    setState(() => sending = true);
    var sent = false;
    await attempt(context, () async {
      await KycRepository.postKyc({
        'idType': type,
        'idNumber': number.text.trim(),
        'country': Api.user['country'] ?? 'KE',
        'documentUrl': document.id,
        'selfieUrl': selfie.id,
      });
      sent = true;
      Api.user = Map<String, dynamic>.from(await AuthRepository.getMe());
    });
    if (!mounted) return;
    setState(() => sending = false);
    if (sent) {
      toast(context, 'Sent for review');
      Navigator.pop(context, true);
    }
  }

  Widget heading(String text) => Padding(
        padding: const EdgeInsets.only(top: 22, bottom: 10),
        child: Text(text,
            style: TextStyle(
                fontSize: 15, fontWeight: FontWeight.w800, color: strong)),
      );

  Widget choice((String, String, IconData) t) {
    final on = type == t.$1;
    return Material(
      color: on ? tint : surface,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: on ? accent : inkLine, width: on ? 2 : 1)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => setState(() => type = t.$1),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
          child: Column(children: [
            Icon(t.$3, color: on ? accent : inkMuted, size: 28),
            const SizedBox(height: 8),
            Text(t.$2,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w700, color: strong)),
          ]),
        ),
      ),
    );
  }

  Widget upload(_Upload slot, IconData icon, String title, String hint) {
    final done = slot.id != null;
    return Material(
      color: surface,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: done ? const Color(0xFF1B8F5A) : inkLine)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: slot.busy ? null : () => pick(slot),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: tint,
              child: slot.busy
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : Icon(done ? Icons.check_rounded : icon,
                      color: done ? const Color(0xFF1B8F5A) : accent),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: TextStyle(
                            fontWeight: FontWeight.w700, color: strong)),
                    const SizedBox(height: 2),
                    Text(done ? (slot.name ?? 'Added') : hint,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12.5, color: inkMuted)),
                  ]),
            ),
            const SizedBox(width: 8),
            Text(done ? 'Change' : 'Choose',
                style: TextStyle(color: accent, fontWeight: FontWeight.w700)),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Verify my identity')),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                        'This takes a few minutes. Our team checks what you send and your account updates once they decide.',
                        style: TextStyle(color: inkMuted, height: 1.45)),
                    heading('1. Which document?'),
                    Row(children: [
                      for (var i = 0; i < types.length; i++) ...[
                        if (i > 0) const SizedBox(width: 10),
                        Expanded(child: choice(types[i])),
                      ],
                    ]),
                    heading('2. Its number'),
                    TextField(
                      controller: number,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                          hintText: 'Exactly as printed on the document',
                          prefixIcon: const Icon(Icons.pin_outlined),
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16))),
                    ),
                    heading('3. Two pictures'),
                    upload(
                        document,
                        Icons.description_outlined,
                        'The document',
                        'All four corners showing, words easy to read'),
                    const SizedBox(height: 10),
                    upload(
                        selfie,
                        Icons.face_outlined,
                        'A selfie',
                        'Your face in good light, without sunglasses or a hat'),
                    const SizedBox(height: 14),
                    Row(children: [
                      Icon(Icons.lock_outline, size: 16, color: inkMuted),
                      const SizedBox(width: 8),
                      Expanded(
                          child: Text(
                              'JPG, PNG or PDF, up to 8 MB each. Only the staff who check identities can open them.',
                              style: TextStyle(
                                  fontSize: 12.5, color: inkMuted))),
                    ]),
                    const SizedBox(height: 20),
                    FilledButton(
                      style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                          shape: const StadiumBorder()),
                      onPressed: ready && !sending ? send : null,
                      child: Text(sending ? 'Sending' : 'Send for review'),
                    ),
                    const SizedBox(height: 24),
                  ]),
            ),
          ),
        ]),
      );
}
