import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/constants.dart';
import '../l10n/localization_context.dart';
import '../logic/progress.dart';
import '../models/library_item.dart';
import '../models/reader.dart';
import '../providers/readers_provider.dart';
import '../services/book_service.dart';
import '../services/library_service.dart';
import '../services/manga_service.dart';
import '../shelf/pulled_book.dart';
import '../shelf/shelf.dart';
import '../shelf/spine_book.dart';
import '../theme/app_theme.dart';
import '../utils/concurrency.dart';
import '../widgets/app_page_route.dart';
import '../widgets/follow_button.dart';
import '../widgets/skeletons.dart';
import 'friend_comparison_screen.dart';

/// The other readers: their requests, their libraries, and who follows whom.
class FriendsScreen extends StatelessWidget {
  const FriendsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final readers = context.watch<ReadersProvider>();
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('friends.title'))),
      body: !readers.isLoaded
          ? const MediaListSkeleton()
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
              children: [
                if (readers.others.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        Icon(Icons.people_outline, size: 48, color: context.colorTextSecondary),
                        const SizedBox(height: 16),
                        Text(
                          context.tr('friends.nobody'),
                          textAlign: TextAlign.center,
                          style: TextStyle(color: context.colorTextSecondary, fontSize: 15),
                        ),
                      ],
                    ),
                  ),
                if (readers.requests.isNotEmpty) ...[
                  _heading(context, 'friends.requests'),
                  for (final r in readers.requests) _Request(key: ValueKey('request ${r.uid}'), reader: r),
                ],
                if (readers.others.isNotEmpty) ...[
                  _heading(context, 'friends.readers'),
                  for (final r in readers.others) _ReaderCard(key: ValueKey(r.uid), reader: r),
                ],
                if (readers.followers.isNotEmpty) ...[
                  _heading(context, 'friends.followers'),
                  for (final r in readers.followers) _Follower(key: ValueKey('follower ${r.uid}'), reader: r),
                ],
              ],
            ),
    );
  }

  Widget _heading(BuildContext context, String key) => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 10),
        child: Text(context.tr(key), style: displayStyle(21)),
      );
}

/// Asks to see one's library.
class _Request extends StatelessWidget {
  final Reader reader;

  const _Request({super.key, required this.reader});

