import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:collection/collection.dart' show mergeSort;
import 'package:flutter/painting.dart';

import '../logic/progress.dart';
import '../logic/volumes.dart';
import '../logic/year_recap.dart';
import '../shelf/cover.dart';
import '../shelf/spine_book.dart' show colorsOf;
import '../shelf/spine_colors.dart';
import '../shelf/spine_design.dart';
import '../shelf/spine_painter.dart';
import '../utils/concurrency.dart';
import 'recap_words.dart';
import 'stage.dart';

/// A book or a volume, drawn once for the whole film.
class ReadThing {
  final DateTime on;

  /// Null for a volume of a manga.
  final int? pages;

  /// On a shelf.
  final ui.Image standing;
  final double width;
  final double height;

  /// In a pile, with its true thickness: a tenth of a centimetre is one.
  final ui.Image lying;
  final double thickness;

  const ReadThing({
    required this.on,
    required this.pages,
    required this.standing,
    required this.width,
    required this.height,
    required this.lying,
    required this.thickness,
  });

  /// From 0.
  int get month => on.month - 1;
}

/// An index card: a book, or the volumes of a series.
class IndexCard {
  final String title;
  final List<String> lines;
  final ui.Image? cover;
  final SpineColors colors;

  const IndexCard({required this.title, required this.lines, required this.cover, required this.colors});
}

/// The thickest book, larger than the others.
typedef ThickestBook = ({ReadBook book, ui.Image spine, double width, double height, ui.Image? cover, SpineColors colors});

/// The most read series, its volumes side by side.
typedef TopSeries = ({ReadSeries series, List<ui.Image> volumes});

/// All the film needs: the figures, the words, and every picture ready.
class RecapStory {
  final YearRecap recap;
  final RecapWords words;
  final String reader;
  final List<ReadThing> things;
  final List<IndexCard> cards;

  /// How many titles have no card, when there are too many.
  final int more;
  final ThickestBook? thickest;
  final TopSeries? topSeries;
  final List<ui.Image> _images;

  const RecapStory._({
    required this.recap,
    required this.words,
    required this.reader,
    required this.things,
    required this.cards,
    required this.more,
    required this.thickest,
    required this.topSeries,
    required List<ui.Image> images,
  }) : _images = images;

  void dispose() {
    for (final image in _images) {
      image.dispose();
    }
  }

  /// Height of a tall book, before any scaling.
  static const tallest = 200.0;
  static const volumeSize = Size(27, 176);
  static const _volumeThickness = 14.0, _pageThickness = .066, _mostCards = 36;

