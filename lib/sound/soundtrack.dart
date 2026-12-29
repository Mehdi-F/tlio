import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

/// The sounds are 16-bit mono at this rate (tool/sounds).
const soundRate = 32000;

/// The recap's sounds, one file each in assets/sounds.
enum Noise { stamp, book, note, air, boom, slam, card, slide, pat, purr, creak }

/// A sound at some point of a scene. [tone] retunes it, in semitones.
typedef Cue = ({double at, Noise noise, double gain, double tone});

Cue cue(double at, Noise noise, {double gain = 1, double tone = 0}) =>
    (at: at, noise: noise, gain: gain, tone: tone);

/// A note by its MIDI number (69 is A, 440 Hz).
Cue note(double at, int midi, {double gain = 1}) =>
    (at: at, noise: Noise.note, gain: gain, tone: midi - _recordedNote);
const _recordedNote = 64.0;

/// A scene's sound, as a .wav file: each cue where the picture needs it.
Future<Uint8List> soundtrack(double seconds, List<Cue> cues) async {
  final samples = {
    for (final noise in {for (final c in cues) c.noise})
      noise.index: readWav(await rootBundle.load('assets/sounds/${noise.name}.wav')),
  };
  return compute(_mix, (
    seconds: seconds,
    samples: samples,
    cues: [for (final c in cues) (at: c.at, noise: c.noise.index, gain: c.gain, tone: c.tone)],
  ));
}

typedef _Score = ({
  double seconds,
  Map<int, Float32List> samples,
  List<({double at, int noise, double gain, double tone})> cues,
});

Uint8List _mix(_Score score) {
  final mix = Float32List((score.seconds * soundRate).ceil());
  for (final c in score.cues) {
    final data = score.samples[c.noise]!, step = pow(2, c.tone / 12).toDouble();
    var from = 0.0;
    for (var i = max(0, (c.at * soundRate).round()); i < mix.length; i++, from += step) {
      final k = from.floor();
      if (k + 1 >= data.length) break;
      final f = from - k;
      mix[i] += (data[k] * (1 - f) + data[k + 1] * f) * c.gain;
    }
  }
  return writeWav(mix);
}

/// Reads a 16-bit mono .wav.
@visibleForTesting
Float32List readWav(ByteData wav) {
  var at = 12;
  while (at + 8 <= wav.lengthInBytes) {
    final size = wav.getUint32(at + 4, Endian.little);
    // "data"
    if (wav.getUint32(at) == 0x64617461) {
      final start = at + 8, count = min(size, wav.lengthInBytes - start) ~/ 2;
      final data = Float32List(count);
      for (var i = 0; i < count; i++) {
        data[i] = wav.getInt16(start + i * 2, Endian.little) / 32768;
      }
      return data;
    }
    at += 8 + size + (size & 1);
  }
  throw const FormatException('No data in this .wav');
}

/// As a .wav file. Loud moments are rounded off rather than cut.
@visibleForTesting
Uint8List writeWav(Float32List mix) {
  final n = mix.length, out = ByteData(44 + n * 2);
  void tag(int at, String text) {
    for (var i = 0; i < 4; i++) {
      out.setUint8(at + i, text.codeUnitAt(i));
    }
  }

  tag(0, 'RIFF');
  out.setUint32(4, 36 + n * 2, Endian.little);
  tag(8, 'WAVE');
  tag(12, 'fmt ');
  out
    ..setUint32(16, 16, Endian.little)
    ..setUint16(20, 1, Endian.little)
    ..setUint16(22, 1, Endian.little)
    ..setUint32(24, soundRate, Endian.little)
    ..setUint32(28, soundRate * 2, Endian.little)
    ..setUint16(32, 2, Endian.little)
    ..setUint16(34, 16, Endian.little);
  tag(36, 'data');
  out.setUint32(40, n * 2, Endian.little);
  // The last instants fade, so nothing clicks.
  final fade = soundRate ~/ 10;
  for (var i = 0; i < n; i++) {
    final v = mix[i], loud = v.abs(), end = min(1.0, (n - 1 - i) / fade);
    // Untouched up to .6, then closer and closer to 1 without reaching it.
    final level = loud <= .6 ? loud : .6 + .4 * (1 - exp(-(loud - .6) / .4));
    out.setInt16(44 + i * 2, (level * v.sign * end * 32000).round(), Endian.little);
  }
  return out.buffer.asUint8List();
}
