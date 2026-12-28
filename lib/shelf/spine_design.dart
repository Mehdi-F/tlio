import 'dart:math' as math;

import 'package:flutter/painting.dart';

import 'spine_colors.dart';

/// How a spine is dressed. Picked from the title, so that a book always looks
/// the same.
enum SpineStyle {
  /// The drawing of the cover goes on at the top and the bottom.
  wrap,

  /// A detail of the cover above the title, on its main colour.
  vignette,

  /// Cloth binding with rules, for books without a cover too.
  cloth,

  /// A sliver of the cover at each end, when the title needs all the room.
  plain,
}

/// The typefaces of the spines: real shelves never have only one.
enum SpineFace {
  condensed('BarlowCondensed', FontWeight.w800, 25, .04),
  serif('DMSerifDisplay', FontWeight.w400, 22, 0),
  slab('Bitter', FontWeight.w700, 22, 0),
  round('JosefinSans', FontWeight.w700, 22, .1);

  const SpineFace(this.family, this.weight, this.largest, this.drop);

  final String family;
  final FontWeight weight;
  final double largest;

  /// How far to lower the letters for them to look centred.
  final double drop;

  TextStyle style(double size, Color color) =>
      TextStyle(fontFamily: family, fontWeight: weight, fontSize: size, color: color, height: 1);
}

/// Thickness of a book on the shelf. Nobody knows the page count: an average
/// one.
double spineThickness(int? pages) => pages == null ? 40 : (23 + pages * .031).clamp(30, 74).roundToDouble();

/// Books are never all as tall as each other.
double spineHeight(String title, double shelf) => shelf - const [0, 9, 3, 14, 6, 11][title.length % 6];

typedef _Fit = ({double size, List<String> lines});

/// Everything needed to draw one spine at one size.
///
/// The title comes first, always: it has a plain area of its own, in a colour
/// that can be read, and when it lacks room it is the drawing that goes.
class SpineDesign {
  final SpineStyle style;
  final Color plate;
  final Color ink;

  /// Where the title's area starts and ends, from 0 at the top to 1.
  final double start;
  final double end;
  final SpineFace face;
  final double fontSize;
  final List<String> lines;

  /// Only when there is room left after the title.
  final String? author;

  const SpineDesign._({
    required this.style,
    required this.plate,
    required this.ink,
    required this.start,
    required this.end,
    required this.face,
    required this.fontSize,
    required this.lines,
    required this.author,
  });

  static const authorSize = 10.5;

  /// Below this the drawing gives its place to the title.
  static const _comfortable = 13.5;

  static final _known = <(String, String?, SpineColors, bool, Size), SpineDesign>{};

  factory SpineDesign.of({
    required String title,
    String? author,
    required SpineColors colors,
    required bool hasCover,
    required Size size,
  }) {
    if (_known.length > 600) _known.clear();
    return _known[(title, author, colors, hasCover, size)] ??= _compute(title, author, colors, hasCover, size);
  }

