import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import 'spine_colors.dart';
import 'spine_design.dart';

const _nearBlack = Color(0xFF1B2126), _nearWhite = Color(0xFFF1F3F4);

/// Text on the bare wall, or on what is almost the wall.
Color wallInk(Color wall) => wall.computeLuminance() > .3 ? _nearBlack : _nearWhite;

RRect _shape(Size size) => RRect.fromRectAndCorners(
      Offset.zero & size,
      topLeft: const Radius.circular(2.5),
      topRight: const Radius.circular(2.5),
      bottomLeft: const Radius.circular(1.5),
      bottomRight: const Radius.circular(1.5),
    );

/// The light that makes a flat strip look like the back of a book: rounded,
/// brighter on the left, dark along the edges.
void paintSpineLight(Canvas canvas, Size size, [double strength = 1]) {
  Color c(int base, double a) => Color(base).withValues(alpha: a * strength);
  final rect = Offset.zero & size;
  canvas.drawRect(
    rect,
    Paint()
      ..shader = ui.Gradient.linear(Offset.zero, Offset(size.width, 0), [
        c(0xFF000000, .42), c(0xFF000000, .14), c(0xFFFFFFFF, .10), c(0xFFFFFFFF, .26), //
        c(0xFFFFFFFF, .04), c(0xFF000000, .10), c(0xFF000000, .26), c(0xFF000000, .50),
      ], const [0, .07, .16, .30, .46, .80, .94, 1]),
  );
  canvas.drawRect(
    rect,
    Paint()
      ..shader = ui.Gradient.linear(Offset.zero, Offset(0, size.height), [
        c(0xFFFFFFFF, .30), c(0xFFFFFFFF, 0), c(0xFF000000, 0), c(0xFF000000, .30), //
      ], const [0, .012, .97, 1]),
  );
}

/// The back of a book, as it shows on a shelf.
class SpinePainter extends CustomPainter {
  final SpineDesign design;

  /// Null while it loads: its place keeps the colour of the plate.
  final ui.Image? cover;

  /// Below 1, the book only has its colours up to where it was read.
  final double progress;
  final Color wall;

