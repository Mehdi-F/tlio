import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../theme/app_theme.dart';
import 'spine_painter.dart';

/// The four books of the logo: T, L, I, O.
class LetterBook {
  final String letter;

  /// Compared to the width of the whole logo.
  final double width;
  final double height;
  final Color color;
  final Color ink;

  const LetterBook(this.letter, this.width, this.height, this.color, this.ink);

  static const all = [
    LetterBook('T', .235, .68, Color(0xFF1F6B5A), Color(0xFFF6E7C6)),
    LetterBook('L', .20, .58, Color(0xFFE0A227), Color(0xFFFFF6DC)),
    LetterBook('I', .15, .72, Color(0xFFB9352B), Color(0xFFFBE7D2)),
    LetterBook('O', .22, .63, Color(0xFF2A579F), Color(0xFFF4F0E2)),
  ];

  static const gap = 2.0;

  static double rowWidth(double unit) => all.fold(0.0, (w, b) => w + b.width * unit + gap) - gap;

  /// Where each book stands, on a shelf at [bottom], starting at [left].
  static List<Rect> places(double unit, double left, double bottom) {
    var x = left;
    return [
      for (final b in all)
        () {
          final rect = Rect.fromLTWH(x, bottom - b.height * unit, b.width * unit, b.height * unit);
          x = rect.right + gap;
          return rect;
        }(),
    ];
  }

  /// [unit] is the width of the logo: all letters have the same size,
  /// however thin their book.
  void paint(Canvas canvas, Size size, double unit) {
    final w = size.width, h = size.height;
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(math.max(1, w * .05))));
    canvas.drawRect(Offset.zero & size, Paint()..color = color);
    final rule = Paint()..color = ink.withValues(alpha: .8);
    for (final y in const [.07, .10, .90, .93]) {
      canvas.drawRect(Rect.fromLTWH(0, h * y, w, math.max(.6, h * .008)), rule);
    }
    final p = TextPainter(
      text: TextSpan(text: letter, style: displayStyle(unit * .235, color: ink, height: 1)),
      textDirection: TextDirection.ltr,
    )..layout();
    p.paint(canvas, Offset((w - p.width) / 2, h * .86 - p.computeDistanceToActualBaseline(TextBaseline.alphabetic)));
    p.dispose();
    paintSpineLight(canvas, size);
    canvas.restore();
  }
}

/// The logo by itself: the four books on their shelf.
class TlioLogo extends StatelessWidget {
  final double width;

  const TlioLogo({super.key, required this.width});

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size(width, width * .8),
        painter: _LogoPainter(dark: context.isDarkMode),
      );
}

class _LogoPainter extends CustomPainter {
  final bool dark;

  const _LogoPainter({required this.dark});

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width * .92, board = size.width * .05, bottom = size.height - board;
    for (final (i, r) in LetterBook.places(unit, (size.width - LetterBook.rowWidth(unit)) / 2, bottom).indexed) {
      canvas.save();
      canvas.translate(r.left, r.top);
      LetterBook.all[i].paint(canvas, r.size, unit);
      canvas.restore();
    }
    paintBoard(canvas, Rect.fromLTWH(0, bottom, size.width, board), dark, 1);
  }

  @override
  bool shouldRepaint(_LogoPainter old) => old.dark != dark;
}

void paintBoard(Canvas canvas, Rect rect, bool dark, double opacity) {
  final tones = dark
      ? const [Color(0xFF7A5636), Color(0xFF5F4027), Color(0xFF442C1A)]
      : const [Color(0xFFE2BE8E), Color(0xFFC99A62), Color(0xFFA87643)];
  canvas.drawRect(
    rect.translate(0, 6).deflate(2),
    Paint()
      ..color = const Color(0xFF000000).withValues(alpha: .3 * opacity)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
  );
  canvas.drawRect(
    rect,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [for (final c in tones) c.withValues(alpha: opacity)],
        stops: [0, math.min(.4, 5 / rect.height), 1],
      ).createShader(rect),
  );
}
