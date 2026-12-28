import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../l10n/localization_context.dart';
import '../models/book_models.dart';
import '../models/library_item.dart';
import '../providers/library_provider.dart';
import '../services/book_service.dart';
import '../theme/app_theme.dart';
import '../widgets/add_bar.dart';
import '../widgets/completion_celebration.dart';
import '../widgets/detail_banner.dart';
import '../widgets/expandable_text.dart';
import '../widgets/library_edits.dart';
import '../widgets/skeletons.dart';

class BookDetailScreen extends StatefulWidget {
  final LibraryItem? libraryItem;
  final String? previewId;
  final String previewType;

  const BookDetailScreen({super.key, required LibraryItem libraryItem})
    : libraryItem = libraryItem,
      previewId = null,
      previewType = 'book';

  const BookDetailScreen.preview({
    super.key,
    required String id,
    String type = 'book',
  }) : libraryItem = null,
       previewId = id,
       previewType = type;

  String get sourceId => libraryItem?.sourceId ?? previewId!;
  String get type => libraryItem?.type ?? previewType;

  @override
  State<BookDetailScreen> createState() => _BookDetailScreenState();
}

class _BookDetailScreenState extends State<BookDetailScreen> with SingleTickerProviderStateMixin, LibraryEdits {
  late final CompletionCelebrator _celebrator;
  BookDetails? _details;
  bool _loadError = false;
  final _pageController = TextEditingController();
  final _pageFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    // Created up front rather than lazily: a lazy first touch from dispose()
    // would build the ticker on a deactivated element and assert.
    _celebrator = CompletionCelebrator(vsync: this);
    // Explorer always opens titles without an item in hand, even those
    // already in the library.
    item = widget.libraryItem ?? context.read<LibraryProvider>().find(widget.type, widget.sourceId);
    _pageController.text = '${item?.pagesRead ?? 0}';
    // A number typed and left there, without the keyboard's own button, used
    // to be lost.
    _pageFocus.addListener(() {
      if (!_pageFocus.hasFocus) _submitPages();
    });
    _load();
  }

  @override
  void dispose() {
    _pageController.dispose();
    _pageFocus.dispose();
    _celebrator.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final book = context.read<BookService>();
    if (_loadError) setState(() => _loadError = false);
    try {
      final details = await book.getDetails(widget.sourceId);
      if (mounted) setState(() => _details = details);
    } catch (_) {
      if (mounted) setState(() => _loadError = true);
    }
  }

  @override
  LibraryItem addItem() => add(
        sourceId: widget.sourceId,
        type: widget.type,
        source: 'googlebooks',
        pagesTotal: _details?.pageCount,
      );

  /// The user's own number of pages if they gave one, or the catalogue's.
  int? get _total => item?.pagesTotal ?? _details?.pageCount;

  void _submitPages() {
    final typed = int.tryParse(_pageController.text.trim());
    final read = item?.pagesRead ?? 0;
    if (typed == null || typed == read) {
      _pageController.text = '$read';
      return;
    }
    _setPages(typed);
  }

  void _setPages(int pages) {
    final total = _total;
    final before = item?.pagesRead ?? 0;
    final read = pages.clamp(0, total ?? 1 << 30);
    _pageController.text = '$read';
    if (read == before) return;
    final current = ensureAdded();
    setState(() => item = current.copyWith(pagesRead: read, lastActivityAt: DateTime.now()));
    save(library.updateBookProgress(uid: uid, docId: current.docId, pagesRead: read));
    // Only on the step that crosses the last page.
    if (total != null && before < total && read >= total) {
      _celebrator.play(context, label: context.tr('celebrate.readCompleted'), coverUrl: _details?.thumbnailUrl);
    }
  }

  Future<void> _editTotal() async {
    final controller = TextEditingController(text: _total?.toString() ?? '');
    final total = await showDialog<int>(
      context: context,
      builder: (dialog) => AlertDialog(
        backgroundColor: context.colorSurface,
        title: Text(context.tr(_total == null ? 'books.setTotal' : 'books.editTotal')),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(helperText: context.tr('books.totalHint')),
          onSubmitted: (v) => Navigator.of(dialog).pop(int.tryParse(v.trim())),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialog).pop(), child: Text(context.tr('common.cancel'))),
          FilledButton(
            onPressed: () => Navigator.of(dialog).pop(int.tryParse(controller.text.trim())),
            child: Text(context.tr('common.save')),
          ),
        ],
      ),
    );
    // Not before the dialog is gone: it still uses it while closing.
    WidgetsBinding.instance.addPostFrameCallback((_) => controller.dispose());
    if (total == null || total <= 0 || !mounted) return;
    final current = ensureAdded();
    setState(() => item = current.copyWith(pagesTotal: total));
    save(library.setPagesTotal(uid: uid, docId: current.docId, pagesTotal: total));
    if ((current.pagesRead ?? 0) > total) _setPages(total);
  }

  AppBar _minimalAppBar() => AppBar(
    backgroundColor: Colors.transparent,
    elevation: 0,
  );

  @override
  Widget build(BuildContext context) {
    final details = _details;
    if (details == null) {
      if (_loadError) {
        return Scaffold(
          appBar: _minimalAppBar(),
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  context.tr('detail.loadError'),
                  style: TextStyle(color: context.colorTextSecondary),
                ),
                const SizedBox(height: 12),
                FilledButton(onPressed: _load, child: Text(context.tr('common.retry'))),
              ],
            ),
          ),
        );
      }
      return Scaffold(appBar: _minimalAppBar(), body: const DetailScreenSkeleton());
    }

    final item = this.item;
    final total = _total;
    final read = item?.pagesRead ?? 0;

    return Scaffold(
      body: SafeArea(
        top: false,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            DetailBanner(
              coverUrl: details.thumbnailUrl,
              title: details.title,
              inLibrary: item != null,
              favorite: item?.favorite ?? false,
              onToggleFavorite: toggleFavorite,
              onRemove: remove,
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (details.authors.isNotEmpty) ...[
                    Text(
                      '${context.tr('detail.by')} ${details.authors.join(', ')}',
                      style: TextStyle(color: context.colorTextSecondary),
                    ),
                    const SizedBox(height: 16),
                  ],
                  ExpandableText(text: details.description),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          // Without a total this whole part used to be
                          // missing: such a book could never be followed.
                          total == null
                              ? context.tr('books.totalUnknown')
                              : '$read/$total ${context.tr('books.pagesProgress')}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.edit_outlined, size: 20),
                        tooltip: context.tr(total == null ? 'books.setTotal' : 'books.editTotal'),
                        onPressed: _editTotal,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _PageStepButton(label: '-10', onTap: () => _setPages(read - 10)),
                      const SizedBox(width: 6),
                      _PageStepButton(label: '-1', onTap: () => _setPages(read - 1)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _pageController,
                          focusNode: _pageFocus,
                          textAlign: TextAlign.center,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()),
                          onTapOutside: (_) => _pageFocus.unfocus(),
                        ),
                      ),
                      const SizedBox(width: 10),
                      _PageStepButton(label: '+1', onTap: () => _setPages(read + 1)),
                      const SizedBox(width: 6),
                      _PageStepButton(label: '+10', onTap: () => _setPages(read + 10)),
                    ],
                  ),
                  if (total != null && read < total) ...[
                    const SizedBox(height: 8),
                    Center(
                      child: TextButton(
                        onPressed: () => _setPages(total),
                        child: Text(context.tr('books.markFinished')),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: AnimatedSlide(
        offset: item == null ? Offset.zero : const Offset(0, 1),
        duration: const Duration(milliseconds: 300),
        child: AnimatedOpacity(
          opacity: item == null ? 1 : 0,
          duration: const Duration(milliseconds: 300),
          child: AddBar(label: context.tr('detail.addToLibrary'), onTap: ensureAdded),
        ),
      ),
    );
  }
}

class _PageStepButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _PageStepButton({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10)),
      child: Text(label),
    );
  }
}