  @override
  Widget build(BuildContext context) {
    final readers = context.read<ReadersProvider>();
    return _Card(
      children: [
        Row(
          children: [
            ReaderAvatar(photoUrl: reader.photoUrl),
            const SizedBox(width: 12),
            Expanded(
              child: _NameAnd(
                name: readerName(context, reader),
                line: context.tr('friends.wantsToSee'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: FilledButton(
                onPressed: () => saveFollow(context, readers.accept(reader)),
                child: Text(context.tr('friends.accept')),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton(
                onPressed: () => saveFollow(context, readers.remove(reader)),
                child: Text(context.tr('friends.refuse')),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ReaderCard extends StatefulWidget {
  final Reader reader;

  const _ReaderCard({super.key, required this.reader});

  @override
  State<_ReaderCard> createState() => _ReaderCardState();
}

class _ReaderCardState extends State<_ReaderCard> {
  /// Pages and volumes read, once known.
  ({int pages, int volumes})? _read;
  bool _asked = false;

  Future<void> _count() async {
    _asked = true;
    try {
      final items = await context.read<LibraryService>().watchLibrary(widget.reader.uid).first;
      if (!mounted) return;
      setState(() => _read = (
            pages: items.where((i) => i.type != 'manga').fold(0, (n, i) => n + readCount(i)),
            volumes: items.where((i) => i.type == 'manga').fold(0, (n, i) => n + readCount(i)),
          ));
    } catch (e) {
      debugPrint('Library of a reader: $e');
      _asked = false; // the next change may open it
    }
  }

  @override
  Widget build(BuildContext context) {
    final reader = widget.reader, readers = context.watch<ReadersProvider>();
    final open = readers.canSee(reader), read = _read, name = readerName(context, reader);
    if (open && !_asked) _count();
    return _Card(
      children: [
        Row(
          children: [
            ReaderAvatar(photoUrl: reader.photoUrl, radius: 28),
            const SizedBox(width: 12),
            Expanded(
              child: _NameAnd(
                name: name,
                locked: reader.isPrivate,
                line: !open
                    ? context.tr('friends.private')
                    : read == null
                        ? ''
                        : '${context.trCount('friends.pages', read.pages)}, '
                            '${context.trCount('friends.volumes', read.volumes)}',
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            if (open) ...[
              Expanded(
                child: FilledButton.tonal(
                  onPressed: () => Navigator.of(context).push(appRoute(builder: (_) => FriendProfileScreen(reader: reader))),
                  child: Text(context.tr('friends.viewLibrary')),
                ),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(child: FollowButton(reader: reader, quiet: open)),
          ],
        ),
      ],
    );
  }
}

/// Follows one's library, and can be removed.
class _Follower extends StatelessWidget {
  final Reader reader;

  const _Follower({super.key, required this.reader});

  Future<void> _remove(BuildContext context) async {
    final readers = context.read<ReadersProvider>(), name = readerName(context, reader);
    final sure = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(context.tr('friends.removeTitle').replaceAll('{name}', name)),
        content: Text(context.tr(readers.me?.isPrivate == true ? 'friends.removePrivate' : 'friends.removePublic')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog), child: Text(context.tr('common.cancel'))),
          FilledButton(onPressed: () => Navigator.pop(dialog, true), child: Text(context.tr('friends.remove'))),
        ],
      ),
    );
    if (sure == true && context.mounted) saveFollow(context, readers.remove(reader));
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            ReaderAvatar(photoUrl: reader.photoUrl, radius: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                readerName(context, reader),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
              ),
            ),
            TextButton(onPressed: () => _remove(context), child: Text(context.tr('friends.remove'))),
          ],
        ),
      );
}

class _Card extends StatelessWidget {
  final List<Widget> children;

  const _Card({required this.children});

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: context.colorSurface, borderRadius: BorderRadius.circular(12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      );
}

class _NameAnd extends StatelessWidget {
  final String name;
  final String line;
  final bool locked;

  const _NameAnd({required this.name, required this.line, this.locked = false});

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
                ),
              ),
              if (locked)
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: Icon(Icons.lock_outline,
                      size: 17, color: context.colorTextSecondary, semanticLabel: context.tr('friends.private')),
                ),
            ],
          ),
          const SizedBox(height: 3),
          Text(line, style: TextStyle(color: context.colorTextSecondary, fontSize: 14)),
        ],
      );
}

class _Resolved {
  final LibraryItem item;
  final TitleInfo info;

  _Resolved(this.item, this.info);

  DateTime get recency => item.lastActivityAt ?? item.addedAt;
}

class FriendProfileScreen extends StatefulWidget {
  final Reader reader;

  const FriendProfileScreen({super.key, required this.reader});

