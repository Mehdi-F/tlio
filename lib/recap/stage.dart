import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

// ---------------------------------------------------------------------------
// Time. Everything on screen is worked out from the seconds since the scene
// started: the film can be paused, or shown at any instant.

/// How far [t] is from [a] to [b], from 0 to 1.
double seg(double t, double a, double b) => ((t - a) / (b - a)).clamp(0.0, 1.0);

double lerp(double a, double b, double k) => a + (b - a) * k;

/// Fast, then slowing down.
double easeOut(double k) => 1 - math.pow(1 - k.clamp(0.0, 1.0), 3).toDouble();

double easeInOut(double k) {
  final x = k.clamp(0.0, 1.0);
  return x < .5 ? 4 * x * x * x : 1 - math.pow(-2 * x + 2, 3) / 2;
}

double smooth(double k) {
  final x = k.clamp(0.0, 1.0);
  return x * x * (3 - 2 * x);
}

/// Goes a little too far and comes back.
double overshoot(double k) {
  final x = k.clamp(0.0, 1.0) - 1;
  return 1 + 2.4 * x * x * x + 1.4 * x * x;
}

/// Where the picture is while it still shakes from a blow struck at [at].
Offset shake(double t, double at, double strength, [double seconds = .45]) {
  final since = t - at;
  if (since < 0 || since > seconds) return Offset.zero;
  final left = math.pow(1 - since / seconds, 2) * strength;
  return Offset(math.sin(since * 71) * left, math.cos(since * 83) * left);
}

// ---------------------------------------------------------------------------

const paper = Color(0xFFFBFAF6), nearBlack = Color(0xFF1B2126);

Color mix(Color a, Color b, double k) => Color.lerp(a, b, k)!;

enum Lettering { title, body }

/// What the scenes draw with: the canvas, and shorthands for what they do all
/// the time.
class Stage {
  final Canvas canvas;

  /// Clear of the status and navigation bars. Backgrounds go on under those,
  /// by [top] and [bottom].
  final Size size;
  final double top;
  final double bottom;

  Stage(this.canvas, this.size, {this.top = 0, this.bottom = 0});

  double get w => size.width;
  double get h => size.height;

  /// The whole screen.
  Rect get all => Rect.fromLTRB(0, -top, w, h + bottom);

  // ------------------------------------------------------------------ shapes

  void rect(Color color, double x, double y, double w, double h) =>
      canvas.drawRect(Rect.fromLTWH(x, y, w, h), Paint()..color = color);

