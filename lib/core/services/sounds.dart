import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:dio/dio.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import '../network/api.dart';
import 'tones.dart';

/// One person's sounds and chat look, as the messenger keeps them.
class SoundPrefs {
  SoundPrefs();
  String ringtone = 'classic',
      messageTone = 'pop',
      groupTone = 'drop',
      sentTone = 'tick',
      chatStyle = 'fresh';
  bool playInApp = true, playSent = true, wallpaper = true;
  int volume = 80;
  String waitingTone = 'pulse';
  bool popups = true;
  bool popupText = true;
  bool quiet = false;
  bool ringWhenQuiet = true;
  bool enterSends = true;
  bool clock24 = true;
  bool bigEmoji = true;
  bool swipeReply = true;
  bool confirmCall = false;
  bool startMuted = false;
  bool cameraOff = false;
  int quietFrom = 1320;
  int quietTo = 420;
  int textSize = 1;
  Map<String, String> chatTones = {};

  /// Uploaded sounds: id and name.
  List<(String, String)> own = [];

  factory SoundPrefs.from(Map<String, dynamic> m) {
    final p = SoundPrefs();
    String text(String k, String otherwise) =>
        (m[k] ?? '').toString().isEmpty ? otherwise : m[k].toString();
    p.ringtone = text('ringtone', p.ringtone);
    p.messageTone = text('messageTone', p.messageTone);
    p.groupTone = text('groupTone', p.groupTone);
    p.sentTone = text('sentTone', p.sentTone);
    p.chatStyle = text('chatStyle', p.chatStyle);
    p.playInApp = m['playInApp'] != false;
    p.playSent = m['playSent'] != false;
    p.wallpaper = m['wallpaper'] != false;
    p.volume = m['volume'] is num ? (m['volume'] as num).round() : p.volume;
    p.waitingTone = text('waitingTone', p.waitingTone);
    p.popups = m['popups'] is bool ? m['popups'] as bool : p.popups;
    p.popupText = m['popupText'] is bool ? m['popupText'] as bool : p.popupText;
    p.quiet = m['quiet'] is bool ? m['quiet'] as bool : p.quiet;
    p.ringWhenQuiet = m['ringWhenQuiet'] is bool ? m['ringWhenQuiet'] as bool : p.ringWhenQuiet;
    p.enterSends = m['enterSends'] is bool ? m['enterSends'] as bool : p.enterSends;
    p.clock24 = m['clock24'] is bool ? m['clock24'] as bool : p.clock24;
    p.bigEmoji = m['bigEmoji'] is bool ? m['bigEmoji'] as bool : p.bigEmoji;
    p.swipeReply = m['swipeReply'] is bool ? m['swipeReply'] as bool : p.swipeReply;
    p.confirmCall = m['confirmCall'] is bool ? m['confirmCall'] as bool : p.confirmCall;
    p.startMuted = m['startMuted'] is bool ? m['startMuted'] as bool : p.startMuted;
    p.cameraOff = m['cameraOff'] is bool ? m['cameraOff'] as bool : p.cameraOff;
    p.quietFrom = m['quietFrom'] is num ? (m['quietFrom'] as num).round() : p.quietFrom;
    p.quietTo = m['quietTo'] is num ? (m['quietTo'] as num).round() : p.quietTo;
    p.textSize = m['textSize'] is num ? (m['textSize'] as num).round() : p.textSize;
    final chats = m['chatTones'];
    if (chats is Map) {
      p.chatTones = {
        for (final e in chats.entries) e.key.toString(): e.value.toString()
      };
    }
    final tones = m['tones'];
    if (tones is List) {
      p.own = [
        for (final t in tones)
          if (t is Map) (t['id'].toString(), (t['name'] ?? 'My sound').toString())
      ];
    }
    return p;
  }

  Map<String, dynamic> toJson() => {
        'ringtone': ringtone,
        'messageTone': messageTone,
        'groupTone': groupTone,
        'sentTone': sentTone,
        'chatStyle': chatStyle,
        'playInApp': playInApp,
        'playSent': playSent,
        'wallpaper': wallpaper,
        'volume': volume,
        'waitingTone': waitingTone,
        'popups': popups,
        'popupText': popupText,
        'quiet': quiet,
        'ringWhenQuiet': ringWhenQuiet,
        'enterSends': enterSends,
        'clock24': clock24,
        'bigEmoji': bigEmoji,
        'swipeReply': swipeReply,
        'confirmCall': confirmCall,
        'startMuted': startMuted,
        'cameraOff': cameraOff,
        'quietFrom': quietFrom,
        'quietTo': quietTo,
        'textSize': textSize,
        'chatTones': chatTones,
      };

  /// True while quiet hours are on. They may run past midnight.
  bool quietAt(DateTime now) {
    if (!quiet || quietFrom == quietTo) return false;
    final m = now.hour * 60 + now.minute;
    return quietFrom < quietTo
        ? m >= quietFrom && m < quietTo
        : m >= quietFrom || m < quietTo;
  }

  String nameOf(String id) {
    if (id == 'none') return 'Silent';
    for (final (own_, name) in own) {
      if (own_ == id) return name;
    }
    return builtInTone(id)?.name ?? 'Standard';
  }
}

