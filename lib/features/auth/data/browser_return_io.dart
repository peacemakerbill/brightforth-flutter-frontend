import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Listens on this device only, for the one address the browser is sent to when a provider sign-in ends.
/// Nothing is typed, and the result cannot reach any other device.
class BrowserReturn {
  BrowserReturn._(this._server, this._appLink);

  final HttpServer _server;
  final bool _appLink;

  static Future<BrowserReturn> open({bool appLink = false}) async =>
      BrowserReturn._(
          await HttpServer.bind(InternetAddress.loopbackIPv4, 0), appLink);

  String get address => 'http://127.0.0.1:${_server.port}/social';

  /// The ticket or the error the browser brought back. Null when it was cancelled or took too long.
  Future<Map<String, String>?> wait(
      {Duration limit = const Duration(minutes: 10)}) async {
    final timer = Timer(limit, close);
    try {
      await for (final request in _server) {
        final query = request.uri.queryParameters;
        final ours = request.uri.path == '/social' &&
            (query['bf_ticket'] != null || query['bf_error'] != null);
        final response = request.response;
        response.statusCode = ours ? HttpStatus.ok : HttpStatus.notFound;
        if (ours) {
          response.headers
            ..contentType = ContentType.html
            ..set('Cache-Control', 'no-store');
          response.write(_page(query['bf_error']));
        }
        await response.close();
        if (ours) return query;
      }
      return null;
    } finally {
      timer.cancel();
      await close();
    }
  }

  Future<void> close() async {
    await _server.close();
  }

  String _page(String? error) {
    final title = error == null ? 'You are signed in' : 'Sign-in did not finish';
    final text = error == null
        ? 'You can close this tab and go back to BrightSist.'
        : const HtmlEscape().convert(error);
    final button = _appLink
        ? '<a href="brightsist://login">Back to BrightSist</a>'
        : '';
    return '<!doctype html><html lang="en"><meta charset="utf-8">'
        '<meta name="viewport" content="width=device-width,initial-scale=1">'
        '<title>BrightSist</title><style>'
        'body{margin:0;background:#101014;color:#fff;text-align:center;'
        'font:16px/1.55 -apple-system,BlinkMacSystemFont,"Segoe UI",Roboto,Helvetica,Arial,sans-serif}'
        'main{max-width:420px;margin:18vh auto 0;padding:0 24px}'
        'h1{font-size:26px;margin:0 0 10px}p{color:#B9B9C2;margin:0 0 28px}'
        'a{display:inline-block;background:#FF5A36;color:#fff;text-decoration:none;'
        'font-weight:600;padding:12px 28px;border-radius:999px}'
        '</style><main><h1>$title</h1><p>$text</p>$button</main></html>';
  }
}
