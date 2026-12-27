import '../../../../core/network/api.dart';

/// API access for this feature. Screens and widgets call this and never build URLs themselves.
class WalletRepository {
  /// The wallet wraps its answers as {success, message, data}. This returns the data.
  static dynamic _data(dynamic r) =>
      r is Map && r.containsKey('data') ? r['data'] : r;

  static Map<String, dynamic> _map(dynamic r) =>
      Map<String, dynamic>.from(_data(r) as Map);

  static List<dynamic> _list(dynamic r) => (_data(r) as List?) ?? [];

  static Future<List<dynamic>> getCryptoCoins() async =>
      _list(await Api.get('$wallet/wallet/crypto/coins'));

  static Future<dynamic> getPrivacyExport() =>
      Api.get('$wallet/privacy/export');

  static Future<Map<String, dynamic>> getWallet() async =>
      _map(await Api.get('$wallet/wallet'));

  static Future<Map<String, dynamic>> putMpesaPhone(String phone) async => _map(
      await Api.put('$wallet/wallet/mpesa-phone', {'mpesaPhoneNumber': phone}));

  static Future<Map<String, dynamic>> putPaypalEmail(String email) async =>
      _map(
          await Api.put('$wallet/wallet/paypal-email', {'paypalEmail': email}));

  static Future<Map<String, dynamic>> postDeposit(Object? body) async =>
      _map(await Api.post('$wallet/wallet/deposit', body));

  static Future<Map<String, dynamic>> postWithdrawal(Object? body,
          {String? key}) async =>
      _map(await Api.post('$wallet/disbursements', body, key: key));

  static Future<Map<String, dynamic>> postTransfer(Object? body,
          {String? key}) async =>
      _map(await Api.post('$wallet/wallet/transfer', body, key: key));

  static Future<Map<String, dynamic>> getProviders() async =>
      _map(await Api.get('$wallet/wallet/providers'));

  static Future<Map<String, dynamic>> getStripeConnectAccount() async =>
      _map(await Api.get('$wallet/wallet/stripe/connect/account'));

  static Future<Map<String, dynamic>> postStripeConnectRefresh() async =>
      _map(await Api.post('$wallet/wallet/stripe/connect/refresh', {}));

  static Future<Map<String, dynamic>> postStripeConnectLink() async =>
      _map(await Api.post('$wallet/wallet/stripe/connect/link', {}));

  static Future<Map<String, dynamic>> getCardMode() async =>
      _map(await Api.get('$wallet/wallet/stripe/card-setup/mode'));

  static Future<List<dynamic>> getCards() async =>
      _list(await Api.get('$wallet/wallet/stripe/cards'));

  static Future<Map<String, dynamic>> postCardCheckout() async =>
      _map(await Api.post('$wallet/wallet/stripe/card-setup/checkout', {}));

  static Future<Map<String, dynamic>> getCardCheckout(String id) async =>
      _map(await Api.get('$wallet/wallet/stripe/card-setup/checkout/$id'));

  static Future<Map<String, dynamic>> postTestCard(String key) async =>
      _map(await Api.post(
          '$wallet/wallet/stripe/card-setup/simulate', {'card': key}));

  static Future<Map<String, dynamic>> getHistoryPage(
      Map<String, String> query) async {
    final q = Uri(queryParameters: query).query;
    return _map(await Api.get('$wallet/transactions/search?$q'));
  }

  static Future<Map<String, dynamic>> getReceipt(String id) async =>
      _map(await Api.get('$wallet/transactions/$id'));

  static Future<Map<String, dynamic>> getStatementExport(
          String from, String to) async =>
      _map(await Api.get('$wallet/wallet/statement/export?from=$from&to=$to'));

  static Future<Map<String, dynamic>> postQuote(
          Map<String, dynamic> body) async =>
      _map(await Api.post('$wallet/wallet/quote', body));

  static Future<Map<String, dynamic>> getRates() async =>
      _map(await Api.get('$wallet/wallet/rates'));

