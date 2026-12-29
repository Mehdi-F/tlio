import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:tlio/sound/soundtrack.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every sound is there, and can be read', () async {
    for (final noise in Noise.values) {
      final data = readWav(await rootBundle.load('assets/sounds/${noise.name}.wav'));
      expect(data.length, greaterThan(1000), reason: noise.name);
      expect(data.any((v) => v.abs() > .01), isTrue, reason: noise.name);
    }
  });

  test('each sound comes when it should', () async {
    final wav = await soundtrack(2, [cue(1, Noise.stamp)]);
    final data = readWav(ByteData.sublistView(wav));
    expect(data.length, 2 * soundRate);
    expect(data.take(soundRate - 1).every((v) => v == 0), isTrue);
    expect(data.skip(soundRate).take(800).any((v) => v.abs() > .1), isTrue);
  });

  test('loud moments are rounded off, not cut', () async {
    final wav = await soundtrack(1, [for (var i = 0; i < 12; i++) cue(.2, Noise.boom)]);
    final data = readWav(ByteData.sublistView(wav));
    expect(data.every((v) => v.abs() < .99), isTrue);
  });
}
