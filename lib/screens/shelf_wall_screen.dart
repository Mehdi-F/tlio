import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/localization_context.dart';
import '../providers/library_provider.dart';
import '../providers/titles_provider.dart';
import '../shelf/shelf.dart';
import '../shelf/spine_book.dart';
import 'books_screen.dart';

/// One shelf of the library in full, on as many planks as it takes.
class ShelfWallScreen extends StatelessWidget {
  final String title;

  /// In order. What becomes of each comes from the library itself, so that a
  /// title removed from its page leaves the shelf too.
  final List<String> ids;

  const ShelfWallScreen({super.key, required this.title, required this.ids});

  static const _height = 176.0, _gap = 2.0;

  @override
  Widget build(BuildContext context) {
    final titles = context.watch<TitlesProvider>();
    final byId = {for (final i in context.watch<LibraryProvider>().items) i.docId: i};
    final books = [
      for (final id in ids)
        if (byId[id] case final item?) shelved(context, item, titles),
    ];
    return Scaffold(
      appBar: AppBar(title: Text('$title, ${context.trCount('books.count', books.length)}')),
      body: LayoutBuilder(
        builder: (context, box) {
          final planks = <List<ShelvedTitle>>[];
          var left = 0.0;
          for (final b in books) {
            final width = SpineBook.sizeOf(b.item, b.info, _height).width + _gap;
            if (planks.isEmpty || width > left) {
              planks.add([]);
              left = box.maxWidth - 2 * shelfMargin;
            }
            planks.last.add(b);
            left -= width;
          }
          return ListView.builder(
            padding: const EdgeInsets.only(bottom: 28),
            itemCount: planks.length,
            itemBuilder: (context, i) => Shelf(
              height: _height,
              shaded: i > 0,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: shelfMargin),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final b in planks[i]) ...[
                      SpineBook(
                        key: ValueKey(b.item.docId),
                        item: b.item,
                        info: b.info,
                        shelf: _height,
                        semanticLabel: bookLabel(context, b),
                      ),
                      const SizedBox(width: _gap),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
