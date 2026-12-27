import 'dart:math';
import 'dart:typed_data';

/// One built-in sound. The sound is worked out from its notes when it is played, so no sound files ship with the app.
class Tone {
  const Tone(this.id, this.name, this.notes,
      {this.voice = 'bell', this.gap = 0.0, this.short = false});
  final String id, name, voice;

  /// (frequency in hertz, seconds). A frequency of 0 is a rest.
  final List<(double, double)> notes;

  /// Silence at the end, which matters when a ringtone repeats.
  final double gap;

  /// Meant for messages rather than calls.
  final bool short;
}

const _c5 = 523.25, _d5 = 587.33, _e5 = 659.25, _g5 = 783.99, _a5 = 880.0;
const _b5 = 987.77, _c6 = 1046.5, _e6 = 1318.5, _g6 = 1568.0, _a4 = 440.0;
const _g4 = 392.0, _e4 = 329.63;

const builtInTones = <Tone>[
  Tone('classic', 'Classic ring', [(_a5, .08), (_e5, .08), (_a5, .08), (_e5, .08), (_a5, .08), (_e5, .08), (0, .2), (_a5, .08), (_e5, .08), (_a5, .08), (_e5, .08), (_a5, .08), (_e5, .08)], voice: 'phone', gap: 1.4),
  Tone('morning', 'Morning', [(_c5, .18), (_e5, .18), (_g5, .18), (_c6, .36), (_g5, .18), (_c6, .48)], gap: .9),
  Tone('marimba', 'Wooden bars', [(_e5, .13), (_g5, .13), (_b5, .13), (_e6, .26), (0, .13), (_b5, .13), (_g5, .26)], voice: 'wood', gap: .9),
  Tone('harp', 'Harp', [(_c5, .11), (_d5, .11), (_e5, .11), (_g5, .11), (_a5, .11), (_c6, .11), (_e6, .5)], voice: 'pluck', gap: 1.0),
  Tone('pulse', 'Pulse', [(_g5, .12), (0, .08), (_g5, .12), (0, .08), (_c6, .3)], voice: 'soft', gap: 1.1),
  Tone('lantern', 'Lantern', [(_a4, .3), (_c5, .3), (_e5, .3), (_a5, .6)], voice: 'soft', gap: 1.0),
  Tone('skylark', 'Skylark', [(_c6, .07), (_e6, .07), (_c6, .07), (_e6, .07), (_g6, .2), (0, .15), (_e6, .07), (_g6, .25)], voice: 'soft', gap: 1.1),
  Tone('chime', 'Door chime', [(_e5, .45), (_c5, .8)], gap: 1.2),
  Tone('retro', 'Retro', [(_c5, .09), (_g5, .09), (_c6, .09), (_g5, .09), (_c5, .09), (_g5, .09), (_c6, .18)], voice: 'square', gap: 1.0),
  Tone('drums', 'Talking drum', [(_g4, .16), (_e4, .16), (_g4, .1), (_g4, .1), (_c5, .25), (0, .12), (_e4, .3)], voice: 'wood', gap: .9),
  Tone('pop', 'Pop', [(_e6, .09)], voice: 'wood', short: true),
  Tone('drop', 'Water drop', [(_c6, .06), (_g6, .12)], voice: 'soft', short: true),
  Tone('ding', 'Ding', [(_a5, .55)], short: true),
  Tone('spark', 'Spark', [(_g5, .07), (_c6, .07), (_e6, .2)], voice: 'pluck', short: true),
  Tone('tick', 'Tick', [(_b5, .045)], voice: 'wood', short: true),
];

Tone? builtInTone(String id) {
  for (final t in builtInTones) {
    if (t.id == id) return t;
  }
  return null;
}

const _rate = 22050;
final Map<String, Uint8List> _made = {};

/// The tone as a WAV file held in memory.
Uint8List toneWav(Tone tone) => _made.putIfAbsent(tone.id, () {
      final out = <double>[];
      for (final (hz, seconds) in tone.notes) {
        final n = (seconds * _rate).round();
        for (var i = 0; i < n; i++) {
          final t = i / _rate;
          out.add(hz == 0 ? 0 : _sample(tone.voice, hz, t, i / n));
        }
      }
      out.addAll(List.filled((tone.gap * _rate).round(), 0));
      return _wav(out);
    });

double _sample(String voice, double hz, double t, double part) {
  final w = 2 * pi * hz * t;
  // A short rise and fall at the ends of each note keeps it from clicking.
  final edge = min(1.0, t / .006) * min(1.0, (1 - part) / .12);
  final v = switch (voice) {
    'wood' => (sin(w) + .35 * sin(w * 3.9) * exp(-t * 40)) * exp(-t * 14),
    'pluck' => (sin(w) + .5 * sin(2 * w) + .25 * sin(3 * w)) / 1.6 * exp(-t * 7),
    'soft' => sin(w) * exp(-t * 2.2),
    'square' => (sin(w) >= 0 ? .45 : -.45) * exp(-t * 3),
    'phone' => (sin(w) + sin(w * 1.25)) / 2,
    _ => (sin(w) + .4 * sin(2.01 * w) + .15 * sin(3.02 * w)) / 1.4 * exp(-t * 3.5),
  };
  return v * edge * .8;
}

Uint8List _wav(List<double> samples) {
  final data = ByteData(44 + samples.length * 2);
  void text(int at, String s) {
    for (var i = 0; i < s.length; i++) {
      data.setUint8(at + i, s.codeUnitAt(i));
    }
  }

  text(0, 'RIFF');
  data.setUint32(4, 36 + samples.length * 2, Endian.little);
  text(8, 'WAVE');
  text(12, 'fmt ');
  data.setUint32(16, 16, Endian.little);
  data.setUint16(20, 1, Endian.little);
  data.setUint16(22, 1, Endian.little);
  data.setUint32(24, _rate, Endian.little);
  data.setUint32(28, _rate * 2, Endian.little);
  data.setUint16(32, 2, Endian.little);
  data.setUint16(34, 16, Endian.little);
  text(36, 'data');
  data.setUint32(40, samples.length * 2, Endian.little);
  for (var i = 0; i < samples.length; i++) {
    data.setInt16(44 + i * 2, (samples[i].clamp(-1.0, 1.0) * 32767).round(), Endian.little);
  }
  return data.buffer.asUint8List();
}
