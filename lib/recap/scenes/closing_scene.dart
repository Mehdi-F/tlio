import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../../sound/soundtrack.dart';
import '../cat.dart';
import '../props.dart';
import '../recap_story.dart';
import '../scene.dart';
import '../stage.dart';

/// The year on two shelves, its figures, and the place kept for the next one.
/// It stays on screen, with room at the bottom for a button.
class ClosingScene extends RecapScene {
  ClosingScene(super.story);

  static const _white = Color(0xFFFFFFFF);

  /// What the cat needs at the end of the second shelf.
  static const _catRoom = 130.0;

  @override
  double get duration => 6;

  List<({String value, String unit})> get _figures {
    final r = story.recap;
    return [
      if (r.books.isNotEmpty) (value: words.number(r.books.length), unit: words.unit('books', r.books.length)),
      if (r.volumes > 0) (value: words.number(r.volumes), unit: words.unit('volumes', r.volumes)),
      if (r.pages > 0) (value: words.number(r.pages), unit: words.unit('pages', r.pages)),
    ];
  }

  @override
  String get says {
    final goal = story.recap.goal;
    return '${[for (final f in _figures) '${f.value} ${f.unit}'].join(', ')}.'
        '${goal == null ? '' : ' ${words.goal(goal, story.recap.total)}'}';
  }

  @override
  void paint(Stage s, double t) {
    s.canvas.drawRect(s.all, Paint()..color = const Color(0xFF1F6B5A));
    s.glow(s.w / 2, -20, s.h * .7, const Color(0x42FFF0BE));
    final row = math.min(s.h * .155, 124.0), lower = s.h * .86, upper = lower - row - 34;
    final under = _paintSign(s, t) + 10, room = upper - row - 14 - under;

    s.rise(t, .5, () {
      final size = math.min(room * .38, 128.0);
      s.text('${words.year}', s.w / 2, under + size * .86 + room * .04, size, _white, align: TextAlign.center);
    });
    s.rise(t, .8, () {
      final figures = _figures;
      for (final (i, f) in figures.indexed) {
        final x = s.w / 2 + (i - (figures.length - 1) / 2) * s.w * .29, y = under + room * .64;
        s.text(f.value, x, y, math.min(38, room * .19), _white, align: TextAlign.center, within: s.w * .27);
        s.text(f.unit, x, y + 20, 17, const Color(0xFFE3F1EB), align: TextAlign.center, lettering: Lettering.body);
      }
    });
    if (story.recap.goal case final goal?) {
      s.rise(
        t,
        1.05,
        () => s.text(words.goal(goal, story.recap.total), s.w / 2, under + room * .96, 17, const Color(0xFFFFE3A8),
            align: TextAlign.center, lettering: Lettering.body, within: s.w - 40),
      );
    }
    _paintShelves(s, t, row, upper, lower);
  }

  /// Swings a little, less and less. Returns where it ends.
  double _paintSign(Stage s, double t) {
    final w = math.min(s.w - 90, 280.0), h = w * .27, cord = math.max(74.0, s.h * .1);
    final angle = .16 * math.exp(-t * .75) * math.sin(t * 4.2 + 1);
    s.at(s.w / 2, -10 - (1 - overshoot(t / .6)) * 160 - s.top, angle: angle, () {
      s.at(0, s.top, () {
        const green = Color(0xFF17443A), rope = Color(0xFFD8C9A2);
        s.line(rope, 2.5, 0, -s.top, -w * .36, cord);
        s.line(rope, 2.5, 0, -s.top, w * .36, cord);
        s.round(const Color(0x40000000), -w / 2 + 3, cord + 5, w, h, 8);
        s.round(paper, -w / 2, cord, w, h, 8);
        s.canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(-w / 2 + 6, cord + 6, w - 12, h - 12), const Radius.circular(4)),
          Paint()
            ..color = green
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
        s.text('The Library Is Open', 0, cord + h * .64, w * .127, green, align: TextAlign.center);
      });
    });
    return cord + h;
  }

  void _paintShelves(Stage s, double t, double row, double upper, double lower) {
    final things = story.things;
    double length(Iterable<ReadThing> of) => of.fold(0, (w, x) => w + x.width + 3);
    final all = length(things), first = s.w - 32, second = s.w - 32 - _catRoom;
    // As many on the first shelf as its length allows, all at the same scale.
    var cut = 0;
    var taken = 0.0;
    while (cut < things.length && taken + things[cut].width + 3 <= all * first / (first + second) + 8) {
      taken += things[cut++].width + 3;
    }
    final scale = [
      (row - 8) / RecapStory.spineHeight,
      if (taken > 0) first / taken,
      if (all > taken) second / (all - taken),
    ].reduce(math.min);

    for (final (shelf, bottom) in [upper, lower].indexed) {
      var x = 16.0;
      for (final (i, thing) in (shelf == 0 ? things.take(cut) : things.skip(cut)).indexed) {
        final k = easeOut((t - .7 - shelf * .35 - i * math.min(.028, 1 / things.length)) / .35);
        final w = thing.width * scale, h = thing.height * scale;
        if (k > 0) s.image(thing.standing, x, bottom - h - (1 - k) * 26, w, h, alpha: k);
        x += (thing.width + 3) * scale;
      }
      s.rect(const Color(0x33000000), 0, bottom + 14, s.w, 8);
      s.board(0, bottom, s.w, 15);
      if (shelf == 0) continue;
      final middle = (math.max(x, 16) + s.w) / 2 + 2, size = math.min((s.w - x - 20) / 215, .72);
      s.rise(t, 1.6, () => s.at(middle, bottom, sx: size, () => s.sleepingCat(t)));
      s.rise(t, 2, () {
        s.round(paper, middle - 29, bottom - 3, 58, 21, 2);
        s.text('${words.year + 1}', middle, bottom + 14, 19, nearBlack, align: TextAlign.center);
      });
    }
  }

  @override
  List<Cue> get cues => [
        cue(.3, Noise.book, gain: .4, tone: -1.8),
        cue(.32, Noise.creak),
        for (var i = 0; i < math.min(story.things.length, 60); i += 3) cue(.8 + i * .026, Noise.book, gain: .18, tone: 4.5),
        for (final (at, n) in const [(.55, 50), (.55, 57), (.72, 62), (.9, 66), (1.1, 69), (1.35, 74), (1.9, 78)])
          note(at, n, gain: .85),
        cue(2.4, Noise.purr),
      ];
}
