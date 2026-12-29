import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../../sound/soundtrack.dart';
import '../cat.dart';
import '../props.dart';
import '../recap_story.dart';
import '../scene.dart';
import '../stage.dart';

/// A bookcase with a compartment for each month. The camera goes from one to
/// the next as they fill up, then steps back.
class BookcaseScene extends RecapScene {
  BookcaseScene(super.story)
      : _byMonth = [
          for (var m = 0; m < 12; m++) [for (final x in story.things) if (x.month == m) x],
        ];

  final List<List<ReadThing>> _byMonth;

  static const _start = .7, _perMonth = .56, _full = _start + _perMonth * 12, _back = _full + 1.35;
  static const _wall = Color(0xFF1C2B30), _frame = 7.0, _shelf = 19.0;

  double _arrival(int month, int i) =>
      _start + _perMonth * month + .1 + i * math.min(.075, .36 / _byMonth[month].length);

  int _shown(int month, double t) {
    var n = 0;
    while (n < _byMonth[month].length && t > _arrival(month, n) + .12) {
      n++;
    }
    return n;
  }

  @override
  double get duration => 12.2;

  @override
  String get says {
    final r = story.recap;
    return '${words.number(r.total)} ${_labels(r.total).join(' ')}. ${words.bestMonth(r.bestMonth, r.monthly[r.bestMonth])}';
  }

  List<String> _labels(int n) =>
      words.thingsRead(n, books: story.recap.books.isNotEmpty, volumes: story.recap.volumes > 0);

  @override
  void paint(Stage s, double t) {
    s.canvas.drawRect(s.all, Paint()..color = _wall);
    final top = math.max(196.0, s.h * .265);
    final cw = (s.w - 28 - _frame * 4) / 3, ch = (s.h - 22 - top - _frame) / 4;
    Offset cell(int month) => Offset(14 + _frame + (month % 3) * (cw + _frame), top + _frame + month ~/ 3 * ch);

    // Follows the months, a short stop on each.
    final u = (t - _start) / _perMonth, from = u.floor().clamp(0, 11), to = math.min(11, from + 1);
    final eye = Offset.lerp(cell(from), cell(to), u < 0 ? 0 : smooth((u - from - .42) / .58))! + Offset(cw / 2, ch / 2);
    final close = 1 - easeInOut(seg(t, _full + .15, _back)), zoom = 1 + .95 * close;
    s.at(close * (s.w / 2 - eye.dx * zoom), close * (s.h * .6 - eye.dy * zoom), sx: zoom,
        () => _paintBookcase(s, t, top, cw, ch, cell));

    // The figures stay readable over the shelves going by.
    s.fade(0, -s.top, s.w, top + 20 + s.top, [_wall, close > 0 ? _wall : _wall.withValues(alpha: 0), _wall.withValues(alpha: 0)],
        const [0, .72, 1]);
    final n = [for (var m = 0; m < 12; m++) _shown(m, t)].fold(0, (a, b) => a + b);
    const white = Color(0xFFFFFFFF);
    s.rise(t, .25, () {
      final width = s.text(words.number(n), 22, RecapScene.headlineY, RecapScene.headline, white);
      final labels = _labels(n);
      s.text(labels.first, 32 + width, 100, 27, white);
      if (labels.length > 1) s.text(labels.last, 32 + width, 130, 27, white);
    });
    final best = story.recap.bestMonth;
    s.rise(
      t,
      _back + .5,
      () => s.text(words.bestMonth(best, _byMonth[best].length), 22, 168, 18, const Color(0xFFFFE3A8),
          lettering: Lettering.body, within: s.w - 44),
    );
  }

