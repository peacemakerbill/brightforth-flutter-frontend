// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'package:material_ui/material_ui.dart';
import '../../../../core/emoji/emoji.dart';
import '../../../../core/ui/ui.dart';

const _words = [
  'Tap a star to rate',
  'Poor',
  'Fair',
  'Good',
  'Very good',
  'Excellent',
];

/// Five stars to tap. The chosen number is lit, with a word that says what it means.
class StarPicker extends StatelessWidget {
  const StarPicker(
      {super.key,
      required this.value,
      required this.onChanged,
      this.size = 42});
  final int value;
  final ValueChanged<int> onChanged;
  final double size;

  @override
  Widget build(BuildContext context) =>
      Column(mainAxisSize: MainAxisSize.min, children: [
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var i = 1; i <= 5; i++)
            Semantics(
              button: true,
              selected: value == i,
              label: i == 1 ? '1 star' : '$i stars',
              child: InkResponse(
                radius: size * 0.7,
                onTap: () => onChanged(i),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 3),
                  child: Icon(
                      value >= i
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                      size: size,
                      color: Color(0xFFF5A623)),
                ),
              ),
            ),
        ]),
        SizedBox(height: 6),
        Text(_words[value],
            style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: value == 0 ? inkMuted : strong)),
      ]);
}

/// Asks for a rating in a floating panel: the stars to tap, and what it was like if the person wants to say.
/// Pass the earlier [stars] and [text] to edit a review. Returns {stars, text}, or null when the panel is closed.
Future<Map<String, dynamic>?> askForReview(BuildContext context,
        {String? name, int stars = 0, String text = ''}) =>
    showPanel<Map<String, dynamic>>(context,
        title: stars > 0 ? 'Edit your review' : 'Review this person',
        subtitle: stars > 0
            ? 'Change the stars or the words. This replaces your earlier review.'
            : (name == null || name.trim().isEmpty
                ? 'Choose the stars, then say what it was like.'
                : 'How was it with ${name.trim()}? You can review a person once, and edit it later.'),
        icon: Icons.star_outline_rounded,
        maxWidth: 440,
        builder: (c) => _ReviewForm(stars: stars, text: text));

class _ReviewForm extends StatefulWidget {
  const _ReviewForm({required this.stars, required this.text});
  final int stars;
  final String text;

  @override
  State<_ReviewForm> createState() => _ReviewFormState();
}

class _ReviewFormState extends State<_ReviewForm> {
  late final TextEditingController text =
      TextEditingController(text: widget.text);
  late int stars = widget.stars;

  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(height: 4),
        StarPicker(value: stars, onChanged: (v) => setState(() => stars = v)),
        SizedBox(height: 18),
        TextField(
          controller: text,
          minLines: 3,
          maxLines: 5,
          maxLength: 2000,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
              hintText: 'What was it like? (optional)',
              counterText: '',
              suffixIcon: EmojiButton(controller: text)),
        ),
        SizedBox(height: 18),
        PanelActions(
            confirm: widget.stars > 0 ? 'Save changes' : 'Submit review',
            onConfirm: stars == 0
                ? null
                : () => Navigator.pop(context, <String, dynamic>{
                      'stars': stars,
                      'text': text.text.trim()
                    })),
      ]);
}
