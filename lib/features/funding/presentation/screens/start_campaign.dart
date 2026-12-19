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

/// A guided page to start a campaign: five short steps, a live preview, and a check of everything before it is sent for review.
class StartCampaignScreen extends StatefulWidget {
  const StartCampaignScreen({super.key});

  @override
  State<StartCampaignScreen> createState() => _StartCampaignScreenState();
}

class _StartCampaignScreenState extends State<StartCampaignScreen> {
  static const _names = ['Type', 'Story', 'Funding', 'Details', 'Review'];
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
  static const _ideas = [
    'Materials',
    'Equipment',
    'Labour',
    'Transport',
    'Fees',
    'Launch',
  ];
  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  int step = 0;
  String kind = 'PROJECT';
  String category = '';
  int? days = 30;
  bool confirmed = false;
  final title = TextEditingController();
  final story = TextEditingController();
  final creditor = TextEditingController();
  final debt = TextEditingController();
  final steps = <_Step>[_Step()];
  final pictures = <String>[];
  final errors = <String, String>{};
  final scroll = ScrollController();
  bool uploading = false;
  bool sending = false;
  String? problem;
  // Kept until a request is refused, so sending again after a lost connection cannot create two campaigns.
  String key = Api.newKey();

  bool get isDebt => kind == 'DEBT';

  bool get dirty =>
      title.text.trim().isNotEmpty ||
      story.text.trim().isNotEmpty ||
      creditor.text.trim().isNotEmpty ||
      debt.text.trim().isNotEmpty ||
      pictures.isNotEmpty ||
      steps.any((s) =>
          s.title.text.trim().isNotEmpty || s.amount.text.trim().isNotEmpty);

  int get total => isDebt
      ? cents(debt.text.trim())
      : steps.fold<int>(0, (a, s) => a + cents(s.amount.text.trim()));

  @override
  void dispose() {
    for (final c in [title, story, creditor, debt, scroll]) {
      c.dispose();
    }
    for (final s in steps) {
      s.dispose();
    }
    super.dispose();
  }

  String endText(int d) {
    final t = DateTime.now().add(Duration(days: d));
    return '${t.day} ${_months[t.month - 1]} ${t.year}';
  }

  // ---------------------------------------------------------------- checks

  bool validate(int s) {
    errors.clear();
    problem = null;
    if (s == 1) {
      if (title.text.trim().isEmpty) {
        errors['title'] = 'Give your campaign a title';
      } else if (title.text.trim().length > 140) {
        errors['title'] = 'The title can be at most 140 characters';
      }
      if (category.isEmpty)
        errors['category'] = 'Choose the category that fits best';
      final len = story.text.trim().length;
      if (len < 30) {
        errors['story'] = len == 0
            ? 'Tell people your story'
            : 'A little more, please. Write at least 30 characters so people know who they are helping';
      }
    }
    if (s == 2) {
      if (isDebt) {
        if (creditor.text.trim().isEmpty) {
          errors['creditor'] = 'Say who the debt is owed to';
        }
        if (cents(debt.text.trim()) < 100) {
          errors['debt'] = 'Enter the amount you owe, at least USD 1.00';
        }
      } else {
        for (var i = 0; i < steps.length; i++) {
          if (steps[i].title.text.trim().isEmpty) {
            errors['m${i}t'] = 'Name this milestone';
          }
          if (cents(steps[i].amount.text.trim()) < 100) {
            errors['m${i}a'] = 'At least USD 1.00';
          }
        }
      }
    }
    if (s == 4 && !confirmed) {
      errors['confirm'] = 'Please confirm before you submit';
    }
    return errors.isEmpty;
  }

  void toTop() {
    if (scroll.hasClients) {
      scroll.animateTo(0,
          duration: Duration(milliseconds: 250), curve: Curves.easeOut);
    }
  }

  void next() {
    if (!validate(step)) {
      setState(() =>
          problem = 'Some details need your attention. They are marked below.');
      toTop();
      return;
    }
    setState(() => step += 1);
    toTop();
  }

