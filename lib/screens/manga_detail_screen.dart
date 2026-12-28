import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../l10n/localization_context.dart';
import '../models/library_item.dart';
import '../models/manga_models.dart';
import '../providers/library_provider.dart';
import '../services/manga_service.dart';
import '../theme/app_theme.dart';
import '../widgets/add_bar.dart';
import '../widgets/completion_celebration.dart';
import '../widgets/detail_banner.dart';
import '../widgets/expandable_text.dart';
import '../widgets/library_edits.dart';
import '../widgets/skeletons.dart';

class MangaDetailScreen extends StatefulWidget {
  final LibraryItem? libraryItem;
  final int? previewId;

  const MangaDetailScreen({super.key, required LibraryItem libraryItem})
      : libraryItem = libraryItem,
        previewId = null;

  const MangaDetailScreen.preview({super.key, required int id})
      : libraryItem = null,
        previewId = id;

  int get anilistId => libraryItem != null ? int.parse(libraryItem!.sourceId) : previewId!;

  @override
  State<MangaDetailScreen> createState() => _MangaDetailScreenState();
}

class _MangaDetailScreenState extends State<MangaDetailScreen> with SingleTickerProviderStateMixin, LibraryEdits {
  late final CompletionCelebrator _celebrator;
  MangaDetails? _details;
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
      if (mounted) setState(() => _details = details);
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

  void _toggleVolume(int volume, bool read) {
    final current = ensureAdded();
    final before = current.volumeReadAt;
    if (before.containsKey('$volume') == read) return;
    final now = DateTime.now();
    final after = {
      for (final e in before.entries)
        if (e.key != '$volume') e.key: e.value,
      if (read) '$volume': now,
    };
    setState(() => item = current.copyWith(volumeReadAt: after, volumesRead: after.length, lastActivityAt: now));
    save(library.markVolumeRead(
      uid: uid,
      docId: current.docId,
      volume: volume,
      readAt: read ? now : null,
      volumesRead: after.length,
    ));
    // AniList only fills in `volumes` once a series has finished publishing,
    // so a known total read in full means the series is done for good — the
    // same bar Showtime uses (ended *and* fully watched), not just "caught up".
    final total = _details?.volumes;
    if (total != null && before.length < total && after.length >= total) {
      _celebrator.play(context, label: context.tr('celebrate.seriesCompleted'), coverUrl: _details?.coverUrl);
    }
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
                Text(context.tr('detail.loadError'), style: TextStyle(color: context.colorTextSecondary)),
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
    final total = details.volumes;

    return Scaffold(
      body: SafeArea(
        top: false,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            DetailBanner(
              coverUrl: details.coverUrl,
              title: details.title,
              inLibrary: item != null,
              favorite: item?.favorite ?? false,
              onToggleFavorite: toggleFavorite,
              onRemove: remove,
              placeholderIcon: Icons.auto_stories,
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ExpandableText(text: details.description),
                  const SizedBox(height: 24),
                  if (total != null) ...[
                    Text('${item?.volumesRead ?? 0}/$total ${context.tr('manga.volumesProgress')}',
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: List.generate(total, (i) {
                        final volume = i + 1;
                        final read = item?.volumeReadAt.containsKey('$volume') ?? false;
                        return FilterChip(
                          label: Text('$volume'),
                          selected: read,
                          onSelected: (v) => _toggleVolume(volume, v),
                        );
                      }),
                    ),
                  ] else
                    // AniList has no volume count for this title, so there's
                    // no fixed range to render chips for — an open-ended
                    // stepper lets progress still be tracked (and still
                    // feeds the same per-volume history as the chips).
                    Builder(builder: (context) {
                      // Derived from the actual volumeReadAt keys, not the
                      // cached item.volumesRead field — that field can drift
                      // from the map (e.g. a stale write), and picking the
                      // next volume off a drifted count re-writes a key that
                      // already exists, which is a silent no-op: the map's
                      // length doesn't change, so the button looks broken.
                      final volumeKeys = item?.volumeReadAt.keys
                              .map((k) => int.tryParse(k) ?? 0)
                              .toList() ??
                          [];
                      final volumesRead = volumeKeys.length;
                      final maxVolume = volumeKeys.isEmpty
                          ? 0
                          : volumeKeys.reduce((a, b) => a > b ? a : b);
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$volumesRead ${context.tr('manga.volumesProgress')}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              OutlinedButton(
                                onPressed: volumesRead > 0
                                    ? () => _toggleVolume(maxVolume, false)
                                    : null,
                                child: const Text('-1'),
                              ),
                              const SizedBox(width: 10),
                              OutlinedButton(
                                onPressed: () => _toggleVolume(maxVolume + 1, true),
                                child: const Text('+1'),
                              ),
                            ],
                          ),
                        ],
                      );
                    }),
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
