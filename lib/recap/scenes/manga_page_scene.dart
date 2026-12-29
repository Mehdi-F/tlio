import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../../sound/soundtrack.dart';
import '../recap_story.dart';
import '../scene.dart';
import '../stage.dart';

const _black = Color(0xFF111111), _white = Color(0xFFFDFCF9);

/// A page of manga that draws itself, read from right to left: only the
/// volumes are in colour.
class MangaPageScene extends RecapScene {
  MangaPageScene(super.story) : _top = story.topSeries!;

  final TopSeries _top;

  static const _count = .35, _eyes = 1.55, _caption = 2.35, _shelf = 2.6, _volumes = 2.95, _run = 1.9, _title = 5.35;
  static const _margin = 10.0, _gutter = 8.0;

  @override
  double get duration => 9.6;

  @override
  Color get ink => _black;

  String get _read => words['topSeriesLine'].replaceAll('{n}', words.volumes(_top.series.volumes.length));

  @override
  String get says => '${words.mangaVolumes(story.recap.volumes)}. ${words['topSeries'].replaceAll('|', ' ')} : '
      '${_top.series.info.title}. $_read.';

  double _lands(int i) => _volumes + _run * i / _top.volumes.length;

  /// Slams a panel onto the page at [at], coming from one side.
  void _panel(Stage s, double t, double at, List<Offset> corners, Offset from, void Function() draw) {
    final k = seg(t, at - .13, at);
    if (k <= 0) return;
    final trembling = shake(t, at, 6, .25), left = 1 - k * k, outline = Path()..addPolygon(corners, true);
    s.at(trembling.dx + from.dx * left * s.w, trembling.dy + from.dy * left * s.h, () {
      s.fill(_white, outline);
      s.clip(outline, draw);
      s.canvas.drawPath(
        outline,
        Paint()
          ..color = _black
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4.5,
      );
    });
  }

  @override
  void paint(Stage s, double t) {
    s.canvas.drawRect(s.all, Paint()..color = _white);
    const top = 64.0, m = _margin;
    final h = s.h - top - 12, right = s.w - m, middle = s.w * .47;
    final a = top + h * .315, b = a + _gutter + h * .155, c = b + _gutter + h * .36;

    _panel(s, t, _count, [const Offset(m, top), Offset(right, top), Offset(right, a - 14), Offset(m, a + 8)],
        const Offset(1, 0), () => _paintCount(s, t, top, h * .315));
    _panel(
      s,
      t,
      _eyes,
      [Offset(middle + 18, a + _gutter - 8), Offset(right, a + _gutter - 15), Offset(right, b), Offset(middle - 4, b)],
      const Offset(1, 0),
      () => _paintEyes(s, t, Rect.fromLTRB(middle - 20, a - 20, s.w, b), h * .155, a + _gutter),
    );
    _panel(
      s,
      t,
      _caption,
      [Offset(m, a + _gutter + 8), Offset(middle + 8, a + _gutter - 6), Offset(middle - 14, b), Offset(m, b)],
      const Offset(-1, 0),
      () {
        _dots(s, Rect.fromLTWH(m, a, middle, h * .155 + 30), 7, (x, y) => (1.15 - y * 1.5).clamp(0, 1) * .8);
        for (final (i, line) in words['topSeries'].split('|').indexed) {
          final y = a + _gutter + h * .155 * (i == 0 ? .46 : .75);
          s.outline(line, m + 14, y, 27, _white, 10);
          s.text(line, m + 14, y, 27, _black);
        }
      },
    );
    _panel(s, t, _shelf, [Offset(m, b + _gutter), Offset(right, b + _gutter), Offset(right, c - 16), Offset(m, c + 6)],
        const Offset(0, 1), () => _paintVolumes(s, t, b, c, h * .36));
    _panel(s, t, _title, [Offset(m, c + _gutter + 6), Offset(right, c + _gutter - 16), Offset(right, s.h - 12), Offset(m, s.h - 12)],
        const Offset(0, .4), () {
      s.rect(_black, 0, c - 20, s.w, s.h);
      final room = s.h - 12 - c - _gutter, y = c + _gutter + room * .47, size = math.min(44.0, room * .42);
      s.text(_top.series.info.title, s.w / 2, y + size * .16, size, _white, align: TextAlign.center, within: s.w - 60);
      s.text(_read, s.w / 2, y + size * .3 + 21, 17, _white,
          align: TextAlign.center, lettering: Lettering.body, within: s.w - 50);
    });
  }

