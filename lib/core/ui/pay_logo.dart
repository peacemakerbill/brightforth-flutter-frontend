import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import 'ui.dart';

const _logos = 'assets/logos/payments';

/// The logo that belongs to a provider code, a provider's display name or a card brand. Null for anything else.
String? payKey(Object? name) {
  final n = (name ?? '').toString().toLowerCase();
  if (n.contains('pesa') || n.contains('pochi') || n == 'till' || n == 'paybill' || n.startsWith('mpesa')) {
    return 'mpesa';
  }
  if (n.contains('stripe')) return 'stripe';
  if (n.contains('paypal')) return 'paypal';
  if (n.contains('flutterwave')) return 'flutterwave';
  if (n.contains('nowpayments')) return 'nowpayments';
  if (n == 'visa') return 'visa';
  if (n == 'mastercard') return 'mastercard';
  if (n == 'amex' || n == 'american express') return 'amex';
  return null;
}

/// A round payment mark. The drawing fills the circle, so the name inside stays large and sharp.
class PayLogo extends StatelessWidget {
  const PayLogo(this.name, {super.key, this.width = 56, this.fallback = Icons.account_balance_wallet_outlined});
  final Object? name;

  /// How wide and tall the circle is.
  final double width;

  /// Shown when there is no logo for the name.
  final IconData fallback;

  @override
  Widget build(BuildContext context) {
    final key = payKey(name);
    final spare = ColoredBox(
        color: Colors.white, child: Icon(fallback, size: width * 0.45, color: const Color(0xFF1F2937)));
    return Container(
      width: width,
      height: width,
      foregroundDecoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: inkLine)),
      child: ClipOval(
        child: key == null
            ? spare
            : SvgPicture.asset('$_logos/$key.svg',
                width: width,
                height: width,
                fit: BoxFit.cover,
                semanticsLabel: '$name',
                errorBuilder: (context, error, stack) => spare),
      ),
    );
  }
}

/// A provider's mark with a small arrow that says whether the money came in or went out.
class PayBadge extends StatelessWidget {
  const PayBadge(this.name, {super.key, required this.incoming});
  final Object? name;
  final bool incoming;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 60,
        height: 58,
        child: Stack(children: [
          Positioned(left: 0, top: 0, child: PayLogo(name, width: 56)),
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              width: 19,
              height: 19,
              decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: incoming ? const Color(0xFF1B8F5A) : const Color(0xFF334155),
                  border: Border.all(color: surface, width: 2)),
              child: Icon(incoming ? Icons.south_west : Icons.north_east, size: 11, color: Colors.white),
            ),
          ),
        ]),
      );
}

/// The reason a payment failed, in words a person can use.
String friendlyReason(String note) {
  final m = RegExp(r'^(.+?) reported status\s*=\s*(\w+)$', caseSensitive: false).firstMatch(note.trim());
  if (m == null) return note;
  return '${m.group(1)} could not complete the payment';
}
