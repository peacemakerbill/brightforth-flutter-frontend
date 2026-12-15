import 'dart:math';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

const host = String.fromEnvironment('HOST', defaultValue: 'localhost');
const auth = 'http://$host:9101/api/v1';
const social = 'http://$host:9102/api/v1';
const messenger = 'http://$host:9103/api/v1';
const funding = 'http://$host:9104/api/v1';
const wallet = 'http://$host:9105/api/v1';
const ai = 'http://$host:9106/api/v1';
const chatSocket = 'ws://$host:9103/ws/chat';

class Api {
  static final _dio = Dio(BaseOptions(
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 60)));
  static const _store = FlutterSecureStorage();
  static String? token;
  static Map<String, dynamic> user = {};

  static Future<bool> restore() async {
    token = await _store.read(key: 'token');
    if (token == null) return false;
    try {
      user = Map<String, dynamic>.from(await get('$auth/auth/me'));
      return true;
    } catch (_) {
      await logout();
      return false;
    }
  }

  static Future<void> signIn(String path, Map<String, dynamic> body) async {
    final res = await post('$auth/auth/$path', body);
    token = res['token'] as String;
    user = Map<String, dynamic>.from(res['user']);
    await _store.write(key: 'token', value: token);
  }

  static Future<void> logout() async {
    token = null;
    user = {};
    await _store.delete(key: 'token');
  }

  static Options _opts([String? key]) => Options(headers: {
        if (token != null) 'Authorization': 'Bearer $token',
        if (key != null) 'Idempotency-Key': key,
      });

  static Future<dynamic> get(String url) async =>
      (await _dio.get(url, options: _opts())).data;
  static Future<dynamic> post(String url, Object? body, {String? key}) async =>
      (await _dio.post(url, data: body, options: _opts(key))).data;
  static Future<dynamic> put(String url, [Object? body]) async =>
      (await _dio.put(url, data: body, options: _opts())).data;
  static Future<dynamic> delete(String url) async =>
      (await _dio.delete(url, options: _opts())).data;

  static String newKey() {
    final r = Random.secure();
    return List.generate(32, (_) => r.nextInt(16).toRadixString(16)).join();
  }

  static String message(Object e) {
    if (e is DioException) {
      final d = e.response?.data;
      if (d is Map && d['message'] != null) return d['message'].toString();
      if (e.response == null)
        return 'Cannot reach the server. Is that service running?';
      return 'Request failed (${e.response?.statusCode})';
    }
    return e.toString();
  }
}

/// KES cents to a display string.
String kes(num cents) => 'KES ${(cents / 100).toStringAsFixed(2)}';
int cents(String shillings) =>
    ((double.tryParse(shillings) ?? 0) * 100).round();