  void round(Color color, double x, double y, double w, double h, double r) =>
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)), Paint()..color = color);

  void dot(Color color, double x, double y, double r) => canvas.drawCircle(Offset(x, y), r, Paint()..color = color);

  void oval(Color color, double x, double y, double rx, double ry, [double angle = 0]) {
    final rect = Rect.fromCenter(center: Offset.zero, width: rx * 2, height: ry * 2);
    if (angle == 0) {
      canvas.drawOval(rect.shift(Offset(x, y)), Paint()..color = color);
    } else {
      at(x, y, angle: angle, () => canvas.drawOval(rect, Paint()..color = color));
    }
  }

  void shape(Color color, List<Offset> points) =>
      canvas.drawPath(Path()..addPolygon(points, true), Paint()..color = color);

  void fill(Color color, Path path) => canvas.drawPath(path, Paint()..color = color);

  void stroke(Color color, double width, Path path) => canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );

  void line(Color color, double width, double x1, double y1, double x2, double y2) => canvas.drawLine(
        Offset(x1, y1),
        Offset(x2, y2),
        Paint()
          ..color = color
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round,
      );

  /// A rectangle that changes colour from top to bottom.
  void fade(double x, double y, double w, double h, List<Color> colors, [List<double>? stops]) => canvas.drawRect(
        Rect.fromLTWH(x, y, w, h),
        Paint()..shader = ui.Gradient.linear(Offset(0, y), Offset(0, y + h), colors, stops ?? _even(colors.length)),
      );

  static List<double> _even(int n) => [for (var i = 0; i < n; i++) i / (n - 1)];

  /// Light around a point.
  void glow(double x, double y, double radius, Color color, [Rect? within]) => canvas.drawRect(
        within ?? all,
        Paint()..shader = ui.Gradient.radial(Offset(x, y), radius, [color, color.withValues(alpha: 0)]),
      );

  void image(ui.Image image, double x, double y, double w, double h, {double alpha = 1, BlendMode? blend}) {
    final paint = Paint()
      ..filterQuality = FilterQuality.medium
      ..color = Color.fromRGBO(0, 0, 0, alpha);
    if (blend != null) paint.blendMode = blend;
    canvas.drawImageRect(
        image, Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()), Rect.fromLTWH(x, y, w, h), paint);
  }

  /// As much of a picture as fills the rectangle.
  void cropped(ui.Image image, double x, double y, double w, double h) {
    final iw = image.width.toDouble(), ih = image.height.toDouble();
    final sw = math.min(iw, ih * w / h), sh = math.min(ih, iw * h / w);
    canvas.drawImageRect(image, Rect.fromLTWH((iw - sw) / 2, (ih - sh) / 2, sw, sh), Rect.fromLTWH(x, y, w, h),
        Paint()..filterQuality = FilterQuality.medium);
  }

  // --------------------------------------------------------------- placement

  /// Draws with the origin at a point.
  void at(double x, double y, void Function() draw, {double angle = 0, double sx = 1, double? sy}) {
    canvas.save();
    canvas.translate(x, y);
    if (angle != 0) canvas.rotate(angle);
    if (sx != 1 || (sy ?? sx) != 1) canvas.scale(sx, sy ?? sx);
    draw();
    canvas.restore();
  }

  /// Everything drawn at once at some opacity.
  void veil(double alpha, void Function() draw) {
    if (alpha <= 0) return;
    if (alpha >= 1) return draw();
    canvas.saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, alpha));
    draw();
    canvas.restore();
  }

  /// Fades in and rises a little once the scene reaches [from].
  void rise(double t, double from, void Function() draw) {
    final k = easeOut((t - from) / .55);
    veil(k, () => at(0, (1 - k) * 14, draw));
  }

  void clip(Path path, void Function() draw) {
    canvas.save();
    canvas.clipPath(path);
    draw();
    canvas.restore();
  }

  // ----------------------------------------------------------------- letters

  /// Writes from [x], on the line [y]. Letters get smaller rather than go
  /// past [within].
  double text(
    String text,
    double x,
    double y,
    double size,
    Color color, {
    Lettering lettering = Lettering.title,
    TextAlign align = TextAlign.left,
    double? within,
  }) {
    final p = _layout(text, size, color, lettering, within);
    final left = switch (align) { TextAlign.center => x - p.width / 2, TextAlign.right => x - p.width, _ => x };
    p.paint(canvas, Offset(left, y - p.computeDistanceToActualBaseline(TextBaseline.alphabetic)));
    return p.width;
  }

  /// The outline of letters, to write over a drawing.
  void outline(String text, double x, double y, double size, Color color, double width, {bool centered = false}) {
    final p = TextPainter(
      text: TextSpan(
        text: text,
        style: _style(size, Lettering.title).copyWith(
          foreground: Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = width
            ..strokeJoin = StrokeJoin.round,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    p.paint(canvas, Offset(centered ? x - p.width / 2 : x, y - p.computeDistanceToActualBaseline(TextBaseline.alphabetic)));
    p.dispose();
  }

  static double widthOf(String text, double size, [Lettering lettering = Lettering.title]) =>
      _layout(text, size, nearBlack, lettering, null).width;

  static TextStyle _style(double size, Lettering lettering) => lettering == Lettering.title
      ? TextStyle(fontFamily: 'BarlowCondensed', fontWeight: FontWeight.w800, fontSize: size, height: 1)
      : TextStyle(fontFamily: 'Barlow', fontWeight: FontWeight.w500, fontSize: size, height: 1);

  // The same words come back at every frame.
  static final _laidOut = <(String, double, Color, Lettering, double?), TextPainter>{};

  static TextPainter _layout(String text, double size, Color color, Lettering lettering, double? within) {
    final key = (text, size, color, lettering, within);
    if (_laidOut[key] case final known?) return known;
    if (_laidOut.length > 300) forget();
    TextPainter lay(double size) => TextPainter(
          text: TextSpan(text: text, style: _style(size, lettering).copyWith(color: color)),
          textDirection: TextDirection.ltr,
          maxLines: 1,
        )..layout();
    var p = lay(size);
    if (within != null && p.width > within) {
      final smaller = size * within / p.width;
      p.dispose();
      p = lay(smaller);
    }
    return _laidOut[key] = p;
  }

  static void forget() {
    for (final p in _laidOut.values) {
      p.dispose();
    }
    _laidOut.clear();
  }
}

/// Draws [paint] once and for all, [scale] pixels to the unit.
Future<ui.Image> record(double width, double height, double scale, void Function(Canvas canvas) paint) async {
  final recorder = ui.PictureRecorder(), canvas = Canvas(recorder)..scale(scale);
  paint(canvas);
  final picture = recorder.endRecording();
  try {
    return await picture.toImage(math.max(1, (width * scale).ceil()), math.max(1, (height * scale).ceil()));
  } finally {
    picture.dispose();
  }
}
