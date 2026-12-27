import '../services/push.dart';
import 'changes.dart';
import 'background.dart';
import 'chunked.dart';
import 'dart:convert';
import 'dart:math';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

// Values come from config/env/*.json through --dart-define-from-file.
// A missing key falls back to the local service on HOST.
const host = String.fromEnvironment('HOST', defaultValue: 'localhost');
const authUrl =
    String.fromEnvironment('AUTH_URL', defaultValue: 'http://$host:9101');
const socialUrl =
    String.fromEnvironment('SOCIAL_URL', defaultValue: 'http://$host:9102');
const messengerUrl =
    String.fromEnvironment('MESSENGER_URL', defaultValue: 'http://$host:9103');
const fundingUrl =
    String.fromEnvironment('FUNDING_URL', defaultValue: 'http://$host:9104');
const walletUrl =
    String.fromEnvironment('WALLET_URL', defaultValue: 'http://$host:9105');
const aiUrl =
    String.fromEnvironment('AI_URL', defaultValue: 'http://$host:9106');
const hakikishaUrl = String.fromEnvironment('HAKIKISHA_URL',
    defaultValue: 'http://$host:9110');
const auth = '$authUrl/api/v1';
const social = '$socialUrl/api/v1';
const messenger = '$messengerUrl/api/v1';
const funding = '$fundingUrl/api/v1';
const wallet = '$walletUrl/api/v1';
const ai = '$aiUrl/api/v1';
const hakikisha = '$hakikishaUrl/api/v1';

