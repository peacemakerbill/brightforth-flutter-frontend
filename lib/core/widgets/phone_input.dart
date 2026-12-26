import 'package:material_ui/material_ui.dart';
import '../constants/countries.dart';
import '../constants/dial_codes.dart';
import '../ui/currencies.dart';
import '../ui/look.dart';
import '../ui/panels.dart';

/// Picks a country from the whole list, with flags and a search box. Returns its two letter code.
Future<String?> pickCountry(BuildContext context,
        {String? current,
        bool withCodes = false,
        String title = 'Choose a country'}) =>
    pickOne<String>(
        context,
        title,
        [
          for (final e in countries.entries)
            PickOption<String>(e.key, e.value,
                subtitle: withCodes && dialCodes[e.key] != null
                    ? '+${dialCodes[e.key]}'
                    : null,
                leading: flagFor(e.key, code: e.key, size: 34)),
        ],
        selected: current,
        search: true,
        searchHint: withCodes ? 'Search by country or code' : 'Search by country');

/// A phone number box with the country's flag and dialling code in front. [controller] always holds the whole
/// number with its country code, so what is saved or sent does not depend on how it was typed.
class PhoneInput extends StatefulWidget {
  const PhoneInput(
      {super.key,
      required this.controller,
      this.country = 'KE',
      this.fixedCode,
      this.plus = false,
      this.label,
      this.autofocus = false,
      this.validator,
      this.onChanged,
      this.onSubmitted,
      this.action});

  final TextEditingController controller;

  /// The country shown until the number says otherwise.
  final String country;

  /// A dialling code that cannot be changed, for a network that works in one country only.
  final String? fixedCode;

  /// Whether the whole number starts with a plus sign.
  final bool plus;
  final String? label;
  final bool autofocus;
  final String? Function(String?)? validator;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onSubmitted;
  final TextInputAction? action;

  @override
  State<PhoneInput> createState() => _PhoneInputState();
}

class _PhoneInputState extends State<PhoneInput> {
  late String country;
  late final TextEditingController box;

  static String _digits(String s) => s.replaceAll(RegExp(r'[^0-9]'), '');

  String get code => widget.fixedCode ?? dialCodes[country] ?? '254';

  @override
  void initState() {
    super.initState();
    country = widget.fixedCode == null
        ? widget.country
        : countryOfNumber('${widget.fixedCode}0000000') ?? widget.country;
    final start = widget.controller.text.trim();
    var rest = _digits(start);
    final whole = start.startsWith('+') || (rest.length >= 11 && !rest.startsWith('0'));
    if (whole) {
      final found = widget.fixedCode == null
          ? countryOfNumber(rest, current: country)
          : null;
      if (found != null) country = found;
      if (rest.startsWith(code)) rest = rest.substring(code.length);
    } else if (rest.startsWith('0')) {
      rest = rest.substring(1);
    }
    // A stored value that is not a number at all is shown as it is.
    box = TextEditingController(text: rest.isEmpty ? start : rest);
  }

  @override
  void dispose() {
    box.dispose();
    super.dispose();
  }

  void _typed(String text) {
    final international = text.trim().startsWith('+');
    var digits = _digits(text);
    if (international) {
      final found = widget.fixedCode == null
          ? countryOfNumber(digits, current: country)
          : null;
      if (found != null) setState(() => country = found);
    } else {
      if (digits.startsWith(code) && digits.length > code.length + 6) {
        digits = digits.substring(code.length);
      }
      if (digits.startsWith('0')) digits = digits.substring(1);
      if (digits.isNotEmpty) digits = '$code$digits';
    }
    final whole = digits.isEmpty ? '' : '${widget.plus ? '+' : ''}$digits';
    widget.controller.text = whole;
    widget.onChanged?.call(whole);
  }

  Future<void> _change() async {
    final picked = await pickCountry(context,
        current: country, withCodes: true, title: 'Country of this number');
    if (picked == null || dialCodes[picked] == null || !mounted) return;
    var rest = _digits(box.text);
    if (box.text.trim().startsWith('+') && rest.startsWith(code)) {
      rest = rest.substring(code.length);
    }
    setState(() {
      country = picked;
      box.text = rest;
    });
    _typed(rest);
  }

  @override
  Widget build(BuildContext context) {
    final p = Look.p;
    return TextFormField(
      controller: box,
      autofocus: widget.autofocus,
      keyboardType: TextInputType.phone,
      textInputAction: widget.action,
      validator: widget.validator == null
          ? null
          : (_) => widget.validator!(widget.controller.text),
      onChanged: _typed,
      onFieldSubmitted: (_) => widget.onSubmitted?.call(),
      decoration: InputDecoration(
        labelText: widget.label,
        hintText: '712 345 678',
        prefixIcon: Padding(
          padding: const EdgeInsets.only(left: 6, right: 8),
          child: InkWell(
            onTap: widget.fixedCode == null ? _change : null,
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                flagFor(country, code: country, size: 24),
                const SizedBox(width: 8),
                Text('+$code',
                    style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: p.text)),
                if (widget.fixedCode == null)
                  Icon(Icons.arrow_drop_down, size: 20, color: p.muted),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
