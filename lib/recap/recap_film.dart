import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show Ticker;
import 'package:flutter/services.dart' show LogicalKeyboardKey, SystemUiOverlayStyle;

import '../l10n/localization_context.dart';
import '../sound/film_sound.dart';
import '../sound/soundtrack.dart';
import '../theme/app_theme.dart';
import 'recap_story.dart';
import 'scene.dart';
import 'scenes/bookcase_scene.dart';
import 'scenes/card_drawer_scene.dart';
import 'scenes/closing_scene.dart';
import 'scenes/loan_card_scene.dart';
import 'scenes/manga_page_scene.dart';
import 'scenes/pile_scene.dart';
import 'scenes/thick_book_scene.dart';
import 'stage.dart';

/// The scenes there is something to put in, ready to be drawn.
Future<List<RecapScene>> scenesOf(RecapStory story) async {
  final scenes = <RecapScene>[
    LoanCardScene(story),
    BookcaseScene(story),
    PileScene(story),
    if (story.thickest != null) ThickBookScene(story),
    if (story.topSeries != null) MangaPageScene(story),
    CardDrawerScene(story),
    ClosingScene(story),
  ];
  await Future.wait([for (final scene in scenes) scene.prepare()]);
  return scenes;
}

/// The yearly recap, played like a short film: it moves on by itself, a tap
/// on the right skips ahead, one on the left goes back.
class RecapFilm extends StatefulWidget {
  final List<RecapScene> scenes;
  final VoidCallback onClose;

  const RecapFilm({super.key, required this.scenes, required this.onClose});

  @override
  State<RecapFilm> createState() => RecapFilmState();
}

class RecapFilmState extends State<RecapFilm> with SingleTickerProviderStateMixin {
  final _time = ValueNotifier<double>(0);
  late final Ticker _ticker = createTicker(_tick);
  Duration _lastTick = Duration.zero;
  int _index = 0;
  bool _playing = true;
  bool? _still; // the system asks for reduced motion
  FilmSound? _sound;
  bool _hidden = false;
  late final AppLifecycleListener _lifecycle;

  /// Stays off for the next time, until the app is closed.
  static bool _soundOn = true;

