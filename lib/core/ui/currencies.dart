// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'package:material_ui/material_ui.dart';
import 'look.dart';
import 'panels.dart';

/// A currency the wallet can show amounts in: its name and the country whose flag stands for it.
class CurrencyInfo {
  const CurrencyInfo(this.name, this.country);
  final String name;

  /// Two letter country code for the flag. The euro uses "eu".
  final String country;
}

/// The names and flags for the currencies Frankfurter publishes rates for. A code that is not here still works, with no flag.
const currencyInfo = <String, CurrencyInfo>{
  'AED': CurrencyInfo('United Arab Emirates dirham', 'ae'),
  'AFN': CurrencyInfo('Afghan afghani', 'af'),
  'ALL': CurrencyInfo('Albanian lek', 'al'),
  'AMD': CurrencyInfo('Armenian dram', 'am'),
  'ANG': CurrencyInfo('Netherlands Antillean guilder', 'cw'),
  'AOA': CurrencyInfo('Angolan kwanza', 'ao'),
  'ARS': CurrencyInfo('Argentine peso', 'ar'),
  'AUD': CurrencyInfo('Australian dollar', 'au'),
  'AWG': CurrencyInfo('Aruban florin', 'aw'),
  'AZN': CurrencyInfo('Azerbaijani manat', 'az'),
  'BAM': CurrencyInfo('Bosnia and Herzegovina convertible mark', 'ba'),
  'BBD': CurrencyInfo('Barbadian dollar', 'bb'),
  'BDT': CurrencyInfo('Bangladeshi taka', 'bd'),
  'BGN': CurrencyInfo('Bulgarian lev', 'bg'),
  'BHD': CurrencyInfo('Bahraini dinar', 'bh'),
  'BIF': CurrencyInfo('Burundian franc', 'bi'),
  'BMD': CurrencyInfo('Bermudian dollar', 'bm'),
  'BND': CurrencyInfo('Brunei dollar', 'bn'),
  'BOB': CurrencyInfo('Bolivian boliviano', 'bo'),
  'BRL': CurrencyInfo('Brazilian real', 'br'),
  'BSD': CurrencyInfo('Bahamian dollar', 'bs'),
  'BTN': CurrencyInfo('Bhutanese ngultrum', 'bt'),
  'BWP': CurrencyInfo('Botswana pula', 'bw'),
  'BYN': CurrencyInfo('Belarusian ruble', 'by'),
  'BZD': CurrencyInfo('Belize dollar', 'bz'),
  'CAD': CurrencyInfo('Canadian dollar', 'ca'),
  'CDF': CurrencyInfo('Congolese franc', 'cd'),
  'CHF': CurrencyInfo('Swiss franc', 'ch'),
  'CLP': CurrencyInfo('Chilean peso', 'cl'),
  'CNY': CurrencyInfo('Chinese yuan', 'cn'),
  'COP': CurrencyInfo('Colombian peso', 'co'),
  'CRC': CurrencyInfo('Costa Rican colon', 'cr'),
  'CUP': CurrencyInfo('Cuban peso', 'cu'),
  'CVE': CurrencyInfo('Cape Verdean escudo', 'cv'),
  'CZK': CurrencyInfo('Czech koruna', 'cz'),
  'DJF': CurrencyInfo('Djiboutian franc', 'dj'),
  'DKK': CurrencyInfo('Danish krone', 'dk'),
  'DOP': CurrencyInfo('Dominican peso', 'do'),
  'DZD': CurrencyInfo('Algerian dinar', 'dz'),
  'EGP': CurrencyInfo('Egyptian pound', 'eg'),
  'ERN': CurrencyInfo('Eritrean nakfa', 'er'),
  'ETB': CurrencyInfo('Ethiopian birr', 'et'),
  'EUR': CurrencyInfo('Euro', 'eu'),
  'FJD': CurrencyInfo('Fijian dollar', 'fj'),
  'FKP': CurrencyInfo('Falkland Islands pound', 'fk'),
  'GBP': CurrencyInfo('British pound', 'gb'),
  'GEL': CurrencyInfo('Georgian lari', 'ge'),
  'GHS': CurrencyInfo('Ghanaian cedi', 'gh'),
  'GIP': CurrencyInfo('Gibraltar pound', 'gi'),
  'GMD': CurrencyInfo('Gambian dalasi', 'gm'),
  'GNF': CurrencyInfo('Guinean franc', 'gn'),
  'GTQ': CurrencyInfo('Guatemalan quetzal', 'gt'),
  'GYD': CurrencyInfo('Guyanese dollar', 'gy'),
  'HKD': CurrencyInfo('Hong Kong dollar', 'hk'),
  'HNL': CurrencyInfo('Honduran lempira', 'hn'),
  'HTG': CurrencyInfo('Haitian gourde', 'ht'),
  'HUF': CurrencyInfo('Hungarian forint', 'hu'),
  'IDR': CurrencyInfo('Indonesian rupiah', 'id'),
  'ILS': CurrencyInfo('Israeli new shekel', 'il'),
  'INR': CurrencyInfo('Indian rupee', 'in'),
  'IQD': CurrencyInfo('Iraqi dinar', 'iq'),
  'IRR': CurrencyInfo('Iranian rial', 'ir'),
  'ISK': CurrencyInfo('Icelandic krona', 'is'),
  'JMD': CurrencyInfo('Jamaican dollar', 'jm'),
  'JOD': CurrencyInfo('Jordanian dinar', 'jo'),
  'JPY': CurrencyInfo('Japanese yen', 'jp'),
  'KES': CurrencyInfo('Kenyan shilling', 'ke'),
  'KGS': CurrencyInfo('Kyrgyzstani som', 'kg'),
  'KHR': CurrencyInfo('Cambodian riel', 'kh'),
  'KMF': CurrencyInfo('Comorian franc', 'km'),
  'KRW': CurrencyInfo('South Korean won', 'kr'),
  'KWD': CurrencyInfo('Kuwaiti dinar', 'kw'),
  'KYD': CurrencyInfo('Cayman Islands dollar', 'ky'),
  'KZT': CurrencyInfo('Kazakhstani tenge', 'kz'),
  'LAK': CurrencyInfo('Lao kip', 'la'),
  'LBP': CurrencyInfo('Lebanese pound', 'lb'),
  'LKR': CurrencyInfo('Sri Lankan rupee', 'lk'),
  'LRD': CurrencyInfo('Liberian dollar', 'lr'),
  'LSL': CurrencyInfo('Lesotho loti', 'ls'),
  'LYD': CurrencyInfo('Libyan dinar', 'ly'),
  'MAD': CurrencyInfo('Moroccan dirham', 'ma'),
  'MDL': CurrencyInfo('Moldovan leu', 'md'),
  'MGA': CurrencyInfo('Malagasy ariary', 'mg'),
  'MKD': CurrencyInfo('Macedonian denar', 'mk'),
  'MMK': CurrencyInfo('Myanmar kyat', 'mm'),
  'MNT': CurrencyInfo('Mongolian tugrik', 'mn'),
  'MOP': CurrencyInfo('Macanese pataca', 'mo'),
  'MRU': CurrencyInfo('Mauritanian ouguiya', 'mr'),
  'MUR': CurrencyInfo('Mauritian rupee', 'mu'),
  'MVR': CurrencyInfo('Maldivian rufiyaa', 'mv'),
  'MWK': CurrencyInfo('Malawian kwacha', 'mw'),
  'MXN': CurrencyInfo('Mexican peso', 'mx'),
  'MYR': CurrencyInfo('Malaysian ringgit', 'my'),
  'MZN': CurrencyInfo('Mozambican metical', 'mz'),
  'NAD': CurrencyInfo('Namibian dollar', 'na'),
  'NGN': CurrencyInfo('Nigerian naira', 'ng'),
  'NIO': CurrencyInfo('Nicaraguan cordoba', 'ni'),
  'NOK': CurrencyInfo('Norwegian krone', 'no'),
  'NPR': CurrencyInfo('Nepalese rupee', 'np'),
  'NZD': CurrencyInfo('New Zealand dollar', 'nz'),
  'OMR': CurrencyInfo('Omani rial', 'om'),
  'PAB': CurrencyInfo('Panamanian balboa', 'pa'),
  'PEN': CurrencyInfo('Peruvian sol', 'pe'),
  'PGK': CurrencyInfo('Papua New Guinean kina', 'pg'),
  'PHP': CurrencyInfo('Philippine peso', 'ph'),
  'PKR': CurrencyInfo('Pakistani rupee', 'pk'),
  'PLN': CurrencyInfo('Polish zloty', 'pl'),
  'PYG': CurrencyInfo('Paraguayan guarani', 'py'),
  'QAR': CurrencyInfo('Qatari riyal', 'qa'),
  'RON': CurrencyInfo('Romanian leu', 'ro'),
  'RSD': CurrencyInfo('Serbian dinar', 'rs'),
  'RUB': CurrencyInfo('Russian ruble', 'ru'),
  'RWF': CurrencyInfo('Rwandan franc', 'rw'),
  'SAR': CurrencyInfo('Saudi riyal', 'sa'),
  'SBD': CurrencyInfo('Solomon Islands dollar', 'sb'),
  'SCR': CurrencyInfo('Seychellois rupee', 'sc'),
  'SDG': CurrencyInfo('Sudanese pound', 'sd'),
  'SEK': CurrencyInfo('Swedish krona', 'se'),
  'SGD': CurrencyInfo('Singapore dollar', 'sg'),
  'SHP': CurrencyInfo('Saint Helena pound', 'sh'),
  'SLE': CurrencyInfo('Sierra Leonean leone', 'sl'),
  'SOS': CurrencyInfo('Somali shilling', 'so'),
  'SRD': CurrencyInfo('Surinamese dollar', 'sr'),
  'SSP': CurrencyInfo('South Sudanese pound', 'ss'),
  'STN': CurrencyInfo('Sao Tome and Principe dobra', 'st'),
  'SYP': CurrencyInfo('Syrian pound', 'sy'),
  'SZL': CurrencyInfo('Swazi lilangeni', 'sz'),
  'THB': CurrencyInfo('Thai baht', 'th'),
  'TJS': CurrencyInfo('Tajikistani somoni', 'tj'),
  'TMT': CurrencyInfo('Turkmenistani manat', 'tm'),
  'TND': CurrencyInfo('Tunisian dinar', 'tn'),
  'TOP': CurrencyInfo('Tongan paanga', 'to'),
  'TRY': CurrencyInfo('Turkish lira', 'tr'),
  'TTD': CurrencyInfo('Trinidad and Tobago dollar', 'tt'),
  'TWD': CurrencyInfo('New Taiwan dollar', 'tw'),
  'TZS': CurrencyInfo('Tanzanian shilling', 'tz'),
  'UAH': CurrencyInfo('Ukrainian hryvnia', 'ua'),
  'UGX': CurrencyInfo('Ugandan shilling', 'ug'),
  'USD': CurrencyInfo('United States dollar', 'us'),
  'UYU': CurrencyInfo('Uruguayan peso', 'uy'),
  'UZS': CurrencyInfo('Uzbekistani som', 'uz'),
  'VES': CurrencyInfo('Venezuelan bolivar', 've'),
  'VND': CurrencyInfo('Vietnamese dong', 'vn'),
  'VUV': CurrencyInfo('Vanuatu vatu', 'vu'),
  'WST': CurrencyInfo('Samoan tala', 'ws'),
  'XAF': CurrencyInfo('Central African CFA franc', 'cm'),
  'XCD': CurrencyInfo('East Caribbean dollar', 'ag'),
  'XOF': CurrencyInfo('West African CFA franc', 'sn'),
  'XPF': CurrencyInfo('CFP franc', 'pf'),
  'YER': CurrencyInfo('Yemeni rial', 'ye'),
  'ZAR': CurrencyInfo('South African rand', 'za'),
  'ZMW': CurrencyInfo('Zambian kwacha', 'zm'),
  'ZWG': CurrencyInfo('Zimbabwe gold', 'zw'),
};

