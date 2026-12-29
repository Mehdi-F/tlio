import 'dart:math' as math;

import '../models/library_item.dart';
import '../services/book_service.dart';
import '../services/manga_service.dart';
import '../utils/concurrency.dart';
import 'progress.dart';

/// A book or comic finished during the year.
class ReadBook {
  final TitleInfo info;
  final int pages;
  final DateTime on;

  const ReadBook({required this.info, required this.pages, required this.on});
}

/// The volumes of a series read during the year, in order.
class ReadSeries {
  final TitleInfo info;
  final List<({int number, DateTime on})> volumes;

  const ReadSeries({required this.info, required this.volumes});
}

/// What was read in a year.
class YearRecap {
  final int year;

  /// In the order they were finished.
  final List<ReadBook> books;

  /// The most read first.
  final List<ReadSeries> series;
  final int? goal;

  const YearRecap({required this.year, required this.books, required this.series, this.goal});

  int get volumes => series.fold(0, (n, s) => n + s.volumes.length);
  int get pages => books.fold(0, (n, b) => n + b.pages);

  /// A volume counts as a book, as for the yearly goal.
  int get total => books.length + volumes;
  bool get isEmpty => total == 0;

  /// The one with the most pages.
  ReadBook? get thickest => books.isEmpty ? null : books.reduce((a, b) => b.pages > a.pages ? b : a);

  /// Books and volumes read each month.
  List<int> get monthly {
    final counts = List.filled(12, 0);
    for (final b in books) {
      counts[b.on.month - 1]++;
    }
    for (final v in series.expand((s) => s.volumes)) {
      counts[v.on.month - 1]++;
    }
    return counts;
  }

  /// The first of the best months, from 0.
  int get bestMonth => monthly.indexOf(monthly.reduce(math.max));
}

/// Titles that can't be looked up are left out.
Future<YearRecap> computeYearRecap({
  required List<LibraryItem> items,
  required BookService bookService,
  required MangaService mangaService,
  required int year,
  int? goal,
}) async {
  final books = <ReadBook>[], series = <ReadSeries>[];
  await forEachBounded(items, 8, (item) async {
    try {
      if (item.type == 'manga') {
        final volumes = [
          for (final e in item.volumeReadAt.entries)
            if (int.tryParse(e.key) case final number? when e.value.year == year) (number: number, on: e.value),
        ]..sort((a, b) => a.number.compareTo(b.number));
        if (volumes.isEmpty) return;
        final details = await mangaService.getDetails(int.parse(item.sourceId));
        final info = details.info.withVolumes(
          item.volumesOwn ?? await mangaService.volumesOut(details),
          await mangaService.volumeCovers(details),
        );
        series.add(ReadSeries(info: info, volumes: volumes));
      } else if (isStarted(item) && finishedOn(item).year == year) {
        final info = (await bookService.getDetails(item.sourceId)).info;
        if (isFinished(item, info)) books.add(ReadBook(info: info, pages: readCount(item), on: finishedOn(item)));
      }
    } catch (_) {
      // Nothing to show for it.
    }
  });
  return YearRecap(
    year: year,
    books: books..sort((a, b) => a.on.compareTo(b.on)),
    series: series
      ..sort((a, b) {
        final most = b.volumes.length.compareTo(a.volumes.length);
        return most != 0 ? most : a.info.title.compareTo(b.info.title);
      }),
    goal: goal,
  );
}
