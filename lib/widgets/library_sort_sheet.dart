import 'package:flutter/material.dart';
import '../l10n/localization_context.dart';
import '../models/library_item.dart';
import '../theme/app_theme.dart';

enum LibrarySort { lastActivity, lastAdded, alphabetical }

String librarySortLabel(BuildContext context, LibrarySort sort) {
  switch (sort) {
    case LibrarySort.lastActivity:
      return context.tr('sort.lastActivity');
    case LibrarySort.lastAdded:
      return context.tr('sort.lastAdded');
    case LibrarySort.alphabetical:
      return context.tr('sort.alphabetical');
  }
}

Future<LibrarySort?> showLibrarySortSheet(BuildContext context, LibrarySort initialSort) {
  return showModalBottomSheet<LibrarySort>(
    context: context,
    backgroundColor: context.colorSurface,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
    builder: (_) => _LibrarySortSheet(initialSort: initialSort),
  );
}

class _LibrarySortSheet extends StatefulWidget {
  final LibrarySort initialSort;

  const _LibrarySortSheet({required this.initialSort});

  @override
  State<_LibrarySortSheet> createState() => _LibrarySortSheetState();
}

class _LibrarySortSheetState extends State<_LibrarySortSheet> {
  late LibrarySort _sort = widget.initialSort;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.tr('common.sortBy'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
            const SizedBox(height: 12),
            for (final option in LibrarySort.values)
              RadioListTile<LibrarySort>(
                value: option,
                groupValue: _sort,
                onChanged: (v) => setState(() => _sort = v as LibrarySort),
                title: Text(librarySortLabel(context, option)),
                activeColor: context.colorAccent,
                contentPadding: EdgeInsets.zero,
              ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(_sort),
                child: Text(context.tr('common.apply').toUpperCase()),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

int compareLibraryByTitle(String a, String b) => a.toLowerCase().compareTo(b.toLowerCase());

extension SortLibrary on List<LibraryItem> {
  /// [titleOf] may not know a title yet: those come last in alphabetical
  /// order.
  void arrangeBy(LibrarySort sort, String? Function(LibraryItem) titleOf) => _sortLibrary(this, sort, titleOf);
}

void _sortLibrary(List<LibraryItem> items, LibrarySort sort, String? Function(LibraryItem) titleOf) {
  switch (sort) {
    case LibrarySort.lastActivity:
      items.sort((a, b) => (b.lastActivityAt ?? b.addedAt).compareTo(a.lastActivityAt ?? a.addedAt));
    case LibrarySort.lastAdded:
      items.sort((a, b) => b.addedAt.compareTo(a.addedAt));
    case LibrarySort.alphabetical:
      items.sort((a, b) {
        final x = titleOf(a), y = titleOf(b);
        if (x == null || y == null) return x == y ? 0 : (x == null ? 1 : -1);
        return compareLibraryByTitle(x, y);
      });
  }
}

/// The order of a shelf, kept while one is looking at it: marking something
/// as read must not make it jump to the top from under the finger.
class ShelfOrder {
  List<String> _ids = const [];

  /// Sorts again at the next [arrange].
  void forget() => _ids = const [];

  /// Puts [items] in order: the one already there, or [sorted]'s when titles
  /// came or went.
  List<LibraryItem> arrange(List<LibraryItem> items, List<LibraryItem> Function(List<LibraryItem>) sorted) {
    final byId = {for (final i in items) i.docId: i};
    if (_ids.length != byId.length || !_ids.every(byId.containsKey)) {
      _ids = [for (final i in sorted(items)) i.docId];
    }
    return [for (final id in _ids) byId[id]!];
  }
}
