import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../../sound/soundtrack.dart';
import '../props.dart';
import '../recap_story.dart';
import '../scene.dart';
import '../stage.dart';

/// The catalogue: a drawer opens, and every title goes by on its card.
class CardDrawerScene extends RecapScene {
  CardDrawerScene(super.story) : _step = math.min(.52, 10.5 / (story.cards.length + 1));

  /// How long each card stays, turning included.
  final double _step;

  static const _start = 2.1, _turning = .24;
  static const _tabs = [Color(0xFFE2574C), Color(0xFFF2B530), Color(0xFF3F8FC4), Color(0xFF22A183)];

  List<IndexCard> get _cards => story.cards;
  double get _lastCard => _start + _step * _cards.length;

  late final ui.Image _mark;

  @override
  double get duration => _lastCard + 2.6;

  @override
  String get says => '${words['everything']} : ${[for (final c in _cards) c.title].join(', ')}.';

  @override
  Future<void> prepare() async {
    final r = story.recap, red = const Color(0xFFC2272D);
    final lines = [
      if (r.books.isNotEmpty) words.books(r.books.length),
      if (r.series.isNotEmpty)
        r.books.isEmpty ? words.volumes(r.volumes) : words.series(r.series.length),
    ];
    _mark = await inkMark(260, 130, seed: 9, draw: (s) {
      s.canvas.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(4, 4, 252, 122), const Radius.circular(9)),
        Paint()
          ..color = red
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6,
      );
      for (final (i, line) in lines.indexed) {
        s.text(line, 130, lines.length == 1 ? 80 : 54.0 + i * 50, 44, red, align: TextAlign.center, within: 230);
      }
    });
  }

  @override
  void dispose() => _mark.dispose();

  @override
  void paint(Stage s, double t) {
    if (t < 1.75) _paintCabinet(s, t);
    s.veil(seg(t, 1.25, 1.75), () => _paintDrawer(s, t));
  }

  /// The whole cabinet, then closer and closer to this year's drawer.
  void _paintCabinet(Stage s, double t) {
    final k = easeInOut(seg(t, .55, 1.55)), w = (s.w - 20) / 3, y = s.h * .52;
    const h = 74.0;
    s.at(s.w / 2, lerp(y, s.h * .8, k), sx: lerp(1, 3.1, k), () {
      s.rect(const Color(0xFF6B4021), -s.w * 2, -s.h * 2, s.w * 4, s.h * 4);
      for (var j = -7; j <= 7; j++) {
        for (var i = -2; i <= 2; i++) {
          if (i == 0 && j == 0) continue;
          final letter = ((j + 7) * 3 + i + 2) % 13 * 2;
          final label = '${String.fromCharCode(65 + letter)} – ${String.fromCharCode(66 + letter)}';
          s.at(i * w, j * (h + 6), () => _paintFront(s, w - 6, h, label, 13.5));
        }
      }
      final out = easeOut((t - .12) / .4) * 7;
      s.rect(const Color(0xFF2A170A), -(w - 6) / 2, -h / 2, w - 6, h);
      s.rect(const Color(0x66000000), -(w - 6) / 2, -h / 2 + out * 2, w - 6, h + out);
      s.at(0, out, sx: 1 + out * .012, () => _paintFront(s, w - 6, h, '${words.year}', 16));
    });
  }

  void _paintFront(Stage s, double w, double h, String label, double size) {
    s.fade(-w / 2, -h / 2, w, h, const [Color(0xFFC48E58), Color(0xFFA97141), Color(0xFF8A5830)], const [0, .08, 1]);
    s.canvas.drawRect(
      Rect.fromLTWH(-w / 2 + .6, -h / 2 + .6, w - 1.2, h - 1.2),
      Paint()
        ..color = const Color(0x80321604)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    s.round(const Color(0xFFC99A3C), -35, -h / 2 + 12, 70, 24, 2.5);
    s.rect(paper, -31, -h / 2 + 15.5, 62, 17);
    s.text(label, 0, -h / 2 + 29, size, nearBlack, align: TextAlign.center);
    s.handle(0, -h / 2 + 43, 30);
  }

  void _paintDrawer(Stage s, double t) {
    s.fade(0, -s.top, s.w, s.h + s.top + s.bottom, const [Color(0xFF3A2312), Color(0xFF56341B), Color(0xFF3A2312)],
        const [0, .6, 1]);
    s.glow(s.w / 2, s.h * .35, s.h * .55, const Color(0x47FFD68C));
    s.text(words['everything'], s.w / 2, 112, 34, const Color(0xFFFFF3DD), align: TextAlign.center, within: s.w - 50);

    final w = s.w * .86, h = math.min(s.h * .5, w * 1.08), bottom = s.h * .8, last = _cards.length;
    final u = (t - _start) / _step, front = u.floor().clamp(0, last);
    final turned = u >= 0 && front < last ? smooth((u - front) * _step / _turning) : 0.0;
    const inside = Color(0xFF6B4021);
    for (var behind = math.min(9, last - front); behind >= 1; behind--) {
      final depth = behind - turned, width = w * (1 - depth * .014), left = s.w / 2 - width / 2;
      final top = bottom - h - depth * 7, shade = math.min(.5, depth * .055);
      s.rect(const Color(0x29000000), left + 2, top - 1.5, width, h);
      s.rect(mix(const Color(0xFFF5F2E6), inside, shade), left, top, width, h);
      s.canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(left + (front + behind) * 61 % (width - 70), top - 9, 54, 11),
          topLeft: const Radius.circular(4),
          topRight: const Radius.circular(4),
        ),
        Paint()..color = mix(_tabs[(front + behind) % 4], inside, shade),
      );
      if (behind == 1 && u >= 0) {
        s.at(s.w / 2, bottom - depth * 7, () => _paintCard(s, front + 1, w * lerp(1, .986, depth), h, t));
      }
    }
    // The one in front falls forward.
    if (turned < 1) {
      final angle = turned * math.pi / 2;
      s.at(s.w / 2, bottom, sx: 1 + math.sin(angle) * .12, sy: math.max(.001, math.cos(angle)), () {
        _paintCard(s, front, w, h, t);
        if (turned > 0) s.rect(Color.fromRGBO(0, 0, 0, turned * .4), -w / 2, -h, w, h);
      });
    }

    s.rect(const Color(0x59000000), 0, bottom - 26, s.w, 30);
    s.fade(0, bottom - 12, s.w, s.h - bottom + 12 + s.bottom, const [Color(0xFFE0B682), Color(0xFFB27C48), Color(0xFF7C4E2A)],
        const [0, .05, 1]);
    s.grain(0, bottom, s.w, s.h - bottom + s.bottom, 3, .18);
    final label = bottom + (s.h - bottom) * .4;
    s.round(const Color(0xFFC99A3C), s.w / 2 - 88, label - 31, 176, 48, 5);
    s.round(const Color(0xFFF2D489), s.w / 2 - 86, label - 29, 172, 2, 1);
    s.rect(paper, s.w / 2 - 78, label - 22, 156, 30);
    s.text(words['drawer'], s.w / 2, label + 2, 23, nearBlack, align: TextAlign.center, within: 146);
    s.handle(s.w / 2, label + 30, 74);
  }

  /// Card number [i], standing on the origin. The one after the last is
  /// signed.
  void _paintCard(Stage s, int i, double w, double h, double t) {
    final left = -w / 2, top = -h;
    s.clip(Path()..addRect(Rect.fromLTWH(left, top, w, h)), () {
      s.rect(const Color(0xFFF8F5EA), left, top, w, h);
      for (var q = 0; q < 9; q++) {
        s.rect(const Color(0x423C69A0), left, top + h * (.3 + q * .083), w, 1);
      }
      s.rect(const Color(0x80C83232), left, top + h * .215, w, 1.4);
      i < _cards.length ? _paintTitle(s, _cards[i], left, top, w, h) : _paintSignature(s, top, w, h, t);
      s.dot(const Color(0xFF5A3A20), 0, top + h * .935, 7);
    });
  }

  void _paintTitle(Stage s, IndexCard card, double left, double top, double w, double h) {
    final ch = h * .54, cw = ch * 2 / 3, x = left + w * .055, y = top + h * .285;
    s.text(card.title, x, top + h * .165, 33, nearBlack, within: w * .89);
    s.rect(const Color(0x40000000), x + 3, y + 4, cw, ch);
    if (card.cover case final cover?) {
      s.cropped(cover, x, y, cw, ch);
    } else {
      s.rect(card.colors.main, x, y, cw, ch);
      s.text(card.title, x + cw / 2, y + ch * .45, 16, card.colors.ink, align: TextAlign.center, within: cw - 14);
    }
    final beside = x + cw + w * .05;
    for (final (i, line) in card.lines.indexed) {
      s.text(line, beside, top + h * (.375 + i * .166), 19, nearBlack,
          lettering: Lettering.body, within: left + w - beside - 12);
    }
  }

  void _paintSignature(Stage s, double top, double w, double h, double t) {
    s.text(story.reader.isEmpty ? words['signedNobody'] : words.signed(story.reader), 0, top + h * .165, 34, nearBlack,
        align: TextAlign.center, within: w - 40);
    final k = seg(t, _lastCard + .65, _lastCard + .75);
    if (k > 0) {
      s.at(0, top + h * .52, angle: -.08, sx: (1.25 - .25 * k) * math.min(1, w / 300),
          () => s.image(_mark, -130, -65, 260, 130, alpha: k, blend: BlendMode.multiply));
    }
    if (story.more > 0) {
      s.text(words.more(story.more), 0, top + h * .82, 17, nearBlack, align: TextAlign.center, lettering: Lettering.body);
    }
  }

  @override
  List<Cue> get cues {
    const tune = [57, 60, 64, 67, 69, 72, 76, 72, 69, 67, 64, 60];
    return [
      cue(.1, Noise.slide),
      cue(.7, Noise.air, gain: .5),
      for (var i = 0; i < _cards.length; i++) ...[
        cue(_start + _step * i, Noise.card, gain: .9),
        note(_start + _step * i + .02, tune[i % 12], gain: .32),
      ],
      cue(_lastCard + .75, Noise.stamp),
      for (final (i, n) in const [57, 64, 69, 73].indexed) note(_lastCard + .8 + i * .06, n, gain: .7),
    ];
  }
}
