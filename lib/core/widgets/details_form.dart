// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'package:material_ui/material_ui.dart';
import '../constants/countries.dart';
import '../network/places_repository.dart';
import '../ui/ui.dart';
import 'phone_input.dart';
import 'place_search.dart';

/// Personal and address fields, shared by sign up and edit profile.
class DetailsController {
  DetailsController([Map<String, dynamic> from = const {}]) {
    String v(String k) => (from[k] ?? '').toString();
    firstName.text = v('firstName');
    middleName.text = v('middleName');
    lastName.text = v('lastName');
    phone.text = v('phone');
    address1.text = v('address1');
    address2.text = v('address2');
    city.text = v('city');
    region.text = v('region');
    postalCode.text = v('postalCode');
    dateOfBirth.text = v('dateOfBirth');
    if (countries.containsKey(v('country'))) country = v('country');
  }

  final firstName = TextEditingController();
  final middleName = TextEditingController();
  final lastName = TextEditingController();
  final phone = TextEditingController();
  final address1 = TextEditingController();
  final address2 = TextEditingController();
  final city = TextEditingController();
  final region = TextEditingController();
  final postalCode = TextEditingController();
  final dateOfBirth = TextEditingController();
  String country = 'KE';

  Map<String, dynamic> toJson() => {
        'firstName': firstName.text.trim(),
        'middleName': middleName.text.trim(),
        'lastName': lastName.text.trim(),
        'phone': phone.text.replaceAll(RegExp(r'[\s-]'), ''),
        'country': country,
        'address1': address1.text.trim(),
        'address2': address2.text.trim(),
        'city': city.text.trim(),
        'region': region.text.trim(),
        'postalCode': postalCode.text.trim(),
        'dateOfBirth': dateOfBirth.text.trim(),
      };

  void dispose() {
    for (final c in [
      firstName,
      middleName,
      lastName,
      phone,
      address1,
      address2,
      city,
      region,
      postalCode,
      dateOfBirth
    ]) {
      c.dispose();
    }
  }
}

String? adultBirthDate(String? v) {
  final d = DateTime.tryParse(v ?? '');
  if (d == null) return 'Required';
  final now = DateTime.now();
  if (d.isAfter(DateTime(now.year - 18, now.month, now.day))) {
    return 'You must be 18 or older';
  }
  return null;
}

String? notEmpty(String? v) =>
    (v == null || v.trim().isEmpty) ? 'Required' : null;

class Field extends StatelessWidget {
  const Field(this.controller, this.label, this.icon,
      {super.key, this.validator, this.keyboard, this.onTap});
  final TextEditingController controller;
  final String label;
  final IconData icon;
  final String? Function(String?)? validator;
  final TextInputType? keyboard;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => TextFormField(
        controller: controller,
        validator: validator,
        keyboardType: keyboard,
        readOnly: onTap != null,
        onTap: onTap,
        decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon)),
      );
}

/// Lays fields out in two columns when there is room, one when there is not.
class Fields extends StatelessWidget {
  const Fields(this.children, {super.key});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (c, box) {
        final width =
            box.maxWidth >= 520 ? (box.maxWidth - 12) / 2 : box.maxWidth;
        return Wrap(spacing: 12, runSpacing: 12, children: [
          for (final w in children) SizedBox(width: width, child: w),
        ]);
      });
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 22, bottom: 12),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(text,
              style: TextStyle(
                  color: strong, fontWeight: FontWeight.w700, fontSize: 16)),
        ),
      );
}

class DetailsFields extends StatefulWidget {
  const DetailsFields(this.data, {super.key});
  final DetailsController data;

  @override
  State<DetailsFields> createState() => _DetailsFieldsState();
}

class _DetailsFieldsState extends State<DetailsFields> {
  late final countryBox =
      TextEditingController(text: countries[widget.data.country] ?? '');

  @override
  void dispose() {
    countryBox.dispose();
    super.dispose();
  }

  /// Fills the address fields from the place that was picked.
  void _filled(PlaceHit hit) {
    final d = widget.data;
    d.address1.text = hit.address1 ?? hit.title;
    d.address2.text = hit.address2 ?? '';
    d.city.text = hit.city ?? '';
    d.region.text = hit.region ?? '';
    d.postalCode.text = hit.postalCode ?? '';
    final code = hit.country;
    if (code != null && countries.containsKey(code)) {
      setState(() => d.country = code);
      countryBox.text = countries[code]!;
    }
    toast(context,
        'Address filled in. Check it and change anything that is not right.');
  }

  Future<void> pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(widget.data.dateOfBirth.text) ??
          DateTime(now.year - 25),
      firstDate: DateTime(1900),
      lastDate: now,
    );
    if (picked == null) return;
    String two(int n) => n.toString().padLeft(2, '0');
    widget.data.dateOfBirth.text =
        '${picked.year}-${two(picked.month)}-${two(picked.day)}';
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    return Column(children: [
      const SectionTitle('Personal details'),
      Fields([
        Field(d.firstName, 'First name', Icons.person_outline,
            validator: notEmpty),
        Field(d.middleName, 'Middle name (optional)', Icons.person_outline),
        Field(d.lastName, 'Last name', Icons.person_outline,
            validator: notEmpty),
        Field(d.dateOfBirth, 'Date of birth', Icons.cake_outlined,
            validator: adultBirthDate, onTap: pickDate),
        PhoneInput(
            controller: d.phone,
            country: d.country,
            plus: true,
            label: 'Phone number',
            validator: (v) => RegExp(r'^\+?\d{9,15}$')
                    .hasMatch((v ?? '').replaceAll(RegExp(r'[\s-]'), ''))
                ? null
                : 'Enter a valid phone number'),
      ]),
      const SectionTitle('Where you live'),
      TextFormField(
        controller: countryBox,
        readOnly: true,
        onTap: () async {
          final code = await pickCountry(context, current: d.country);
          if (code == null || !mounted) return;
          setState(() {
            d.country = code;
            countryBox.text = countries[code]!;
          });
        },
        decoration: InputDecoration(
          labelText: 'Country',
          prefixIcon: Padding(
            padding: const EdgeInsets.all(12),
            child: flagFor(d.country, code: d.country, size: 24),
          ),
          suffixIcon: const Icon(Icons.arrow_drop_down),
        ),
      ),
      const SizedBox(height: 12),
      PlaceSearchBox(country: () => d.country, onPicked: _filled),
      const SizedBox(height: 12),
      Field(d.address1, 'Address line 1', Icons.home_outlined,
          validator: notEmpty),
      const SizedBox(height: 12),
      Field(d.address2, 'Address line 2 (optional)', Icons.apartment_outlined),
      const SizedBox(height: 12),
      Fields([
        Field(d.city, 'City or town', Icons.location_city_outlined,
            validator: notEmpty),
        Field(d.region, 'County, state or province', Icons.map_outlined),
        Field(d.postalCode, 'Postal code (optional)',
            Icons.markunread_mailbox_outlined),
      ]),
    ]);
  }
}