  static Future<Map<String, dynamic>> putFreeze() async =>
      _map(await Api.put('$wallet/wallet/freeze', {}));

  static Future<Map<String, dynamic>> putPreferredCurrency(String code) async =>
      _map(await Api.put(
          '$wallet/wallet/preferred-currency', {'currency': code}));

  static Future<List<dynamic>> getPayees() async =>
      _list(await Api.get('$wallet/wallet/payees'));

  static Future<Map<String, dynamic>> postPayee(
          Map<String, dynamic> body) async =>
      _map(await Api.post('$wallet/wallet/payees', body));

  static Future<void> deletePayee(String id) async {
    await Api.delete('$wallet/wallet/payees/$id');
  }

  static Future<Map<String, dynamic>> getRequests() async =>
      _map(await Api.get('$wallet/wallet/requests'));

  static Future<Map<String, dynamic>> postRequest(
          Map<String, dynamic> body) async =>
      _map(await Api.post('$wallet/wallet/requests', body));

  static Future<Map<String, dynamic>> getPublicRequest(String code) async =>
      _map(await Api.get(
          '$wallet/wallet/requests/public/${Uri.encodeComponent(code)}'));

  static Future<Map<String, dynamic>> postPayRequest(String code) async =>
      _map(await Api.post(
          '$wallet/wallet/requests/${Uri.encodeComponent(code)}/pay', {}));

  static Future<Map<String, dynamic>> postDeclineRequest(String id) async =>
      _map(await Api.post('$wallet/wallet/requests/$id/decline', {}));

  static Future<Map<String, dynamic>> postCancelRequest(String id) async =>
      _map(await Api.post('$wallet/wallet/requests/$id/cancel', {}));

  static Future<List<dynamic>> getTopups() async =>
      _list(await Api.get('$wallet/wallet/topups'));

  static Future<Map<String, dynamic>> postTopup(
          Map<String, dynamic> body) async =>
      _map(await Api.post('$wallet/wallet/topups', body));

  static Future<Map<String, dynamic>> pauseTopup(String id) async =>
      _map(await Api.post('$wallet/wallet/topups/$id/pause', {}));

  static Future<Map<String, dynamic>> resumeTopup(String id) async =>
      _map(await Api.post('$wallet/wallet/topups/$id/resume', {}));

  static Future<void> deleteTopup(String id) async {
    await Api.delete('$wallet/wallet/topups/$id');
  }

  static Future<Map<String, dynamic>> getLimits() async =>
      _map(await Api.get('$wallet/wallet/limits'));

  /// A null amount removes the person's own limit.
  static Future<Map<String, dynamic>> postLimit(num? dailyUsd) async =>
      _map(await Api.post('$wallet/wallet/limits', {'dailyUsd': dailyUsd}));

  static Future<Map<String, dynamic>> getNotifications() async =>
      _map(await Api.get('$wallet/wallet/notifications'));

  static Future<int> getUnread() async =>
      ((_map(await Api.get('$wallet/wallet/notifications/unread'))['unread']
                  as num?) ??
              0)
          .toInt();

  static Future<void> postNotificationRead(String id) async {
    await Api.post('$wallet/wallet/notifications/$id/read', {});
  }

  static Future<void> postNotificationsReadAll() async {
    await Api.post('$wallet/wallet/notifications/read-all', {});
  }

  static Future<void> putDefaultCard(String id) async {
    await Api.put('$wallet/wallet/stripe/cards/$id/default');
  }

  static Future<void> deleteCard(String id) async {
    await Api.delete('$wallet/wallet/stripe/cards/$id');
  }

  static Future<Map<String, dynamic>> postReconcileDeposit(Object? id) async =>
      _map(await Api.post('$wallet/wallet/reconcile/deposit/$id', {}));

  static Future<Map<String, dynamic>> postCancelDeposit(Object? id) async =>
      _map(await Api.post('$wallet/wallet/reconcile/deposit/$id/cancel', {}));

