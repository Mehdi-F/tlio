import 'package:flutter_test/flutter_test.dart';
import 'package:tlio/logic/friend_comparison.dart';
import 'package:tlio/logic/progress.dart';
import 'package:tlio/models/library_item.dart';

import '../test_screens/harness.dart';

void main() {
  const infos = {
    'book_a': TitleInfo(title: 'A', coverUrl: null, total: 200),
    'book_b': TitleInfo(title: 'B', coverUrl: null, total: 100),
    'book_c': TitleInfo(title: 'C', coverUrl: null, total: null),
    'manga_1': TitleInfo(title: 'M', coverUrl: null, total: 12),
    'manga_2': TitleInfo(title: 'N', coverUrl: null, total: 5, ongoing: true),
  };
  LibraryComparison compare(List<LibraryItem> mine, List<LibraryItem> theirs, {Set<String> setApart = const {}}) =>
      compareLibraries(mine: mine, theirs: theirs, infoOf: (i) => infos[i.docId], setApart: setApart);
  List<String> ids(Iterable<ReaderTitle> titles) => [for (final t in titles) t.item.docId];

  test('what each read, finished, shares and has alone', () {
    final c = compare(
      [book('a', pagesRead: 200), book('b', pagesRead: 40), series(1, read: 3)],
      [book('a', pagesRead: 20), series(1, read: 12), series(2, read: 5), book('c', pagesRead: 30)],
    );
    expect((c.mine.pages, c.mine.volumes), (240, 3));
    expect(ids(c.mine.finished), ['book_a']);
    expect((c.theirs.pages, c.theirs.volumes), (50, 17));
    // Up to date with a series that goes on isn't having finished it.
    expect(ids(c.theirs.finished), ['manga_1']);
    expect({for (final t in c.common) t.info.title}, {'A', 'M'});
    expect(ids(c.onlyMine), ['book_b']);
    expect(ids(c.onlyTheirs), ['book_c', 'manga_2']);
  });

  test('each reads their own edition', () {
    const info = TitleInfo(title: 'A', coverUrl: null, total: 200);
    expect(shareRead(book('a', pagesRead: 100), info), .5);
    expect(shareRead(book('a', pagesRead: 100, pagesTotal: 400), info), .25);
    expect(shareRead(book('a', pagesRead: 500), info), 1);
    expect(shareRead(book('c', pagesRead: 5), infos['book_c']!), isNull);
  });

  test('a book taken from the other stays among theirs until the next visit', () {
    final mine = [book('b')], theirs = [book('b', pagesRead: 10)];
    expect(compare(mine, theirs).common, hasLength(1));
    final apart = compare(mine, theirs, setApart: {'book_b'});
    expect(apart.common, isEmpty);
    expect(ids(apart.onlyTheirs), ['book_b']);
  });

  test('a title nobody knows still counts in the totals', () {
    final c = compare([book('zzz', pagesRead: 70)], [book('zzz', pagesRead: 30)]);
    expect((c.mine.pages, c.theirs.pages, c.common.length), (70, 30, 0));
  });
}
