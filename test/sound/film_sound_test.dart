import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:tlio/sound/film_sound.dart';
import 'package:tlio/sound/sound_output.dart';

import '../../test_screens/harness.dart' show SilentDeck;

void main() {
  late double clock;
  setUp(() {
    SilentDeck.all.clear();
    SoundDeck.create = SilentDeck.new;
    clock = 0;
  });

  // Scene n has a track of n + 1 bytes.
  FilmSound film({Future<Uint8List?> Function(int)? trackOf}) => FilmSound(
        trackOf: trackOf ?? (i) async => Uint8List(i + 1),
        clock: () => clock,
        sceneCount: 4,
      );
  Future<void> rest() => Future<void>.delayed(const Duration(milliseconds: 5));
  List<int> playing() => [for (final d in SilentDeck.all) if (d.playing) d.loaded - 1];

  test('plays a scene and gets the next one ready', () async {
    final sound = film();
    await sound.start(0);
    await rest();
    expect(playing(), [0]);
    expect(SilentDeck.all.map((d) => d.loaded - 1), containsAll([0, 1]));
    await sound.start(1);
    await rest();
    expect(playing(), [1]);
  });

  test('skipping quickly leaves only the last one playing', () async {
    final sound = film(trackOf: (i) async {
      await Future<void>.delayed(const Duration(milliseconds: 2));
      return Uint8List(i + 1);
    });
    unawaited(sound.start(0));
    unawaited(sound.start(1));
    unawaited(sound.start(2));
    await sound.start(3);
    await rest();
    expect(playing(), [3]);
  });

  test('a scene that took time to load joins the picture where it is', () async {
    final ready = Completer<void>();
    final sound = film(trackOf: (i) async {
      await ready.future;
      return Uint8List(i + 1);
    });
    final started = sound.start(0);
    clock = .8;
    ready.complete();
    await started;
    expect(SilentDeck.all.firstWhere((d) => d.playing).from, .8);
  });

  test('pausing while it loads keeps it quiet, and resuming picks it up', () async {
    final sound = film();
    unawaited(sound.start(0));
    sound.pause();
    await rest();
    expect(playing(), isEmpty);
    clock = 2;
    await sound.start(0);
    expect(playing(), [0]);
    expect(SilentDeck.all.firstWhere((d) => d.playing).from, 2);
  });

  test('a track that fails does not stop the others', () async {
    final sound = film(trackOf: (i) async => i == 1 ? throw StateError('no') : Uint8List(i + 1));
    await sound.start(0);
    await rest();
    await sound.start(1);
    await rest();
    expect(playing(), isEmpty);
    await sound.start(2);
    expect(playing(), [2]);
  });
}