  static Future<Map<String, dynamic>> postReconcileWithdrawal(
          Object? id) async =>
      _map(await Api.post('$wallet/wallet/reconcile/withdrawal/$id', {}));

  static Future<List<dynamic>> getDeposits() async =>
      _list(await Api.get('$wallet/deposits/history'));

  static Future<List<dynamic>> getWithdrawals() async =>
      _list(await Api.get('$wallet/disbursements/history'));

  static Future<List<dynamic>> getTransfers() async =>
      _list(await Api.get('$wallet/wallet/transfer/history'));

  static Future<List<dynamic>> getPending() async =>
      _list(await Api.get('$wallet/admin/reconciliation/pending'));

  static Future<Map<String, dynamic>> getFinanceSummary() async =>
      _map(await Api.get('$wallet/admin/finance/reports/summary'));

  static Future<dynamic> postApproveDeposit(Object? id) =>
      Api.post('$wallet/admin/reconciliation/deposits/$id/approve', {});

  static Future<dynamic> postRejectDeposit(Object? id, String reason) => Api.post(
      '$wallet/admin/reconciliation/deposits/$id/reject?reason=${Uri.encodeQueryComponent(reason)}',
      {});

  static Future<dynamic> postApproveWithdrawal(Object? id) =>
      Api.post('$wallet/admin/reconciliation/disbursements/$id/approve', {});

  static Future<dynamic> postRejectWithdrawal(Object? id, String reason) =>
      Api.post(
          '$wallet/admin/reconciliation/disbursements/$id/reject?reason=${Uri.encodeQueryComponent(reason)}',
          {});

  static Future<List<dynamic>> getAlerts() async =>
      _list(await Api.get('$wallet/admin/wallet/alerts'));

  static Future<List<dynamic>> getGatewayBalances() async =>
      _list(await Api.get('$wallet/admin/gateway-balances/saved'));

  /// Asks every provider now. M-Pesa answers later, and its real balance is saved when it arrives.
  static Future<List<dynamic>> getAllGatewayBalances() async =>
      _list(await Api.get('$wallet/admin/gateway-balances'));

  /// Asks the provider now. M-Pesa answers later, so its message says so.
  static Future<Map<String, dynamic>> getGatewayBalance(
          String provider) async =>
      _map(await Api.get(
          '$wallet/admin/gateway-balances/${provider.toLowerCase()}'));

  static Future<
      List<
          dynamic>> searchWallets(String query) async => _list(await Api.get(
      '$wallet/admin/wallet/wallets/search?query=${Uri.encodeQueryComponent(query)}'));

  /// Every wallet, a page of 200 at a time, so a screen can list them all and narrow the list as someone types.
  static Future<List<dynamic>> getAllWallets() async {
    final out = <dynamic>[];
    for (var page = 0; page < 25; page++) {
      final r =
          _map(await Api.get('$wallet/admin/wallet/wallets?page=$page&size=200'));
      out.addAll((r['content'] as List?) ?? const []);
      final pages = ((r['page'] as Map?)?['totalPages'] as num?)?.toInt() ?? 1;
      if (page + 1 >= pages) break;
    }
    return out;
  }

  static Future<dynamic> putWalletFrozen(Object? userId, bool frozen) => Api.put(
      '$wallet/admin/wallet/wallets/$userId/${frozen ? 'freeze' : 'unfreeze'}',
      {});

  static Future<List<dynamic>> getAdjustmentRequests(String status) async =>
      _list(await Api.get(
          '$wallet/admin/wallet/adjustment-requests?status=$status'));

  static Future<Map<String, dynamic>> postAdjustmentRequest(
          Object? body) async =>
      _map(await Api.post('$wallet/admin/wallet/adjustment-requests', body));

  static Future<dynamic> postAdjustmentApproval(Object? id) =>
      Api.post('$wallet/admin/wallet/adjustment-requests/$id/approve', {});

  static Future<dynamic> postAdjustmentRejection(Object? id, String note) =>
      Api.post('$wallet/admin/wallet/adjustment-requests/$id/reject',
          {'note': note});

