import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/network/api.dart';
import '../../../../core/ui/ui.dart';
import '../../data/repositories/wallet_repository.dart';

/// One coin on one network.
class Coin {
  const Coin(this.code, this.name, this.network, {this.logo = false});
  final String code;
  final String name;
  final String network;

  /// True when the wallet service has a logo for it.
  final bool logo;
}

/// Shown first, and on their own when the server cannot list the coins.
const _common = [
  Coin('btc', 'Bitcoin', 'btc'),
  Coin('eth', 'Ethereum', 'eth'),
  Coin('usdttrc20', 'Tether USD', 'trx'),
  Coin('usdterc20', 'Tether USD', 'eth'),
  Coin('usdtbsc', 'Tether USD', 'bsc'),
  Coin('usdc', 'USD Coin', 'eth'),
  Coin('bnbbsc', 'BNB', 'bsc'),
  Coin('sol', 'Solana', 'sol'),
  Coin('trx', 'TRON', 'trx'),
  Coin('ltc', 'Litecoin', 'ltc'),
  Coin('doge', 'Dogecoin', 'doge'),
  Coin('bch', 'Bitcoin Cash', 'bch'),
  Coin('ada', 'Cardano', 'ada'),
  Coin('matic', 'Polygon', 'matic'),
];

List<Coin> _coins = _common;
bool _listed = false;

String _network(String n) => switch (n.toLowerCase()) {
      '' => '',
      'btc' => 'Bitcoin',
      'eth' => 'Ethereum (ERC20)',
      'trx' => 'Tron (TRC20)',
      'bsc' => 'BNB Smart Chain (BEP20)',
      'sol' => 'Solana',
      'matic' => 'Polygon',
      _ => n.toUpperCase(),
    };

int _rank(Coin c) {
  final i = _common.indexWhere((x) => x.code == c.code);
  return i < 0 ? _common.length : i;
}

Future<List<Coin>> _load() async {
  if (_listed) return _coins;
  try {
    final rows = await WalletRepository.getCryptoCoins();
    final got = <Coin>[
      for (final r in rows)
        if (r is Map)
          Coin('${r['code']}', '${r['name']}', '${r['network'] ?? ''}', logo: r['logo'] == true),
    ];
    if (got.isNotEmpty) {
      got.sort((a, b) {
        final first = _rank(a).compareTo(_rank(b));
        return first != 0 ? first : a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
      _coins = got;
      _listed = true;
    }
  } catch (_) {
    // The short list still lets a person carry on.
  }
  return _coins;
}

Coin _find(String code) => _coins.firstWhere((c) => c.code == code.toLowerCase(),
    orElse: () => Coin(code.toLowerCase(), code.toUpperCase(), ''));

const _tints = [
  Color(0xFFF7931A),
  Color(0xFF627EEA),
  Color(0xFF26A17B),
  Color(0xFF2775CA),
  Color(0xFF8B5CF6),
  Color(0xFFDC2626),
  Color(0xFF0F766E),
];

/// The coin's logo in a circle, or its first letters when there is none.
class CoinIcon extends StatelessWidget {
  const CoinIcon(this.coin, {super.key, this.size = 40});
  final Coin coin;
  final double size;

  @override
  Widget build(BuildContext context) {
    final letters = coin.code.toUpperCase();
    final spare = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      color: _tints[coin.code.codeUnits.fold<int>(0, (a, b) => a + b) % _tints.length],
      child: Text(letters.substring(0, letters.length < 3 ? letters.length : 3),
          style: TextStyle(color: Colors.white, fontSize: size * 0.28, fontWeight: FontWeight.w800)),
    );
    return ClipOval(
      child: !coin.logo
          ? spare
          : SvgPicture.network('$wallet/wallet/crypto/logos/${coin.code}',
              width: size,
              height: size,
              placeholderBuilder: (context) => spare,
              errorBuilder: (context, error, stack) => spare),
    );
  }
}

/// A chosen coin as it reads inside a form box.
class CoinLine extends StatelessWidget {
  const CoinLine(this.code, {super.key});
  final String code;

  @override
  Widget build(BuildContext context) {
    final coin = _find(code);
    final network = _network(coin.network);
    return Row(children: [
      CoinIcon(coin, size: 26),
      const SizedBox(width: 10),
      Expanded(
        child: Text(network.isEmpty ? coin.name : '${coin.name} on $network',
            maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: strong)),
      ),
    ]);
  }
}

/// Lists the coins with a search box. Returns the code of the one picked, or null if it was closed.
Future<String?> pickCoin(BuildContext context, String current) => showPanel<String>(context,
    title: 'Choose a coin',
    subtitle: 'Check the network too. Money sent on the wrong network cannot be brought back.',
    icon: Icons.currency_bitcoin,
    builder: (c) => _Coins(current: current));

class _Coins extends StatefulWidget {
  const _Coins({required this.current});
  final String current;

  @override
  State<_Coins> createState() => _CoinsState();
}

class _CoinsState extends State<_Coins> {
  late final Future<List<Coin>> coins = _load();
  String query = '';

  @override
  Widget build(BuildContext context) {
    final height = (MediaQuery.sizeOf(context).height * 0.5).clamp(260.0, 460.0).toDouble();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TextField(
        autofocus: true,
        onChanged: (v) => setState(() => query = v.trim().toLowerCase()),
        decoration: const InputDecoration(hintText: 'Search by name, code or network', prefixIcon: Icon(Icons.search)),
      ),
      const SizedBox(height: 10),
      SizedBox(
        height: height,
        child: FutureBuilder<List<Coin>>(
          future: coins,
          builder: (context, snap) {
            if (!snap.hasData) return const Center(child: BrandSpinner());
            final rows = [
              for (final c in snap.data!)
                if ('${c.name} ${c.code} ${_network(c.network)}'.toLowerCase().contains(query)) c,
            ];
            if (rows.isEmpty) return Center(child: Text('No coin matches that', style: TextStyle(color: inkMuted)));
            return ListView.builder(
              itemCount: rows.length,
              itemBuilder: (context, i) {
                final c = rows[i];
                final network = _network(c.network);
                return InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => Navigator.pop(context, c.code),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 9),
                    child: Row(children: [
                      CoinIcon(c),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(c.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: strong)),
                          Text(network.isEmpty ? c.code.toUpperCase() : '${c.code.toUpperCase()}, $network',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12.5, color: inkMuted)),
                        ]),
                      ),
                      if (c.code == widget.current) Icon(Icons.check_circle, color: accent, size: 20),
                    ]),
                  ),
                );
              },
            );
          },
        ),
      ),
    ]);
  }
}
