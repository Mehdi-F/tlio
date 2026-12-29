import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../../sound/soundtrack.dart';
import '../props.dart';
import '../recap_story.dart';
import '../scene.dart';
import '../stage.dart';

/// The thickest book of the year, dropped on a table.
class ThickBookScene extends RecapScene {
  ThickBookScene(super.story) : _thickest = story.thickest!;

  final ThickestBook _thickest;

  static const _hit = 1.05, _turn = 2.15;

  @override
  double get duration => 7.6;

  bool get _onlyOne => story.recap.books.length == 1;

  String get _pages => words.pages(_thickest.book.pages);

  List<String> get _lines =>
      _onlyOne ? [_pages, words['onlyBook']] : [words['thickest'].replaceAll('{n}', _pages), words['thickest2']];

  @override
  String get says => '${_thickest.book.info.title}. ${_lines.join(' ')}';

  /// The wall goes with the cover.
  late final Color _wall = mix(
    _thickest.colors.all.firstWhere((c) => c.computeLuminance() < .25, orElse: () => _thickest.colors.main),
    const Color(0xFF8E2A2A),
    .45,
  );

  /// How high something jumps, and for how long, when the table is hit.
  static double _hop(double t, double seconds, double height) {
    final since = t - _hit;
    return since <= 0 ? 0 : math.max(0, math.sin(math.min(1, since / seconds) * math.pi) * height);
  }

  @override
  void paint(Stage s, double t) {
    final trembling = shake(t, _hit, 16, .6), table = s.h * .69;
    s.fade(0, -s.top, s.w, s.h + s.top + s.bottom, [mix(_wall, const Color(0xFF000000), .35), _wall, _wall],
        const [0, .7, 1]);
    s.at(trembling.dx, trembling.dy, () {
      _paintLamp(s, t, table);
      s.fade(-30, table, s.w + 60, s.h - table + s.bottom + 40,
          const [Color(0xFFC08A54), Color(0xFF9A6637), Color(0xFF5E3A1E)], const [0, .06, 1]);
      s.grain(-30, table + 16, s.w + 60, s.h - table + s.bottom + 30, 7, .16);
      s.fade(-30, table, s.w + 60, 7, const [Color(0xFFE3B982), Color(0xFFB98550)]);
      _paintCup(s, t, table);
      _paintPencils(s, t, table);
      _paintBook(s, t, table);
    });
    s.rise(t, _turn + .95, () {
      final y = table + (s.h - table) * .36;
      s.text(_thickest.book.info.title, s.w / 2, y, 46, const Color(0xFFFFF6E6), align: TextAlign.center, within: s.w - 44);
      for (final (i, line) in _lines.indexed) {
        s.text(line, s.w / 2, y + 32 + i * 24, 18, const Color(0xFFF5DDBB),
            align: TextAlign.center, lettering: Lettering.body, within: s.w - 44);
      }
    });
  }

  void _paintLamp(Stage s, double t, double table) {
    final since = t - _hit, cord = math.min(s.h * .155, 132.0);
    final swing = since > 0 ? .3 * math.exp(-since * .62) * math.sin(since * 4.6) : 0.0;
    s.at(s.w / 2, -20, angle: swing, () {
      s.rect(const Color(0xFF15120F), -1.5, -s.top - 60, 3, cord + s.top + 50);
      s.at(0, cord, () {
        s.canvas.drawPath(
          Path()
            ..moveTo(-34, 14)
            ..lineTo(34, 14)
            ..lineTo(s.w * .47, table + 10)
            ..lineTo(-s.w * .47, table + 10),
          Paint()
            ..shader = ui.Gradient.linear(
                Offset.zero, Offset(0, table), const [Color(0x6AFFE8AA), Color(0x07FFE8AA)]),
        );
        s.oval(const Color(0xFFFFF0C2), 0, 15, 17, 8);
        s.canvas.drawPath(
          Path()
            ..moveTo(-52, 16)
            ..cubicTo(-46, -18, -16, -20, -9, -26)
            ..lineTo(9, -26)
            ..cubicTo(16, -20, 46, -18, 52, 16),
          Paint()
            ..shader = ui.Gradient.linear(const Offset(-50, 0), const Offset(50, 0),
                const [Color(0xFF0F5846), Color(0xFF39B592), Color(0xFF0B4234)], const [0, .35, 1]),
        );
      });
    });
  }

