import 'dart:math' as math;

import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../l10n/localization_context.dart';
import '../logic/progress.dart';
import '../logic/volumes.dart';
import '../models/library_item.dart';
import '../providers/auth_provider.dart';
import '../providers/library_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/titles_provider.dart';
import '../services/library_service.dart';
import '../shelf/pulled_book.dart';
import '../shelf/shelf.dart';
import '../shelf/spine_book.dart';
import '../theme/app_theme.dart';
import '../widgets/app_page_route.dart';
import '../widgets/completion_celebration.dart';
import '../widgets/empty_state.dart';
import '../widgets/library_sort_sheet.dart';
import 'books_screen.dart';
import 'volume_history_screen.dart';

class MangaScreen extends StatefulWidget {
  /// Changes each time the tab is opened again.
  final int visit;

  const MangaScreen({super.key, this.visit = 0});

  @override
  State<MangaScreen> createState() => _MangaScreenState();
}

class _MangaScreenState extends State<MangaScreen> {
  LibrarySort _sort = LibrarySort.lastActivity;
  final _order = ShelfOrder();

  @override
  void didUpdateWidget(MangaScreen old) {
    super.didUpdateWidget(old);
    if (old.visit != widget.visit) _order.forget();
  }

  @override
  Widget build(BuildContext context) {
    context.watch<SettingsProvider>(); // the language
    final library = context.watch<LibraryProvider>(), titles = context.watch<TitlesProvider>();
    if (!library.isLoaded || !titles.isReady) return const Scaffold(body: ShelvesSkeleton());

    final items = _order.arrange(library.items.where((i) => i.type == 'manga').toList(), (items) {
      items.arrangeBy(_sort, (i) => titles[i]?.title);
      // Finished series go to the bottom shelves.
      bool done(LibraryItem i) => isFinished(i, titles[i]);
      return [...items.whereNot(done), ...items.where(done)];
    });
    final series = [for (final i in items) shelved(context, i, titles)];

    final header = ShelfHeader(
      title: context.tr('manga.title'),
      actions: [
        if (items.any(isStarted))
          IconButton(
            icon: const Icon(Icons.history),
            tooltip: context.tr('manga.historyTitle'),
            onPressed: () => Navigator.of(context).push(appRoute(builder: (_) => const VolumeHistoryScreen())),
          ),
        if (items.length > 1)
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
      ],
    );
    if (series.isEmpty) {
      return Scaffold(
        body: ListView(children: [
          header,
          const Shelf(height: 160, shaded: false, child: SizedBox()),
          EmptyState(icon: Icons.auto_stories_outlined, message: context.tr('manga.empty')),
        ]),
      );
    }
    return Scaffold(
      body: ListView.builder(
        padding: const EdgeInsets.only(bottom: 28),
        itemCount: series.length + 1,
        itemBuilder: (context, i) => i == 0
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  header,
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: shelfMargin),
                    child: Text(
                      context.tr('manga.tip'),
                      style: TextStyle(color: context.colorTextSecondary, fontSize: 15),
                    ),
                  ),
                ],
              )
            : _SeriesShelf(key: ValueKey(series[i - 1].item.docId), series: series[i - 1], first: i == 1),
      ),
    );
  }
}

/// A series and its volumes: touching one marks it as read.
class _SeriesShelf extends StatefulWidget {
  final ShelvedTitle series;
  final bool first;

  const _SeriesShelf({super.key, required this.series, required this.first});

  @override
  State<_SeriesShelf> createState() => _SeriesShelfState();
}

class _SeriesShelfState extends State<_SeriesShelf> with SingleTickerProviderStateMixin {
  static const _height = 158.0, _gap = 2.0, _narrowest = 29.0, _widest = 40.0;

  ScrollController? _scroll;
  late final CompletionCelebrator _celebrator = CompletionCelebrator(vsync: this);

  LibraryItem get _item => widget.series.item;
  TitleInfo get _info => widget.series.info;
  int? get _total => totalCount(_item, _info);
  Set<int> get _read => {..._item.volumeReadAt.keys.map(int.tryParse).nonNulls};

  @override
  void initState() {
    super.initState();
    _celebrator;
  }

  @override
  void dispose() {
    _scroll?.dispose();
    _celebrator.dispose();
    super.dispose();
  }

  void _touch(int volume) {
    final messenger = ScaffoldMessenger.of(context), service = context.read<LibraryService>();
    final uid = context.read<AuthProvider>().user!.uid, failed = context.tr('common.saveFailed');
    final before = _item, total = _total;
    final after = applyVolumes(before, volumesTouched(before, volume, DateTime.now()));
    Future<void> write(Map<int, DateTime?> volumes, int read) => service
        .markVolumes(uid: uid, docId: before.docId, volumes: volumes, volumesRead: read)
        .catchError((Object _) {
          messenger.showSnackBar(SnackBar(content: Text(failed)));
        });
    // The library on screen changes at once, connection or not.
    write(after.changes, after.item.volumesRead!);

    final marked = after.changes.keys.toList()..sort();
    final text = after.changes[volume] == null
        ? context.tr('manga.unmarked').replaceAll('{n}', '$volume')
        : marked.length == 1
            ? context.tr('manga.marked').replaceAll('{n}', '$volume')
            : context.tr('manga.markedMany').replaceAll('{a}', '${marked.first}').replaceAll('{b}', '$volume');
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(text),
        duration: const Duration(seconds: 3),
        action: SnackBarAction(
          label: context.tr('common.undo'),
          onPressed: () => write(
            {for (final n in marked) n: before.volumeReadAt['$n']},
            before.volumeReadAt.length,
          ),
        ),
      ));
    if (total != null && !_info.ongoing && before.volumeReadAt.length < total && after.item.volumeReadAt.length >= total) {
      _celebrator.play(context, label: context.tr('celebrate.seriesCompleted'), coverUrl: _info.coverUrl);
    }
  }

  @override
  Widget build(BuildContext context) {
    final read = _read, total = _total;
    final ongoing = _info.ongoing;
    final count = volumesShown(read, total, ongoing: ongoing), next = nextVolume(read, total, ongoing: ongoing);
    return Shelf(
      label: _info.title,
      trailing: volumesText(context, read.length, total, ongoing: ongoing),
      onTap: () => openItem(context, _item, _info),
      height: _height,
      shaded: !widget.first,
      child: LayoutBuilder(
        builder: (context, box) {
          final room = box.maxWidth - 2 * shelfMargin;
          final width = ((room + _gap) / math.max(count, 1) - _gap).clamp(_narrowest, _widest).floorToDouble();
          // Opens on the next volume, not on the first ones, read long ago.
          _scroll ??= ScrollController(
            initialScrollOffset: math.max(
              0,
              math.min((next ?? 1) * (width + _gap) - room * .75, count * (width + _gap) - _gap - room),
            ),
          );
          return ShelfRow(
            controller: _scroll,
            count: count,
            gap: _gap,
            builder: (context, i) => VolumeSpine(
              info: _info,
              number: i + 1,
              shown: count,
              read: read.contains(i + 1),
              next: i + 1 == next,
              size: Size(width, _height),
              semanticLabel: '${_info.title}, ${volumeLabel(context, i + 1, read.contains(i + 1))}',
              onTap: () => _touch(i + 1),
            ),
          );
        },
      ),
    );
  }
}
