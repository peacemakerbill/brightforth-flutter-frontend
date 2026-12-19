// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'package:dio/dio.dart' show DioException;
import 'package:material_ui/material_ui.dart';
import '../../../../core/network/api.dart';
import '../../../../core/network/media.dart';
import '../../../../core/ui/ui.dart';
import '../../data/repositories/campaign_repository.dart';
import '../widgets/campaign_parts.dart';

class _Step {
  final title = TextEditingController();
  final amount = TextEditingController();
  void dispose() {
    title.dispose();
    amount.dispose();
  }
}

/// One page to describe a campaign. It is reviewed before it opens for support.
class StartCampaignScreen extends StatefulWidget {
  const StartCampaignScreen({super.key});

  @override
  State<StartCampaignScreen> createState() => _StartCampaignScreenState();
}

class _StartCampaignScreenState extends State<StartCampaignScreen> {
  static const _mostSteps = 12;
  static const _mostPictures = 6;
  static const _deadlines = <int?, String>{
    7: '1 week',
    14: '2 weeks',
    30: '30 days',
    60: '60 days',
    90: '90 days',
    180: '6 months',
    null: 'No deadline',
  };

  String kind = 'PROJECT';
  String category = '';
  int? days = 30;
  final title = TextEditingController();
  final story = TextEditingController();
  final creditor = TextEditingController();
  final debt = TextEditingController();
  final steps = <_Step>[_Step()];
  final pictures = <String>[];
  bool uploading = false;
  bool sending = false;
  String? problem;
  // Kept until the request succeeds, so sending again after a timeout cannot create two campaigns.
  String key = Api.newKey();

  bool get isDebt => kind == 'DEBT';

  @override
  void dispose() {
    title.dispose();
    story.dispose();
    creditor.dispose();
    debt.dispose();
    for (final s in steps) {
      s.dispose();
    }
    super.dispose();
  }

  int get total => isDebt
      ? cents(debt.text.trim())
      : steps.fold<int>(0, (a, s) => a + cents(s.amount.text.trim()));

  String? check() {
    if (title.text.trim().isEmpty) return 'Give your campaign a title';
    if (title.text.trim().length > 140) {
      return 'The title can be at most 140 characters';
    }
    if (story.text.trim().length < 30) {
      return 'Tell your story in a few sentences, so people know who they are helping';
    }
    if (category.isEmpty) return 'Choose a category';
    if (isDebt) {
      if (creditor.text.trim().isEmpty) return 'Say who the debt is owed to';
      if (cents(debt.text.trim()) < 100) {
        return 'Enter the amount you owe, at least USD 1.00';
      }
    } else {
      for (var i = 0; i < steps.length; i++) {
        final s = steps[i];
        if (s.title.text.trim().isEmpty) {
          return 'Name milestone ${i + 1}, for example "Buy materials"';
        }
        if (cents(s.amount.text.trim()) < 100) {
          return 'Enter the amount for milestone ${i + 1}, at least USD 1.00';
        }
      }
    }
    return null;
  }

  Future<void> addPicture() async {
    setState(() => uploading = true);
    try {
      final id = await Media.pickAndUpload();
      if (id != null && mounted) setState(() => pictures.add(id));
    } catch (e) {
      if (mounted) toast(context, Api.message(e));
    }
    if (mounted) setState(() => uploading = false);
  }

  Future<void> submit() async {
    final why = check();
    if (why != null) {
      setState(() => problem = why);
      return;
    }
    setState(() {
      problem = null;
      sending = true;
    });
    final milestones = isDebt
        ? [
            {
              'title': 'Pay ${creditor.text.trim()}',
              'amount': cents(debt.text.trim())
            }
          ]
        : [
            for (final s in steps)
              {
                'title': s.title.text.trim(),
                'amount': cents(s.amount.text.trim())
              }
          ];
    try {
      await CampaignRepository.postCampaigns({
        'type': kind,
        'title': title.text.trim(),
        'story': story.text.trim(),
        'country': 'KE',
        'category': category,
        'media': List<String>.of(pictures),
        if (days != null)
          'deadline': DateTime.now()
              .toUtc()
              .add(Duration(days: days!))
              .toIso8601String(),
        if (isDebt) 'creditor': creditor.text.trim(),
        'milestones': milestones,
      }, key: key);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      // A refusal means nothing was created, so the next try is a new request. A lost connection keeps the key.
      if (e is DioException && e.response != null) key = Api.newKey();
      if (mounted) {
        setState(() {
          problem = Api.message(e);
          sending = false;
        });
      }
    }
  }

