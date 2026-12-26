// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import '../../../../core/ui/live_refresh.dart';
import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/ui.dart';
import '../../data/repositories/campaign_repository.dart';
import 'campaign_parts.dart';

const documentKinds = <String, String>{
  'BUSINESS': 'Business',
  'CERTIFICATE': 'Certificate',
  'FINANCIAL': 'Financial',
  'LETTER': 'Letter',
  'QUOTE': 'Quote',
  'PROPERTY': 'Property',
  'OTHER': 'Other',
};

const _mostDocuments = 10;
const _mostBytes = 8 * 1024 * 1024;

IconData kindIcon(Object? kind) => switch (kind) {
      'BUSINESS' => Icons.storefront_outlined,
      'CERTIFICATE' => Icons.workspace_premium_outlined,
      'FINANCIAL' => Icons.account_balance_outlined,
      'LETTER' => Icons.mail_outline,
      'QUOTE' => Icons.request_quote_outlined,
      'PROPERTY' => Icons.home_work_outlined,
      _ => Icons.description_outlined,
    };

String documentStatusText(Object? status) => switch (status) {
      'VERIFIED' => 'Verified',
      'REJECTED' => 'Not accepted',
      _ => 'Waiting for review',
    };

Color documentStatusColor(Object? status) => switch (status) {
      'VERIFIED' => Color(0xFF1B8F5A),
      'REJECTED' => Color(0xFFC53030),
      _ => Color(0xFFB7791F),
    };

String fileSize(Object? bytes) {
  final n = (bytes as num?) ?? 0;
  if (n >= 1024 * 1024) return '${(n / (1024 * 1024)).toStringAsFixed(1)} MB';
  return '${(n / 1024).ceil()} KB';
}

/// Opens a document in the browser or the viewer on the device, through a link that expires after five minutes.
Future<void> openDocument(
    BuildContext context, String campaignId, String docId) async {
  try {
    final res =
        await CampaignRepository.getCampaignDocumentLink(campaignId, docId)
            as Map;
    final opened = await launchUrl(Uri.parse('$fundingUrl${res['url']}'),
        mode: LaunchMode.externalApplication);
    if (!opened && context.mounted) {
      toast(context, 'The document could not be opened');
    }
  } catch (e) {
    if (context.mounted) toast(context, Api.message(e));
  }
}

/// The owner's view of a campaign's documents: what has been added, where each one stands, and a way to add more.
/// Before the campaign has been saved, [ensure] saves it and returns its id.
class DocumentManager extends StatefulWidget {
  const DocumentManager(
      {super.key,
      required this.campaignId,
      required this.ensure,
      required this.draft,
      this.onCount});
  final String? campaignId;
  final Future<String?> Function() ensure;

  /// A verified document can be removed from a draft, and stays on the record once the campaign is submitted.
  final bool draft;
  final void Function(int count)? onCount;

  @override
  State<DocumentManager> createState() => _DocumentManagerState();
}

class _DocumentManagerState extends State<DocumentManager> with LiveRefresh {
  @override
  Duration get liveEvery => const Duration(seconds: 20);

  @override
  Future<void> liveReload() async {
    final cid = id;
    if (cid == null || loading) return;
    final list = await CampaignRepository.getCampaignDocuments(cid) as List;
    if (!mounted) return;
    setState(() {
      docs = [for (final d in list) Map<String, dynamic>.from(d as Map)];
      problem = null;
    });
    changed();
  }

  String? id;
  List<Map<String, dynamic>> docs = [];
  bool loading = false;
  bool busy = false;
  String? problem;
  final title = TextEditingController();
  String kind = 'BUSINESS';
  bool shared = true;

  @override
  void initState() {
    super.initState();
    id = widget.campaignId;
    if (id != null) Future.microtask(load);
  }

  @override
  void dispose() {
    title.dispose();
    super.dispose();
  }

