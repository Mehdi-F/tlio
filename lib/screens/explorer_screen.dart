import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../l10n/localization_context.dart';
import '../logic/isbn_match.dart';
import '../logic/progress.dart';
import '../models/book_models.dart';
import '../models/manga_models.dart';
import '../providers/auth_provider.dart';
import '../providers/library_provider.dart';
import '../providers/settings_provider.dart';
import '../services/book_service.dart';
import '../services/library_service.dart';
import '../services/manga_service.dart';
import '../shelf/pulled_book.dart';
import '../shelf/shelf.dart';
import '../shelf/spine_book.dart';
import '../theme/app_theme.dart';
import '../widgets/app_page_route.dart';
import '../widgets/empty_state.dart';
import '../widgets/media_tile.dart';
import 'isbn_scanner_screen.dart';

enum _ExplorerMode { books, manga }

const _bookCategories = [
  ('explorer.categoryComics', 'Comics & Graphic Novels'),
  ('explorer.categoryFiction', 'Fiction'),
  ('explorer.categoryFantasy', 'Fantasy'),
  ('explorer.categoryThriller', 'Thrillers'),
  ('explorer.categoryYoung', 'Juvenile Fiction'),
];

const _mangaCategories = [
  ('explorer.mangaTrending', 'TRENDING_DESC'),
  ('explorer.mangaPopular', 'POPULARITY_DESC'),
];

class ExplorerScreen extends StatefulWidget {
  const ExplorerScreen({super.key});

  @override
  State<ExplorerScreen> createState() => _ExplorerScreenState();
}

class _ExplorerScreenState extends State<ExplorerScreen> {
  _ExplorerMode _mode = _ExplorerMode.books;
  final _controller = TextEditingController();
  List<BookSearchResult> _bookResults = [];
  List<MangaSearchResult> _mangaResults = [];
  bool _loading = false;
  bool _showDiscover = true;
  bool _error = false;
  Timer? _debounce;
  int _searchToken = 0;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    setState(() => _showDiscover = value.trim().isEmpty);
    _debounce?.cancel();
    if (value.trim().isEmpty) {
      setState(() {
        _bookResults = [];
        _mangaResults = [];
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 400), () => _search(value));
  }

  Future<void> _search([String? query]) async {
    final q = (query ?? _controller.text).trim();
    if (q.isEmpty) return;
    final token = ++_searchToken;
    setState(() {
      _loading = true;
      _error = false;
    });
    try {
      if (_mode == _ExplorerMode.books) {
        // A typed ISBN goes through the same resolution as a scanned one —
        // a plain Google query for the digits mostly returns unrelated
        // catalogue listings.
        final books = context.read<BookService>();
        final isbn = parseIsbn(q);
        final results = isbn != null ? await books.searchByIsbn(isbn) : await books.search(q);
        if (!mounted || token != _searchToken) return;
        setState(() => _bookResults = results);
      } else {
        final results = await context.read<MangaService>().search(q);
        if (!mounted || token != _searchToken) return;
        setState(() => _mangaResults = results);
      }
    } catch (_) {
      if (!mounted || token != _searchToken) return;
      setState(() => _error = true);
    } finally {
      if (mounted && token == _searchToken) setState(() => _loading = false);
    }
  }

  bool _alreadyInLibrary(String type, String sourceId) {
    return context.read<LibraryProvider>().items.any(
      (i) => i.type == type && i.sourceId == sourceId,
    );
  }

  void _addBook(BookSearchResult result) => _add(sourceId: result.id, type: 'book', source: 'googlebooks');

  void _addManga(MangaSearchResult result) =>
      _add(sourceId: '${result.id}', type: 'manga', source: 'anilist', volumesTotal: result.volumes);

  // Not awaited: offline, the write only completes once back online.
  void _add({required String sourceId, required String type, required String source, int? volumesTotal}) {
    final messenger = ScaffoldMessenger.of(context);
    final failed = context.tr('common.saveFailed');
    final added = context.read<LibraryService>().addToLibrary(
      uid: context.read<AuthProvider>().user!.uid,
      sourceId: sourceId,
      type: type,
      source: source,
      volumesTotal: volumesTotal,
    );
    unawaited(added.saved.catchError((Object _) {
      messenger.showSnackBar(SnackBar(content: Text(failed)));
    }));
  }