/// Plays every ringtone and notification sound, and keeps the choices.
/// A sound that cannot be played is skipped quietly: it must never get in the way of a call or a message.
class Sounds {
  static const _base = '$messenger/sounds';
  static final ValueNotifier<SoundPrefs> prefs =
      ValueNotifier<SoundPrefs>(SoundPrefs());

  static AudioPlayer? _loop, _once;
  static int _loopTurn = 0;
  static final Map<String, Uint8List> _own = {};
  static final Map<String, String> _files = {};

  static void _take(dynamic res) =>
      prefs.value = SoundPrefs.from(Map<String, dynamic>.from(res as Map));

  static Future<void> load() async {
    // Another person may have signed in on this device.
    prefs.value = SoundPrefs();
    _own.clear();
    _files.clear();
    try {
      _take(await Api.get(_base));
    } catch (_) {}
  }

  static Future<void> save(void Function(SoundPrefs) change) async {
    final next = SoundPrefs.from({
      ...prefs.value.toJson(),
      'tones': [
        for (final (id, name) in prefs.value.own) {'id': id, 'name': name}
      ],
    });
    change(next);
    prefs.value = next;
    _take(await Api.put(_base, next.toJson()));
  }

  /// Lets the person choose an audio file from this device and keeps it. Returns false when nothing was chosen.
  static Future<bool> upload() async {
    final file = await openFile(acceptedTypeGroups: const [
      XTypeGroup(
          label: 'Audio',
          extensions: ['mp3', 'wav', 'ogg', 'm4a', 'flac', 'webm'])
    ]);
    if (file == null) return false;
    final bytes = await file.readAsBytes();
    if (bytes.length > 3 * 1024 * 1024) {
      throw Exception('Choose a sound of up to 3 MB');
    }
    _take(await Api.post('$_base/tones',
        FormData.fromMap({
          'file': MultipartFile.fromBytes(bytes, filename: file.name),
        })));
    return true;
  }

  /// The conversation on screen, which needs no pop-up.
  static String? openChat;

  /// Everything back to standard. Uploaded sounds are kept.
  static Future<void> reset() async =>
      _take(await Api.put(_base, SoundPrefs().toJson()));

  static Future<void> remove(String id) async =>
      _take(await Api.delete('$_base/tones/$id'));

  static Future<Source?> _source(String id) async {
    if (id == 'none') return null;
    final Uint8List bytes;
    var type = 'audio/wav';
    if (id.startsWith('own-')) {
      final held = _own[id] ??=
          Uint8List.fromList(await Api.bytes('$_base/tones/$id'));
      bytes = held;
      type = _kind(held);
    } else {
      bytes = toneWav(builtInTone(id) ?? builtInTones.first);
    }
    if (kIsWeb) return BytesSource(bytes, mimeType: type);
    // Desktop and phone players are steadiest with a real file.
    var path = _files[id];
    if (path == null) {
      final dir = await getTemporaryDirectory();
      path = '${dir.path}/brightforth-tone-$id.${type.split('/').last}';
      await XFile.fromData(bytes, mimeType: type).saveTo(path);
      _files[id] = path;
    }
    return DeviceFileSource(path);
  }

  static String _kind(Uint8List b) {
    String at(int from) =>
        b.length < from + 4 ? '' : String.fromCharCodes(b, from, from + 4);
    if (at(0) == 'RIFF') return 'audio/wav';
    if (at(0) == 'OggS') return 'audio/ogg';
    if (at(0) == 'fLaC') return 'audio/flac';
    if (at(4) == 'ftyp') return 'audio/mp4';
    if (b.isNotEmpty && b[0] == 0x1a) return 'audio/webm';
    return 'audio/mpeg';
  }

  /// Plays a sound once.
  static Future<void> play(String id) async {
    try {
      final source = await _source(id);
      final player = _once ??= AudioPlayer();
      await player.stop();
      if (source == null) return;
      await player.setReleaseMode(ReleaseMode.stop);
      await player.play(source, volume: prefs.value.volume / 100);
    } catch (e) {
      debugPrint('sound not played: $e');
    }
  }

  static Future<void> _repeat(String id, double volume) async {
    final turn = ++_loopTurn;
    try {
      final source = await _source(id);
      final player = _loop ??= AudioPlayer();
      await player.stop();
      if (source == null || turn != _loopTurn) return;
      await player.setReleaseMode(ReleaseMode.loop);
      await player.play(source, volume: volume);
      // Stopped while it was starting.
      if (turn != _loopTurn) await player.stop();
    } catch (e) {
      debugPrint('sound not played: $e');
    }
  }

  static Future<void> startRinging() async {
    final p = prefs.value;
    if (p.quietAt(DateTime.now()) && !p.ringWhenQuiet) return;
    await _repeat(p.ringtone, p.volume / 100);
  }

  /// What the caller hears while waiting for an answer.
  static Future<void> startWaiting() =>
      _repeat(prefs.value.waitingTone, prefs.value.volume / 250);

  static Future<void> stopRinging() async {
    _loopTurn++;
    try {
      await _loop?.stop();
    } catch (_) {}
  }

  static void message(String chatId, {required bool group}) {
    final p = prefs.value;
    if (!p.playInApp || p.quietAt(DateTime.now())) return;
    unawaited(play(p.chatTones[chatId] ?? (group ? p.groupTone : p.messageTone)));
  }

  static void sent() {
    final p = prefs.value;
    if (p.playInApp && p.playSent) unawaited(play(p.sentTone));
  }
}