/// The ones people reach for first, shown above the rest.
const _popular = [
  'USD',
  'KES',
  'EUR',
  'GBP',
  'NGN',
  'GHS',
  'UGX',
  'TZS',
  'ZAR',
  'RWF',
  'INR',
  'CAD',
  'AUD',
  'AED',
];

String currencyName(String code) => currencyInfo[code]?.name ?? code;

/// A round flag for a country, or the letters of the code when the picture cannot load.
Widget flagFor(String? country, {String? code, double size = 40}) {
  final p = Look.p;
  final label = code ?? '?';
  final short = label.length > 3 ? label.substring(0, 3) : label;
  Widget letters() => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: p.fill, shape: BoxShape.circle),
        child: Text(short,
            style: TextStyle(
                fontSize: size * 0.27,
                fontWeight: FontWeight.w800,
                color: p.text)),
      );
  if (country == null || country.length != 2) return letters();
  return ClipOval(
    child: SizedBox(
      width: size,
      height: size,
      child: Image.network(
        'https://flagcdn.com/w80/${country.toLowerCase()}.png',
        fit: BoxFit.cover,
        errorBuilder: (c, e, s) => letters(),
        loadingBuilder: (c, child, progress) =>
            progress == null ? child : letters(),
      ),
    ),
  );
}

/// The flag that stands for a currency.
Widget currencyFlag(String code, {double size = 40}) =>
    flagFor(currencyInfo[code]?.country, code: code, size: size);

/// Picks a currency from the ones [available], with flags, names and a search box. Returns its code, or null if closed.
Future<String?> pickCurrency(BuildContext context,
    {required Iterable<String> available,
    String? current,
    String title = 'Choose a currency'}) {
  final codes = {...available}.toList();
  codes.sort((a, b) {
    final pa = _popular.indexOf(a);
    final pb = _popular.indexOf(b);
    if (pa >= 0 && pb >= 0) return pa.compareTo(pb);
    if (pa >= 0) return -1;
    if (pb >= 0) return 1;
    return a.compareTo(b);
  });
  return pickOne<String>(
      context,
      title,
      [
        for (final c in codes)
          PickOption<String>(c, c,
              subtitle: currencyName(c), leading: currencyFlag(c, size: 38)),
      ],
      selected: current,
      search: true,
      searchHint: 'Search by name or code');
}
