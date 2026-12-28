import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../l10n/localization_context.dart';
import '../logic/progress.dart';
import '../models/library_item.dart';
import '../providers/library_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/titles_provider.dart';
import '../shelf/launch_intro.dart';
import '../shelf/pulled_book.dart';
import '../shelf/shelf.dart';
import '../shelf/spine_book.dart';
import '../theme/app_theme.dart';
import '../widgets/app_page_route.dart';
import '../widgets/empty_state.dart';
import '../widgets/library_sort_sheet.dart';
import '../widgets/media_tile.dart';
import 'shelf_wall_screen.dart';

enum _Filter { all, books, comics }

/// A title of the library with what is known of it. A title nobody could
/// look up still has its place on the shelf, under a name one can read:
/// never the catalogue's id.
typedef ShelvedTitle = ({LibraryItem item, TitleInfo info});

ShelvedTitle shelved(BuildContext context, LibraryItem item, TitlesProvider titles) => (
      item: item,
      info: titles[item] ??
          TitleInfo(
            title: context.tr(titles.hasFailed(item) ? 'title.unavailable' : 'books.noTitle'),
            coverUrl: null,
            total: null,
          ),
    );

String bookProgress(BuildContext context, ShelvedTitle book) {
  final total = totalCount(book.item, book.info), read = readCount(book.item);
  if (total == null) return read == 0 ? '' : context.trCount('books.pagesOnly', read);
  if (read == 0) return context.trCount('books.pages', total);
  return context
      .tr('books.pagesOf')
      .replaceAll('{read}', context.number(read))
      .replaceAll('{total}', context.number(total));
}

String bookLabel(BuildContext context, ShelvedTitle book) =>
    [book.info.title, ?book.info.author, bookProgress(context, book)].where((s) => s.isNotEmpty).join(', ');

class BooksScreen extends StatefulWidget {
  /// Changes each time the tab is opened again.
  final int visit;

  const BooksScreen({super.key, this.visit = 0});

  @override
  State<BooksScreen> createState() => _BooksScreenState();
}

class _BooksScreenState extends State<BooksScreen> {
  _Filter _filter = _Filter.all;
  LibrarySort _sort = LibrarySort.lastActivity;
  final _order = ShelfOrder();

  @override
  void didUpdateWidget(BooksScreen old) {
    super.didUpdateWidget(old);
    if (old.visit != widget.visit) _order.forget();
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final library = context.watch<LibraryProvider>(), titles = context.watch<TitlesProvider>();
    if (!library.isLoaded || !titles.isReady) return const Scaffold(body: ShelvesSkeleton());

    final all = _order.arrange(
      library.items.where((i) => i.type != 'manga').toList(),
      (items) => items..arrangeBy(_sort, (i) => titles[i]?.title),
    );
    final hasComics = all.any((i) => isComic(i, titles[i])), hasBooks = all.any((i) => !isComic(i, titles[i]));
    final filter = hasComics && hasBooks ? _filter : _Filter.all;
    final items = [
      for (final i in all)
        if (filter == _Filter.all || (filter == _Filter.comics) == isComic(i, titles[i])) i,
    ];
    final reading = <ShelvedTitle>[], toRead = <ShelvedTitle>[], finished = <ShelvedTitle>[];
    for (final i in items) {
      (isFinished(i, titles[i]) ? finished : isStarted(i) ? reading : toRead).add(shelved(context, i, titles));
    }
    final asList = settings.booksAsList;

    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.only(bottom: 28),
        children: [
          ShelfHeader(
            title: context.tr('books.title'),
            actions: [
              if (all.length > 1)
                IconButton(
                  icon: const Icon(Icons.sort),
                  tooltip: context.tr('common.sortBy'),
                  onPressed: () async {
                    final result = await showLibrarySortSheet(context, _sort);
                    if (result == null || !mounted) return;
                    setState(() => _sort = result);
                    _order.forget();
                  },
                ),
              const SizedBox(width: 4),
              ShelfSegments(
                labels: [context.tr('books.viewShelf'), context.tr('books.viewList')],
                selected: asList ? 1 : 0,
                onSelected: (i) => settings.setBooksAsList(i == 1),
              ),
            ],
          ),
          if (hasComics && hasBooks)
            Padding(
              padding: const EdgeInsets.fromLTRB(shelfMargin, 6, shelfMargin, 0),
              child: Wrap(
                spacing: 8,
                children: [
                  for (final (i, key) in const ['books.filterAll', 'books.filterBooks', 'books.filterComics'].indexed)
                    ChoiceChip(
                      label: Text(context.tr(key)),
                      selected: filter.index == i,
                      showCheckmark: false,
                      labelStyle: TextStyle(
                        fontFamily: 'Barlow',
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                        color: filter.index == i ? context.colorOnAccent : context.colorTextPrimary,
                      ),
                      onSelected: (_) => setState(() => _filter = _Filter.values[i]),
                    ),
                ],
              ),
            ),
          if (items.isEmpty) ...[
            Shelf(height: 212, shaded: false, boardKey: IntroTargets.board, child: const SizedBox()),
            EmptyState(icon: Icons.menu_book_outlined, message: context.tr('books.empty')),
          ] else if (asList) ...[
            ..._list(context.tr('books.inProgress'), reading),
            ..._list(context.tr('books.toRead'), toRead),
            ..._list(context.tr('books.finished'), finished),
          ] else ...[
            _ReadingShelf(books: reading),
            _row(context.tr('books.toRead'), toRead),
            _row(context.tr('books.finished'), finished),
          ],
        ],
      ),
    );
  }

  List<Widget> _list(String title, List<ShelvedTitle> books) => [
        if (books.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(shelfMargin, 20, shelfMargin, 6),
            child: Semantics(header: true, child: Text(title, style: displayStyle(21))),
          ),
        for (final b in books)
          Builder(
            builder: (context) {
              final total = totalCount(b.item, b.info), read = readCount(b.item);
              final underway = total != null && read > 0 && read < total;
              return MediaTile(
                key: ValueKey(b.item.docId),
                info: b.info,
                subtitle: bookProgress(context, b),
                trailing: underway
                    ? Text('${(read / total * 100).floor()} %', style: displayStyle(23, color: context.colorAccent))
                    : null,
                onTap: () => openItem(context, b.item, b.info),
              );
            },
          ),
      ];

  Widget _row(String label, List<ShelvedTitle> books) {
    if (books.isEmpty) return const SizedBox.shrink();
    const height = 186.0;
    return Shelf(
      label: label,
      trailing: context.trCount('books.count', books.length),
      onTap: books.length < 5
          ? null
          : () => Navigator.of(context).push(appRoute(
                builder: (_) => ShelfWallScreen(title: label, ids: [for (final b in books) b.item.docId]),
              )),
      height: height,
      child: ShelfRow(
        count: books.length,
        builder: (context, i) => SpineBook(
          key: ValueKey(books[i].item.docId),
          item: books[i].item,
          info: books[i].info,
          shelf: height,
          leaning: i == books.length - 1 && i > 1,
          semanticLabel: bookLabel(context, books[i]),
        ),
      ),
    );
  }
}