  void changed() => widget.onCount?.call(docs.length);

  Future<void> load() async {
    final cid = id;
    if (cid == null) return;
    setState(() => loading = true);
    try {
      final list = await CampaignRepository.getCampaignDocuments(cid) as List;
      if (!mounted) return;
      setState(() {
        docs = [for (final d in list) Map<String, dynamic>.from(d as Map)];
        loading = false;
        problem = null;
      });
      changed();
    } catch (e) {
      if (mounted) {
        setState(() {
          problem = Api.message(e);
          loading = false;
        });
      }
    }
  }

  Future<void> add() async {
    final name = title.text.trim();
    if (name.isEmpty) {
      setState(() => problem =
          'Give the document a short name first, for example Business registration');
      return;
    }
    final file = await openFile(acceptedTypeGroups: [
      XTypeGroup(
        label: 'Documents',
        extensions: const ['pdf', 'jpg', 'jpeg', 'png'],
        mimeTypes: const ['application/pdf', 'image/jpeg', 'image/png'],
        uniformTypeIdentifiers: const [
          'com.adobe.pdf',
          'public.jpeg',
          'public.png'
        ],
      ),
    ]);
    if (file == null || !mounted) return;
    setState(() {
      busy = true;
      problem = null;
    });
    try {
      final bytes = await file.readAsBytes();
      if (bytes.length > _mostBytes) {
        if (mounted) {
          setState(() {
            busy = false;
            problem = 'The file must be 8 MB or smaller';
          });
        }
        return;
      }
      final cid = id ?? await widget.ensure();
      if (cid == null) {
        if (mounted) setState(() => busy = false);
        return;
      }
      id = cid;
      final made = await CampaignRepository.uploadCampaignDocument(cid, bytes,
          title: name, kind: kind, shared: shared);
      if (!mounted) return;
      setState(() {
        docs.add(Map<String, dynamic>.from(made as Map));
        title.clear();
        busy = false;
      });
      changed();
    } catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          problem = Api.message(e);
        });
      }
    }
  }

  Future<void> remove(Map<String, dynamic> d) async {
    final yes = await confirmPanel(context,
        title: 'Remove this document?',
        message:
            '"${d['title']}" will be deleted from this campaign. You can add it again later.',
        confirm: 'Remove',
        cancel: 'Keep it',
        danger: true);
    if (yes != true || !mounted || id == null) return;
    try {
      await CampaignRepository.deleteCampaignDocument(id, d['id']);
      if (!mounted) return;
      setState(() => docs.removeWhere((x) => x['id'] == d['id']));
      changed();
    } catch (e) {
      if (mounted) toast(context, Api.message(e));
    }
  }

  Future<void> share(Map<String, dynamic> d, bool value) async {
    if (id == null) return;
    try {
      await CampaignRepository.putCampaignDocumentShared(id, d['id'], value);
      if (mounted) setState(() => d['shared'] = value);
    } catch (e) {
      if (mounted) toast(context, Api.message(e));
    }
  }

  Widget tile(Map<String, dynamic> d) {
    final status = d['status'];
    final note = (d['note'] ?? '').toString();
    final removable = widget.draft || status != 'VERIFIED';
    return Container(
      margin: EdgeInsets.only(bottom: 10),
      padding: EdgeInsets.fromLTRB(14, 12, 6, 6),
      decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: inkLine),
          color: tint.withValues(alpha: 0.4)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(shape: BoxShape.circle, color: tint),
            child: Icon(kindIcon(d['kind']), size: 20, color: accent),
          ),
          SizedBox(width: 12),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(d['title'].toString(),
                  style: TextStyle(fontWeight: FontWeight.w700, color: strong)),
              SizedBox(height: 6),
              Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Tag(documentStatusText(status),
                        color: documentStatusColor(status)),
                    Text(
                        '${documentKinds[d['kind']] ?? 'Other'}, ${fileSize(d['size'])}',
                        style: TextStyle(color: inkMuted, fontSize: 12)),
                  ]),
            ]),
          ),
          IconButton(
              tooltip: 'Open',
              icon: Icon(Icons.open_in_new, size: 20),
              onPressed: id == null
                  ? null
                  : () => openDocument(context, id!, d['id'].toString())),
          IconButton(
              tooltip: removable
                  ? 'Remove'
                  : 'A verified document stays on the record',
              icon: Icon(Icons.delete_outline, size: 20),
              onPressed: removable ? () => remove(d) : null),
        ]),
        if (note.isNotEmpty)
          Padding(
            padding: EdgeInsets.fromLTRB(52, 8, 8, 0),
            child: Text('Our team wrote: $note',
                style: TextStyle(
                    color: status == 'REJECTED' ? Color(0xFFC53030) : inkMuted,
                    fontSize: 13,
                    height: 1.4)),
          ),
        Padding(
          padding: EdgeInsets.only(left: 40),
          child: SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.only(left: 12),
            title: Text('Tell supporters this is verified',
                style: TextStyle(fontSize: 13, color: strong)),
            value: d['shared'] == true,
            onChanged: (v) => share(d, v),
          ),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final full = docs.length >= _mostDocuments;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
        padding: EdgeInsets.all(14),
        decoration:
            BoxDecoration(color: tint, borderRadius: BorderRadius.circular(16)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.lock_outline, size: 18, color: accent),
          SizedBox(width: 10),
          Expanded(
            child: Text(
                'Only you and our review team can open your documents. Supporters never see the file. If you choose to, they see only that a document of that kind was verified.',
                style: TextStyle(color: inkMuted, fontSize: 13, height: 1.45)),
          ),
        ]),
      ),
      SizedBox(height: 16),
      if (loading && docs.isEmpty)
        Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Center(child: BrandSpinner()))
      else
        for (final d in docs) tile(d),
      if (docs.isEmpty && !loading)
        Padding(
          padding: EdgeInsets.only(bottom: 14),
          child: Text('No documents added yet.',
              style: TextStyle(color: inkMuted, fontSize: 13.5)),
        ),
      Text('Add a document',
          style: TextStyle(fontWeight: FontWeight.w700, color: strong)),
      SizedBox(height: 10),
      TextField(
          controller: title,
          enabled: !busy && !full,
          maxLength: 80,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
              labelText: 'Name', hintText: 'Business registration certificate'),
          onChanged: (_) {
            if (problem != null) setState(() => problem = null);
          }),
      SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final e in documentKinds.entries)
          ChoiceChip(
            shape: StadiumBorder(),
            avatar: Icon(kindIcon(e.key), size: 16),
            label: Text(e.value),
            selected: kind == e.key,
            onSelected: busy ? null : (_) => setState(() => kind = e.key),
          ),
      ]),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text('Tell supporters it is verified',
            style: TextStyle(fontSize: 14, color: strong)),
        subtitle: Text('Only once our team has verified it.',
            style: TextStyle(fontSize: 12.5, color: inkMuted)),
        value: shared,
        onChanged: busy ? null : (v) => setState(() => shared = v),
      ),
      if (problem != null)
        Padding(
          padding: EdgeInsets.only(bottom: 10),
          child: Text(problem!,
              style: TextStyle(color: Color(0xFFC53030), fontSize: 13)),
        ),
      Row(children: [
        FilledButton.icon(
          icon: busy
              ? SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : Icon(Icons.upload_file, size: 20),
          label: Text(busy ? 'Uploading...' : 'Choose a file'),
          onPressed: busy || full ? null : add,
        ),
        SizedBox(width: 12),
        Expanded(
          child: Text(
              full
                  ? 'You have added the most a campaign can have.'
                  : 'PDF, JPG or PNG, up to 8 MB. Up to $_mostDocuments documents.',
              style: TextStyle(color: inkMuted, fontSize: 12.5)),
        ),
      ]),
    ]);
  }
}