  void back() {
    setState(() {
      errors.clear();
      problem = null;
      step -= 1;
    });
    toTop();
  }

  void goTo(int s) {
    if (s >= step) return;
    setState(() {
      errors.clear();
      problem = null;
      step = s;
    });
    toTop();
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
    for (final s in [1, 2, 4]) {
      if (!validate(s)) {
        setState(() {
          step = s;
          problem = 'Some details need your attention. They are marked below.';
        });
        toTop();
        return;
      }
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
        toTop();
      }
    }
  }

  Future<void> leave(bool didPop) async {
    if (didPop) return;
    final sure = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Leave without submitting?'),
        content: Text('What you have written will be lost.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text('Keep editing')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true), child: Text('Leave')),
        ],
      ),
    );
    if (sure == true && mounted) Navigator.pop(context);
  }

  // ---------------------------------------------------------------- pieces

  Map<String, dynamic> get preview => {
        'title': title.text.trim().isEmpty
            ? 'Your campaign title'
            : title.text.trim(),
        'story': story.text,
        'type': kind,
        'category': category.isEmpty ? 'OTHER' : category,
        'media': List<String>.of(pictures),
        'target': total,
        'raised': 0,
        'status': 'LIVE',
        'ownerName': (Api.user['name'] ?? 'You').toString(),
        'deadline': days == null ? null : 'preview',
        'daysLeft': days,
      };

  Widget previewBlock() =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Live preview',
            style: TextStyle(
                fontWeight: FontWeight.w800, fontSize: 15, color: strong)),
        SizedBox(height: 4),
        Text('This is how your campaign will look when people browse.',
            style: TextStyle(color: inkMuted, fontSize: 12.5)),
        SizedBox(height: 12),
        CampaignCard(campaign: preview, onTap: () {}),
      ]);

  Widget heading(String text, String hint) => Padding(
        padding: EdgeInsets.only(bottom: 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(text,
              style: TextStyle(
                  fontSize: 26,
                  height: 1.15,
                  fontWeight: FontWeight.w800,
                  color: strong)),
          SizedBox(height: 8),
          Text(hint, style: TextStyle(color: inkMuted, height: 1.45)),
        ]),
      );

  Widget panel(List<Widget> children) => Container(
        width: double.infinity,
        padding: EdgeInsets.all(20),
        margin: EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: inkLine)),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: children),
      );

  Widget label(String text) => Padding(
        padding: EdgeInsets.only(bottom: 10),
        child: Text(text,
            style: TextStyle(fontWeight: FontWeight.w700, color: strong)),
      );

  Widget fieldError(String? text) => text == null
      ? SizedBox.shrink()
      : Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text(text,
              style: TextStyle(color: Color(0xFFC53030), fontSize: 12.5)));

  Widget progress() => Container(
        padding: EdgeInsets.fromLTRB(16, 12, 16, 10),
        decoration: BoxDecoration(
            color: surface, border: Border(bottom: BorderSide(color: inkLine))),
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 720),
            child: Row(children: [
              for (var i = 0; i < _names.length; i++)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => goTo(i),
                    child: Padding(
                      padding: EdgeInsets.only(
                          right: i == _names.length - 1 ? 0 : 6),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            AnimatedContainer(
                              duration: Duration(milliseconds: 250),
                              height: 5,
                              decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(99),
                                  color: i <= step ? accent : inkLine),
                            ),
                            SizedBox(height: 6),
                            Text('${i + 1}  ${_names[i]}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: i == step
                                        ? FontWeight.w800
                                        : FontWeight.w500,
                                    color: i == step ? strong : inkMuted)),
                          ]),
                    ),
                  ),
                ),
            ]),
          ),
        ),
      );

  Widget kindChoice(String value, IconData icon, String name, String text) {
    final on = kind == value;
    return Material(
      color: on ? accent.withValues(alpha: 0.08) : surface,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: on ? accent : inkLine, width: on ? 2 : 1)),
      child: InkWell(
        customBorder:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        onTap: () => setState(() => kind = value),
        child: Padding(
          padding: EdgeInsets.all(18),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                    shape: BoxShape.circle, color: on ? accent : tint),
                child: Icon(icon,
                    color: on ? Color(0xFFFFFFFF) : inkMuted, size: 22),
              ),
              Spacer(),
              if (on) Icon(Icons.check_circle, color: accent),
            ]),
            SizedBox(height: 14),
            Text(name,
                style: TextStyle(
                    fontWeight: FontWeight.w800, fontSize: 17, color: strong)),
            SizedBox(height: 4),
            Text(text,
                style: TextStyle(color: inkMuted, fontSize: 13.5, height: 1.4)),
          ]),
        ),
      ),
    );
  }

  Widget how(IconData icon, String head, String text) => Padding(
        padding: EdgeInsets.only(bottom: 14),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(shape: BoxShape.circle, color: tint),
            child: Icon(icon, size: 18, color: accent),
          ),
          SizedBox(width: 12),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(head,
                  style: TextStyle(fontWeight: FontWeight.w700, color: strong)),
              SizedBox(height: 2),
              Text(text,
                  style: TextStyle(color: inkMuted, fontSize: 13, height: 1.4)),
            ]),
          ),
        ]),
      );

  // ---------------------------------------------------------------- steps

  Widget typeStep() =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        heading('What do you need help with?',
            'Choose the one that fits. You can write the details in the next steps.'),
        LayoutBuilder(builder: (context, box) {
          final a = kindChoice(
              'PROJECT',
              Icons.rocket_launch_outlined,
              'Fund a project',
              'Raise money for something you are building or doing. It is paid out in steps as you make progress.');
          final b = kindChoice(
              'DEBT',
              Icons.receipt_long_outlined,
              'Clear a debt',
              'Ask your community to help you pay off what you owe, such as fees or a loan.');
          if (box.maxWidth < 520) {
            return Column(children: [a, SizedBox(height: 12), b]);
          }
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: a),
            SizedBox(width: 12),
            Expanded(child: b),
          ]);
        }),
        SizedBox(height: 24),
        panel([
          Text('How it works',
              style: TextStyle(
                  fontWeight: FontWeight.w800, fontSize: 16, color: strong)),
          SizedBox(height: 14),
          how(Icons.fact_check_outlined, 'We review it',
              'Every campaign is checked before it opens, usually before anyone can give.'),
          how(Icons.lock_outline, 'Support is held in escrow',
              'People give to the campaign, and the money stays held until it is paid out.'),
          how(Icons.flag_outlined, 'Paid out by milestone',
              'You show proof for each milestone. Money is released after the proof is reviewed.'),
        ]),
      ]);

  Widget storyStep() =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        heading('Tell people about it',
            'A clear title and an honest story are what make people trust a campaign.'),
        panel([
          TextField(
              controller: title,
              maxLength: 140,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                  labelText: 'Title',
                  helperText:
                      'Be specific, for example who it helps and the goal.',
                  hintText: isDebt
                      ? 'Help me clear my university fees'
                      : 'Solar water pump for our community farm',
                  errorText: errors['title']),
              onChanged: (_) => setState(() => errors.remove('title'))),
          SizedBox(height: 14),
          label('Category'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final e in categoryNames.entries)
              ChoiceChip(
                shape: StadiumBorder(),
                avatar: Icon(categoryIcon(e.key), size: 16),
                label: Text(e.value),
                selected: category == e.key,
                onSelected: (_) => setState(() {
                  category = e.key;
                  errors.remove('category');
                }),
              ),
          ]),
          fieldError(errors['category']),
        ]),
        panel([
          TextField(
              controller: story,
              minLines: 7,
              maxLines: 16,
              maxLength: 10000,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                  labelText: 'Your story',
                  alignLabelWithHint: true,
                  errorText: errors['story'],
                  errorMaxLines: 3),
              onChanged: (_) => setState(() => errors.remove('story'))),
          SizedBox(height: 14),
          Container(
            padding: EdgeInsets.all(16),
            decoration: BoxDecoration(
                color: tint, borderRadius: BorderRadius.circular(16)),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('A good story says',
                  style: TextStyle(fontWeight: FontWeight.w700, color: strong)),
              SizedBox(height: 8),
              for (final t in const [
                'Who you are and where you are',
                'What you need, and why now',
                'What the money will pay for',
                'How you will show people your progress',
              ])
                Padding(
                  padding: EdgeInsets.only(bottom: 4),
                  child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.check, size: 16, color: accent),
                        SizedBox(width: 8),
                        Expanded(
                            child: Text(t,
                                style:
                                    TextStyle(color: inkMuted, fontSize: 13))),
                      ]),
                ),
            ]),
          ),
        ]),
      ]);

  Widget milestoneTile(int i) {
    final s = steps[i];
    return Container(
      margin: EdgeInsets.only(bottom: 12),
      padding: EdgeInsets.all(14),
      decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: inkLine),
          color: tint.withValues(alpha: 0.4)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Tag('Milestone ${i + 1}', color: accent),
          Spacer(),
          if (steps.length > 1)
            IconButton(
                tooltip: 'Remove this milestone',
                visualDensity: VisualDensity.compact,
                icon: Icon(Icons.delete_outline, size: 20),
                onPressed: () => setState(() {
                      steps.removeAt(i).dispose();
                      errors.removeWhere((k, _) => k.startsWith('m'));
                    })),
        ]),
        SizedBox(height: 10),
        TextField(
            controller: s.title,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
                labelText: 'What will this step achieve?',
                errorText: errors['m${i}t']),
            onChanged: (_) => setState(() => errors.remove('m${i}t'))),
        SizedBox(height: 10),
        TextField(
            controller: s.amount,
            keyboardType: TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
                labelText: 'What it costs in USD',
                prefixText: 'USD  ',
                errorText: errors['m${i}a']),
            onChanged: (_) => setState(() => errors.remove('m${i}a'))),
      ]),
    );
  }

  void useIdea(String idea) {
    final empty = steps.indexWhere((s) => s.title.text.trim().isEmpty);
    setState(() {
      if (empty >= 0) {
        steps[empty].title.text = idea;
        errors.remove('m${empty}t');
      } else if (steps.length < _mostSteps) {
        steps.add(_Step()..title.text = idea);
      }
    });
  }

  Widget fundingStep() => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: isDebt
          ? [
              heading('About the debt',
                  'Supporters give towards one payment. Once it is funded and you have shown proof, it is paid out.'),
              panel([
                TextField(
                    controller: creditor,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                        labelText: 'Who is it owed to?',
                        hintText: 'A bank, a landlord, a school',
                        errorText: errors['creditor']),
                    onChanged: (_) =>
                        setState(() => errors.remove('creditor'))),
                SizedBox(height: 14),
                TextField(
                    controller: debt,
                    keyboardType:
                        TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                        labelText: 'Amount owed in USD',
                        prefixText: 'USD  ',
                        errorText: errors['debt']),
                    onChanged: (_) => setState(() => errors.remove('debt'))),
              ]),
            ]
          : [
              heading('Plan the money',
                  'Break the work into steps and say what each costs. Money is paid out one step at a time as you show proof.'),
              panel([
                label('Quick ideas for a step'),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final i in _ideas)
                    ActionChip(
                        shape: StadiumBorder(),
                        label: Text(i),
                        onPressed: () => useIdea(i)),
                ]),
              ]),
              for (var i = 0; i < steps.length; i++) milestoneTile(i),
              Row(children: [
                OutlinedButton.icon(
                    icon: Icon(Icons.add, size: 18),
                    label: Text('Add a milestone'),
                    onPressed: steps.length >= _mostSteps
                        ? null
                        : () => setState(() => steps.add(_Step()))),
                Spacer(),
                Text('Goal  ', style: TextStyle(color: inkMuted)),
                Text(shortMoney(total),
                    style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 20,
                        color: strong)),
              ]),
            ]);

  Widget detailsStep() =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        heading('Time and pictures',
            'Say how long people have to give, and show them what you are raising money for.'),
        panel([
          label('How long do you need?'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final e in _deadlines.entries)
              ChoiceChip(
                shape: StadiumBorder(),
                label: Text(e.value),
                selected: days == e.key,
                onSelected: (_) => setState(() => days = e.key),
              ),
          ]),
          SizedBox(height: 12),
          Text(
              days == null
                  ? 'It stays open until it is fully funded.'
                  : 'People can give until ${endText(days!)}.',
              style: TextStyle(color: inkMuted, fontSize: 13)),
        ]),
        panel([
          label('Pictures (optional)'),
          Text(
              'The first picture is the cover. Up to $_mostPictures, each under 5 MB.',
              style: TextStyle(color: inkMuted, fontSize: 13)),
          SizedBox(height: 14),
          Wrap(spacing: 10, runSpacing: 10, children: [
            for (var i = 0; i < pictures.length; i++)
              Stack(children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Image.network(Media.url(pictures[i]),
                      width: 112,
                      height: 112,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stack) => Container(
                          width: 112,
                          height: 112,
                          color: tint,
                          child: Icon(Icons.broken_image_outlined,
                              color: inkMuted))),
                ),
                if (i == 0)
                  Positioned(
                      left: 8, bottom: 8, child: Tag('Cover', onMedia: true)),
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
                      child:
                          Icon(Icons.close, size: 14, color: Color(0xFFFFFFFF)),
                    ),
                  ),
                ),
              ]),
            if (pictures.length < _mostPictures)
              InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: uploading ? null : addPicture,
                child: Container(
                  width: 112,
                  height: 112,
                  decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: inkLine, width: 1.5),
                      color: tint),
                  child: uploading
                      ? Center(
                          child: SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(strokeWidth: 2)))
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                              Icon(Icons.add_photo_alternate_outlined,
                                  color: inkMuted),
                              SizedBox(height: 6),
                              Text('Add a picture',
                                  style: TextStyle(
                                      color: inkMuted,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600)),
                            ]),
                ),
              ),
          ]),
        ]),
      ]);

  Widget summaryRow(String name, String value, int to) => Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
              width: 96,
              child: Text(name,
                  style: TextStyle(color: inkMuted, fontSize: 13.5))),
          Expanded(
              child: Text(value,
                  style:
                      TextStyle(fontWeight: FontWeight.w600, color: strong))),
          TextButton(
              onPressed: () => goTo(to),
              style: TextButton.styleFrom(
                  minimumSize: Size(0, 32),
                  padding: EdgeInsets.symmetric(horizontal: 10)),
              child: Text('Edit')),
        ]),
      );

  Widget reviewStep(bool wide) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        heading('Check and submit',
            'Read it once more. After you submit, our team reviews it. You can follow it under My campaigns.'),
        panel([
          summaryRow(
              'Type', isDebt ? 'Clearing a debt' : 'Funding a project', 0),
          Divider(),
          summaryRow('Title', title.text.trim(), 1),
          Divider(),
          summaryRow('Category', categoryNames[category] ?? '', 1),
          Divider(),
          summaryRow(
              'Goal',
              isDebt
                  ? '${shortMoney(total)} owed to ${creditor.text.trim()}'
                  : '${shortMoney(total)} in ${steps.length} ${steps.length == 1 ? 'milestone' : 'milestones'}',
              2),
          if (!isDebt) ...[
            for (var i = 0; i < steps.length; i++)
              Padding(
                padding: EdgeInsets.only(left: 96, bottom: 4),
                child: Row(children: [
                  Expanded(
                      child: Text('${i + 1}. ${steps[i].title.text.trim()}',
                          style: TextStyle(color: inkMuted, fontSize: 13))),
                  Text(shortMoney(cents(steps[i].amount.text.trim())),
                      style: TextStyle(color: inkMuted, fontSize: 13)),
                ]),
              ),
          ],
          Divider(),
          summaryRow('Deadline',
              days == null ? 'No deadline' : 'Until ${endText(days!)}', 3),
          Divider(),
          summaryRow(
              'Pictures',
              pictures.isEmpty
                  ? 'None added'
                  : '${pictures.length} added, the first is the cover',
              3),
        ]),
        if (!wide) ...[previewBlock(), SizedBox(height: 16)],
        Container(
          padding: EdgeInsets.fromLTRB(8, 4, 16, 4),
          decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                  color:
                      errors['confirm'] != null ? Color(0xFFC53030) : inkLine)),
          child: CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: confirmed,
            onChanged: (v) => setState(() {
              confirmed = v ?? false;
              errors.remove('confirm');
            }),
            title: Text(
                'I confirm these details are true. I understand that support is held in escrow and paid out milestone by milestone after my proof is reviewed.',
                style: TextStyle(fontSize: 13.5, height: 1.4)),
          ),
        ),
        fieldError(errors['confirm']),
      ]);

  Widget stepBody(bool wide) => switch (step) {
        0 => typeStep(),
        1 => storyStep(),
        2 => fundingStep(),
        3 => detailsStep(),
        _ => reviewStep(wide),
      };

  Widget banner() => Container(
        margin: EdgeInsets.only(bottom: 16),
        padding: EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: Color(0xFFC53030).withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(16)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.error_outline, size: 20, color: Color(0xFFC53030)),
          SizedBox(width: 10),
          Expanded(
              child:
                  Text(problem!, style: TextStyle(color: strong, height: 1.4))),
        ]),
      );

  Widget content() => LayoutBuilder(builder: (context, box) {
        final wide = box.maxWidth >= 1060;
        final form =
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (problem != null) banner(),
          AnimatedSwitcher(
            duration: Duration(milliseconds: 200),
            child: KeyedSubtree(key: ValueKey(step), child: stepBody(wide)),
          ),
        ]);
        return SingleChildScrollView(
          controller: scroll,
          padding: EdgeInsets.fromLTRB(16, 24, 16, 32),
          child: Center(
            child: wide
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                        SizedBox(width: 640, child: form),
                        SizedBox(width: 36),
                        SizedBox(width: 340, child: previewBlock()),
                      ])
                : ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: 640), child: form),
          ),
        );
      });

  Widget bottomBar() => Container(
        padding: EdgeInsets.fromLTRB(16, 10, 16, 10),
        decoration: BoxDecoration(
            color: surface, border: Border(top: BorderSide(color: inkLine))),
        child: SafeArea(
          top: false,
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: 640),
              child: Row(children: [
                if (step > 0)
                  OutlinedButton(
                      onPressed: sending ? null : back, child: Text('Back'))
                else
                  SizedBox.shrink(),
                Spacer(),
                if (step == 2 && !isDebt)
                  Padding(
                    padding: EdgeInsets.only(right: 14),
                    child: Text('Goal ${shortMoney(total)}',
                        style: TextStyle(
                            color: inkMuted, fontWeight: FontWeight.w600)),
                  ),
                SizedBox(
                  height: 48,
                  child: step < _names.length - 1
                      ? FilledButton(onPressed: next, child: Text('Continue'))
                      : FilledButton(
                          onPressed: sending || uploading ? null : submit,
                          child: Text(
                              sending ? 'Submitting...' : 'Submit for review')),
                ),
              ]),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !dirty || sending,
        onPopInvokedWithResult: (didPop, result) => leave(didPop),
        child: Scaffold(
          appBar: AppBar(title: Text('Start a campaign')),
          body: Column(children: [
            progress(),
            Expanded(child: content()),
            bottomBar(),
          ]),
        ),
      );
}