  // ---------------------------------------------------------------- pieces

  Widget card(String number, String heading, String? hint, List<Widget> body) =>
      Container(
        margin: EdgeInsets.only(bottom: 16),
        padding: EdgeInsets.all(22),
        decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: inkLine)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(shape: BoxShape.circle, color: tint),
              child: Text(number,
                  style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                      color: strong)),
            ),
            SizedBox(width: 12),
            Expanded(
                child: Text(heading,
                    style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: strong))),
          ]),
          if (hint != null) ...[
            SizedBox(height: 8),
            Text(hint, style: TextStyle(color: inkMuted, height: 1.4)),
          ],
          SizedBox(height: 16),
          ...body,
        ]),
      );

  Widget kindChoice(String value, IconData icon, String name, String text) {
    final on = kind == value;
    return Expanded(
      child: Material(
        color: on ? accent.withValues(alpha: 0.08) : surface,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: on ? accent : inkLine, width: on ? 2 : 1)),
        child: InkWell(
          customBorder:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          onTap: () => setState(() => kind = value),
          child: Padding(
            padding: EdgeInsets.all(16),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(icon, color: on ? accent : inkMuted),
              SizedBox(height: 10),
              Text(name,
                  style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                      color: strong)),
              SizedBox(height: 4),
              Text(text,
                  style:
                      TextStyle(color: inkMuted, fontSize: 12.5, height: 1.35)),
            ]),
          ),
        ),
      ),
    );
  }

  Widget stepRow(int i) {
    final s = steps[i];
    return Padding(
      padding: EdgeInsets.only(bottom: 12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          flex: 5,
          child: TextField(
              controller: s.title,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(labelText: 'Milestone ${i + 1}'),
              onChanged: (_) => setState(() => problem = null)),
        ),
        SizedBox(width: 10),
        Expanded(
          flex: 3,
          child: TextField(
              controller: s.amount,
              keyboardType: TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: 'USD', hintText: '0'),
              onChanged: (_) => setState(() => problem = null)),
        ),
        if (steps.length > 1)
          IconButton(
              tooltip: 'Remove',
              icon: Icon(Icons.close),
              onPressed: () => setState(() {
                    steps.removeAt(i).dispose();
                  })),
      ]),
    );
  }

  Widget moneyCard() => isDebt
      ? card('3', 'The debt',
          'Supporters pay the amount towards the debt in one milestone.', [
          TextField(
              controller: creditor,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                  labelText: 'Who is it owed to?',
                  hintText: 'A bank, a landlord, a school'),
              onChanged: (_) => setState(() => problem = null)),
          SizedBox(height: 12),
          TextField(
              controller: debt,
              keyboardType: TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                  labelText: 'Amount owed in USD', prefixText: 'USD  '),
              onChanged: (_) => setState(() => problem = null)),
        ])
      : card(
          '3',
          'Milestones',
          'Break the work into steps with a cost each. Money is paid out as you finish each one and show proof.',
          [
              for (var i = 0; i < steps.length; i++) stepRow(i),
              Row(children: [
                OutlinedButton.icon(
                    icon: Icon(Icons.add, size: 18),
                    label: Text('Add a milestone'),
                    onPressed: steps.length >= _mostSteps
                        ? null
                        : () => setState(() => steps.add(_Step()))),
                Spacer(),
                Text('Goal ', style: TextStyle(color: inkMuted)),
                Text(shortMoney(total),
                    style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                        color: strong)),
              ]),
            ]);

  Widget picturesCard() => card(
          '5',
          'Pictures',
          'Optional. A clear picture of the project or the person makes a campaign easier to trust. Up to $_mostPictures, each under 5 MB.',
          [
            Wrap(spacing: 10, runSpacing: 10, children: [
              for (var i = 0; i < pictures.length; i++)
                Stack(children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Image.network(Media.url(pictures[i]),
                        width: 104,
                        height: 104,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stack) => Container(
                            width: 104,
                            height: 104,
                            color: tint,
                            child: Icon(Icons.broken_image_outlined,
                                color: inkMuted))),
                  ),
                  Positioned(
                    right: 6,
                    top: 6,
                    child: InkWell(
                      onTap: () => setState(() => pictures.removeAt(i)),
                      customBorder: CircleBorder(),
                      child: Container(
                        padding: EdgeInsets.all(4),
                        decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Color(0xFF000000).withValues(alpha: 0.6)),
                        child: Icon(Icons.close,
                            size: 14, color: Color(0xFFFFFFFF)),
                      ),
                    ),
                  ),
                ]),
              if (pictures.length < _mostPictures)
                InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: uploading ? null : addPicture,
                  child: Container(
                    width: 104,
                    height: 104,
                    decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: inkLine, width: 1.5),
                        color: tint),
                    child: uploading
                        ? Center(
                            child: SizedBox(
                                width: 22,
                                height: 22,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2)))
                        : Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                                Icon(Icons.add_photo_alternate_outlined,
                                    color: inkMuted),
                                SizedBox(height: 6),
                                Text('Add',
                                    style: TextStyle(
                                        color: inkMuted,
                                        fontWeight: FontWeight.w600)),
                              ]),
                  ),
                ),
            ]),
          ]);

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text('Start a campaign')),
        bottomNavigationBar: SafeArea(
          child: Container(
            padding: EdgeInsets.fromLTRB(16, 10, 16, 10),
            decoration: BoxDecoration(
                color: surface,
                border: Border(top: BorderSide(color: inkLine))),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: 720),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  if (problem != null)
                    Padding(
                      padding: EdgeInsets.only(bottom: 8),
                      child: Row(children: [
                        Icon(Icons.error_outline,
                            size: 18, color: Color(0xFFC53030)),
                        SizedBox(width: 8),
                        Expanded(
                            child: Text(problem!,
                                style: TextStyle(
                                    color: Color(0xFFC53030), fontSize: 13))),
                      ]),
                    ),
                  Row(children: [
                    Expanded(
                      child: Text(
                          'It is reviewed by our team before it opens for support.',
                          style: TextStyle(color: inkMuted, fontSize: 12.5)),
                    ),
                    SizedBox(width: 12),
                    SizedBox(
                      height: 48,
                      child: FilledButton(
                          onPressed: sending || uploading ? null : submit,
                          child: Text(
                              sending ? 'Submitting...' : 'Submit for review')),
                    ),
                  ]),
                ]),
              ),
            ),
          ),
        ),
        body: ListView(
          padding: EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: 720),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      card('1', 'What do you need help with?', null, [
                        Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              kindChoice(
                                  'PROJECT',
                                  Icons.rocket_launch_outlined,
                                  'Fund a project',
                                  'Raise money for something you are building or doing, paid out by milestone.'),
                              SizedBox(width: 12),
                              kindChoice(
                                  'DEBT',
                                  Icons.receipt_long_outlined,
                                  'Clear a debt',
                                  'Ask your community to help you pay off what you owe.'),
                            ]),
                      ]),
                      card('2', 'Tell people about it', null, [
                        TextField(
                            controller: title,
                            maxLength: 140,
                            textCapitalization: TextCapitalization.sentences,
                            decoration: InputDecoration(
                                labelText: 'Title',
                                hintText: isDebt
                                    ? 'Help me clear my school fees'
                                    : 'A short, clear name for the project'),
                            onChanged: (_) => setState(() => problem = null)),
                        SizedBox(height: 8),
                        TextField(
                            controller: story,
                            minLines: 5,
                            maxLines: 12,
                            maxLength: 10000,
                            textCapitalization: TextCapitalization.sentences,
                            decoration: InputDecoration(
                                labelText: 'Your story',
                                alignLabelWithHint: true,
                                hintText:
                                    'Who you are, what you need, and what the money will do.'),
                            onChanged: (_) => setState(() => problem = null)),
                        SizedBox(height: 12),
                        Text('Category',
                            style: TextStyle(
                                fontWeight: FontWeight.w700, color: strong)),
                        SizedBox(height: 10),
                        Wrap(spacing: 8, runSpacing: 8, children: [
                          for (final e in categoryNames.entries)
                            ChoiceChip(
                              shape: StadiumBorder(),
                              avatar: Icon(categoryIcon(e.key), size: 16),
                              label: Text(e.value),
                              selected: category == e.key,
                              onSelected: (_) => setState(() {
                                category = e.key;
                                problem = null;
                              }),
                            ),
                        ]),
                      ]),
                      moneyCard(),
                      card(
                          '4',
                          'How long do you need?',
                          'People can give until the deadline. You can also leave it open.',
                          [
                            Wrap(spacing: 8, runSpacing: 8, children: [
                              for (final e in _deadlines.entries)
                                ChoiceChip(
                                  shape: StadiumBorder(),
                                  label: Text(e.value),
                                  selected: days == e.key,
                                  onSelected: (_) =>
                                      setState(() => days = e.key),
                                ),
                            ]),
                          ]),
                      picturesCard(),
                    ]),
              ),
            ),
          ],
        ),
      );
}