/// What supporters see: which documents have been verified, never the files.
class PublicDocuments extends StatelessWidget {
  const PublicDocuments(this.docs, {super.key});
  final List<Map<String, dynamic>> docs;

  @override
  Widget build(BuildContext context) => Column(children: [
        for (final d in docs)
          Padding(
            padding: EdgeInsets.only(bottom: 10),
            child: Row(children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color(0xFF1B8F5A).withValues(alpha: 0.12)),
                child: Icon(kindIcon(d['kind']),
                    size: 20, color: Color(0xFF1B8F5A)),
              ),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(d['title'].toString(),
                          style: TextStyle(
                              fontWeight: FontWeight.w700, color: strong)),
                      Text(documentKinds[d['kind']] ?? 'Other',
                          style: TextStyle(color: inkMuted, fontSize: 12.5)),
                    ]),
              ),
              Tag('Verified',
                  color: Color(0xFF1B8F5A), icon: Icons.verified_outlined),
            ]),
          ),
      ]);
}

/// The staff view: open each document, then verify it or refuse it with a reason the owner will read.
class StaffDocuments extends StatefulWidget {
  const StaffDocuments({super.key, required this.campaignId});
  final String campaignId;

  @override
  State<StaffDocuments> createState() => _StaffDocumentsState();
}

