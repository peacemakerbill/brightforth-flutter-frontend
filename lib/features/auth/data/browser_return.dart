// Waiting for the browser to hand a sign-in back needs a small local server, which only exists outside the web.
export 'browser_return_stub.dart'
    if (dart.library.io) 'browser_return_io.dart';
