import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../../sound/soundtrack.dart';
import '../props.dart';
import '../scene.dart';
import '../stage.dart';

/// The library card at the end of a book: twelve months stamped one after the
/// other, then the year.
class LoanCardScene extends RecapScene {
  LoanCardScene(super.story);

  /// When each month is stamped, faster and faster.
  static final _months = () {
    var at = .95;
    return [
      for (var i = 0; i < 12; i++)
        () {
          final now = at;
          at += lerp(.29, .15, i / 11);
          return now;
        }(),
    ];
  }();
  static final _year = _months.last + .15 + .75;

  static const _ink = [Color(0xFF2B3F93), Color(0xFF8E2A3A)], _red = Color(0xFFC2272D);

  late final List<ui.Image> _marks;
  late final ui.Image _yearMark;

  /// How askew each month was stamped.
  static final _askew = () {
    final random = math.Random(4);
    return [for (var i = 0; i < 12; i++) (random.nextDouble() - .5) * .13];
  }();

  @override
  double get duration => _year + 2.7;

  @override
  String get says => '${words['yourYear']} ${words.year}';

  @override
  Future<void> prepare() async {
    _marks = [
      for (var i = 0; i < 12; i++)
        await inkMark(112, 34, seed: 20 + i, wear: .7, draw: (s) {
          s.text('${words.stamps[i]} ${words.year}', 56, 26, 27, _ink[i % 5 == 2 ? 1 : 0],
              align: TextAlign.center, within: 108);
        }),
    ];
    _yearMark = await inkMark(300, 168, seed: 3, wear: .55, draw: (s) {
      for (final (inset, width, radius) in const [(5.0, 7.0, 10.0), (13.0, 2.0, 5.0)]) {
        s.canvas.drawRRect(
          RRect.fromRectAndRadius((Offset.zero & s.size).deflate(inset), Radius.circular(radius)),
          Paint()
            ..color = _red
            ..style = PaintingStyle.stroke
            ..strokeWidth = width,
        );
      }
      s.text(words['yourYear'], 150, 46, 31, _red, align: TextAlign.center, within: 260);
      s.text('${words.year}', 150, 143, 122, _red, align: TextAlign.center);
    });
  }

  @override
  void dispose() {
    for (final mark in _marks) {
      mark.dispose();
    }
    _yearMark.dispose();
  }

  @override
  void paint(Stage s, double t) {
    _paintDesk(s);
    final cw = math.min(s.w * .86, s.h * .56), ch = math.min(s.h * .76, cw * 1.78);
    final trembling = shake(t, _year, 9), arrived = easeOut(t / .6);
    s.at(
      s.w / 2 + trembling.dx,
      s.h * .55 + (1 - arrived) * s.h + trembling.dy,
      angle: -.03 + (1 - arrived) * .16,
      () => s.at(-cw / 2, -ch / 2, () => _paintCard(s, t, cw, ch)),
    );
  }

  void _paintDesk(Stage s) {
    s.canvas.drawRect(s.all, Paint()..color = const Color(0xFF23483D));
    final random = math.Random(5);
    for (var i = 0; i < 260; i++) {
      s.rect(i.isOdd ? const Color(0x0DFFFFFF) : const Color(0x0D000000), random.nextDouble() * s.w,
          random.nextDouble() * s.h, 1.4, 5);
    }
    s.glow(s.w * .2, s.h * .12, s.h * .75, const Color(0x4DFFE296));
  }

