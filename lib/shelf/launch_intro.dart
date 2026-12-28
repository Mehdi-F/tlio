import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'letter_books.dart';

/// What the opening lands on: the first shelf and its first books.
class IntroTargets {
  IntroTargets._();

  static final board = GlobalKey(debugLabel: 'first shelf');
  static final books = List.generate(4, (i) => GlobalKey(debugLabel: 'first shelf, book $i'));
}

/// Plays the opening over [child], once per launch.
///
/// Four books fall on a shelf, the sign turns from "Closed" to "The Library
/// Is Open", and the books take their place among the reader's own. Meanwhile
/// the library loads underneath.
class LaunchIntro extends StatefulWidget {
  final Widget child;

  /// Whether what is underneath can be shown.
  final bool Function(BuildContext context) isReady;

  const LaunchIntro({super.key, required this.isReady, required this.child});

  static const opening = Duration(milliseconds: 2350);
  static const landing = Duration(milliseconds: 640);

  /// The sign stays up this much longer at most: a slow connection must not
  /// lock anyone out.
  static const patience = Duration(seconds: 3);

  @override
  State<LaunchIntro> createState() => _LaunchIntroState();
}

class _LaunchIntroState extends State<LaunchIntro> with TickerProviderStateMixin {
  late final _opening = AnimationController(vsync: this, duration: LaunchIntro.opening);
  late final _landing = AnimationController(vsync: this, duration: LaunchIntro.landing);
  final _overlay = GlobalKey();
  Timer? _waiting;
  DateTime? _since;
  bool _done = false;
  Rect? _board;
  List<Rect?> _books = const [];