/// The books being read, larger, next to where the last one is at.
class _ReadingShelf extends StatelessWidget {
  final List<ShelvedTitle> books;

  const _ReadingShelf({required this.books});

  static const _height = 212.0, _gap = 5.0, _panel = 126.0;

  @override
  Widget build(BuildContext context) {
    final books = this.books;
    if (books.isEmpty) {
      return Shelf(
        label: context.tr('books.inProgress'),
        height: 110,
        shaded: false,
        boardKey: IntroTargets.board,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(shelfMargin, 0, shelfMargin, 16),
          child: Align(
            alignment: Alignment.bottomLeft,
            child: Text(context.tr('books.nothingStarted'), style: TextStyle(color: context.colorTextSecondary)),
          ),
        ),
      );
    }
    var last = books.first;
    for (final b in books) {
      final date = lastReadAt(b.item), latest = lastReadAt(last.item);
      if (date != null && (latest == null || date.isAfter(latest))) last = b;
    }
    Widget book(int i) => KeyedSubtree(
          key: i < IntroTargets.books.length ? IntroTargets.books[i] : null,
          child: SpineBook(
            key: ValueKey(books[i].item.docId),
            item: books[i].item,
            info: books[i].info,
            shelf: _height,
            showProgress: true,
            semanticLabel: bookLabel(context, books[i]),
          ),
        );
    return Shelf(
      label: context.tr('books.inProgress'),
      trailing: context.trCount('books.count', books.length),
      height: _height,
      shaded: false,
      boardKey: IntroTargets.board,
      child: LayoutBuilder(
        builder: (context, box) {
          final needed = books.fold(0.0, (w, b) => w + SpineBook.sizeOf(b.item, b.info, _height).width + _gap);
          final free = box.maxWidth - shelfMargin - _panel;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (needed <= free) ...[
                const SizedBox(width: shelfMargin),
                for (var i = 0; i < books.length; i++) ...[book(i), const SizedBox(width: _gap)],
              ] else
                Expanded(child: ShelfRow(count: books.length, gap: _gap, builder: (_, i) => book(i))),
              if (needed <= free)
                Expanded(child: _LastRead(book: last))
              else
                SizedBox(width: _panel, child: _LastRead(book: last)),
            ],
          );
        },
      ),
    );
  }
}

class _LastRead extends StatelessWidget {
  final ShelvedTitle book;

  const _LastRead({required this.book});

  @override
  Widget build(BuildContext context) {
    final total = totalCount(book.item, book.info), read = readCount(book.item);
    // Says nothing its book doesn't already say.
    return ExcludeSemantics(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => openItem(context, book.item, book.info),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 14, 30),
          child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.15,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(book.info.title, maxLines: 4, overflow: TextOverflow.ellipsis, style: displayStyle(21)),
              if (total != null)
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '${(read / total * 100).floor()} %',
                    maxLines: 1,
                    style: displayStyle(44, color: context.colorAccent, height: 1.15),
                  ),
                ),
              Text(
                bookProgress(context, book),
                style: TextStyle(fontSize: 14, color: context.colorTextSecondary, height: 1.25),
              ),
            ],
          ),
          ),
        ),
      ),
    );
  }
}
