/// The web app never uses this: the provider sends the page straight back to it.
class BrowserReturn {
  static Future<BrowserReturn> open({bool appLink = false}) =>
      throw UnsupportedError('Not used on the web');

  String get address => '';

  Future<Map<String, String>?> wait(
          {Duration limit = const Duration(minutes: 10)}) async =>
      null;

  Future<void> close() async {}
}