  static Future<List<dynamic>> getProviderStats(int days) async =>
      _list(await Api.get('$wallet/admin/finance/provider-stats?days=$days'));

  /// The last ledger check, or null when none has run since the service started.
  static Future<Map<String, dynamic>?> getLedgerCheck() async {
    final d = _data(await Api.get('$wallet/admin/finance/ledger-check'));
    return d is Map && d.containsKey('checkedAt')
        ? Map<String, dynamic>.from(d)
        : null;
  }

  static Future<Map<String, dynamic>> postLedgerCheckRun() async =>
      _map(await Api.post('$wallet/admin/finance/ledger-check/run', {}));

  static Future<dynamic> postCreditorPayout(Object? campaignId, Object? body) =>
      Api.post('$wallet/admin/creditor-payouts/$campaignId', body);

  static Future<Map<String, dynamic>> postCreateWallet() async =>
      _map(await Api.post('$wallet/wallet/create', {}));

  static Future<Map<String, dynamic>> putUnfreeze() async =>
      _map(await Api.put('$wallet/wallet/unfreeze', {}));

  static Future<Map<String, dynamic>> putPochiPhone(String phone) async => _map(
      await Api.put('$wallet/wallet/pochi-phone', {'pochiPhoneNumber': phone}));

  static Future<Map<String, dynamic>> deleteMpesaPhone() async =>
      _map(await Api.delete('$wallet/wallet/mpesa-phone'));

  static Future<Map<String, dynamic>> deletePochiPhone() async =>
      _map(await Api.delete('$wallet/wallet/pochi-phone'));

  /// Looks up who a phone number is registered to. A number that cannot be checked comes back as {found: false, message}.
  static Future<Map<String, dynamic>> postPhoneOwner(
      String phone, String expectedName) async {
    final r = await Api.post('$wallet/wallet/phone-owner/check', {
      'phoneNumber': phone,
      if (expectedName.trim().isNotEmpty) 'expectedName': expectedName.trim(),
    });
    final d = _data(r);
    if (d is Map) return Map<String, dynamic>.from(d);
    return {
      'found': false,
      'message': (r is Map ? r['message'] : null) ??
          'This number could not be checked',
    };
  }

  static Future<Map<String, dynamic>> postPaypalLink() async =>
      _map(await Api.post('$wallet/wallet/paypal/link', {}));

  static Future<void> postPaypalLinkConfirm(String setupTokenId) async {
    await Api.post(
        '$wallet/wallet/paypal/link/confirm', {'setupTokenId': setupTokenId});
  }

  static Future<Map<String, dynamic>> putPaypalDisconnect() async =>
      _map(await Api.put('$wallet/wallet/paypal/disconnect', {}));

  static Future<Map<String, dynamic>> deleteStripeConnect() async =>
      _map(await Api.delete('$wallet/wallet/stripe/connect/link'));

  static Future<Map<String, dynamic>> postPochiWithdrawal(Object? body,
          {String? key}) async =>
      _map(await Api.post('$wallet/disbursements/b2pochi', body, key: key));

  /// Looks up which business a till or paybill belongs to. An answer that cannot be read comes back as {found: false, message}.
  static Future<Map<String, dynamic>> postOrgOwner(
      String kind, String number) async {
    final r = await Api.post(
        '$wallet/wallet/org-owner/check', {'kind': kind, 'number': number});
    final d = _data(r);
    if (d is Map) return Map<String, dynamic>.from(d);
    return {
      'found': false,
      'message': (r is Map ? r['message'] : null) ??
          'This number could not be checked',
    };
  }

  static Future<Map<String, dynamic>> postBusinessWithdrawal(Object? body,
          {String? key}) async =>
      _map(await Api.post('$wallet/disbursements/b2b', body, key: key));

  /// For each person found in a search: whether they have a wallet that can receive money, and their email with the middle hidden.
  static Future<List<dynamic>> postPeopleResolve(List<String> ids) async =>
      _list(await Api.post('$wallet/wallet/people/resolve', {'userIds': ids}));
}