  void _paintCard(Stage s, double t, double cw, double ch) {
    s.round(const Color(0x47000000), 6, 10, cw, ch, 8);
    s.round(const Color(0xFFDDE9E1), 0, 0, cw, ch, 6);
    final margin = cw * .07, top = ch * .2;
    final row = (ch - top - ch * .05) / 9.4, column = (cw - margin * 2) / 2;
    Offset place(int month) => Offset(margin + column * (month % 2 + .5), top + row * (month ~/ 2 + .5));

    s.clip(Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, cw, ch), const Radius.circular(6))), () {
      s.glow(0, 0, cw * 1.1, const Color(0x8CFFFAD7), Rect.fromLTWH(0, 0, cw, ch));
      final x = s.logo(margin, ch * .145, cw * .2) + 10;
      s.text('The Library Is Open', x, ch * .095, cw * .083, const Color(0xFF17443A), within: cw - x - margin);
      s.text(words['loanCard'], x, ch * .137, 15, const Color(0xFF3C5F56), lettering: Lettering.body);
      s.rect(_red, 0, top - 8, cw, 1.6);
      for (var i = 0; i <= 9; i++) {
        s.rect(const Color(0x6B345C96), margin, top + row * i, cw - margin * 2, 1);
      }
      s.rect(const Color(0x6B345C96), cw / 2, top, 1, row * 9);

      final size = math.min(1.0, column / 118);
      for (var i = 0; i < 12 && t >= _months[i]; i++) {
        final at = place(i);
        s.at(
          at.dx + (i * 37 % 9 - 4),
          at.dy + (i * 53 % 7 - 3),
          angle: _askew[i],
          () => s.image(_marks[i], -56 * size, -17 * size, 112 * size, 34 * size, alpha: .9, blend: BlendMode.multiply),
        );
      }
      if (t >= _year) {
        final w = cw * .86, h = w * .56;
        s.at(cw * .5, top + row * 7.4, angle: -.1,
            () => s.image(_yearMark, -w / 2, -h / 2, w, h, alpha: .94, blend: BlendMode.multiply));
      }
      _paintSmallStamp(s, t, cw, place);
    });
    _paintLargeStamp(s, t, cw, top + row * 7.4 + cw * .2);

    // Somebody walked through the wet ink.
    for (final (i, (x, y, angle)) in const [(.62, .955, 1.26), (.76, .985, 1.33), (.88, .945, 1.29)].indexed) {
      if (t > _step(i)) s.pawPrint(cw * x, ch * y - 6, 1, angle, const Color(0xBF2B3F93));
    }
  }

  static double _step(int i) => _year + 1 + i * .24;

  /// Hops from month to month, then off the card.
  void _paintSmallStamp(Stage s, double t, double cw, Offset Function(int month) place) {
    if (t < _months.first - .45 || t >= _year) return;
    final next = _months.indexWhere((at) => t < at + .03);
    if (next < 0) {
      final away = seg(t, _months.last + .03, _months.last + .4), from = place(11);
      s.rubberStamp(from.dx + away * 180, from.dy + 14 - away * away * 420, cw * .3);
      return;
    }
    final from = next == 0 ? Offset(cw * .9, -120) : place(next - 1), to = place(next);
    final k = seg(t, next == 0 ? _months.first - .45 : _months[next - 1] + .03, _months[next]);
    final at = Offset.lerp(from, to, smooth(k))!, lift = math.sin(math.pi * math.min(1, k * 1.02)) * 46;
    s.rubberStamp(at.dx, at.dy + 14 - lift, cw * .3);
  }

  void _paintLargeStamp(Stage s, double t, double cw, double y) {
    if (t <= _year - .3 || t >= _year + .5) return;
    final up = t < _year
        ? 1 - math.pow(seg(t, _year - .3, _year), 2).toDouble()
        : math.pow(seg(t, _year + .09, _year + .5), 1.6).toDouble();
    s.at(0, -up * (s.h + 60), angle: -.05, () => s.rubberStamp(cw * .47, y, cw * .84, cw * .4));
  }

  @override
  List<Cue> get cues => [
        cue(.1, Noise.air, gain: .6),
        for (final (i, at) in _months.indexed) cue(at, Noise.stamp, gain: i.isEven ? .75 : 1),
        cue(_year, Noise.boom),
        cue(_year, Noise.stamp, gain: .4),
        for (var i = 0; i < 3; i++) cue(_step(i), Noise.pat),
      ];
}