  const SpinePainter({required this.design, required this.cover, required this.wall, this.progress = 1});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRRect(_shape(size));
    _paintBinding(canvas, size);
    if (progress >= 1) {
      _paintTitle(canvas, size, design.ink);
      paintSpineLight(canvas, size);
    } else {
      final level = size.height * (1 - progress);
      canvas.save();
      canvas.clipRect(Rect.fromLTRB(0, level, size.width, size.height));
      _paintTitle(canvas, size, design.ink);
      paintSpineLight(canvas, size);
      canvas.restore();
      canvas.save();
      canvas.clipRect(Rect.fromLTRB(0, 0, size.width, level));
      canvas.drawRect(Offset.zero & size, Paint()..color = wall.withValues(alpha: .87));
      paintSpineLight(canvas, size, .5);
      _paintTitle(canvas, size, wallInk(wall));
      canvas.restore();
    }
    canvas.restore();
  }

  void _paintBinding(Canvas canvas, Size size) {
    final w = size.width, h = size.height, cover = this.cover;
    canvas.drawRect(Offset.zero & size, Paint()..color = design.plate);
    final line = Paint()..color = design.ink;
    final picture = Paint()..filterQuality = FilterQuality.medium;
    void rule(double y, [double thickness = 1]) => canvas.drawRect(Rect.fromLTWH(0, y, w, thickness), line);
    switch (design.style) {
      case SpineStyle.wrap:
        final top = h * design.start, bottom = h * design.end;
        if (cover != null) {
          // The left edge of the cover, mirrored: that is how a drawing goes
          // on round the hinge. From below the title, so that no letters
          // come out the wrong way round.
          void band(double from, double y, double height) {
            final sh = cover.height * .15, sw = math.min(cover.width.toDouble(), sh * w / height);
            canvas.save();
            canvas.translate(w, y);
            canvas.scale(-1, 1);
            canvas.drawImageRect(cover, Rect.fromLTWH(0, cover.height * from, sw, sh),
                Rect.fromLTWH(0, 0, w, height), picture);
            canvas.restore();
          }

          band(.5, 0, top);
          band(.85, bottom, h - bottom);
        }
        line.color = design.ink.withValues(alpha: .75);
        rule(top + 2);
        rule(bottom - 3);
      case SpineStyle.vignette || SpineStyle.pale:
        if (cover != null) {
          final side = cover.width.toDouble(), sh = math.min(side * .9, cover.height * .56);
          canvas.drawImageRect(cover, Rect.fromLTWH(0, cover.height * .42, side, sh),
              Rect.fromLTWH(0, h * .045, w, w * .9), picture);
        }
        canvas.drawCircle(Offset(w / 2, h * .945), math.min(3.6, w * .1), line);
      case SpineStyle.cloth:
        final thread = Paint()..color = const Color(0x0F000000);
        for (var y = 0.0; y < h; y += 1.6) {
          canvas.drawRect(Rect.fromLTWH(0, y, w, .7), thread);
        }
        for (final y in const [.05, .065, .13, .87, .935, .95]) {
          rule(h * y, 1.1);
        }
      case SpineStyle.plain:
        rule(h * .035, 1.1);
        rule(h * .965, 1.1);
    }
  }

  void _paintTitle(Canvas canvas, Size size, Color color) {
    canvas.save();
    canvas.translate(size.width / 2, size.height * design.end - 5);
    canvas.rotate(-math.pi / 2);
    final z = design.fontSize, n = design.lines.length;
    for (final (i, text) in design.lines.indexed) {
      final p = TextPainter(
        text: TextSpan(text: text, style: design.face.style(z, color)),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      p.paint(canvas, Offset(0, z * design.face.drop + (i - (n - 1) / 2) * z * 1.04 - p.height / 2));
      p.dispose();
    }
    if (design.author case final author?) {
      final p = TextPainter(
        text: TextSpan(text: author, style: SpineDesign.authorStyle(color.withValues(alpha: .85))),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      p.paint(canvas, Offset(size.height * (design.end - design.start) - 10 - p.width, -p.height / 2));
      p.dispose();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(SpinePainter old) =>
      old.design != design || old.cover != cover || old.progress != progress || old.wall != wall;
}

/// One volume of a manga. Side by side, the volumes of a series make up one
/// picture, as some publishers do.
class VolumePainter extends CustomPainter {
  /// Volumes that share one picture.
  static const perPicture = 12;

  final ui.Image? picture;
  final SpineColors colors;

  /// Place of this volume in the picture, out of [count].
  final int index;
  final int count;
  final int number;
  final bool read;
  final Color wall;

  const VolumePainter({
    required this.picture,
    required this.colors,
    required this.index,
    required this.count,
    required this.number,
    required this.read,
    required this.wall,
  });

  static const _label = 26.0;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRRect(_shape(size));
    final art = Size(size.width, size.height - _label);
    canvas.drawRect(Offset.zero & size, Paint()..color = colors.main);
    final picture = this.picture;
    if (picture != null) {
      // The part of the picture as wide, compared to its height, as the row.
      final w = picture.width.toDouble(), h = picture.height.toDouble(), wanted = count * art.width / art.height;
      final sw = math.min(w, h * wanted), sh = math.min(h, w / wanted);
      canvas.drawImageRect(
        picture,
        Rect.fromLTWH((w - sw) / 2 + sw / count * index, (h - sh) * .4, sw / count, sh),
        Offset.zero & art,
        Paint()..filterQuality = FilterQuality.medium,
      );
    }
    if (read) {
      canvas.drawRect(Rect.fromLTWH(0, art.height, size.width, _label), Paint()..color = const Color(0xFFFBFAF6));
      paintSpineLight(canvas, size);
    } else {
      canvas.drawRect(Offset.zero & size, Paint()..color = wall.withValues(alpha: .84));
      paintSpineLight(canvas, size, .4);
    }
    final p = TextPainter(
      text: TextSpan(
        text: '$number',
        style: TextStyle(
          fontFamily: 'BarlowCondensed',
          fontWeight: FontWeight.w800,
          fontSize: number > 99 ? 13 : 15,
          height: 1,
          color: read ? _nearBlack : wallInk(wall).withValues(alpha: .8),
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    p.paint(canvas, Offset((size.width - p.width) / 2, art.height + (_label - p.height) / 2));
    p.dispose();
    canvas.restore();
  }

  @override
  bool shouldRepaint(VolumePainter old) =>
      old.picture != picture ||
      old.colors != colors ||
      old.index != index ||
      old.count != count ||
      old.number != number ||
      old.read != read ||
      old.wall != wall;
}