  @override
  State<FriendProfileScreen> createState() => _FriendProfileScreenState();
}

class _FriendProfileScreenState extends State<FriendProfileScreen> {
  bool _loading = true;
  bool _error = false;
  List<_Resolved> _resolved = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = false;
    });
    // Captured before the first await: if the screen is popped while the
    // library is still loading, context.read would throw on a disposed
    // element and surface as a bogus error state.
    final library = context.read<LibraryService>();
    final book = context.read<BookService>();
    final manga = context.read<MangaService>();
    try {
      final items = await library.watchLibrary(widget.reader.uid).first;
      final resolved = List<_Resolved?>.filled(items.length, null);
      await manga.prefetch([
        for (final i in items)
          if (i.type == 'manga') ?int.tryParse(i.sourceId),
      ]);
      final all = forEachBounded(List.generate(items.length, (i) => i), 8, (i) async {
        final item = items[i];
        try {
          if (item.type == 'manga') {
            final details = await manga.getDetails(int.parse(item.sourceId));
            resolved[i] = _Resolved(item, details.info);
          } else {
            final details = await book.getDetails(item.sourceId);
            resolved[i] = _Resolved(item, details.info);
          }
        } catch (_) {}
      });
      // Shows what is there without making slow titles wait, then the rest:
      // whatever took longer than this used to be missing for good.
      await all.timeout(AppConstants.initialLoadTimeout, onTimeout: () {});
      if (!mounted) return;
      setState(() {
        _resolved = resolved.whereType<_Resolved>().toList();
        _loading = _resolved.isEmpty && items.isNotEmpty;
      });
      await all;
      if (mounted) setState(() => _resolved = resolved.whereType<_Resolved>().toList());
    } catch (_) {
      if (mounted) setState(() => _error = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // As they are now: following can stop, or the profile close, meanwhile.
    final readers = context.watch<ReadersProvider>();
    final reader = readers.others.where((r) => r.uid == widget.reader.uid).firstOrNull ?? widget.reader;
    return Scaffold(
      appBar: AppBar(title: Text(readerName(context, reader))),
      body: readers.canSee(reader)
          ? RefreshIndicator(onRefresh: _load, child: _buildBody(context, reader))
          : ListView(
              children: [
                const SizedBox(height: 24),
                _buildHeader(context, reader),
                Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(
                    context.tr('friends.closed'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: context.colorTextSecondary, fontSize: 15),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildHeader(BuildContext context, Reader reader) => Center(
        child: Column(
          children: [
            ReaderAvatar(photoUrl: reader.photoUrl, radius: 40),
            const SizedBox(height: 12),
            Text(readerName(context, reader), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 20)),
            const SizedBox(height: 12),
            FollowButton(reader: reader),
          ],
        ),
      );

  Widget _buildBody(BuildContext context, Reader reader) {
    if (_loading) return const MediaListSkeleton();
    if (_error) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          Padding(
            padding: const EdgeInsets.all(32),
            child: Text(
              context.tr('compare.error'),
              textAlign: TextAlign.center,
              style: TextStyle(color: context.colorTextSecondary),
            ),
          ),
        ],
      );
    }

    final books = _resolved.where((r) => r.item.type != 'manga' && (r.item.pagesRead ?? 0) > 0).toList()
      ..sort((a, b) => b.recency.compareTo(a.recency));
    final manga = _resolved.where((r) => r.item.type == 'manga' && (r.item.volumesRead ?? 0) > 0).toList()
      ..sort((a, b) => b.recency.compareTo(a.recency));
    final pagesRead = _resolved.where((r) => r.item.type != 'manga').fold<int>(0, (s, r) => s + (r.item.pagesRead ?? 0));
    final volumesRead = _resolved.where((r) => r.item.type == 'manga').fold<int>(0, (s, r) => s + (r.item.volumesRead ?? 0));

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      children: [
        const SizedBox(height: 24),
        _buildHeader(context, reader),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: Column(
                children: [
                  Text(context.number(pagesRead), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                  Text(context.tr('profile.pagesRead'), style: TextStyle(color: context.colorTextSecondary, fontSize: 12)),
                ],
              ),
            ),
            Expanded(
              child: Column(
                children: [
                  Text(context.number(volumesRead), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                  Text(context.tr('profile.volumesRead'), style: TextStyle(color: context.colorTextSecondary, fontSize: 12)),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(appRoute(
                builder: (_) => FriendComparisonScreen(
                  friendUid: reader.uid,
                  friendName: readerName(context, reader),
                ),
              )),
              icon: const Icon(Icons.bar_chart, size: 18),
              label: Text(context.tr('compare.cardTitle')),
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (books.isNotEmpty) ..._carousel(context, context.tr('profile.books'), books),
        if (manga.isNotEmpty) ..._carousel(context, context.tr('profile.manga'), manga),
        if (books.isEmpty && manga.isEmpty)
          Padding(
            padding: const EdgeInsets.all(32),
            child: Center(
              child: Text(context.tr('friends.emptyLibrary'), style: TextStyle(color: context.colorTextSecondary)),
            ),
          ),
        const SizedBox(height: 24),
      ],
    );
  }

  List<Widget> _carousel(BuildContext context, String title, List<_Resolved> items) {
    const width = 106.0;
    return [
      Shelf(
        label: title,
        height: FaceOut.heightFor(width),
        child: ShelfRow(
          count: items.length,
          gap: 14,
          builder: (context, i) {
            final r = items[i];
            return Builder(
              builder: (context) => FaceOut(
                info: r.info,
                width: width,
                onTap: () => openPreview(
                  context,
                  type: r.item.type == 'manga' ? 'manga' : 'book',
                  sourceId: r.item.sourceId,
                  info: r.info,
                ),
              ),
            );
          },
        ),
      ),
    ];
  }
}
