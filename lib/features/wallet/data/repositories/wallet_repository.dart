import '../../../../core/network/api.dart';

/// API access for this feature. Screens and widgets call this and never build URLs themselves.
class WalletRepository {
  static Future<dynamic> getPrivacyExport() =>
      Api.get('$wallet/privacy/export');

  static Future<dynamic> getAdminWithdrawals() =>
      Api.get('$wallet/admin/withdrawals');

  static Future<dynamic> postAdminWithdrawalsPaid(
          Object? withdrawalId, Object? body,
          {String? key}) =>
      Api.post('$wallet/admin/withdrawals/$withdrawalId/paid', body, key: key);

  static Future<dynamic> postAdminWithdrawalsFailed(
          Object? withdrawalId, Object? body, {String? key}) =>
      Api.post('$wallet/admin/withdrawals/$withdrawalId/failed', body,
          key: key);

  static Future<dynamic> getWallet() => Api.get('$wallet/wallet');

  static Future<dynamic> postDepositsMpesa(Object? body, {String? key}) =>
      Api.post('$wallet/wallet/deposits/mpesa', body, key: key);

  static Future<dynamic> getDepositsById(Object? depositId) =>
      Api.get('$wallet/wallet/deposits/$depositId');

  static Future<dynamic> postWithdrawals(Object? body, {String? key}) =>
      Api.post('$wallet/wallet/withdrawals', body, key: key);

  static Future<dynamic> postDevTopup(Object? body, {String? key}) =>
      Api.post('$wallet/wallet/dev/topup', body, key: key);
}