class Api {
  static final Dio _dio = Dio(BaseOptions(
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 60)))
    ..interceptors.add(InterceptorsWrapper(onRequest: (request, handler) async {
      try {
        askForBackground(request, social);
        await splitUpload(_dio, request, const [social, messenger], newKey);
        handler.next(request);
      } on DioException catch (e) {
        handler.reject(e, true);
      } catch (e) {
        handler.reject(DioException(requestOptions: request, error: e), true);
      }
    }, onResponse: (res, handler) async {
      try {
        final done = await awaitJob(_dio, res, social, freshToken);
        // Anything changed from this app shows on every screen straight away.
        noteChange(done.requestOptions.method, done.requestOptions.path);
        handler.next(done);
      } on DioException catch (e) {
        handler.reject(e, true);
      } catch (e) {
        handler.reject(
            DioException(requestOptions: res.requestOptions, error: e), true);
      }
    }));
  static const _store = FlutterSecureStorage();
  static String? token;
  static String? _refreshToken;
  static Future<void>? _refreshing;
  static Map<String, dynamic> user = {};

  /// Set for the duration of one retried request after the user re-enters their password.
  static String? confirmToken;

  /// Called when the session has ended and the user must sign in again.
  static void Function()? onSessionEnded;

  static Future<bool> restore() async {
    token = await _store.read(key: 'token');
    _refreshToken = await _store.read(key: 'refreshToken');
    if (token == null || _refreshToken == null) {
      await _clear();
      return false;
    }
    try {
      user = Map<String, dynamic>.from(await get('$auth/auth/me'));
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> adopt(dynamic res) async {
    token = res['token'] as String;
    _refreshToken = res['refreshToken'] as String;
    user = Map<String, dynamic>.from(res['user']);
    await _store.write(key: 'token', value: token);
    await _store.write(key: 'refreshToken', value: _refreshToken);
    _openWallet();
  }

  static bool _walletOpened = false;

  /// Opens the person's wallet the first time they sign in, so nobody has to ask for one. Staff accounts hold no wallet.
  static void _openWallet() {
    if (_walletOpened || const ['ADMIN', 'FINANCE'].contains(user['role'])) {
      return;
    }
    _walletOpened = true;
    get('$wallet/wallet').then((_) {}, onError: (_) {
      _walletOpened = false;
    });
  }

  static Future<void> signIn(String path, Map<String, dynamic> body) async {
    final res = await _dio.post('$auth/auth/$path', data: body);
    await adopt(res.data);
  }

  /// Gets new tokens and a fresh copy of the user, for example after a role or security change.
  static Future<void> renew() => _refresh();

  static Future<void> _clear() async {
    token = null;
    _refreshToken = null;
    user = {};
    _walletOpened = false;
    await _store.delete(key: 'token');
    await _store.delete(key: 'refreshToken');
  }

  static Future<void> logout() async {
    await stopPush();
    final refresh = _refreshToken;
    await _clear();
    if (refresh == null) return;
    try {
      await _dio.post('$auth/auth/logout', data: {'refreshToken': refresh});
    } catch (_) {
      // Signed out locally either way.
    }
  }

  static bool _expiring(String jwt) {
    try {
      final body = jsonDecode(utf8
          .decode(base64Url.decode(base64Url.normalize(jwt.split('.')[1]))));
      final exp = (body['exp'] as num).toInt();
      return exp - DateTime.now().millisecondsSinceEpoch ~/ 1000 < 60;
    } catch (_) {
      return true;
    }
  }

  /// A token that is good for at least another minute, refreshing it first if needed.
  static Future<String?> freshToken() async {
    final t = token;
    if (t == null || !_expiring(t)) return t;
    _refreshing ??= _refresh().whenComplete(() => _refreshing = null);
    await _refreshing;
    return token;
  }

  static Future<void> _refresh() async {
    for (var tries = 0; tries < 3; tries++) {
      try {
        final res = await _dio
            .post('$auth/auth/refresh', data: {'refreshToken': _refreshToken});
        await adopt(res.data);
        return;
      } on DioException catch (e) {
        final code = e.response?.statusCode;
        if (code == 409) {
          // Another tab refreshed a moment ago. Pick up what it stored.
          await Future<void>.delayed(const Duration(seconds: 1));
          token = await _store.read(key: 'token');
          _refreshToken = await _store.read(key: 'refreshToken');
          if (token != null && !_expiring(token!)) return;
          continue;
        }
        if (code == 401) {
          await _clear();
          onSessionEnded?.call();
        }
        rethrow;
      }
    }
  }

  static Future<Options> _opts([String? key]) async {
    final t = await freshToken();
    return Options(headers: {
      if (t != null) 'Authorization': 'Bearer $t',
      if (key != null) 'Idempotency-Key': key,
      if (confirmToken != null) 'X-Confirm-Token': confirmToken,
    });
  }

  static Future<dynamic> get(String url) async =>
      (await _dio.get(url, options: await _opts())).data;
  static Future<dynamic> post(String url, Object? body, {String? key}) async =>
      (await _dio.post(url, data: body, options: await _opts(key))).data;
  /// For answers that take a while to prepare, such as the assistant's.
  static Future<dynamic> postSlow(String url, Object? body) async =>
      (await _dio.post(url,
              data: body,
              options: (await _opts())
                  .copyWith(receiveTimeout: const Duration(minutes: 5))))
          .data;
  static Future<dynamic> put(String url, [Object? body]) async =>
      (await _dio.put(url, data: body, options: await _opts())).data;
  static Future<dynamic> delete(String url) async =>
      (await _dio.delete(url, options: await _opts())).data;

  static Future<List<int>> bytes(String url) async =>
      (await _dio.get<List<int>>(url,
              options:
                  (await _opts()).copyWith(responseType: ResponseType.bytes)))
          .data!;

  /// Posts JSON and returns the bytes the service answers with.
  static Future<List<int>> postBytes(String url, Object? body) async =>
      (await _dio.post<List<int>>(url,
              data: body,
              options: (await _opts()).copyWith(
                  responseType: ResponseType.bytes,
                  receiveTimeout: const Duration(minutes: 16))))
          .data!;

  static Future<void> unregisterPush(String device) async {
    await _dio.delete('$auth/auth/security/push',
        data: {'token': device}, options: await _opts());
  }

  static Future<String> upload(String url, List<int> bytes) async =>
      (await uploadJson(url, bytes))['ref'] as String;

  /// Sends the bytes as the request body and returns what the service answers.
  static Future<dynamic> uploadJson(String url, List<int> bytes) async {
    final t = await freshToken();
    final res = await _dio.post(url,
        data: Stream.fromIterable([bytes]),
        options: Options(contentType: 'application/octet-stream', headers: {
          'Authorization': 'Bearer $t',
          Headers.contentLengthHeader: bytes.length,
        }));
    return res.data;
  }

  /// For endpoints that are called while signed out.
  static Future<dynamic> postPublic(String url, Object? body) async =>
      (await _dio.post(url, data: body)).data;

  static String newKey() {
    final r = Random.secure();
    return List.generate(32, (_) => r.nextInt(16).toRadixString(16)).join();
  }

  /// What the last failed call looked like, so a message can say whether it was a refusal, a typo or no connection.
  static String? lastText;
  static int? lastStatus;

  static String message(Object e) {
    final text = _say(e);
    lastText = text;
    lastStatus = e is DioException ? e.response?.statusCode : null;
    return text;
  }

  static String _say(Object e) {
    if (e is DioException) {
      final code = e.response?.statusCode;
      final d = e.response?.data;
      final sent = d is Map && d['message'] != null
          ? d['message'].toString().trim()
          : '';
      const bare = {
        '',
        'not found',
        'forbidden',
        'bad request',
        'unauthorized',
        'conflict',
        'internal server error',
        'no message available',
      };
      if (!bare.contains(sent.toLowerCase())) return sent;
      switch (e.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.sendTimeout:
        case DioExceptionType.receiveTimeout:
          return 'The server took too long to answer. Check your connection and try again.';
        case DioExceptionType.connectionError:
          return 'Cannot reach the server. Check your internet connection, and that the Brightforth services are running.';
        case DioExceptionType.cancel:
          return 'That was cancelled.';
        default:
          break;
      }
      if (code == null) {
        return 'Cannot reach the server. Check your internet connection, and that the Brightforth services are running.';
      }
      return switch (code) {
        400 =>
          'Something in that request was not right. Check what you entered and try again.',
        401 => 'Your session has ended. Please sign in again.',
        403 => 'You do not have permission to do that.',
        404 =>
          'That could not be found. It may have been removed, or the server has not been updated yet.',
        408 => 'The server took too long to answer. Try again.',
        409 =>
          'That clashes with something that already exists or has just changed. Refresh and try again.',
        413 => 'That file is too big. Choose a smaller one.',
        415 => 'That kind of file is not supported.',
        422 =>
          'Some of what you entered cannot be accepted. Check it and try again.',
        429 => 'Too many tries in a short time. Wait a minute and try again.',
        502 ||
        503 ||
        504 =>
          'The service is starting up or is not available. Try again in a moment.',
        >= 500 =>
          'The server had a problem. Try again in a moment, and tell support if it keeps happening.',
        _ => 'Something went wrong (code $code). Please try again.',
      };
    }
    return e.toString();
  }
}

/// Funding amounts travel as whole cents of a dollar. This shows them as dollars.
String money(num cents) => usd(cents / 100);

/// A dollar amount, as the wallet reports it.
String usd(num dollars) => 'USD ${dollars.toStringAsFixed(2)}';
int cents(String dollars) => ((double.tryParse(dollars) ?? 0) * 100).round();
