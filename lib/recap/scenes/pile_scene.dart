import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../../sound/soundtrack.dart';
import '../cat.dart';
import '../recap_story.dart';
import '../scene.dart';
import '../stage.dart';

/// Everything read, piled up, next to the library's cat.
class PileScene extends RecapScene {
  PileScene(super.story) {
    final random = math.Random(12), n = story.things.length;
    var y = 0.0;
    for (final (i, thing) in story.things.indexed) {
      _pile.add((
        thing: thing,
        at: _start + _falling * math.pow(i / n, .62) + .3,
        y: y,
        askew: (random.nextDouble() - .5) * 22,
      ));
      y += thing.thickness;
    }
    _height = y;
  }

  final _pile = <({ReadThing thing, double at, double y, double askew})>[];

  /// Ten to the centimetre.
  late final double _height;

  static const _start = .45, _falling = 6.0, _leap = _start + _falling + 1.35, _landed = _leap + .62;
  static const _ink = Color(0xFF17161B);

  @override
  Color get ink => _ink;

  @override
  double get duration => 11.6;

  String get _centimetres => '${words.number(math.max(1, (_height / 10).round()))} cm';

  bool get _countsPages => story.recap.books.isNotEmpty;

  @override
  String get says => '${_countsPages ? words.pages(story.recap.pages) : words.volumes(story.recap.volumes)}. '
      '$_centimetres ${words['ofReading']} ${words.cats(_height / 10)}.';

  @override
  void paint(Stage s, double t) {
    final floor = s.h * .935, x = s.w * .31;
    final grown = _pile.fold(0.0, (h, p) => h + p.thing.thickness * smooth((t - p.at + .35) / .6));
    // The camera steps back as the pile grows, and to make room for the cat.
    final headroom = lerp(110, 430, smooth(seg(t, _leap - .75, _leap + .05)));
    final scale = math.min(s.w / 384 * .62, (floor - math.max(206, s.h * .27)) / (grown + headroom));

    s.canvas.drawRect(s.all, Paint()..color = const Color(0xFFF2B530));
    s.dot(const Color(0xFFF8C955), x, floor, s.h * .52);
    s.rect(const Color(0xFFD9861F), 0, floor, s.w, s.h - floor + s.bottom);
    s.rect(const Color(0xFFEFA437), 0, floor, s.w, 5);

    final since = t - _landed;
    final jolt = since > 0 ? math.sin(since * 13) * .05 * math.exp(-since * 2.2) : 0.0;
    double sway(double height) =>
        (math.sin(t * 2.1) * .011 * math.min(1, grown / 500) + jolt) * height * height / math.max(300, _height);

    s.at(x, floor, sx: scale, () {
      s.oval(const Color(0x47783C00), 6, 2, 122, 9);
      var top = 0.0;
      for (final p in _pile) {
        final k = (t - p.at + .34) / .34;
        if (k <= 0) continue;
        final fall = k < 1 ? (1 - k * k) * (s.h / scale * .9) : 0.0, after = t - p.at;
        final squash = after > 0 && after < .16 ? math.sin(after / .16 * math.pi) * .12 : 0.0;
        final w = p.thing.height, h = p.thing.thickness;
        s.at(
          p.askew + sway(p.y),
          -p.y - fall,
          angle: k < 1 ? (1 - k) * .14 * p.askew.sign : 0,
          sx: 1 + squash * .3,
          sy: 1 - squash,
          () {
            s.image(p.thing.lying, -w / 2, -h, w, h);
            s.rect(const Color(0x2E3C1400), -w / 2, -1.4, w, 1.4);
          },
        );
        if (after > -.05) top = p.y + h;
      }
      _paintCat(s, t, math.min((s.w - x) / scale - 190, 250), top, sway(_height), jolt);
    });
    if (since > .35) _paintMeasure(s, t, x + 118 * scale + 16, floor, _height * scale);

    s.rise(t, .15, () {
      var n = 0;
      for (final p in _pile) {
        if (t > p.at) n += _countsPages ? p.thing.pages ?? 0 : 1;
      }
      s.text(words.number(n), 22, RecapScene.headlineY, RecapScene.headline, _ink, within: s.w - 44);
      s.text(words.unit(_countsPages ? 'pagesTurned' : 'piled', n), 23, 166, 27, _ink);
    });
  }

  /// Watches the pile go up, then jumps on it.
  void _paintCat(Stage s, double t, double x, double top, double sway, double jolt) {
    if (t < _leap) {
      s.at(x, 0, () {
        s.cat(
          t,
          lookX: -.9,
          lookY: ((top - 230) / 420).clamp(-.35, 1),
          blink: t % 3.1 > 2.96,
          squash: smooth(seg(t, _leap - .28, _leap)) * 1.4,
        );
      });
    } else if (t < _landed) {
      final k = seg(t, _leap, _landed);
      final y = lerp(150, _height + 110, 1 - math.pow(1 - k, 2.2).toDouble()) + math.sin(k * math.pi) * 210;
      s.at(lerp(x, 0, k), -y, () => s.leapingCat(lerp(.95, -.5, k)));
    } else {
      final since = t - _landed;
      s.at(sway, -_height, angle: jolt * .5, () {
        s.cat(
          t,
          lookX: lerp(-.6, .25, smooth(since / .8)),
          lookY: -.1,
          blink: (since > 1 && since < 1.2) || (since > 2.5 && since < 2.62),
          squash: since < .3 ? math.sin(since / .3 * math.pi) : 0,
        );
      });
    }
  }

  void _paintMeasure(Stage s, double t, double x, double floor, double height) {
    final top = floor - height * easeOut(seg(t, _landed + .35, _landed + .9));
    s.line(_ink, 2.5, x, floor - 1, x, top);
    s.line(_ink, 2.5, x - 7, floor - 1, x + 7, floor - 1);
    s.line(_ink, 2.5, x - 7, top, x + 7, top);
    s.rise(t, _landed + .6, () {
      final y = math.min(floor - height / 2, floor - 64), room = s.w - x - 28;
      s.text(_centimetres, x + 18, y + 8, 54, _ink, within: room);
      s.text(words['ofReading'], x + 18, y + 36, 17, _ink, lettering: Lettering.body, within: room);
      s.text(words.cats(_height / 10), x + 18, y + 58, 17, _ink, lettering: Lettering.body, within: room);
    });
  }

  @override
  List<Cue> get cues => [
        for (final (i, p) in _pile.indexed)
          if (p.thing.pages case final pages?)
            cue(p.at, Noise.book, gain: (.55 + pages / 1500).clamp(.5, 1), tone: _semitones(1.25 - pages / 1600))
          else
            cue(p.at, Noise.book, gain: .42, tone: _semitones(1.35 + i * .006)),
        cue(_leap, Noise.air, gain: .9),
        cue(_landed, Noise.book, gain: .8, tone: _semitones(.7)),
        cue(_landed + .12, Noise.creak),
        cue(_landed + .9, Noise.purr),
      ];

  /// Thick books sound lower.
  static double _semitones(double pitch) => 12 * math.log(pitch.clamp(.45, 1.6)) / math.ln2;
}
