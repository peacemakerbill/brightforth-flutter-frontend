// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'package:material_ui/material_ui.dart';
import '../../../../core/network/media.dart';
import '../../../../core/ui/ui.dart';
import '../../../social/presentation/widgets/post_card.dart' show Initial;

const categoryNames = <String, String>{
  'EDUCATION': 'Education',
  'HEALTH': 'Health',
  'BUSINESS': 'Business',
  'COMMUNITY': 'Community',
  'EMERGENCY': 'Emergency',
  'FAMILY': 'Family',
  'OTHER': 'Other',
};

IconData categoryIcon(Object? category, [Object? type]) {
  if (type == 'DEBT' && (category == null || category == 'OTHER')) {
    return Icons.receipt_long_outlined;
  }
  return switch (category) {
    'EDUCATION' => Icons.school_outlined,
    'HEALTH' => Icons.favorite_border,
    'BUSINESS' => Icons.storefront_outlined,
    'COMMUNITY' => Icons.groups_outlined,
    'EMERGENCY' => Icons.warning_amber_rounded,
    'FAMILY' => Icons.home_outlined,
    _ => Icons.category_outlined,
  };
}

/// What a status from the funding service means to a person.
String statusText(Object? status) => switch (status) {
      'DRAFT' => 'Draft',
      'UNDER_REVIEW' => 'Under review',
      'LIVE' => 'Open for support',
      'FUNDED' => 'Fully funded',
      'COMPLETED' => 'Completed',
      'REJECTED' => 'Not approved',
      'REFUNDING' => 'Being refunded',
      'REFUNDED' => 'Refunded',
      _ => status?.toString() ?? '',
    };

String milestoneText(Object? status) => switch (status) {
      'LOCKED' => 'Waiting for funding',
      'IN_REVIEW' => 'Proof under review',
      'RELEASING' => 'Paying out',
      'RELEASED' => 'Paid out',
      _ => status?.toString() ?? '',
    };

Color statusColor(Object? status) => switch (status) {
      'LIVE' => Color(0xFF1B8F5A),
      'FUNDED' || 'COMPLETED' => Color(0xFF1F6FEB),
      'UNDER_REVIEW' || 'REFUNDING' => Color(0xFFB7791F),
      'REJECTED' => Color(0xFFC53030),
      _ => Color(0xFF6B7280),
    };

double fraction(Map<String, dynamic> c) {
  final target = (c['target'] as num?) ?? 0;
  final raised = (c['raised'] as num?) ?? 0;
  return target <= 0 ? 0 : (raised / target).clamp(0, 1).toDouble();
}

String dayText(Map<String, dynamic> c) {
  final days = c['daysLeft'];
  if (c['deadline'] == null) return '';
  if (days is num && days > 0) {
    return days == 1 ? '1 day left' : '${days.toInt()} days left';
  }
  return 'Ended';
}

String grouped(num n) {
  final s = n.round().abs().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return '${n < 0 ? '-' : ''}$b';
}

/// Whole dollars with thousands separators, and cents only when there are some.
String shortMoney(num cents) {
  if (cents % 100 == 0) return 'USD ${grouped(cents / 100)}';
  final parts = (cents / 100).toStringAsFixed(2).split('.');
  return 'USD ${grouped(int.parse(parts[0]))}.${parts[1]}';
}

/// A small rounded label. On a picture it sits on a dark pill so it stays readable.
class Tag extends StatelessWidget {
  const Tag(this.text,
      {super.key, this.color, this.icon, this.onMedia = false});
  final String text;
  final Color? color;
  final IconData? icon;
  final bool onMedia;

  @override
  Widget build(BuildContext context) {
    final c = color ?? inkMuted;
    final fg = onMedia ? Color(0xFFFFFFFF) : c;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
          color: onMedia
              ? Color(0xFF000000).withValues(alpha: 0.58)
              : c.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(99)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[
          Icon(icon, size: 13, color: fg),
          SizedBox(width: 4),
        ],
        Text(text,
            style: TextStyle(
                fontSize: 12, fontWeight: FontWeight.w600, color: fg)),
      ]),
    );
  }
}

/// A slim progress bar that fills in when it first appears.
class FundingBar extends StatelessWidget {
  const FundingBar(this.value, {super.key, this.height = 8, this.color});
  final double value;
  final double height;
  final Color? color;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value.clamp(0, 1).toDouble()),
        duration: Duration(milliseconds: 650),
        curve: Curves.easeOutCubic,
        builder: (context, v, _) => ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
              value: v,
              minHeight: height,
              color: color ?? accent,
              backgroundColor: inkLine),
        ),
      );
}