  /// Scan a book's barcode and jump straight to its page.
  Future<void> _scanIsbn() async {
    // Read everything off context before the first await — the scanner is a
    // pushed route, and this screen can be gone by the time it pops.
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final books = context.read<BookService>();
    final notFound = context.tr('scan.notFound');
    final failed = context.tr('scan.lookupFailed');

    final isbn = await navigator.push<String>(appRoute(builder: (_) => const IsbnScannerScreen()));
    if (isbn == null) return;

    try {
      final results = await books.searchByIsbn(isbn);
      if (!mounted) return;
      if (results.isEmpty) {
        messenger.showSnackBar(SnackBar(content: Text(notFound.replaceAll('{isbn}', isbn))));
        return;
      }
      openPreview(context, type: 'book', sourceId: results.first.id, info: results.first.info, fly: false);
    } catch (_) {
      if (mounted) messenger.showSnackBar(SnackBar(content: Text(failed)));
    }
  }

  @override
  Widget build(BuildContext context) {
    context.watch<SettingsProvider>(); // the language
    // Nothing else in this screen subscribes to LibraryProvider — without
    // this, _alreadyInLibrary's context.read never triggers a rebuild after
    // adding, so the + icon never flips to a checkmark even though the
    // Firestore write succeeded. Looks completely dead no matter how many
    // times it's tapped.
    context.watch<LibraryProvider>();
    final books = _mode == _ExplorerMode.books;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: BorderSide(color: context.colorSurfaceVariant),
    );
    return Scaffold(
      body: Column(
        children: [
          ShelfHeader(
            title: context.tr('nav.explore'),
            actions: [
              ShelfSegments(
                labels: [context.tr('explorer.toggleBooks'), context.tr('explorer.toggleManga')],
                selected: _mode.index,
                onSelected: _changeMode,
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(shelfMargin, 8, shelfMargin, 4),
            child: TextField(
              controller: _controller,
              textInputAction: TextInputAction.search,
              onChanged: _onQueryChanged,
              onSubmitted: (v) {
                _debounce?.cancel();
                _search(v);
              },
              decoration: InputDecoration(
                hintText: context.tr(books ? 'explorer.searchBooks' : 'explorer.searchManga'),
                filled: true,
                fillColor: context.colorSurface,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                enabledBorder: border,
                border: border,
                // ISBNs resolve through Google Books, so scanning lives on
                // the books side only — a manga volume's ISBN would come
                // back as a plain book, detached from its AniList series.
                suffixIcon: _controller.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close),
                        tooltip: context.tr('common.reset'),
                        onPressed: () {
                          _controller.clear();
                          _onQueryChanged('');
                        },
                      )
                    : books
                        ? IconButton(
                            tooltip: context.tr('scan.tooltip'),
                            icon: const Icon(Icons.qr_code_scanner),
                            onPressed: _scanIsbn,
                          )
                        : null,
              ),
            ),
          ),
          Expanded(child: _showDiscover ? _buildDiscover(context) : _buildResults(context)),
        ],
      ),
    );
  }

  void _changeMode(int index) {
    setState(() => _mode = _ExplorerMode.values[index]);
    // The words typed are for this side too.
    if (_controller.text.trim().isNotEmpty) _search();
  }

  Widget _buildDiscover(BuildContext context) => ListView(
        // One list per side: each keeps its place.
        key: PageStorageKey(_mode),
        padding: const EdgeInsets.only(bottom: 28),
        children: _mode == _ExplorerMode.books
            ? [
                for (final (i, (labelKey, subject)) in _bookCategories.indexed)
                  _CategoryShelf<BookSearchResult>(
                    key: ValueKey(subject),
                    title: context.tr(labelKey),
                    first: i == 0,
                    type: 'book',
                    load: () => context.read<BookService>().discover(subject),
                    idOf: (r) => r.id,
                    infoOf: (r) => r.info,
                    alreadyInLibrary: _alreadyInLibrary,
                    onAdd: _addBook,
                  ),
              ]
            : [
                for (final (i, (labelKey, sort)) in _mangaCategories.indexed)
                  _CategoryShelf<MangaSearchResult>(
                    key: ValueKey(sort),
                    title: context.tr(labelKey),
                    first: i == 0,
                    type: 'manga',
                    load: () => context.read<MangaService>().discover(sort: sort),
                    idOf: (r) => '${r.id}',
                    infoOf: (r) => r.info,
                    alreadyInLibrary: _alreadyInLibrary,
                    onAdd: _addManga,
                  ),
              ],
      );

  Widget _buildResults(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error) {
      return EmptyState(icon: Icons.wifi_off, message: context.tr('explorer.searchFailed'));
    }
    // A list rather than a shelf: several editions of a book look alike, and
    // their authors tell them apart.
    final results = _mode == _ExplorerMode.books
        ? [for (final r in _bookResults) (type: 'book', id: r.id, info: r.info, add: () => _addBook(r))]
        : [for (final r in _mangaResults) (type: 'manga', id: '${r.id}', info: r.info, add: () => _addManga(r))];
    if (results.isEmpty) {
      return EmptyState(icon: Icons.search_off, message: context.tr('explorer.noResults'));
    }
    return ListView.builder(
      padding: const EdgeInsets.only(top: 8, bottom: 28),
      itemCount: results.length,
      itemBuilder: (context, i) {
        final r = results[i], owned = _alreadyInLibrary(r.type, r.id);
        return MediaTile(
          info: r.info,
          trailing: IconButton(
            tooltip: context.tr(owned ? 'explorer.owned' : 'explorer.added').replaceAll('{title}', r.info.title),
            icon: Icon(owned ? Icons.check : Icons.add, color: context.colorAccent),
            onPressed: owned ? null : r.add,
          ),
          onTap: () => openPreview(context, type: r.type, sourceId: r.id, info: r.info),
        );
      },
    );
  }
}