  @override
  void initState() {
    super.initState();
    _opening.addStatusListener((status) {
      if (status == AnimationStatus.completed) _tryLanding();
    });
    _landing.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) setState(() => _done = true);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_opening.isAnimating || _opening.isCompleted || _done) return;
    if (MediaQuery.disableAnimationsOf(context)) _opening.value = .72;
    _opening.forward();
  }

  void _tryLanding() {
    if (!mounted || _done || _landing.isAnimating) return;
    _since ??= DateTime.now();
    final late = DateTime.now().difference(_since!) >= LaunchIntro.patience;
    if (!late && !widget.isReady(context)) {
      _waiting = Timer(const Duration(milliseconds: 60), _tryLanding);
      return;
    }
    // Whatever just got ready is laid out in the next frame.
    WidgetsBinding.instance
      ..addPostFrameCallback((_) => _land())
      ..scheduleFrame();
  }

  void _land() {
    if (!mounted || _done || _landing.isAnimating) return;
    final origin = _rectOf(_overlay)?.topLeft ?? Offset.zero;
    setState(() {
      _board = _rectOf(IntroTargets.board)?.shift(-origin);
      _books = [for (final key in IntroTargets.books) _rectOf(key)?.shift(-origin)];
    });
    _landing.forward();
  }

  static Rect? _rectOf(GlobalKey key) {
    final box = key.currentContext?.findRenderObject();
    return box is RenderBox && box.attached && box.hasSize ? box.localToGlobal(Offset.zero) & box.size : null;
  }

  @override
  void dispose() {
    _waiting?.cancel();
    _opening.dispose();
    _landing.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
        children: [
          // Nobody should hear the shelves announced behind the sign.
          ExcludeSemantics(excluding: !_done, child: widget.child),
          if (!_done)
            Positioned.fill(
              key: _overlay,
              child: Semantics(
                label: 'The Library Is Open',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    _opening.value = 1;
                    _tryLanding();
                  },
                  child: AnimatedBuilder(
                    animation: Listenable.merge([_opening, _landing]),
                    builder: (context, _) => CustomPaint(
                      painter: IntroPainter(
                        seconds: _opening.value * LaunchIntro.opening.inMilliseconds / 1000,
                        landing: _landing.value,
                        board: _board,
                        books: _books,
                        dark: context.isDarkMode,
                        wall: context.colorBackground,
                        thread: context.colorTextSecondary,
                      ),
                      size: Size.infinite,
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
}

class IntroPainter extends CustomPainter {
  final double seconds;

  /// From 0, on the sign, to 1, in the library.
  final double landing;
  final Rect? board;
  final List<Rect?> books;
  final bool dark;
  final Color wall;
  final Color thread;

  const IntroPainter({
    required this.seconds,
    required this.landing,
    required this.board,
    required this.books,
    required this.dark,
    required this.wall,
    required this.thread,
  });

  static double _part(double value, double from, double to) => ((value - from) / (to - from)).clamp(0.0, 1.0);

  @override
  void paint(Canvas canvas, Size size) {
    final unit = math.min(size.width * .62, 250.0), y = size.height * .5;
    final row = LetterBook.rowWidth(unit), left = (size.width - row) / 2;
    final move = Curves.easeInOutCubic.transform(landing);

    canvas.drawRect(Offset.zero & size, Paint()..color = wall.withValues(alpha: 1 - _part(landing, .4, .95)));
    if (landing < .3) _paintSign(canvas, size, y, 1 - _part(landing, 0, .3));

    final grown = Curves.easeOutCubic.transform(_part(seconds, 0, .32));
    final start = Rect.fromCenter(center: Offset(size.width / 2, y + 6), width: (row + 44) * grown, height: 12);
    final fading = 1 - _part(landing, .7, 1);
    if (start.width > 0 && fading > 0) {
      paintBoard(canvas, board == null ? start : Rect.lerp(start, board, move)!, dark, board == null ? 1 - _part(landing, .3, .9) : fading);
    }

    for (final (i, place) in LetterBook.places(unit, left, y).indexed) {
      final begin = .16 + i * .11, t = _part(seconds, begin, begin + .48);
      if (t == 0) continue;
      final drop = t < .68
          ? -(1 - Curves.easeInQuad.transform(_part(t, 0, .68))) * (y + 20)
          : -9 * math.sin((t - .68) / .32 * math.pi);
      final target = i < books.length ? books[i] : null;
      final from = place.translate(0, drop);
      final rect = target == null ? from : Rect.lerp(from, target, move)!;
      final opacity = 1 - _part(landing, .4, .9);
      if (opacity == 0) continue;
      canvas.save();
      canvas.translate(rect.left, rect.top);
      canvas.scale(rect.width / place.width, rect.height / place.height);
      if (opacity < 1) {
        canvas.saveLayer(Offset.zero & place.size, Paint()..color = Color.fromRGBO(0, 0, 0, opacity));
      }
      LetterBook.all[i].paint(canvas, place.size, unit);
      if (opacity < 1) canvas.restore();
      canvas.restore();
    }
  }

  void _paintSign(Canvas canvas, Size size, double y, double presence) {
    final shown = Curves.easeOut.transform(_part(seconds, .30, .56)) * presence;
    if (shown == 0) return;
    const width = 248.0, height = 60.0;
    final swing = _part(seconds, .56, 1.46);
    canvas.save();
    canvas.translate(size.width / 2, y + 12 - 14 * (1 - shown));
    canvas.rotate(math.sin(swing * math.pi * 4) * (1 - swing) * .042);
    final string = Paint()
      ..color = thread.withValues(alpha: shown)
      ..strokeWidth = 1.5;
    for (final x in const [-80.0, 80.0]) {
      canvas.drawLine(Offset(x, -2), Offset(x, 21), string);
    }
    // Turning around its middle; a little too far, then back.
    final t = _part(seconds, 1.08, 1.60);
    final turn = t < .7
        ? Curves.easeInOut.transform(_part(t, 0, .7)) * 198
        : 198 - 18 * Curves.easeOut.transform(_part(t, .7, 1));
    final open = turn > 90, squash = math.cos(turn * math.pi / 180).abs();
    canvas.translate(0, 20 + height / 2);
    canvas.scale(1, math.max(squash, .02));
    final plate = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: width, height: height), const Radius.circular(4));
    canvas.drawRRect(
      plate.shift(const Offset(0, 3)),
      Paint()
        ..color = Colors.black.withValues(alpha: .28 * shown)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    canvas.drawRRect(
      plate,
      Paint()..color = (open ? AppColors.lightAccent : const Color(0xFFFBFAF6)).withValues(alpha: shown),
    );
    final p = TextPainter(
      text: TextSpan(
        text: open ? 'The Library Is Open' : 'Closed',
        style: displayStyle(27,
            color: (open ? Colors.white : AppColors.lightTextPrimary).withValues(alpha: shown), height: 1),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    p.paint(canvas, Offset(-p.width / 2, -p.height / 2));
    p.dispose();
    canvas.restore();
  }

  @override
  bool shouldRepaint(IntroPainter old) =>
      old.seconds != seconds || old.landing != landing || old.board != board || old.dark != dark;
}