/// The first picture of a campaign, or a quiet placeholder with the category icon.
class CampaignCover extends StatelessWidget {
  const CampaignCover(this.campaign, {super.key, this.aspect = 16 / 10});
  final Map<String, dynamic> campaign;
  final double aspect;

  @override
  Widget build(BuildContext context) {
    final media = (campaign['media'] as List?) ?? const [];
    Widget placeholder() => Container(
          color: tint,
          alignment: Alignment.center,
          child: Icon(categoryIcon(campaign['category'], campaign['type']),
              size: 46, color: inkMuted.withValues(alpha: 0.55)),
        );
    return AspectRatio(
      aspectRatio: aspect,
      child: media.isEmpty
          ? placeholder()
          : Image.network(Media.url(media.first),
              fit: BoxFit.cover,
              width: double.infinity,
              height: double.infinity,
              errorBuilder: (context, error, stack) => placeholder(),
              loadingBuilder: (context, child, progress) =>
                  progress == null ? child : Container(color: tint)),
    );
  }
}

class OwnerLine extends StatelessWidget {
  const OwnerLine(this.campaign, {super.key, this.size = 22, this.you = false});
  final Map<String, dynamic> campaign;
  final double size;
  final bool you;

  @override
  Widget build(BuildContext context) {
    final name = (campaign['ownerName'] ?? 'Brightforth member').toString();
    return Row(children: [
      Initial(name, size: size),
      SizedBox(width: 8),
      Flexible(
          child: Text(you ? '$name (you)' : name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: inkMuted, fontSize: 13))),
    ]);
  }
}

/// One campaign in a grid: picture, title, who is raising it, and how far along it is.
class CampaignCard extends StatelessWidget {
  const CampaignCard({super.key, required this.campaign, required this.onTap});
  final Map<String, dynamic> campaign;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = campaign;
    final target = (c['target'] as num?) ?? 0;
    final raised = (c['raised'] as num?) ?? 0;
    final days = dayText(c);
    final pct = (fraction(c) * 100).round();
    final live = c['status'] == 'LIVE';
    return Material(
      color: surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: inkLine)),
      child: InkWell(
        onTap: onTap,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Stack(children: [
            CampaignCover(c),
            Positioned(
              left: 12,
              top: 12,
              right: 12,
              child:
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Flexible(
                  child: Wrap(spacing: 6, runSpacing: 6, children: [
                    Tag(c['type'] == 'DEBT' ? 'Debt' : 'Project',
                        onMedia: true),
                    if (!live) Tag(statusText(c['status']), onMedia: true),
                    if (((c['verifiedDocuments'] as num?) ?? 0) > 0)
                      Tag('Verified documents',
                          icon: Icons.verified_outlined, onMedia: true),
                  ]),
                ),
                if (days.isNotEmpty) ...[
                  SizedBox(width: 6),
                  Tag(days, icon: Icons.schedule, onMedia: true),
                ],
              ]),
            ),
          ]),
          Padding(
            padding: EdgeInsets.all(16),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(
                height: 42,
                child: Text(c['title'].toString(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 16,
                        height: 1.25,
                        fontWeight: FontWeight.w700,
                        color: strong)),
              ),
              SizedBox(height: 8),
              OwnerLine(c),
              SizedBox(height: 16),
              FundingBar(fraction(c)),
              SizedBox(height: 10),
              Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Expanded(
                  child: Text(shortMoney(raised),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: strong)),
                ),
                Text('$pct%',
                    style:
                        TextStyle(fontWeight: FontWeight.w700, color: strong)),
              ]),
              SizedBox(height: 2),
              Text('raised of ${shortMoney(target)}',
                  style: TextStyle(color: inkMuted, fontSize: 12)),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// The campaign at the top of the browse page, shown large.