/// Hides titles already in the library from a discovery row, recomputed on
/// every build so it can't go stale. Titles added from the row while it's on
/// screen stay put, so the + badge can flip to a check instead of the cover
/// vanishing under the finger that tapped it. Same approach as Showtime's
/// Explorer rows.
mixin _HidesOwnedTitles<W extends StatefulWidget> on State<W> {
  final Set<String> _sticky = {};
  Set<String>? _lastOwned;

  List<R> withoutOwned<R>(
    List<R> data,
    String type,
    String Function(R) idOf,
    LibraryProvider library,
  ) {
    final owned = library.items.where((i) => i.type == type).map((i) => i.sourceId).toSet();
    final previous = _lastOwned;
    if (previous != null) {
      // Anything owned since the last build was on screen a moment ago.
      _sticky.addAll(owned.difference(previous));
    }
    _lastOwned = owned;
    return data.where((r) {
      final id = idOf(r);
      return !owned.contains(id) || _sticky.contains(id);
    }).toList();
  }
}

/// New titles of one kind, shown from the front.
class _CategoryShelf<R> extends StatefulWidget {
  final String title;
  final bool first;
  final String type;
  final Future<List<R>> Function() load;
  final String Function(R) idOf;
  final TitleInfo Function(R) infoOf;
  final bool Function(String type, String sourceId) alreadyInLibrary;
  final void Function(R) onAdd;

  const _CategoryShelf({
    super.key,
    required this.title,
    required this.first,
    required this.type,
    required this.load,
    required this.idOf,
    required this.infoOf,
    required this.alreadyInLibrary,
    required this.onAdd,
  });

  @override
  State<_CategoryShelf<R>> createState() => _CategoryShelfState<R>();
}

class _CategoryShelfState<R> extends State<_CategoryShelf<R>>
    with _HidesOwnedTitles<_CategoryShelf<R>>, AutomaticKeepAliveClientMixin {
  static const _width = 106.0;

  late Future<List<R>> _future = widget.load();

  // Scrolled away and back, the shelf must not fill up again from scratch.
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final library = context.watch<LibraryProvider>();
    return FutureBuilder<List<R>>(
      future: _future,
      builder: (context, snapshot) {
        final data = snapshot.data;
        // Before the library's first snapshot, an empty list isn't an empty
        // library — don't fill the shelf unfiltered against it.
        final items = data == null || !library.isLoaded ? null : withoutOwned(data, widget.type, widget.idOf, library);
        if (items != null && items.isEmpty) return const SizedBox.shrink();
        return Shelf(
          label: widget.title,
          height: FaceOut.heightFor(_width),
          shaded: !widget.first,
          child: snapshot.hasError
              ? Center(
                  child: TextButton.icon(
                    icon: const Icon(Icons.refresh),
                    label: Text(context.tr('explorer.discoverFailed')),
                    onPressed: () => setState(() => _future = widget.load()),
                  ),
                )
              : AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  // The shelf stands there empty until its books are known,
                  // instead of pushing the others down when they come.
                  child: items == null
                      ? const SizedBox.expand()
                      : ShelfRow(
                          count: items.length,
                          gap: 14,
                          builder: (context, i) {
                            final r = items[i], info = widget.infoOf(r), id = widget.idOf(r);
                            final owned = widget.alreadyInLibrary(widget.type, id);
                            return Builder(
                              builder: (context) => FaceOut(
                                info: info,
                                width: _width,
                                owned: owned,
                                addLabel: context
                                    .tr(owned ? 'explorer.owned' : 'explorer.added')
                                    .replaceAll('{title}', info.title),
                                onAdd: () => widget.onAdd(r),
                                onTap: () => openPreview(context, type: widget.type, sourceId: id, info: info),
                              ),
                            );
                          },
                        ),
                ),
        );
      },
    );
  }
}