  static SpineDesign _compute(String title, String? author, SpineColors colors, bool hasCover, Size size) {
    final hash = stableHash(title);
    // Always in the colours of the cover. One in four used to be on white
    // paper, as some publishers do: among coloured covers it looked like a
    // picture that hadn't loaded.
    var style = hasCover
        ? const [SpineStyle.wrap, SpineStyle.vignette, SpineStyle.wrap, SpineStyle.vignette, SpineStyle.cloth][hash % 5]
        : SpineStyle.cloth;
    var face = SpineFace.values[(hash >> 4) % SpineFace.values.length];

    final picture = .045 + size.width * .9 / size.height + .03;
    var (start, end) = switch (style) {
      SpineStyle.wrap => (.17, .86),
      SpineStyle.vignette => (picture, .9),
      SpineStyle.cloth => (.16, .84),
      SpineStyle.plain => (.09, .93),
    };
    double room() => size.height * (end - start) - 10;
    var fit = _fit(title, face, size.width, room());
    if (fit.size < _comfortable) {
      style = SpineStyle.plain;
      start = .09;
      end = .93;
      fit = _fit(title, face, size.width, room());
      if (fit.size < _comfortable) {
        // Then the narrowest letters, then without the subtitle.
        for (final text in [title, _withoutSubtitle(title)]) {
          final narrow = _fit(text, SpineFace.condensed, size.width, room());
          if (narrow.size > fit.size) {
            fit = narrow;
            face = SpineFace.condensed;
          }
          if (fit.size >= 12) break;
        }
      }
    }
    if (fit.size < 12) fit = _cut(title, size.width, room());

    String? shownAuthor;
    final surname =
        author?.trim().split(RegExp(r'\s+')).lastWhere((w) => !const {'fils', 'père', 'jr', 'jr.'}.contains(w.toLowerCase()), orElse: () => '');
    if (surname != null && surname.isNotEmpty && fit.lines.length == 1 && size.width >= 30) {
      final used = _width(fit.lines.first, face) * fit.size + _width(surname, null) * authorSize;
      if (used + 16 < room()) shownAuthor = surname;
    }
    return SpineDesign._(
      style: style,
      plate: colors.main,
      ink: colors.ink,
      start: start,
      end: end,
      face: fit.size < 12.01 && fit.lines.last.endsWith('…') ? SpineFace.condensed : face,
      fontSize: fit.size,
      lines: fit.lines,
      author: shownAuthor,
    );
  }

  /// The largest title that fits, on one line or on two.
  static _Fit _fit(String title, SpineFace face, double width, double room) {
    final one = [width * .58, face.largest, room / _width(title, face)].reduce(math.min);
    final words = title.split(' ');
    double? widest;
    List<String>? two;
    for (var i = 1; i < words.length; i++) {
      final lines = [words.take(i).join(' '), words.skip(i).join(' ')];
      final w = math.max(_width(lines[0], face), _width(lines[1], face));
      if (widest == null || w < widest) {
        widest = w;
        two = lines;
      }
    }
    if (two != null) {
      final size = [(width - 5) / 2.06, 20.0, room / widest!].reduce(math.min);
      if (size > one * 1.12) return (size: size, lines: two);
    }
    return (size: one, lines: [title]);
  }

  static String _withoutSubtitle(String title) {
    final cut = title.indexOf(RegExp(r'\s*[:(\[]|\s[-–—]\s'));
    return cut > 2 ? title.substring(0, cut).trim() : title;
  }

  /// Last resort: the beginning of the title, at a size that can be read.
  static _Fit _cut(String title, double width, double room) {
    const face = SpineFace.condensed, size = 12.0;
    final lines = <String>[], count = width >= 29 ? 2 : 1;
    var rest = title.split(' ');
    while (rest.isNotEmpty && lines.length < count) {
      var taken = 1;
      while (taken < rest.length && _width(rest.take(taken + 1).join(' '), face) * size <= room) {
        taken++;
      }
      lines.add(rest.take(taken).join(' '));
      rest = rest.skip(taken).toList();
    }
    var last = lines.removeLast();
    if (rest.isNotEmpty || _width(last, face) * size > room) {
      while (last.length > 1 && _width('$last…', face) * size > room) {
        last = last.substring(0, last.length - 1);
      }
      last = '${last.trimRight()}…';
    }
    return (size: size, lines: [...lines, last]);
  }

  static const _any = Color(0xFF000000);
  static final _widths = <(String, SpineFace?), double>{};

  /// Width of [text] at size 1; without a face, in the author's.
  static double _width(String text, SpineFace? face) {
    if (_widths.length > 6000) _widths.clear();
    return _widths[(text, face)] ??= () {
      final painter = TextPainter(
        text: TextSpan(text: text, style: face?.style(100, _any) ?? authorStyle(_any).copyWith(fontSize: 100)),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      final width = painter.width / 100;
      painter.dispose();
      return math.max(width, .01);
    }();
  }

  static TextStyle authorStyle(Color color) => TextStyle(
      fontFamily: 'Barlow', fontWeight: FontWeight.w600, fontSize: authorSize, color: color, height: 1);
}
