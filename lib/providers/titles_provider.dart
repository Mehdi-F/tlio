import 'dart:async';

import 'package:flutter/foundation.dart';

import '../logic/progress.dart';
import '../models/library_item.dart';
import '../services/api_cache.dart';
import '../services/book_service.dart';
import '../services/manga_service.dart';
import '../utils/concurrency.dart';

/// Titles, covers and page counts of the whole library, looked up once for
/// every screen.
///
/// Each tab used to look everything up for itself, redraw once per title, and
/// show whatever it had after 0.6 s, with catalogue ids in place of the
/// titles still missing.
class TitlesProvider extends ChangeNotifier {
  TitlesProvider(this._books, this._manga, this._cache) {
    _cache.revision.addListener(_reread);
  }

  final BookService _books;
  final MangaService _manga;
  final ApiCache _cache;

  final Map<String, TitleInfo> _infos = {};
  final Set<String> _failed = {};
  final Set<String> _pending = {};
  List<LibraryItem> _items = const [];
  Timer? _patience;
  Timer? _flush;
  bool _ready = false;

  /// How long the first screen waits for titles before showing without them.
  static const _firstWait = Duration(milliseconds: 1200);

  /// How long a series waits for the number and the covers of its volumes.
  static const _briefly = Duration(milliseconds: 600);

  /// Whether there is enough to draw the library.
  bool get isReady => _ready;

  TitleInfo? operator [](LibraryItem item) => _infos[item.docId];

  /// Looked up without success; tried again when the library changes.
  bool hasFailed(LibraryItem item) => _failed.contains(item.docId);

  /// Called with the library each time it changes. [loaded] is false until
  /// its first snapshot: an empty list then says nothing.
  void update(List<LibraryItem> items, {required bool loaded}) {
    if (!loaded) {
      _items = const [];
      _infos.clear();
      _failed.clear();
      _ready = false;
      return;
    }
    if (identical(items, _items)) return;
    _items = items;
    final ids = {for (final i in items) i.docId};
    _infos.removeWhere((id, _) => !ids.contains(id));
    _failed.clear();
    unawaited(_resolve([
      for (final i in items)
        if (!_infos.containsKey(i.docId) && !_pending.contains(i.docId)) i,
    ]));
  }

  Future<void> _resolve(List<LibraryItem> missing) async {
    if (missing.isEmpty) {
      if (_pending.isEmpty) _show();
      return;
    }
    if (!_ready) _patience ??= Timer(_firstWait, _show);
    _pending.addAll(missing.map((i) => i.docId));
    final manga = [
      for (final i in missing)
        if (i.type == 'manga') ?int.tryParse(i.sourceId),
    ];
    try {
      if (manga.isNotEmpty) await _manga.prefetch(manga);
    } catch (_) {
      // Each one is asked for below anyway.
    }
    await forEachBounded(missing, 8, (item) async {
      try {
        _infos[item.docId] = await _lookUp(item);
        _failed.remove(item.docId);
      } catch (_) {
        _failed.add(item.docId);
      }
      _pending.remove(item.docId);
      // Late arrivals join in groups rather than one redraw each.
      if (_ready) _flush ??= Timer(const Duration(milliseconds: 120), _notify);
    });
    if (_pending.isEmpty) _show();
  }

  /// What is known of a title that may be in somebody else's library. Throws
  /// when nothing is.
  Future<TitleInfo> infoOf(LibraryItem item) async {
    if (_infos[item.docId] case final known?) return known;
    if (item.type != 'manga') return (await _books.getDetails(item.sourceId)).info;
    final details = await _manga.getDetails(int.parse(item.sourceId));
    return details.info.withVolumes(await _manga.volumesOut(details), const {});
  }

  Future<TitleInfo> _lookUp(LibraryItem item) async {
    if (item.type == 'manga') {
      final details = await _manga.getDetails(int.parse(item.sourceId));
      int? total;
      var covers = const <int, String>{}, late = false;
      // Nobody waits long for the volumes: they join the shelf when they come.
      void join() {
        if (!late || !_infos.containsKey(item.docId)) return;
        _infos[item.docId] = details.info.withVolumes(total, covers);
        if (_ready) _flush ??= Timer(const Duration(milliseconds: 120), _notify);
      }

      await Future.wait([
        _manga.volumesOut(details).then((n) {
          total = n;
          join();
        }),
        _manga.volumeCovers(details).then((urls) {
          covers = urls;
          join();
        }),
      ]).timeout(_briefly, onTimeout: () => const []);
      late = true;
      return details.info.withVolumes(total, covers);
    }
    final d = await _books.getDetails(item.sourceId);
    return d.info;
  }

  /// A background refresh changed something: read it again, from memory.
  Future<void> _reread() async {
    for (final item in _items) {
      if (!_infos.containsKey(item.docId)) continue;
      try {
        final info = await _lookUp(item);
        if (_infos.containsKey(item.docId)) _infos[item.docId] = info;
      } catch (_) {
        // The one on screen stays.
      }
    }
    _notify();
  }

  void _show() {
    _patience?.cancel();
    _patience = null;
    _ready = true;
    _notify();
  }

  bool _disposed = false;

  void _notify() {
    _flush?.cancel();
    _flush = null;
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _patience?.cancel();
    _flush?.cancel();
    _cache.revision.removeListener(_reread);
    super.dispose();
  }
}