  List<RecapScene> get _scenes => widget.scenes;
  bool get _last => _index == _scenes.length - 1;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onHide: () => _setHidden(true), onShow: () => _setHidden(false));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.disableAnimationsOf(context);
    if (still == _still) return;
    _still = still;
    if (still) _playing = false;
    _go(_index);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _sound?.dispose();
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  void _tick(Duration elapsed) {
    // A long gap means the app was in the background: carry on from there.
    // A short one is a slow frame, which the sound didn't wait for.
    final dt = math.min(.25, (elapsed - _lastTick).inMicroseconds / 1e6);
    _lastTick = elapsed;
    final next = _time.value + dt;
    // The last scene stays, and keeps moving.
    if (next < _scenes[_index].duration || _last) {
      _time.value = next;
    } else {
      _go(_index + 1);
    }
  }

  bool get _running => _playing && !_hidden && _still != true;

  /// Plays the current scene's sound from where the picture is.
  Future<void>? _startSound() {
    if (!_soundOn || !_running || _time.value >= _scenes[_index].duration) return null;
    final sound = _sound ??= FilmSound(
      trackOf: (i) => soundtrack(_scenes[i].duration, _scenes[i].cues),
      clock: () => _time.value,
      sceneCount: _scenes.length,
    );
    return sound.start(_index);
  }

  void _toggleSound() {
    setState(() => _soundOn = !_soundOn);
    _soundOn ? _startSound() : _sound?.pause();
  }

  void _setHidden(bool hidden) {
    if (hidden == _hidden) return;
    _hidden = hidden;
    hidden ? _sound?.pause() : _startSound();
    _updateTicker();
  }

  void _updateTicker() {
    final run = _running;
    if (run && !_ticker.isActive) {
      _lastTick = Duration.zero;
      _ticker.start();
    } else if (!run && _ticker.isActive) {
      _ticker.stop();
    }
  }

  void _go(int index) {
    final target = index.clamp(0, _scenes.length - 1);
    // Reduced motion: every scene is shown finished.
    _time.value = _still == true ? _scenes[target].duration : 0;
    if (target != _index) setState(() => _index = target);
    final sound = _startSound();
    if (target > 0 || sound == null) {
      if (sound == null) _sound?.pause();
      _updateTicker();
      return;
    }
    // The first stamps have to be heard on time: the picture waits for the
    // sound to be ready, but not for long.
    _ticker.stop();
    sound.timeout(const Duration(milliseconds: 600), onTimeout: () {}).whenComplete(() {
      if (mounted) _updateTicker();
    });
  }

  void _next() {
    if (!_last) _go(_index + 1);
  }

  void _previous() => _go(_still != true && _time.value > 1.5 ? _index : _index - 1);

  void _togglePlay() {
    setState(() => _playing = !_playing);
    _playing ? _startSound() : _sound?.pause();
    _updateTicker();
  }

  void _replay() {
    setState(() => _playing = _still != true);
    _go(0);
  }

  /// Shows a scene as it is after [seconds]; for the pictures of the screens.
  @visibleForTesting
  void showAt(int index, double seconds) {
    _ticker.stop();
    setState(() {
      _playing = false;
      _index = index;
    });
    _time.value = seconds;
  }

  @override
  Widget build(BuildContext context) {
    final scene = _scenes[_index], insets = MediaQuery.paddingOf(context);
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowRight): _next,
        const SingleActivator(LogicalKeyboardKey.arrowLeft): _previous,
        const SingleActivator(LogicalKeyboardKey.space): _togglePlay,
        const SingleActivator(LogicalKeyboardKey.keyM): _toggleSound,
        const SingleActivator(LogicalKeyboardKey.escape): widget.onClose,
      },
      child: Focus(
        autofocus: true,
        child: AnnotatedRegion<SystemUiOverlayStyle>(
          value: scene.ink.computeLuminance() < .3 ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light,
          child: Stack(
            children: [
              Positioned.fill(
                child: Semantics(
                  liveRegion: true,
                  label: scene.says,
                  child: RepaintBoundary(
                    child: CustomPaint(painter: ScenePainter(time: _time, scene: scene, insets: insets)),
                  ),
                ),
              ),
              Positioned.fill(
                child: Row(
                  children: [
                    Expanded(child: _tapZone('recap.previous', _previous)),
                    Expanded(flex: 2, child: _tapZone('recap.next', _next)),
                  ],
                ),
              ),
              Positioned(top: 8 + insets.top, left: 12, right: 12, child: _progress(scene.ink)),
              Positioned(top: 14 + insets.top, right: 4, child: _buttons(scene.ink)),
              if (_last)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 22 + insets.bottom,
                  child: Center(
                    child: FilledButton(
                      onPressed: _replay,
                      style: FilledButton.styleFrom(
                        backgroundColor: paper,
                        foregroundColor: const Color(0xFF17352C),
                        minimumSize: const Size(140, 50),
                        textStyle: displayStyle(21, height: 1),
                      ),
                      child: Text(context.tr('recap.replay')),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buttons(Color ink) {
    Widget button(IconData icon, String name, VoidCallback onPressed) => IconButton(
          icon: Icon(icon, color: ink),
          tooltip: context.tr('recap.$name'),
          onPressed: onPressed,
        );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_still != true)
          button(_soundOn ? Icons.volume_up : Icons.volume_off, _soundOn ? 'soundOff' : 'soundOn', _toggleSound),
        if (_still != true && !_last)
          button(_playing ? Icons.pause : Icons.play_arrow, _playing ? 'pause' : 'play', _togglePlay),
        button(Icons.close, 'close', widget.onClose),
      ],
    );
  }

  Widget _tapZone(String name, VoidCallback onTap) => Semantics(
        button: true,
        label: context.tr(name),
        child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: const SizedBox.expand()),
      );

  Widget _progress(Color ink) => SizedBox(
        height: 3,
        child: CustomPaint(
          painter: _ProgressPainter(
            time: _time,
            index: _index,
            durations: [for (final s in _scenes) s.duration],
            ink: ink,
          ),
          child: const SizedBox.expand(),
        ),
      );
}

class ScenePainter extends CustomPainter {
  final ValueNotifier<double> time;
  final RecapScene scene;
  final EdgeInsets insets;

  ScenePainter({required this.time, required this.scene, required this.insets}) : super(repaint: time);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate(0, insets.top);
    scene.paint(
      Stage(canvas, Size(size.width, size.height - insets.vertical), top: insets.top, bottom: insets.bottom),
      time.value,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(ScenePainter old) => old.scene != scene || old.insets != insets;
}

/// One bar a scene, as on a story.
class _ProgressPainter extends CustomPainter {
  final ValueNotifier<double> time;
  final int index;
  final List<double> durations;
  final Color ink;

  _ProgressPainter({required this.time, required this.index, required this.durations, required this.ink})
      : super(repaint: time);

  @override
  void paint(Canvas canvas, Size size) {
    const gap = 4.0;
    final width = (size.width - gap * (durations.length - 1)) / durations.length;
    void bar(int i, double width, Color color) => canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(i * (size.width + gap) / durations.length, 0, width, size.height), const Radius.circular(2)),
          Paint()..color = color,
        );
    for (final (i, duration) in durations.indexed) {
      bar(i, width, ink.withValues(alpha: .28));
      final done = i < index ? 1.0 : i > index ? 0.0 : (time.value / duration).clamp(0.0, 1.0);
      if (done > 0) bar(i, width * done, ink);
    }
  }

  @override
  bool shouldRepaint(_ProgressPainter old) => old.index != index || old.ink != ink;
}
