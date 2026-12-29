import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';

/// Plays one long track at a time.
abstract class SoundDeck {
  Future<void> load(Uint8List wav);
  Future<void> play({double from = 0});
  Future<void> pause();
  Future<void> dispose();

  /// What makes the noise; tests put their own.
  static SoundDeck Function() create = _DeviceDeck.new;
}

class _DeviceDeck implements SoundDeck {
  // The recap is a film: it uses the media volume, over lowered music.
  static final _context = AudioContext(
    android: const AudioContextAndroid(audioFocus: AndroidAudioFocus.gainTransientMayDuck),
  );

  final _player = AudioPlayer();
  bool _moved = false; // already played since it was loaded

  @override
  Future<void> load(Uint8List wav) async {
    _moved = false;
    await _player.setAudioContext(_context);
    await _player.setReleaseMode(ReleaseMode.stop);
    await _player.setSource(BytesSource(wav, mimeType: 'audio/wav'));
  }

  @override
  Future<void> play({double from = 0}) async {
    // The player answers once it has moved. Should that answer get lost, a
    // sound slightly off is better than none.
    if (_moved || from > .06) {
      await _player
          .seek(Duration(microseconds: (from * 1e6).round()))
          .timeout(const Duration(milliseconds: 500), onTimeout: () {});
    }
    _moved = true;
    await _player.resume();
  }

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> dispose() => _player.dispose();
}
