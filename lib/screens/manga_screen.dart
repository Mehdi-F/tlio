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
import 'manga_detail_screen.dart';

class MangaScreen extends StatefulWidget {
  const MangaScreen({super.key});

  @override
  State<MangaScreen> createState() => _MangaScreenState();
}

class _MangaScreenState extends State<MangaScreen> {
  static const _historyPageSize = 15;

  bool _historyExpanded = false;
  int _historyVisibleCount = _historyPageSize;
  LibrarySort _sort = LibrarySort.lastActivity;

  /// Every volume read, the latest first.
  static List<({LibraryItem item, int volume, DateTime readAt})> _history(List<LibraryItem> items) {
    return [
      for (final item in items)
        for (final e in item.volumeReadAt.entries)
          if (int.tryParse(e.key) case final volume?) (item: item, volume: volume, readAt: e.value),
    ]..sort((a, b) => b.readAt.compareTo(a.readAt));
  }

  @override
  Widget build(BuildContext context) {
    context.watch<SettingsProvider>(); // the language
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('manga.title'))),
      body: _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    final library = context.watch<LibraryProvider>();
    final titles = context.watch<TitlesProvider>();
    if (!library.isLoaded || !titles.isReady) return const MediaListSkeleton();

    final items = library.items.where((i) => i.type == 'manga').toList();
    if (items.isEmpty) {
      return EmptyState(icon: Icons.auto_stories_outlined, message: context.tr('manga.empty'));
    }
    final history = _history(items);
    final toRead = items.where((i) => !isFinished(i, titles[i])).toList();
    sortLibrary(toRead, _sort, (i) => titles[i]?.title);

    return Stack(
      children: [
        ListView(
          padding: const EdgeInsets.only(top: 8, bottom: 80),
          children: [
            if (history.isNotEmpty)
              HistoryToggle(
                expanded: _historyExpanded,
                label: context.tr(_historyExpanded ? 'manga.hideHistory' : 'manga.showHistory'),
                onTap: () => setState(() => _historyExpanded = !_historyExpanded),
              ),
            if (_historyExpanded) ...[
              if (_historyVisibleCount < history.length)
                HistoryLoadMore(onTap: () => setState(() => _historyVisibleCount += _historyPageSize)),
              for (final e in history.take(_historyVisibleCount))
                _tile(
                  context,
                  e.item,
                  titles,
                  subtitle: context.tr('manga.volume').replaceAll('{n}', '${e.volume}'),
                  dimmed: true,
                ),
            ],
            if (toRead.isEmpty)
              EmptyState(icon: Icons.auto_stories_outlined, message: context.tr('manga.allCaughtUp'))
            else ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Text(
                  context.tr('manga.toRead'),
                  style: TextStyle(
                    color: context.colorTextSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              for (final i in toRead) _tile(context, i, titles, subtitle: _progress(context, i, titles[i])),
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

  /// AniList only knows the number of volumes of finished series: for the
  /// others, how many were read is all there is to say.
  String _progress(BuildContext context, LibraryItem item, TitleInfo? info) {
    final total = totalCount(item, info);
    final read = readCount(item);
    return '${total == null ? read : '$read/$total'} ${context.tr('manga.volumesProgress')}';
  }

  Widget _tile(
    BuildContext context,
    LibraryItem item,
    TitlesProvider titles, {
    required String subtitle,
    bool dimmed = false,
  }) {
    final info = titles[item];
    return MediaTile(
      coverUrl: info?.coverUrl,
      title: info?.title ?? (titles.hasFailed(item) ? context.tr('title.unavailable') : '…'),
      subtitle: subtitle,
      placeholderIcon: Icons.auto_stories,
      dimmed: dimmed,
      onTap: () => Navigator.of(context).push(appRoute(builder: (_) => MangaDetailScreen(libraryItem: item))),
    );
  }
}
