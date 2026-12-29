import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../l10n/localization_context.dart';
import '../logic/progress.dart';
import '../models/library_item.dart';
import '../providers/library_provider.dart';
import '../providers/titles_provider.dart';
import '../shelf/pulled_book.dart';
import '../widgets/empty_state.dart';
import '../widgets/media_tile.dart';
import 'books_screen.dart';

/// Every volume read, the latest first.
class VolumeHistoryScreen extends StatelessWidget {
  const VolumeHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final titles = context.watch<TitlesProvider>();
    final read = <({LibraryItem item, int volume, DateTime at})>[
      for (final item in context.watch<LibraryProvider>().items)
        if (item.type == 'manga')
          for (final e in item.volumeReadAt.entries)
            if (int.tryParse(e.key) case final volume?) (item: item, volume: volume, at: e.value),
    ]..sort((a, b) {
        // Volumes caught up in one touch share the same moment.
        final byDate = b.at.compareTo(a.at);
        return byDate != 0 ? byDate : b.volume.compareTo(a.volume);
      });
    final dates = DateFormat('d/M/y');
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('manga.historyTitle'))),
      body: read.isEmpty
          ? EmptyState(icon: Icons.history, message: context.tr('manga.historyEmpty'))
          : ListView.builder(
              padding: const EdgeInsets.only(bottom: 28),
              itemCount: read.length,
              itemBuilder: (context, i) {
                final e = read[i], title = shelved(context, e.item, titles);
                return MediaTile(
                  info: title.info,
                  coverUrl: volumeCover(title.info, e.volume),
                  subtitle: context.tr('manga.volume').replaceAll('{n}', '${e.volume}'),
                  trailing: Text(dates.format(e.at)),
                  onTap: () => openItem(context, e.item, title.info),
                );
              },
            ),
    );
  }
}