  /// Loads the covers and draws the spines. A cover that takes too long is
  /// done without.
  static Future<RecapStory> prepare(
    YearRecap recap, {
    required RecapWords words,
    required String reader,
    Duration patience = const Duration(seconds: 5),
  }) async {
    final images = <ui.Image>[];
    ui.Image keep(ui.Image image) {
      images.add(image);
      return image;
    }

    // One picture for several volumes: each is only loaded once.
    final urls = <String>{
      for (final b in recap.books) ?b.info.coverUrl,
      for (final s in recap.series) ...[
        ?s.info.coverUrl,
        for (final v in s.volumes) ?_pictureOf(s.info, v.number).url,
      ],
    };
    final covers = <String, ui.Image>{};
    var tooLate = false;
    await forEachBounded(urls.toList(), 8, (url) async {
      if (tooLate) return;
      final image = await CoverColors.load(url);
      if (image == null) return;
      tooLate ? image.dispose() : covers[url] = keep(image);
    }).timeout(patience, onTimeout: () => tooLate = true);

    // Fewer pixels each when there are a great many.
    final scale = math.min(3.0, math.sqrt(12e6 / (12000 * math.max(1, recap.total))));
    final things = <ReadThing>[];
    for (final b in recap.books) {
      final info = b.info, width = spineThickness(b.pages), height = spineHeight(info.title, RecapStory.tallest);
      final thickness = math.max(20.0, b.pages * _pageThickness);
      things.add(ReadThing(
        on: b.on,
        pages: b.pages,
        standing: keep(await _spine(info, covers[info.coverUrl], Size(width, height), scale)),
        width: width,
        height: height,
        lying: keep(await _spine(info, covers[info.coverUrl], Size(thickness, height), scale, lying: true)),
        thickness: thickness,
      ));
    }
    for (final s in recap.series) {
      for (final v in s.volumes) {
        final standing = keep(await _volume(s.info, v.number, covers, volumeSize, scale));
        things.add(ReadThing(
          on: v.on,
          pages: null,
          standing: standing,
          width: volumeSize.width,
          height: volumeSize.height,
          lying: keep(await _lyingVolume(standing, words.volume(v.number), scale)),
          thickness: _volumeThickness,
        ));
      }
    }

    // Volumes marked in one go share the same moment: they stay in order.
    mergeSort(things, compare: (a, b) => a.on.compareTo(b.on));

    ThickestBook? thickest;
    if (recap.thickest case final book?) {
      final info = book.info, size = Size(spineThickness(book.pages), RecapStory.tallest);
      final url = info.coverUrl;
      final large = url == null || tooLate
          ? null
          : await CoverColors.load(url, large: true).timeout(const Duration(seconds: 2), onTimeout: () => null);
      thickest = (
        book: book,
        spine: keep(await _spine(info, covers[url], size, 7)),
        width: size.width,
        height: size.height,
        cover: large == null ? covers[url] : keep(large),
        colors: colorsOf(info, CoverColors.of(url)),
      );
    }

    TopSeries? topSeries;
    if (recap.series.firstOrNull case final series?) {
      topSeries = (
        series: series,
        volumes: [
          // Past thirty they would be mere slivers.
          for (final v in series.volumes.take(30))
            keep(await _volume(series.info, v.number, covers, volumeSize, scale < 3 ? 3 : 4)),
        ],
      );
    }

    final cards = [
      for (final b in recap.books)
        IndexCard(
          title: b.info.title,
          lines: [?b.info.author, words.pages(b.pages), words.readIn(b.on.month - 1)],
          cover: covers[b.info.coverUrl],
          colors: colorsOf(b.info, CoverColors.of(b.info.coverUrl)),
        ),
      for (final s in recap.series)
        IndexCard(
          title: s.info.title,
          lines: [
            words.manga,
            words.volumeRange([for (final v in s.volumes) v.number]),
            words.readBetween([for (final v in s.volumes) v.on.month - 1]),
          ],
          cover: covers[s.info.coverUrl] ?? covers[_pictureOf(s.info, s.volumes.first.number).url],
          colors: colorsOf(s.info, CoverColors.of(s.info.coverUrl)),
        ),
    ];
    return RecapStory._(
      recap: recap,
      words: words,
      reader: reader,
      things: things,
      cards: cards.take(_mostCards).toList(),
      more: math.max(0, cards.length - _mostCards),
      thickest: thickest,
      topSeries: topSeries,
      images: images,
    );
  }

  static ({String? url, int index, int count}) _pictureOf(TitleInfo info, int number) {
    final shown = math.max(info.total ?? 0, number);
    final slot = pictureSlot(number, shown, volumeSize.width / (volumeSize.height - VolumePainter.label));
    final first = number - slot.index;
    return (url: pictureFor(info, first, first + slot.count - 1), index: slot.index, count: slot.count);
  }

  static Future<ui.Image> _spine(TitleInfo info, ui.Image? cover, Size size, double scale, {bool lying = false}) {
    final painter = SpinePainter(
      design: SpineDesign.of(
        title: info.title,
        author: info.author,
        colors: colorsOf(info, CoverColors.of(info.coverUrl)),
        hasCover: cover != null,
        size: size,
      ),
      cover: cover,
      wall: nearBlack,
    );
    if (!lying) return record(size.width, size.height, scale, (canvas) => painter.paint(canvas, size));
    return record(size.height, size.width, scale, (canvas) {
      canvas
        ..translate(size.height, 0)
        ..rotate(math.pi / 2);
      painter.paint(canvas, size);
    });
  }

  static Future<ui.Image> _volume(TitleInfo info, int number, Map<String, ui.Image> covers, Size size, double scale) {
    final place = _pictureOf(info, number);
    final painter = VolumePainter(
      picture: covers[place.url] ?? covers[info.coverUrl],
      colors: colorsOf(info, CoverColors.of(info.coverUrl)),
      index: place.index,
      count: place.count,
      number: number,
      read: true,
      wall: nearBlack,
    );
    return record(size.width, size.height, scale, (canvas) => painter.paint(canvas, size));
  }

  static Future<ui.Image> _lyingVolume(ui.Image standing, String label, double scale) {
    final length = volumeSize.height;
    return record(length, _volumeThickness, scale, (canvas) {
      final s = Stage(canvas, Size(length, _volumeThickness));
      s.at(0, _volumeThickness, angle: -math.pi / 2, () => s.image(standing, 0, 0, _volumeThickness, length));
      s.rect(paper, length - 40, 0, 40, _volumeThickness);
      s.text(label, length - 20, 11, 10.5, nearBlack, align: TextAlign.center, within: 34);
      s.fade(0, 0, length, _volumeThickness,
          const [Color(0x4DFFFFFF), Color(0x00FFFFFF), Color(0x66000000)], const [0, .3, 1]);
    });
  }
}
