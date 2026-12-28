import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:tlio/shelf/spine_colors.dart';
import 'package:tlio/shelf/spine_design.dart';

import '../test_screens/harness.dart' show loadTestFonts;

void main() {
  setUpAll(loadTestFonts);

  test('a spine is dressed in the main colour of the cover', () {
    final pixels = [
      for (var i = 0; i < 600; i++) ...const [20, 72, 74, 255],
      for (var i = 0; i < 264; i++) ...const [233, 180, 76, 255],
    ];
    final colors = SpineColors.fromPixels(pixels)!;
    expect(colors.main, const Color(0xFF14484A));
    expect(colors.ink, const Color(0xFFE9B44C));
    expect(SpineColors.fromPixels(const [0, 0, 0, 0]), isNull);
    expect(SpineColors.fromJson(colors.toJson()), colors);
  });

  test('the title can always be read on its background', () {
    for (var v = 0; v < 4096; v += 7) {
      final background = Color.fromARGB(255, (v >> 8) * 17, (v >> 4 & 15) * 17, (v & 15) * 17);
      final colors = SpineColors([background, Color.lerp(background, const Color(0xFF808080), .5)!]);
      expect(contrast(colors.ink, background), greaterThanOrEqualTo(4.5), reason: '$background');
    }
  });

  test('thickness follows the number of pages', () {
    expect(spineThickness(1400), greaterThan(spineThickness(600)));
    expect(spineThickness(40), 30);
    expect(spineThickness(5000), 74);
  });

  const titles = {
    'Germinal': 590,
    'Vingt mille lieues sous les mers': 620,
    'Le Tour du monde en 80 jours': 310,
    'La Machine à explorer le temps': 160,
    'Alice au pays des merveilles': 200,
    'Le Mystère de la chambre jaune': 340,
  };

  test('ordinary titles stand in full, at a size one can read', () {
    for (final e in titles.entries) {
      final d = SpineDesign.of(
        title: e.key,
        author: 'Jules Verne',
        colors: SpineColors.cloth(e.key),
        hasCover: true,
        size: Size(spineThickness(e.value), spineHeight(e.key, 186)),
      );
      expect(d.lines.join(' '), e.key);
      expect(d.fontSize, greaterThanOrEqualTo(12), reason: e.key);
    }
  });

  test('an endless title loses its subtitle, then its end, never its size', () {
    SpineDesign design(String title) => SpineDesign.of(
        title: title, colors: SpineColors.cloth(title), hasCover: true, size: const Size(30, 170));
    expect(design("Le Guide complet du jardinier : semer, planter, tailler et récolter toute l'année").lines.join(' '),
        'Le Guide complet du jardinier');
    final long = design("De l'art et de la manière de ranger une bibliothèque sans jamais retrouver aucun livre");
    expect(long.fontSize, 12);
    expect(long.lines.last, endsWith('…'));
  });
}
