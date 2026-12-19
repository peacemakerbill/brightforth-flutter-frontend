import 'api.dart';

/// One place found by the address search. An address from Google arrives in two steps, so its lines are empty until they are asked for.
class PlaceHit {
  const PlaceHit(
      {required this.id,
      required this.title,
      this.subtitle = '',
      this.address1,
      this.address2,
      this.city,
      this.region,
      this.postalCode,
      this.country});

  factory PlaceHit.fromJson(Map<String, dynamic> j) {
    String? s(String k) {
      final v = (j[k] ?? '').toString().trim();
      return v.isEmpty ? null : v;
    }

    return PlaceHit(
        id: s('id') ?? '',
        title: s('title') ?? s('address1') ?? '',
        subtitle: s('subtitle') ?? '',
        address1: s('address1'),
        address2: s('address2'),
        city: s('city'),
        region: s('region'),
        postalCode: s('postalCode'),
        country: s('country'));
  }

  final String id, title, subtitle;
  final String? address1, address2, city, region, postalCode, country;

  /// True once the address lines are known.
  bool get complete => address1 != null;
}

class PlaceResults {
  const PlaceResults(this.hits, this.attribution);
  final List<PlaceHit> hits;
  final String attribution;
}

/// Address search, through the auth service so that no map key is ever kept in the app.
class PlacesRepository {
  static Future<PlaceResults> search(String q, String country,
      {String? session}) async {
    final r = await Api.get('$auth/places/search'
        '?q=${Uri.encodeQueryComponent(q)}'
        '&country=${Uri.encodeQueryComponent(country)}'
        '${session == null ? '' : '&session=${Uri.encodeQueryComponent(session)}'}');
    final map = r is Map ? r : const {};
    return PlaceResults([
      for (final i in (map['items'] is List ? map['items'] as List : const []))
        if (i is Map) PlaceHit.fromJson(Map<String, dynamic>.from(i)),
    ], (map['attribution'] ?? '').toString());
  }

  static Future<PlaceHit> details(String id, {String? session}) async {
    final r = await Api.get('$auth/places/details'
        '?id=${Uri.encodeQueryComponent(id)}'
        '${session == null ? '' : '&session=${Uri.encodeQueryComponent(session)}'}');
    return PlaceHit.fromJson(Map<String, dynamic>.from(r as Map));
  }
}
