/// Turns technical failures into words anyone can act on. Ordinary messages pass through unchanged.
String friendly(String raw) {
  var text = raw.trim();
  final low = text.toLowerCase();
  bool has(List<String> words) => words.any(low.contains);
  final media = has(const ['getusermedia', 'mediadevices', 'media device', 'mediastream']);
  if (has(const ['requested device not found', 'notfounderror', 'devicesnotfound'])) {
    return 'No microphone or camera was found. Connect one, or check your device settings, then try again.';
  }
  if (has(const ['notallowederror', 'permission denied', 'permissiondenied']) && !has(const ['play()', "didn't interact"])) {
    return media || low.contains('permission')
        ? 'Brightforth is not allowed to use your microphone or camera. Allow it in your browser or device settings, then try again.'
        : 'That was blocked by your browser or device. Check its permissions and try again.';
  }
  if (has(const ['notreadableerror', 'trackstarterror', 'could not start audio source', 'could not start video source'])) {
    return 'Your microphone or camera is busy. Close other apps that are using it, then try again.';
  }
  if (has(const ['overconstrained'])) {
    return 'Your camera or microphone cannot do what was asked. Try a different one.';
  }
  if (media) return 'We could not use your microphone or camera. Check that one is connected and allowed.';
  if (has(const ['socketexception', 'connection refused', 'xmlhttprequest', 'clientexception', 'failed host lookup', 'websocketchannelexception', 'network is unreachable'])) {
    return 'We could not connect. Check your internet connection and try again.';
  }
  if (has(const ['timeoutexception', 'timed out after'])) {
    return 'That took too long. Check your connection and try again.';
  }
  if (has(const ['missingpluginexception', 'unimplementederror', 'unsupported operation'])) {
    return 'That is not available on this device.';
  }
  if (has(const ['media_element_error', 'mediaerror', 'notsupportederror', 'audioplayerexception', 'platformexception(video'])) {
    return 'This file cannot be played here. Download it to open it.';
  }
  if (has(const ['livekit', 'mediaconnectexception', 'connectexception', 'negotiationerror'])) {
    return 'The call could not connect. Check your connection and try again.';
  }
  // Anything that still reads like code is not for people.
  if (has(const [
    'typeerror', 'rangeerror', 'stateerror', 'nosuchmethod', 'null check operator',
    'is not a subtype', "instance of '", 'formatexception', 'platformexception',
    'bad state:', 'assertion failed', '\n#0', 'dioexception', 'java.', 'org.spring'
  ])) {
    return 'Something went wrong. Please try again.';
  }
  text = text.replaceFirst(RegExp(r'^(Exception|Error|Bad state):\s*'), '');
  return text;
}
