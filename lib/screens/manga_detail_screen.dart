import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show OverflowBoxFit;
import 'package:provider/provider.dart';
import '../l10n/localization_context.dart';
import '../logic/progress.dart';
import '../logic/volumes.dart';
import '../models/library_item.dart';
import '../models/manga_models.dart';
import '../providers/library_provider.dart';
import '../services/manga_service.dart';
import '../shelf/pulled_book.dart';
import '../shelf/shelf.dart';
import '../shelf/spine_book.dart';
import '../theme/app_theme.dart';
import '../widgets/add_bar.dart';
import '../widgets/ask_number.dart';
import '../widgets/completion_celebration.dart';
import '../widgets/expandable_text.dart';
import '../widgets/library_edits.dart';
import '../widgets/title_actions.dart';

class MangaDetailScreen extends StatefulWidget {
  final LibraryItem? libraryItem;
  final int anilistId;

  /// What the screen before already knew, to show the book at once.
  final TitleInfo? info;

  MangaDetailScreen({super.key, required LibraryItem this.libraryItem, this.info})
      : anilistId = int.parse(libraryItem.sourceId);

  const MangaDetailScreen.preview({super.key, required int id, this.info})
      : libraryItem = null,
        anilistId = id;

  @override
  State<MangaDetailScreen> createState() => _MangaDetailScreenState();
}

class _MangaDetailScreenState extends State<MangaDetailScreen> with SingleTickerProviderStateMixin, LibraryEdits {
  late final CompletionCelebrator _celebrator;
  MangaDetails? _details;
  int? _volumesOut;
  Map<int, String>? _covers;
  bool _loadError = false;

  @override
  void initState() {
    super.initState();
    // Created up front rather than lazily: a lazy first touch from dispose()
    // would build the ticker on a deactivated element and assert.
    _celebrator = CompletionCelebrator(vsync: this);
    // Explorer always opens titles without an item in hand, even those
    // already in the library.
    item = widget.libraryItem ?? context.read<LibraryProvider>().find('manga', '${widget.anilistId}');
    _load();
  }

  @override
  void dispose() {
    _celebrator.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final manga = context.read<MangaService>();
    if (_loadError) setState(() => _loadError = false);
    try {
      final details = await manga.getDetails(widget.anilistId);
      if (!mounted) return;
      setState(() => _details = details);
      final volumes = await manga.volumesOut(details);
      if (mounted) setState(() => _volumesOut = volumes);
      final covers = await manga.volumeCovers(details);
      if (mounted) setState(() => _covers = covers);
    } catch (_) {
      if (mounted) setState(() => _loadError = true);
    }
  }

  @override
  LibraryItem addItem() => add(
        sourceId: '${widget.anilistId}',
        type: 'manga',
        source: 'anilist',
        volumesTotal: _details?.volumes,
      );

  TitleInfo? get _info {
    final details = _details;
    if (details == null) return widget.info;
    return details.info.withVolumes(
      _volumesOut ?? details.volumes ?? widget.info?.total,
      _covers ?? widget.info?.volumeCovers ?? const {},
    );
  }

  Future<void> _editTotal(int? shown) async {
    final total = await askNumber(
      context,
      title: context.tr(shown == null ? 'manga.setTotal' : 'manga.editTotal'),
      hint: context.tr('manga.totalHint'),
      initial: shown,
    );
    if (total != null && mounted) _setTotal(total);
  }

  /// 0 goes back to the catalogue's number.
  void _setTotal(int total) {
    final current = ensureAdded(), own = total > 0 ? total : null;
    setState(() => item = current.copyWith(volumesOwn: () => own));
    save(library.setVolumesOwn(uid: uid, docId: current.docId, volumes: own));
  }

  /// Here each volume counts for itself, unlike on the shelf: this is where
  /// one puts a mistake right.
  void _toggle(int volume) {
    final current = ensureAdded(), before = current.volumeReadAt.length;
    final after = applyVolumes(current, {volume: current.volumeReadAt.containsKey('$volume') ? null : DateTime.now()});
    setState(() => item = after.item);
    save(library.markVolumes(
      uid: uid,
      docId: current.docId,
      volumes: after.changes,
      volumesRead: after.item.volumesRead!,
    ));
    // Done for good, not just caught up: the same bar as Showtime, where a
    // series must have ended and be fully watched.
    final info = _info, total = totalCount(after.item, info);
    if (total != null && !(info?.ongoing ?? true) && before < total && after.item.volumeReadAt.length >= total) {
      _celebrator.play(context, label: context.tr('celebrate.seriesCompleted'), coverUrl: _details?.coverUrl);
    }
  }