class _StaffDocumentsState extends State<StaffDocuments> with LiveRefresh {
  @override
  Duration get liveEvery => const Duration(seconds: 20);

  @override
  Future<void> liveReload() => load();

  List<Map<String, dynamic>>? docs;
  String? problem;

  @override
  void initState() {
    super.initState();
    Future.microtask(load);
  }

  Future<void> load() async {
    try {
      final list =
          await CampaignRepository.getCampaignDocuments(widget.campaignId)
              as List;
      if (mounted) {
        setState(() =>
            docs = [for (final d in list) Map<String, dynamic>.from(d as Map)]);
      }
    } catch (e) {
      if (mounted) setState(() => problem = Api.message(e));
    }
  }

  Future<void> review(Map<String, dynamic> d, bool verify) async {
    var note = '';
    if (!verify) {
      final r = await ask(
          context, 'Why is this not accepted?', ['Reason the owner will read']);
      if (r == null || r[0].isEmpty) return;
      note = r[0];
    }
    if (!mounted) return;
    await attempt(context, () async {
      await CampaignRepository.postAdminCampaignDocumentReview(
          widget.campaignId, d['id'], {'verify': verify, 'note': note});
      await load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final list = docs;
    if (problem != null) {
      return Text(problem!, style: TextStyle(color: Color(0xFFC53030)));
    }
    if (list == null) return SizedBox(height: 4);
    if (list.isEmpty) {
      return Text('No documents attached.',
          style: TextStyle(color: inkMuted, fontSize: 13));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Documents',
          style: TextStyle(fontWeight: FontWeight.w700, color: strong)),
      SizedBox(height: 6),
      for (final d in list)
        Padding(
          padding: EdgeInsets.only(bottom: 6),
          child: Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Icon(kindIcon(d['kind']), size: 18, color: inkMuted),
                Text('${d['title']}, ${documentKinds[d['kind']] ?? 'Other'}',
                    style: TextStyle(color: strong)),
                Tag(documentStatusText(d['status']),
                    color: documentStatusColor(d['status'])),
                TextButton(
                    onPressed: () => openDocument(
                        context, widget.campaignId, d['id'].toString()),
                    child: Text('View')),
                if (d['status'] != 'VERIFIED')
                  TextButton(
                      onPressed: () => review(d, true), child: Text('Verify')),
                if (d['status'] != 'REJECTED')
                  TextButton(
                      onPressed: () => review(d, false),
                      child: Text('Not accepted')),
              ]),
        ),
    ]);
  }
}
