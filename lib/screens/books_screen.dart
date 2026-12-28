import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../l10n/localization_context.dart';
import '../logic/progress.dart';
import '../models/library_item.dart';
import '../providers/library_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/titles_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/app_page_route.dart';
import '../widgets/empty_state.dart';
import '../widgets/history_rows.dart';
import '../widgets/library_sort_sheet.dart';
import '../widgets/media_tile.dart';
import '../widgets/skeletons.dart';
import 'book_detail_screen.dart';

enum _Filter { all, books, comics }

class BooksScreen extends StatefulWidget {
  const BooksScreen({super.key});

  @override
  State<BooksScreen> createState() => _BooksScreenState();
}

class _BooksScreenState extends State<BooksScreen> with SingleTickerProviderStateMixin {
  static const _historyPageSize = 15;

  late final TabController _tabController;
  _Filter _filter = _Filter.all;
  LibrarySort _sort = LibrarySort.lastActivity;
  bool _historyExpanded = false;
  int _historyVisibleCount = _historyPageSize;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _Filter.values.length, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    context.watch<SettingsProvider>(); // the language
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('books.title')),
        bottom: TabBar(
          controller: _tabController,
          onTap: (i) => setState(() {
            _filter = _Filter.values[i];
            _historyVisibleCount = _historyPageSize;
            _historyExpanded = false;
          }),
          tabs: [
            Tab(text: context.tr('books.filterAll')),
            Tab(text: context.tr('books.filterBooks')),
            Tab(text: context.tr('books.filterComics')),
          ],
        ),
      ),
      body: _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    final library = context.watch<LibraryProvider>();
    final titles = context.watch<TitlesProvider>();
    if (!library.isLoaded || !titles.isReady) return const MediaListSkeleton();

    final items = [
      for (final i in library.items)
        if (i.type != 'manga' && (_filter == _Filter.all || (_filter == _Filter.comics) == isComic(i, titles[i]))) i,
    ];
    if (items.isEmpty) {
      return EmptyState(icon: Icons.menu_book_outlined, message: context.tr('books.empty'));
    }

    sortLibrary(items, _sort, (i) => titles[i]?.title);
    final inProgress = <LibraryItem>[], toRead = <LibraryItem>[], finished = <LibraryItem>[];
    for (final i in items) {
      (isFinished(i, titles[i]) ? finished : isStarted(i) ? inProgress : toRead).add(i);
    }

    return Stack(
      children: [
        ListView(
          padding: const EdgeInsets.only(top: 8, bottom: 80),
          children: [
            if (finished.isNotEmpty)
              HistoryToggle(
                expanded: _historyExpanded,
                label: context.tr(_historyExpanded ? 'books.hideHistory' : 'books.showHistory'),
                onTap: () => setState(() => _historyExpanded = !_historyExpanded),
              ),
            if (_historyExpanded) ...[
              if (_historyVisibleCount < finished.length)
                HistoryLoadMore(onTap: () => setState(() => _historyVisibleCount += _historyPageSize)),
              for (final i in finished.take(_historyVisibleCount)) _tile(context, i, titles, dimmed: true),
            ],
            if (inProgress.isNotEmpty) ...[
              _sectionHeader(context, context.tr('books.inProgress')),
              for (final i in inProgress) _tile(context, i, titles),
            ],
            if (toRead.isNotEmpty) ...[
              _sectionHeader(context, context.tr('books.toRead')),
              for (final i in toRead) _tile(context, i, titles),
            ],
          ],
        ),
        Positioned(
          right: 16,
          bottom: 16,
          child: LibrarySortButton(onTap: () async {
            final result = await showLibrarySortSheet(context, _sort);
            if (result != null && mounted) setState(() => _sort = result);
          }),
        ),
      ],
    );
  }

  Widget _sectionHeader(BuildContext context, String label) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Text(
          label,
          style: TextStyle(
            color: context.colorTextSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
          ),
        ),
      );

  Widget _tile(BuildContext context, LibraryItem item, TitlesProvider titles, {bool dimmed = false}) {
    final info = titles[item];
    final total = totalCount(item, info);
    return MediaTile(
      key: ValueKey(item.docId),
      coverUrl: info?.coverUrl,
      // Never the catalogue's id: nobody can read that.
      title: info?.title ?? (titles.hasFailed(item) ? context.tr('title.unavailable') : '…'),
      subtitle: total != null ? '${readCount(item)}/$total ${context.tr('books.pagesProgress')}' : null,
      dimmed: dimmed,
      onTap: () => Navigator.of(context).push(appRoute(builder: (_) => BookDetailScreen(libraryItem: item))),
    );
  }
}