  void _paintCup(Stage s, double t, double table) {
    const china = Color(0xFFF1EDE2);
    s.at(s.w * .09, table + 3 - _hop(t, .5, 46), angle: _hop(t, .5, .22), () {
      s.stroke(china, 6, Path()..addArc(Rect.fromCircle(center: const Offset(22, -20), radius: 10), -1.4, 2.8));
      s.canvas.drawRRect(
        RRect.fromRectAndCorners(
          const Rect.fromLTWH(-20, -38, 42, 38),
          topLeft: const Radius.circular(3),
          topRight: const Radius.circular(3),
          bottomLeft: const Radius.circular(13),
          bottomRight: const Radius.circular(13),
        ),
        Paint()..color = china,
      );
      s.rect(const Color(0xFF22A183), -20, -27, 42, 6);
    });
  }

  void _paintPencils(Stage s, double t, double table) {
    s.at(s.w * .92, table + 3 - _hop(t, .62, 64), angle: -_hop(t, .62, .3), () {
      for (final (color, x, angle, length) in const [
        (Color(0xFFF2B530), -9.0, -.16, 74.0), (Color(0xFFE2574C), 1.0, .05, 86.0), (Color(0xFF3F8FC4), 9.0, .2, 70.0), //
      ]) {
        s.at(x, -20 - _hop(t, .8, 18), angle: angle, () {
          s.rect(color, -3.5, -length + 20, 7, length - 20);
          s.shape(const Color(0xFFF3DDB8), [Offset(-3.5, -length + 20), Offset(3.5, -length + 20), Offset(0, -length + 8)]);
          s.shape(const Color(0xFF222222), [Offset(-1.4, -length + 13), Offset(1.4, -length + 13), Offset(0, -length + 8)]);
        });
      }
      s.round(const Color(0xFF2B3C4A), -19, -44, 38, 44, 3);
      s.rect(const Color(0xFF3E5567), -19, -44, 9, 44);
    });
  }

  /// Falls showing its spine, then turns to show its cover.
  void _paintBook(Stage s, double t, double table) {
    final since = t - _hit, height = math.min(s.h * .385, s.w * .82), scale = height / RecapStory.spineHeight;
    final thickness = _thickest.width * scale, depth = height * 2 / 3;
    final left = 1 - math.pow(math.min(1, t / _hit), 2.6).toDouble();
    final turning = seg(t, _turn, _turn + 1.05), angle = easeInOut(turning) * 1.24;
    final squash = since > 0 && since < .2 ? math.sin(since / .2 * math.pi) * .07 : 0.0;
    final spine = thickness * math.cos(angle), front = depth * math.sin(angle), width = spine + front;

    s.oval(const Color(0x66000000), s.w / 2, table + 6, width * .62 * (1 - left * .7), 9);
    s.at(
      s.w / 2 - width / 2,
      table + 4 - left * (s.h + height + s.top) - math.sin(turning * math.pi) * 16,
      sx: 1 + squash * .4,
      sy: 1 - squash,
      () {
        s.image(_thickest.spine, 0, -height, spine, height);
        if (front < .5) return;
        final shade = math.sin(angle);
        s.rect(Color.fromRGBO(0, 0, 0, .5 * shade), 0, -height, spine, height);
        s.at(spine, -height, sx: shade, sy: 1, () => _paintCover(s, depth, height));
        s.rect(Color.fromRGBO(0, 0, 0, .45 * (1 - shade)), spine, -height, front, height);
        s.rect(const Color(0x47FFFFFF), spine, -height, 1.5, height);
      },
    );

    if (since <= 0 || since >= 1.5) return;
    for (final side in const [-1.0, 1.0]) {
      for (var i = 0; i < 9; i++) {
        final random = math.Random(i * 31 + (side > 0 ? 5 : 9)), spread = easeOut(since / 1.3);
        s.dot(
          Color.fromRGBO(245, 226, 196, .34 * (1 - since / 1.5)),
          s.w / 2 + side * (thickness * .45 + spread * (40 + random.nextDouble() * s.w * .42)),
          table + 2 - spread * (6 + random.nextDouble() * 70) * (i / 9 + .2),
          (8 + random.nextDouble() * 20) * (.4 + spread),
        );
      }
    }
  }

  void _paintCover(Stage s, double w, double h) {
    if (_thickest.cover case final cover?) return s.cropped(cover, 0, 0, w, h);
    final colors = _thickest.colors;
    s.rect(colors.main, 0, 0, w, h);
    s.text(_thickest.book.info.title, w / 2, h * .45, 30, colors.ink, align: TextAlign.center, within: w - 28);
  }

  @override
  List<Cue> get cues => [
        cue(_hit - .5, Noise.air, gain: .8),
        cue(_hit, Noise.boom),
        cue(_hit + .5, Noise.pat),
        cue(_hit + .62, Noise.stamp, gain: .5),
        cue(_hit + .9, Noise.creak),
        cue(_hit + 1.6, Noise.creak),
        cue(_turn + .1, Noise.air, gain: .45),
        for (final (i, n) in const [57, 64, 69].indexed) note(_turn + 1 + i * .09, n, gain: .7),
      ];
}
