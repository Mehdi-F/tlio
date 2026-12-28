import 'dart:math' as math;
import 'dart:ui' show Color;

import 'package:flutter/foundation.dart' show listEquals;

/// A number that is always the same for the same text. `String.hashCode`
/// isn't: it may change from one launch to the next, and between the app and
/// the site.
int stableHash(String text) {
  var h = 7;
  for (final unit in text.codeUnits) {
    h = (h * 31 + unit) & 0x3fffffff;
  }
  return h;
}

/// Contrast between two colours, from 1 (the same) to 21 (black on white).
double contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return (math.max(x, y) + .05) / (math.min(x, y) + .05);
}

const _paper = Color(0xFFFFFFFF), _black = Color(0xFF000000);

/// The first of [candidates] that can be read on [background], or else white
/// or black.
Color readableOn(Color background, [Iterable<Color> candidates = const []]) {
  for (final c in candidates) {
    if (contrast(c, background) >= 4.5) return c;
  }
  // One of the two always can.
  return contrast(_paper, background) >= 4.5 ? _paper : _black;
}

/// The colours a book is dressed with: those of its cover, or a cloth picked
/// from its name when there is no cover.
class SpineColors {
  /// The strongest first.
  final List<Color> all;

  const SpineColors(this.all);

  @override
  bool operator ==(Object other) => other is SpineColors && listEquals(other.all, all);

  @override
  int get hashCode => Object.hashAll(all);

  Color get main => all.first;
  Color get ink => readableOn(main, all.skip(1));

  /// Width and height of the reduced cover [fromPixels] works on.
  static const sampleWidth = 24, sampleHeight = 36;

  /// The colours that cover most of [rgba], the bright ones counting a little
  /// more: a red title on a grey photo is what one remembers.
  static SpineColors? fromPixels(List<int> rgba) {
    final groups = <int, ({double weight, int count, int r, int g, int b})>{};
    for (var i = 0; i + 3 < rgba.length; i += 4) {
      final r = rgba[i], g = rgba[i + 1], b = rgba[i + 2];
      if (rgba[i + 3] < 128) continue;
      final spread = (math.max(r, math.max(g, b)) - math.min(r, math.min(g, b))) / 255;
      final key = (r >> 5) << 6 | (g >> 5) << 3 | b >> 5;
      final e = groups[key] ?? (weight: 0.0, count: 0, r: 0, g: 0, b: 0);
      groups[key] = (weight: e.weight + 1 + spread * 1.2, count: e.count + 1, r: e.r + r, g: e.g + g, b: e.b + b);
    }
    if (groups.isEmpty) return null;
    final sorted = groups.values.toList()..sort((a, b) => b.weight.compareTo(a.weight));
    return SpineColors([
      for (final e in sorted.take(5)) Color.fromARGB(255, e.r ~/ e.count, e.g ~/ e.count, e.b ~/ e.count),
    ]);
  }

  static const _cloths = [
    0xFF1F4E46, 0xFF7A2230, 0xFF243B66, 0xFF3C2F55, 0xFF5B3A22, 0xFF2D5A3A, 0xFF8C3B23, 0xFF35424A, //
  ];

  factory SpineColors.cloth(String seed) =>
      SpineColors([Color(_cloths[stableHash(seed) % _cloths.length]), const Color(0xFFF3E6C6)]);

  /// From AniList's own idea of the main colour of a cover, `#e4a15d`.
  static SpineColors? tryHex(String? hex) {
    final value = hex == null ? null : int.tryParse(hex.replaceFirst('#', ''), radix: 16);
    return value == null ? null : SpineColors([Color(0xFF000000 | value)]);
  }

  List<int> toJson() => [for (final c in all) c.toARGB32()];

  static SpineColors? fromJson(Object? json) =>
      json is List && json.isNotEmpty ? SpineColors([for (final v in json) Color((v as num).toInt())]) : null;
}
