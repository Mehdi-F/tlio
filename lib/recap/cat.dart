import 'dart:math' as math;

import 'package:flutter/painting.dart';

import 'stage.dart';

const _fur = Color(0xFF17161B), _soft = Color(0xFF2E2C35), _eye = Color(0xFFD9EC72);
const _pink = Color(0xFFE59AA6), _ear = Color(0xFF8A4F5E), _collar = Color(0xFF22A183);

/// The library's cat. It sits [height] high on the origin.
extension LibraryCat on Stage {
  static const height = 400.0;

  /// Sitting. [lookX] and [lookY] go from -1 to 1 (up), [squash] from 0 to 1
  /// or so when it crouches.
  void cat(double t, {double lookX = 0, double lookY = 0, bool blink = false, double squash = 0}) {
    at(0, 0, sx: 1 + squash * .12, sy: 1 - squash * .14, () {
      final wag = math.sin(t * 1.7) * 18;
      stroke(_fur, 30, Path()..moveTo(66, -20)..cubicTo(140, -6, 168, -60 + wag * .4, 140 + wag * .5, -120 + wag));
      fill(
        _fur,
        Path()
          ..moveTo(-92, -4)
          ..cubicTo(-116, -96, -64, -150, -52, -240)
          ..lineTo(52, -240)
          ..cubicTo(64, -150, 116, -96, 92, -4)
          ..quadraticBezierTo(0, 8, -92, -4),
      );
      for (final side in const [-1.0, 1.0]) {
        oval(_fur, side * 25, -9, 28, 14);
      }
      stroke(
        _soft,
        4,
        Path()
          ..moveTo(0, -112)
          ..quadraticBezierTo(3, -60, 0, -14)
          ..moveTo(-50, -20)
          ..quadraticBezierTo(-60, -70, -46, -104)
          ..moveTo(50, -20)
          ..quadraticBezierTo(60, -70, 46, -104),
      );
      fill(
        _collar,
        Path()
          ..moveTo(-54, -232)
          ..quadraticBezierTo(0, -206, 54, -232)
          ..lineTo(54, -214)
          ..quadraticBezierTo(0, -188, -54, -214)
          ..close(),
      );
      dot(const Color(0xFFF4C64E), 0, -194, 12);
      at(lookX * 5, 0, angle: lookX * .05, () => _face(lookX, lookY, blink));
    });
  }

  void _face(double lookX, double lookY, bool blink) {
    final up = lookY * 16, over = lookX * 6;
    for (final s in const [-1.0, 1.0]) {
      shape(_fur, [Offset(s * 76, -300), Offset(s * 66, -396 - up * .9), Offset(s * 14, -342)]);
      shape(_ear, [Offset(s * 62, -326), Offset(s * 60, -374 - up * .9), Offset(s * 32, -342)]);
    }
    oval(_fur, 0, -290, 80, 66);
    final eyes = -296 - up;
    for (final s in const [-1.0, 1.0]) {
      final x = s * 32 + over;
      if (blink) {
        stroke(_eye, 5,
            Path()..addArc(Rect.fromCircle(center: Offset(x, eyes - 4), radius: 15), .35, math.pi - .7));
      } else {
        final px = x + lookX * 8, py = eyes - lookY * 8;
        oval(_eye, x, eyes, 20, 21);
        oval(const Color(0xFF0C0B0E), px, py, 8.5, 13);
        dot(const Color(0xFFFFFFFF), px + 4, py - 5, 3.4);
      }
    }
    shape(_pink, [Offset(-8 + over, -268 - up), Offset(8 + over, -268 - up), Offset(over, -259 - up)]);
    for (final s in const [-1.0, 1.0]) {
      for (final k in const [-1.0, 0.0, 1.0]) {
        line(const Color(0xFF8B8894), 2.4, s * 30 + over, -262 + k * 6 - lookY * 14, s * 92 + over,
            -266 + k * 15 - lookY * 14);
      }
    }
  }

  /// In mid-leap, seen from the side, heading left.
  void leapingCat(double angle) => at(0, 0, angle: angle, () {
        for (final (x1, y1, x2, y2) in const [
          (-90.0, 14.0, -176.0, 40.0), (-80.0, 24.0, -160.0, 66.0), //
          (92.0, 16.0, 182.0, 52.0), (84.0, 24.0, 164.0, 74.0),
        ]) {
          line(_fur, 30, x1, y1, x2, y2);
        }
        stroke(_fur, 24, Path()..moveTo(110, -10)..cubicTo(170, -20, 190, -70, 240, -64));
        oval(_fur, 0, 0, 128, 48);
        shape(_collar, const [Offset(-96, -42), Offset(-80, -48), Offset(-70, 34), Offset(-86, 34)]);
        oval(_fur, -134, -26, 56, 48);
        shape(_fur, const [Offset(-160, -60), Offset(-150, -112), Offset(-122, -70)]);
        shape(_fur, const [Offset(-128, -68), Offset(-104, -112), Offset(-92, -54)]);
        dot(_eye, -152, -34, 11);
        dot(const Color(0xFF0C0B0E), -154, -34, 6);
      });

  /// Curled up, about 200 wide.
  void sleepingCat(double t) {
    final breath = math.sin(t * 2) * 2.4;
    oval(_fur, 4, -46 - breath / 2, 98, 48 + breath);
    rect(_fur, -86, -22, 180, 22);
    oval(_fur, -58, -38, 46, 36);
    shape(_fur, const [Offset(-96, -54), Offset(-92, -94), Offset(-64, -70)]);
    shape(_fur, const [Offset(-56, -72), Offset(-30, -92), Offset(-24, -54)]);
    shape(_ear, const [Offset(-88, -62), Offset(-88, -82), Offset(-72, -70)]);
    for (final x in const [-74.0, -44.0]) {
      stroke(_eye, 3.6, Path()..addArc(Rect.fromCircle(center: Offset(x, -42), radius: 8), .3, math.pi - .6));
    }
    shape(_pink, const [Offset(-63, -30), Offset(-55, -30), Offset(-59, -26)]);
    stroke(_soft, 17, Path()..moveTo(94, -24)..cubicTo(84, -2, 20, -6, -20, -10));
    stroke(_soft, 3.4, Path()..addArc(Rect.fromCircle(center: const Offset(48, -34), radius: 34), -2.4, 1.8));
  }
}
