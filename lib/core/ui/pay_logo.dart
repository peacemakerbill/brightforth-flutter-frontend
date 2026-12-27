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

/// A payment logo on a white tile, so it reads the same in the light and the dark themes.
class PayLogo extends StatelessWidget {
  const PayLogo(this.name, {super.key, this.width = 48, this.fallback = Icons.account_balance_wallet_outlined});
  final Object? name;
  final double width;

  /// Shown when there is no logo for the name.
  final IconData fallback;

  @override
  Widget build(BuildContext context) {
    final key = payKey(name);
    final height = width * 0.72;
    final spare = Icon(fallback, size: height * 0.6, color: const Color(0xFF1F2937));
    return Container(
      width: width,
      height: height,
      padding: EdgeInsets.all(width * 0.1),
      alignment: Alignment.center,
      decoration: BoxDecoration(
          color: Colors.white, borderRadius: BorderRadius.circular(width * 0.2), border: Border.all(color: inkLine)),
      child: key == null
          ? spare
          : SvgPicture.asset('$_logos/$key.svg',
              fit: BoxFit.contain, semanticsLabel: '$name', errorBuilder: (context, error, stack) => spare),
    );
  }
}

/// A provider's logo with a small arrow that says whether the money came in or went out.
class PayBadge extends StatelessWidget {
  const PayBadge(this.name, {super.key, required this.incoming});
  final Object? name;
  final bool incoming;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 52,
        height: 44,
        child: Stack(children: [
          Positioned(left: 0, top: 2, child: PayLogo(name, width: 48)),
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: incoming ? const Color(0xFF1B8F5A) : const Color(0xFF334155),
                  border: Border.all(color: surface, width: 2)),
              child: Icon(incoming ? Icons.south_west : Icons.north_east, size: 10, color: Colors.white),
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
