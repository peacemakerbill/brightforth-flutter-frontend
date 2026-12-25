import '../../../../core/network/api.dart';

/// Finance reports, records, exchange rates and settings from the wallet service. It wraps its answers as {success, message, data}.
class FinanceRepository {
  static dynamic _data(dynamic r) =>
      r is Map && r.containsKey('data') ? r['data'] : r;

  static Map<String, dynamic> _map(dynamic r) =>
      Map<String, dynamic>.from((_data(r) as Map?) ?? {});

  static List<dynamic> _list(dynamic r) => (_data(r) as List?) ?? [];

  static String _query(Map<String, String?> q) {
    final parts = [
      for (final e in q.entries)
        if ((e.value ?? '').isNotEmpty)
          '${e.key}=${Uri.encodeQueryComponent(e.value!)}'
    ];
    return parts.isEmpty ? '' : '?${parts.join('&')}';
  }

  static Future<Map<String, dynamic>> getSummary() async =>
      _map(await Api.get('$wallet/admin/finance/reports/summary'));

  static Future<Map<String, dynamic>> getDaily(String isoDay) async =>
      _map(await Api.get('$wallet/admin/finance/reports/daily?date=$isoDay'));

  static Future<Map<String, dynamic>> getBalances({int top = 8}) async =>
      _map(await Api.get(
          '$wallet/admin/finance/reports/balance-overview?topN=$top'));

  /// One page of deposits, disbursements, transfers, payments or the company ledger. Newest first.
  static Future<Map<String, dynamic>> getRecords(String kind,
          {Map<String, String?> filters = const {},
          int page = 0,
          int size = 20}) async =>
      _map(await Api.get(
          '$wallet/admin/finance/$kind${_query({...filters, 'page': '$page', 'size': '$size', 'sort': 'createdAt,desc'})}'));

  static Future<Map<String, dynamic>> getMpesaOperations(
          {Map<String, String?> filters = const {},
          int page = 0,
          int size = 20}) async =>
      _map(await Api.get(
          '$wallet/admin/reconciliation/mpesa-operations${_query({...filters, 'page': '$page', 'size': '$size', 'sort': 'createdAt,desc'})}'));

  static Future<dynamic> postCompleteReversal(Object? id) => Api.post(
      '$wallet/admin/reconciliation/mpesa-operations/$id/approve-reversal', {});

  static Future<dynamic> postRejectReversal(Object? id, String reason) =>
      Api.post(
          '$wallet/admin/reconciliation/mpesa-operations/$id/reject-reversal?reason=${Uri.encodeQueryComponent(reason)}',
          {});

  static Future<dynamic> postCloseOperation(Object? id, String note) =>
      Api.post(
          '$wallet/admin/reconciliation/mpesa-operations/$id/close${_query({'note': note})}',
          {});

  static Future<List<dynamic>> getRates() async =>
      _list(await Api.get('$wallet/admin/exchange-rates'));

  static Future<List<dynamic>> postFetchRates(String base) async => _list(
      await Api.post(
          '$wallet/admin/exchange-rates/fetch?base=${Uri.encodeQueryComponent(base)}',
          {}));

  static Future<Map<String, dynamic>> getSettings() async =>
      _map(await Api.get('$wallet/admin/finance/settings'));

  static Future<Map<String, dynamic>> putSetting(
          String key, String value) async =>
      _map(await Api.put(
          '$wallet/admin/finance/settings/${Uri.encodeComponent(key)}',
          {'value': value}));

  static Future<Map<String, dynamic>> deleteSetting(String key) async =>
      _map(await Api.delete(
          '$wallet/admin/finance/settings/${Uri.encodeComponent(key)}'));
}