  @override
  Widget build(BuildContext context) {
    final details = _details, item = this.item;
    final info = _info, ongoing = info?.ongoing ?? false;
    final total = item == null || info == null ? info?.total : totalCount(item, info);
    final read = item?.volumeReadAt.length ?? 0;

    return TitlePage(
      info: info,
      pages: null,
      actions: titleActions(context, item: item, onFavorite: toggleFavorite, onRemove: remove),
      bottom: item == null && details != null
          ? AddBar(label: context.tr('detail.addToLibrary'), onTap: ensureAdded)
          : null,
      children: [
        if (details == null)
          _loadError ? LoadFailed(onRetry: _load) : const SizedBox(height: 120)
        else ...[
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(width: 48),
              Flexible(
                child: Text(
                  volumesText(context, read, total, ongoing: ongoing),
                  textAlign: TextAlign.center,
                  style: displayStyle(24, color: context.colorAccent),
                ),
              ),
              IconButton(
                icon: Icon(Icons.edit_outlined, size: 19, color: context.colorTextSecondary),
                tooltip: context.tr(total == null ? 'manga.setTotal' : 'manga.editTotal'),
                onPressed: () => _editTotal(total),
              ),
            ],
          ),
          _VolumeWall(info: info!, item: item, total: total, onTap: _toggle),
          // Over, but nobody knows with which volume: the reader may.
          if (total == null && !ongoing && read > 0) ...[
            const SizedBox(height: 12),
            Center(
              child: TextButton(
                onPressed: () => _setTotal(item!.volumeReadAt.keys.map(int.tryParse).nonNulls.fold(0, math.max)),
                child: Text(context.tr('manga.wasLast')),
              ),
            ),
          ],
          const SizedBox(height: 24),
          const PutBack(),
          if (details.description.isNotEmpty) ...[
            const SizedBox(height: 24),
            DefaultTextStyle.merge(
              style: TextStyle(color: context.colorTextSecondary),
              child: ExpandableText(text: details.description),
            ),
          ],
        ],
      ],
    );
  }
}

/// Every volume, on as many shelves as it takes.
class _VolumeWall extends StatelessWidget {
  final TitleInfo info;
  final LibraryItem? item;
  final int? total;
  final ValueChanged<int> onTap;

  const _VolumeWall({required this.info, required this.item, required this.total, required this.onTap});

  static const _height = 118.0, _narrowest = 27.0, _widest = 40.0, _gap = 2.0;

  @override
  Widget build(BuildContext context) {
    final read = {...?item?.volumeReadAt.keys.map(int.tryParse).nonNulls};
    final ongoing = info.ongoing;
    final count = volumesShown(read, total, ongoing: ongoing), next = nextVolume(read, total, ongoing: ongoing);
    // As wide as the screen, like every other shelf.
    final width = MediaQuery.sizeOf(context).width;
    final room = width - 2 * shelfMargin + _gap;
    final perShelf = (room / (_narrowest + _gap)).floor().clamp(1, 60);
    final size = Size((room / perShelf.clamp(1, count) - _gap).clamp(_narrowest, _widest), _height);
    return OverflowBox(
      maxWidth: width,
      minWidth: width,
      fit: OverflowBoxFit.deferToChild,
      child: Column(
        children: [
          for (var first = 1; first <= count; first += perShelf)
            Shelf(
              height: _height,
              shaded: first > 1,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: shelfMargin),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (var n = first; n < first + perShelf && n <= count; n++) ...[
                      if (n > first) const SizedBox(width: _gap),
                      VolumeSpine(
                        info: info,
                        number: n,
                        first: first,
                        shown: math.min(perShelf, count - first + 1),
                        read: read.contains(n),
                        next: n == next,
                        size: size,
                        semanticLabel: volumeLabel(context, n, read.contains(n)),
                        onTap: () => onTap(n),
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
