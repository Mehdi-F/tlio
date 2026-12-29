import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../shelf/letter_books.dart';
import 'stage.dart';

/// The furniture of the library.
extension Props on Stage {
  /// A board seen from the front.
  void board(double x, double y, double w, double h) =>
      fade(x, y, w, h, const [Color(0xFFD9AE78), Color(0xFFB98550), Color(0xFF8E5D33)], const [0, .16, 1]);

  void grain(double x, double y, double w, double h, int seed, double alpha) {
    final random = math.Random(seed);
    final paint = Paint()
      ..color = Color.fromRGBO(50, 22, 4, alpha)
      ..style = PaintingStyle.stroke;
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(x, y, w, h));
    for (var i = 0; i < h / 7; i++) {
      final line = y + random.nextDouble() * h, bend = random.nextDouble() * 9;
      paint.strokeWidth = .6 + random.nextDouble() * 1.3;
      canvas.drawPath(
        Path()
          ..moveTo(x, line)
          ..cubicTo(x + w * .3, line + bend, x + w * .7, line - bend, x + w, line + bend * .4),
        paint,
      );
    }
    canvas.restore();
  }

  /// The four books of the logo, standing at ([x], [y]). Returns where they
  /// end.
  double logo(double x, double y, double unit) {
    final places = LetterBook.places(unit, x, y);
    for (final (i, place) in places.indexed) {
      at(place.left, place.top, () => LetterBook.all[i].paint(canvas, place.size, unit));
    }
    return places.last.right;
  }

  /// A wooden rubber stamp. ([x], [y]) is the middle of what it stamps with.
  void rubberStamp(double x, double y, double w, [double h = 26]) => at(x, y, () {
        oval(const Color(0x38000000), 0, 4, w * .62, 9);
        rect(const Color(0xFF2A2F36), -w / 2 + 3, -6, w - 6, 6);
        final wood = Paint()
          ..shader = ui.Gradient.linear(
            Offset(-w / 2, 0),
            Offset(w / 2, 0),
            const [Color(0xFF7B4A24), Color(0xFFD19A5E), Color(0xFFB27A42), Color(0xFF6B3E1C)],
            const [0, .3, .6, 1],
          );
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromLTWH(-w / 2, -6 - h, w, h),
            topLeft: const Radius.circular(5),
            topRight: const Radius.circular(5),
            bottomLeft: const Radius.circular(2),
            bottomRight: const Radius.circular(2),
          ),
          wood,
        );
        final n = math.min(w * .3, 34.0), tall = n * 2.1, base = -h - 6;
        canvas.drawPath(
          Path()
            ..moveTo(-n * .5, base)
            ..cubicTo(-n * .2, base - tall * .35, -n * .75, base - tall * .55, -n * .62, base - tall * .85)
            ..arcTo(Rect.fromCircle(center: Offset(0, base - tall * .88), radius: n * .62), math.pi, math.pi, false)
            ..cubicTo(n * .75, base - tall * .55, n * .2, base - tall * .35, n * .5, base)
            ..close(),
          wood,
        );
        oval(const Color(0x59FFFFFF), -n * .2, base - tall * 1.05, n * .14, n * .24, .5);
      });

  void pawPrint(double x, double y, double size, double angle, Color color) => at(x, y, angle: angle, sx: size, () {
        final paint = Paint()
          ..color = color
          ..blendMode = BlendMode.multiply;
        canvas.drawPath(
          Path()
            ..moveTo(-9, 6)
            ..cubicTo(-9, -2, -4, -6, 0, -6)
            ..cubicTo(4, -6, 9, -2, 9, 6)
            ..cubicTo(9, 11, 4, 10, 0, 8)
            ..cubicTo(-4, 10, -9, 11, -9, 6),
          paint,
        );
        for (final (x, y, a) in const [(-10.0, -6.0, -.5), (-4.0, -13.0, -.15), (4.0, -13.0, .15), (10.0, -6.0, .5)]) {
          at(x, y, angle: a, () {
            canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 6.2, height: 9.2), paint);
          });
        }
      });

  /// A brass cup handle. ([x], [y]) is the middle of its top.
  void handle(double x, double y, double w) {
    final h = w * .42;
    oval(const Color(0x66281202), x, y + h * .95, w * .5, h * .3);
    canvas.drawPath(
      Path()
        ..moveTo(x - w / 2, y)
        ..lineTo(x + w / 2, y)
        ..cubicTo(x + w * .5, y + h * 1.25, x - w * .5, y + h * 1.25, x - w / 2, y),
      Paint()
        ..shader = ui.Gradient.linear(Offset(0, y), Offset(0, y + h),
            const [Color(0xFFF4DA94), Color(0xFFCFA046), Color(0xFF87611D)], const [0, .4, 1]),
    );
  }

  void cushion() {
    round(const Color(0xFFC9503F), -108, -26, 216, 26, 13);
    oval(const Color(0xFFE9806A), 0, -24, 100, 13);
  }
}

/// Ink left by a stamp: thinner here and there, never twice the same.
Future<ui.Image> inkMark(double w, double h, {required int seed, double wear = .5, required void Function(Stage s) draw}) =>
    record(w, h, 3, (canvas) {
      final bounds = Rect.fromLTWH(0, 0, w, h), random = math.Random(seed);
      canvas.saveLayer(bounds, Paint());
      draw(Stage(canvas, bounds.size));
      final gone = Paint()..blendMode = BlendMode.dstOut;
      for (var i = 0; i < w * h * .05 * wear; i++) {
        gone.color = Color.fromRGBO(0, 0, 0, random.nextDouble() * .75);
        canvas.drawCircle(
            Offset(random.nextDouble() * w, random.nextDouble() * h), random.nextDouble() * 1.2, gone);
      }
      for (var i = 0; i < 4; i++) {
        final at = Offset(random.nextDouble() * w, random.nextDouble() * h);
        canvas.drawRect(
          bounds,
          Paint()
            ..blendMode = BlendMode.dstOut
            ..shader = ui.Gradient.radial(
                at, w * .2, [Color.fromRGBO(0, 0, 0, .45 * wear), const Color(0x00000000)]),
        );
      }
      canvas.restore();
    });
