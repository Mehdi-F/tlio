import 'dart:math' as math;

import '../models/library_item.dart';
import 'progress.dart';

typedef ReaderTitle = ({LibraryItem item, TitleInfo info});

/// What somebody has read in all.
class ReaderTotals {
  final int pages;
  final int volumes;

  /// The last one finished first.
  final List<ReaderTitle> finished;

  const ReaderTotals({required this.pages, required this.volumes, required this.finished});
}

/// A title in both libraries, and where each reader is.
class CommonTitle {
  final LibraryItem mine;
  final LibraryItem theirs;
  final TitleInfo info;

  const CommonTitle({required this.mine, required this.theirs, required this.info});

  bool get isManga => mine.type == 'manga';
}

/// Two libraries side by side.
class LibraryComparison {
  final ReaderTotals mine;
  final ReaderTotals theirs;

  /// The last read first, whoever read it.
  final List<CommonTitle> common;

  /// Those worth a look first: finished, then started, then the rest.
  final List<ReaderTitle> onlyMine;
  final List<ReaderTitle> onlyTheirs;

  const LibraryComparison({
    required this.mine,
    required this.theirs,
    required this.common,
    required this.onlyMine,
    required this.onlyTheirs,
  });
}

/// Compares two libraries. Titles [infoOf] knows nothing about count in the
/// totals, but aren't shown.
///
/// [setApart] holds what was added to one's own library since the page opened:
/// those stay where they were, among the other's books.
LibraryComparison compareLibraries({
  required List<LibraryItem> mine,
  required List<LibraryItem> theirs,
  required TitleInfo? Function(LibraryItem) infoOf,
  Set<String> setApart = const {},
}) {
  final myItems = {for (final i in mine) i.docId: i}, theirItems = {for (final i in theirs) i.docId: i};
  List<ReaderTitle> known(Iterable<LibraryItem> items) => [
        for (final i in items)
          if (infoOf(i) case final info?) (item: i, info: info),
      ];
  final common = [
    for (final (:item, :info) in known(mine))
      if (theirItems[item.docId] case final other? when !setApart.contains(item.docId))
        CommonTitle(mine: item, theirs: other, info: info),
  ];
  DateTime lastRead(CommonTitle t) => [
        for (final i in [t.mine, t.theirs]) lastReadAt(i) ?? DateTime(0),
      ].reduce((a, b) => a.isAfter(b) ? a : b);
  return LibraryComparison(
    mine: _totals(mine, known(mine)),
    theirs: _totals(theirs, known(theirs)),
    common: common..sort((a, b) => lastRead(b).compareTo(lastRead(a))),
    onlyMine: _worthALook(known(mine.where((i) => !theirItems.containsKey(i.docId)))),
    onlyTheirs: _worthALook(
      known(theirs.where((i) => !myItems.containsKey(i.docId) || setApart.contains(i.docId))),
    ),
  );
}

ReaderTotals _totals(List<LibraryItem> items, List<ReaderTitle> known) => ReaderTotals(
      pages: items.where((i) => i.type != 'manga').fold(0, (n, i) => n + readCount(i)),
      volumes: items.where((i) => i.type == 'manga').fold(0, (n, i) => n + readCount(i)),
      finished: [
        for (final t in known)
          if (isFinished(t.item, t.info)) t,
      ]..sort((a, b) => finishedOn(b.item).compareTo(finishedOn(a.item))),
    );

List<ReaderTitle> _worthALook(List<ReaderTitle> titles) {
  int rank(ReaderTitle t) => isFinished(t.item, t.info) ? 0 : (isStarted(t.item) ? 1 : 2);
  return titles
    ..sort((a, b) {
      final byRank = rank(a).compareTo(rank(b));
      return byRank != 0 ? byRank : a.info.title.compareTo(b.info.title);
    });
}

/// How far into a title somebody is, from 0 to 1, in their own edition. Null
/// when nobody knows how long it is.
double? shareRead(LibraryItem item, TitleInfo info) {
  final total = totalCount(item, info);
  return total == null || total <= 0 ? null : (readCount(item) / total).clamp(0.0, 1.0);
}

/// The last volume read, or 0.
int lastVolume(LibraryItem item) =>
    item.volumeReadAt.isEmpty ? readCount(item) : item.volumeReadAt.keys.map(int.tryParse).nonNulls.fold(0, math.max);
