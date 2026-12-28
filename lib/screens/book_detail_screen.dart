import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../l10n/localization_context.dart';
import '../logic/progress.dart';
import '../models/book_models.dart';
import '../models/library_item.dart';
import '../providers/library_provider.dart';
import '../services/book_service.dart';
import '../shelf/pulled_book.dart';
import '../theme/app_theme.dart';
import '../widgets/add_bar.dart';
import '../widgets/completion_celebration.dart';
import '../widgets/expandable_text.dart';
import '../widgets/library_edits.dart';
import '../widgets/title_actions.dart';

class BookDetailScreen extends StatefulWidget {
  final LibraryItem? libraryItem;
  final String sourceId;
  final String type;

  /// What the screen before already knew, to show the book at once.
  final TitleInfo? info;

  BookDetailScreen({super.key, required LibraryItem this.libraryItem, this.info})
      : sourceId = libraryItem.sourceId,
        type = libraryItem.type;

  const BookDetailScreen.preview({super.key, required String id, this.info})
      : libraryItem = null,
        sourceId = id,
        type = 'book';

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

  void _step(int pages) => _setPages((item?.pagesRead ?? 0) + pages);

  @override
  Widget build(BuildContext context) {
    final details = _details, item = this.item;
    final total = _total ?? widget.info?.total, read = item?.pagesRead ?? 0;
    final secondary = TextStyle(color: context.colorTextSecondary);

    return TitlePage(
      info: details?.info ?? widget.info,
      pages: total,
      actions: titleActions(context, item: item, onFavorite: toggleFavorite, onRemove: remove),
      bottom: item == null && details != null
          ? AddBar(label: context.tr('detail.addToLibrary'), onTap: ensureAdded)
          : null,
      children: [
        if (details == null)
          _loadError ? LoadFailed(onRetry: _load) : const SizedBox(height: 120)
        else ...[
          const SizedBox(height: 10),
          if (total != null)
            Text(
              '${(read / total * 100).floor()} %',
              textAlign: TextAlign.center,
              style: displayStyle(42, color: context.colorAccent),
            ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(width: 48),
              Flexible(
                child: Text(
                  // Without a total this whole part used to be missing: such
                  // a book could never be followed.
                  total == null
                      ? context.tr('books.totalUnknown')
                      : context
                          .tr('books.pagesOf')
                          .replaceAll('{read}', context.number(read))
                          .replaceAll('{total}', context.number(total)),
                  textAlign: TextAlign.center,
                ),
              ),
              IconButton(
                icon: Icon(Icons.edit_outlined, size: 19, color: context.colorTextSecondary),
                tooltip: context.tr(total == null ? 'books.setTotal' : 'books.editTotal'),
                onPressed: _editTotal,
              ),
            ],
          ),
          if (total != null)
            Center(
              child: Container(
                constraints: const BoxConstraints(maxWidth: 290),
                margin: const EdgeInsets.only(top: 2, bottom: 6),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: (read / total).clamp(0, 1)),
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutCubic,
                    builder: (context, value, _) =>
                        LinearProgressIndicator(value: value, minHeight: 8, backgroundColor: context.colorSurfaceVariant),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 10),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Row(
                children: [
                  _PageStepButton(label: '−10', onTap: () => _step(-10)),
                  const SizedBox(width: 6),
                  _PageStepButton(label: '−1', onTap: () => _step(-1)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _pageController,
                      focusNode: _pageFocus,
                      textAlign: TextAlign.center,
                      keyboardType: TextInputType.number,
                      style: displayStyle(21, height: 1.2),
                      decoration: InputDecoration(
                        isDense: true,
                        filled: true,
                        fillColor: context.colorSurface,
                        contentPadding: const EdgeInsets.symmetric(vertical: 12),
                        enabledBorder: OutlineInputBorder(
                          borderSide: BorderSide(color: context.colorSurfaceVariant),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      onTapOutside: (_) => _pageFocus.unfocus(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _PageStepButton(label: '+1', onTap: () => _step(1)),
                  const SizedBox(width: 6),
                  _PageStepButton(label: '+10', onTap: () => _step(10)),
                ],
              ),
            ),
          ),
          if (total != null && read < total) ...[
            const SizedBox(height: 4),
            Center(
              child: TextButton(onPressed: () => _setPages(total), child: Text(context.tr('books.markFinished'))),
            ),
          ],
          const SizedBox(height: 12),
          const PutBack(),
          if (details.description.isNotEmpty) ...[
            const SizedBox(height: 24),
            DefaultTextStyle.merge(style: secondary, child: ExpandableText(text: details.description)),
          ],
        ],
      ],
    );
  }
}

class _PageStepButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _PageStepButton({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(50, 48)),
        child: Text(label),
      );
}