  void _paintCount(Stage s, double t, double top, double h) {
    final x = s.w / 2, y = top + h * .5, n = story.recap.volumes;
    // Redrawn a little differently nine times a second, as if by hand.
    _speedLines(s, x, y, s.w * .4, s.w * 1.1, 110, (t * 9).floor() % 4);
    final size = math.min(h * .66, s.w * .4) * (1 + .35 * (1 - easeOut((t - _count - .1) / .25)));
    final unit = words.mangaVolumes(n).replaceFirst(words.number(n), '').trim();
    s.at(x, y, angle: -.05, () {
      s.outline(words.number(n), 0, size * .24, size, _white, 16, centered: true);
      s.text(words.number(n), 0, size * .24, size, _black, align: TextAlign.center);
      s.outline(unit, 0, size * .24 + 32, 30, _white, 12, centered: true);
      s.text(unit, 0, size * .24 + 32, 30, _black, align: TextAlign.center);
    });
  }

  /// The cat, as intense as a hero.
  void _paintEyes(Stage s, double t, Rect panel, double h, double top) {
    const night = Color(0xFF0E0D11), light = Color(0xFFFFFFFF);
    s.canvas.drawRect(panel, Paint()..color = night);
    final x = (panel.left + 20 + s.w - _margin) / 2 + 4, y = top + h * .46;
    final open = easeOut((t - _eyes - .15) / .25), blinking = t % 2.7 > 2.58;
    for (final side in const [-1.0, 1.0]) {
      s.at(x + side * s.w * .115, y, angle: -side * .12, () {
        s.oval(light, 0, 0, s.w * .085, math.max(1.5, h * .24 * (blinking ? .05 : open)));
        if (!blinking) s.oval(night, math.sin(t * 1.3) * 7, h * .03, s.w * .02, h * .21 * open);
      });
      for (final q in const [-1, 0, 1]) {
        s.line(light, 2, x + side * s.w * .05, y + h * .36 + q * 2, x + side * s.w * .2, y + h * (.38 + q * .09));
      }
    }
  }

  void _paintVolumes(Stage s, double t, double top, double bottom, double h) {
    _dots(s, Rect.fromLTWH(_margin, top, s.w - _margin * 2, h + 10), 8, (x, y) => (.62 - y * .75).clamp(0, 1) * .62);
    final board = bottom - 22, all = _top.volumes, room = s.w - _margin * 2 - 22;
    // A short series stands in the middle, at its true proportions.
    const shape = RecapStory.volumeSize;
    final height = math.min(h - 44, math.max(110.0, room / all.length * shape.height / shape.width * 1.15));
    final width = math.min(room / all.length, height * shape.width / shape.height * 1.1);
    final left = (s.w - width * all.length) / 2;
    for (final (i, volume) in all.indexed) {
      final k = seg(t, _lands(i), _lands(i) + .17);
      if (k <= 0) continue;
      final after = t - _lands(i) - .17, hop = after > 0 && after < .2 ? math.sin(after / .2 * math.pi) * 5 : 0;
      s.image(volume, left + i * width, board - height - (1 - k * k) * h * 1.2 - hop, width - 1, height);
    }
    s.rect(_black, 0, board, s.w, 5);
  }

  /// Lines rushing towards a point.
  static void _speedLines(Stage s, double x, double y, double from, double to, int n, int variant) {
    final random = math.Random(977 * variant + 1), lines = Path();
    for (var i = 0; i < n; i++) {
      final a = i / n * 2 * math.pi + random.nextDouble() * .05, w = .006 + random.nextDouble() * .021;
      final start = from * (1 + random.nextDouble() * .5);
      lines
        ..moveTo(x + math.cos(a) * start, y + math.sin(a) * start * .62)
        ..lineTo(x + math.cos(a - w) * to, y + math.sin(a - w) * to)
        ..lineTo(x + math.cos(a + w) * to, y + math.sin(a + w) * to)
        ..close();
    }
    s.fill(_black, lines);
  }

  /// A screentone: dots every [step], as large as [amount] says for a point
  /// of the area.
  static void _dots(Stage s, Rect area, double step, double Function(double x, double y) amount) {
    final dots = Path();
    for (var j = 0; j * step < area.height + step; j++) {
      for (var i = 0; i * step < area.width + step; i++) {
        final r = amount(i * step / area.width, j * step / area.height) * step * .62;
        if (r > .4) {
          dots.addOval(Rect.fromCircle(
              center: Offset(area.left + i * step + (j.isOdd ? step / 2 : 0), area.top + j * step), radius: r));
        }
      }
    }
    s.fill(_black, dots);
  }

  // A panel's blow comes .13 s into its sound.
  static Cue _slam(double at, double gain) => cue(at - .13, Noise.slam, gain: gain);

  @override
  List<Cue> get cues {
    const scale = [0, 3, 5, 7, 10];
    return [
      _slam(_count, 1),
      _slam(_eyes, .7),
      _slam(_caption, .7),
      _slam(_shelf, .85),
      for (var i = 0; i < _top.volumes.length; i++) ...[
        cue(_lands(i) + .17, Noise.book, gain: .5, tone: 3 + i * .3),
        note(_lands(i) + .17, 57 + scale[i % 5] + 12 * math.min(2, i ~/ 5), gain: .45),
      ],
      _slam(_title, .8),
      cue(_title, Noise.boom),
    ];
  }
}