class FeaturedCampaign extends StatelessWidget {
  const FeaturedCampaign(
      {super.key, required this.campaign, required this.onTap});
  final Map<String, dynamic> campaign;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = campaign;
    final target = (c['target'] as num?) ?? 0;
    final raised = (c['raised'] as num?) ?? 0;
    final days = dayText(c);
    final story = (c['story'] ?? '').toString().trim().replaceAll('\n', ' ');
    final category = (c['category'] ?? '').toString();
    return LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth >= 760;
      final text = Padding(
        padding: EdgeInsets.all(wide ? 28 : 18),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(spacing: 6, runSpacing: 6, children: [
                Tag('Featured', color: accent, icon: Icons.bolt),
                Tag(c['type'] == 'DEBT' ? 'Debt' : 'Project'),
                if (category.isNotEmpty && category != 'OTHER')
                  Tag(categoryNames[category] ?? category),
                if (days.isNotEmpty) Tag(days, icon: Icons.schedule),
              ]),
              SizedBox(height: 14),
              Text(c['title'].toString(),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: wide ? 28 : 22,
                      height: 1.2,
                      fontWeight: FontWeight.w800,
                      color: strong)),
              SizedBox(height: 10),
              OwnerLine(c, size: 26),
              if (story.isNotEmpty) ...[
                SizedBox(height: 12),
                Text(story,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style:
                        TextStyle(color: inkMuted, height: 1.5, fontSize: 14)),
              ],
              SizedBox(height: 20),
              FundingBar(fraction(c), height: 10),
              SizedBox(height: 12),
              Wrap(
                  spacing: 24,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.end,
                  children: [
                    Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(shortMoney(raised),
                              style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  color: strong)),
                          Text('raised of ${shortMoney(target)}',
                              style: TextStyle(color: inkMuted, fontSize: 12)),
                        ]),
                    Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('${(fraction(c) * 100).round()}%',
                              style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  color: strong)),
                          Text('funded',
                              style: TextStyle(color: inkMuted, fontSize: 12)),
                        ]),
                  ]),
              SizedBox(height: 20),
              FilledButton(onPressed: onTap, child: Text('View campaign')),
            ]),
      );
      return Material(
        color: surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: inkLine)),
        child: InkWell(
          onTap: onTap,
          child: wide
              ? Row(children: [
                  Expanded(flex: 5, child: CampaignCover(c, aspect: 4 / 3)),
                  Expanded(flex: 5, child: text),
                ])
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  CampaignCover(c, aspect: 16 / 9),
                  text,
                ]),
        ),
      );
    });
  }
}

/// A grey card shape shown while campaigns load.
class CardSkeleton extends StatelessWidget {
  const CardSkeleton({super.key});

  Widget bar(double w, double h) => Container(
      width: w,
      height: h,
      decoration:
          BoxDecoration(color: tint, borderRadius: BorderRadius.circular(8)));

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: inkLine)),
        clipBehavior: Clip.antiAlias,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AspectRatio(aspectRatio: 16 / 10, child: Container(color: tint)),
          Padding(
            padding: EdgeInsets.all(16),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              bar(double.infinity, 14),
              SizedBox(height: 8),
              bar(150, 14),
              SizedBox(height: 22),
              bar(110, 12),
              SizedBox(height: 18),
              bar(double.infinity, 8),
              SizedBox(height: 14),
              bar(90, 16),
            ]),
          ),
        ]),
      );
}

/// A row of labelled facts, such as raised, funded and days left.
class FactRow extends StatelessWidget {
  const FactRow(this.facts, {super.key});
  final List<(String, String)> facts;

  @override
  Widget build(BuildContext context) => Row(children: [
        for (var i = 0; i < facts.length; i++) ...[
          if (i > 0)
            Container(
                width: 1,
                height: 34,
                margin: EdgeInsets.symmetric(horizontal: 14),
                color: inkLine),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(facts[i].$1,
                    style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: strong)),
              ),
              SizedBox(height: 2),
              Text(facts[i].$2,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: inkMuted, fontSize: 12)),
            ]),
          ),
        ],
      ]);
}

/// How many cards fit across [width], one to four.
int gridColumns(double width) {
  if (width < 620) return 1;
  if (width < 940) return 2;
  if (width < 1240) return 3;
  return 4;
}

/// Lays children out in equal columns that wrap, so cards of different heights never overflow.
class CardGrid extends StatelessWidget {
  const CardGrid({super.key, required this.children, this.gap = 16});
  final List<Widget> children;
  final double gap;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final cols = gridColumns(box.maxWidth);
        final w = (box.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(spacing: gap, runSpacing: gap, children: [
          for (final c in children) SizedBox(width: w, child: c),
        ]);
      });
}

/// Brightforth's own tone for an empty result with one clear next step.
class Nothing extends StatelessWidget {
  const Nothing(
      {super.key,
      required this.icon,
      required this.title,
      required this.text,
      this.action,
      this.onAction});
  final IconData icon;
  final String title;
  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.symmetric(vertical: 56, horizontal: 24),
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 420),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(shape: BoxShape.circle, color: tint),
                child: Icon(icon, size: 32, color: inkMuted),
              ),
              SizedBox(height: 18),
              Text(title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: strong)),
              SizedBox(height: 6),
              Text(text,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: inkMuted, height: 1.45)),
              if (action != null) ...[
                SizedBox(height: 20),
                FilledButton(onPressed: onAction, child: Text(action!)),
              ],
            ]),
          ),
        ),
      );
}