  void _paintBookcase(Stage s, double t, double top, double cw, double ch, Offset Function(int month) cell) {
    s.glow(s.w / 2, top, s.h * .6, const Color(0x24FFD68C));
    s.rect(const Color(0x59000000), 19, top + 8, s.w - 28, s.h - top);
    s.board(9, top - 9, s.w - 18, 12);
    s.fade(14, top, s.w - 28, s.h - top + 40 + s.bottom, const [Color(0xFFA8733F), Color(0xFF7C4E2A)]);

    // One scale for the whole year, or a full month would look like any other.
    final inside = ch - _shelf - _frame;
    var scale = (inside - 8) / RecapStory.spineHeight;
    for (final things in _byMonth) {
      if (things.isNotEmpty) scale = math.min(scale, (cw - 8) / things.fold(0.0, (w, x) => w + x.width + 1));
    }

    final lit = seg(t, _back + .35, _back + .9), best = story.recap.bestMonth;
    for (var m = 0; m < 12; m++) {
      final at = cell(m), x = at.dx, y = at.dy, floor = y + inside + _frame;
      s.fade(x, y, cw, inside + _frame, const [Color(0xFF2C1B0F), Color(0xFF4A301C), Color(0xFF5E3E25)],
          const [0, .35, 1]);
      if (_byMonth[m].isEmpty && t > _start + _perMonth * m - .6) {
        s.at(x + cw / 2, floor, sx: cw / 230, () {
          s.glow(0, -60, 150, const Color(0x80FFD68C), Rect.fromLTRB(-115, -150, 115, 0));
          s.cushion();
          s.at(0, -16, () => s.sleepingCat(t));
        });
      }
      var left = x + 4;
      for (final (i, thing) in _byMonth[m].indexed) {
        final w = thing.width * scale, h = thing.height * scale, k = (t - _arrival(m, i)) / .24;
        if (k > 0) {
          // Pushed in from the front.
          final close = easeOut(k);
          s.at(left + w / 2, floor - h / 2, sx: 1.5 - .5 * close, () {
            if (close < 1) s.rect(const Color(0x4D000000), -w / 2 + 4, -h / 2 + 6, w, h);
            s.image(thing.standing, -w / 2, -h / 2, w, h, alpha: math.min(1, k * 3));
          });
        }
        left += w + 1;
      }
      s.fade(x, y, cw, 14, const [Color(0x73000000), Color(0x00000000)]);
      s.board(x - _frame / 2, floor, cw + _frame, _shelf);
      final dimmed = m == best ? 0.0 : lit;
      if (dimmed > 0) s.rect(Color.fromRGBO(14, 21, 24, dimmed * .4), x - _frame / 2, y - 1, cw + _frame, ch);
      final width = Stage.widthOf(words.months[m], 13), clear = 1 - dimmed * .45;
      s.round(paper.withValues(alpha: clear), x + 3, floor + 2.5, width + 12, _shelf - 5, 1.5);
      s.text(words.months[m], x + 9, floor + 14, 13, nearBlack.withValues(alpha: clear));
      final n = _shown(m, t);
      if (n > 0) {
        s.text('$n', x + cw - 5, floor + 14.5, 14, const Color(0xFF2B1A0B).withValues(alpha: clear), align: TextAlign.right);
      }
    }
    if (lit > 0) {
      final at = cell(best), rect = Rect.fromLTWH(at.dx, at.dy, cw, ch - 1);
      s.canvas.drawRect(
        rect.inflate(_frame),
        Paint()
          ..blendMode = BlendMode.screen
          ..shader = ui.Gradient.radial(rect.topCenter + Offset(0, inside * .4), cw * .9,
              [Color.fromRGBO(255, 224, 140, .5 * lit), const Color(0x00FFD678)]),
      );
      s.canvas.drawRect(
        rect.inflate(1),
        Paint()
          ..color = const Color(0xFFFFD98A).withValues(alpha: lit)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
    }
  }

  @override
  List<Cue> get cues {
    const scale = [0, 2, 4, 7, 9];
    return [
      for (var m = 0; m < 12; m++)
        if (_byMonth[m].isEmpty)
          cue(_start + _perMonth * m - .1, Noise.purr, gain: .8)
        else ...[
          for (var i = 0; i < _byMonth[m].length; i++) cue(_arrival(m, i) + .14, Noise.book, gain: .3, tone: 1.6),
          note(_start + _perMonth * m + .16, 62 + scale[m % 5] + 12 * (m ~/ 5),
              gain: .45 + .09 * math.min(6, _byMonth[m].length)),
        ],
      cue(_full + .15, Noise.air, gain: .7),
      for (final (i, n) in const [62, 69, 74, 78].indexed) note(_back + .4 + i * .07, n, gain: .8),
    ];
  }
}
