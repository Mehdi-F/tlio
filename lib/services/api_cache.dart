import 'dart:async';

import 'package:flutter/foundation.dart';

import 'body_store.dart';

/// Answers from Google Books and AniList, kept on the device.
///
/// What is stored is used at once, however old: the screen paints with it,
/// and entries past their age limit are fetched again quietly. When that
/// brings back something different, [revision] ticks. Waiting on the network
/// first, as this used to do after six hours, made most launches rebuild the
/// library title by title.
class ApiCache {
  ApiCache({BodyStore? store, Duration refreshDelay = const Duration(seconds: 3)})
      : _store = store ?? createBodyStore(),
        // Lets the launch itself go first.
        _gate = Future<void>.delayed(refreshDelay);

  final BodyStore _store;
  final Future<void> _gate;

  final ValueNotifier<int> revision = ValueNotifier<int>(0);

  final Map<String, String> _bodies = {};
  final Map<String, Future<String>> _inflight = {};
  final Set<String> _refreshed = {};
  final List<Future<void> Function()> _queue = [];
  int _active = 0;
  Timer? _announceTimer;

  /// The body for [key], from memory, the device or [fetch], in that order.
  Future<String> get(String key, {required Duration freshFor, required Future<String> Function() fetch}) async {
    final known = _bodies[key];
    if (known != null) return known;
    // Block body on purpose: an arrow returning the removed Future would
    // make whenComplete wait on itself.
    return _inflight[key] ??= _load(key, freshFor, fetch).whenComplete(() {
      _inflight.remove(key);
    });
  }

  Future<String> _load(String key, Duration freshFor, Future<String> Function() fetch) async {
    final stored = await _read(key);
    if (stored != null) {
      _bodies[key] = stored.body;
      if (_isStale(stored, freshFor) && _refreshed.add(key)) {
        refreshLater(() async => put(key, await fetch()));
      }
      return stored.body;
    }
    final body = await fetch();
    put(key, body);
    return body;
  }

  /// Reads [keys] from the device in one go. Returns those that are missing,
  /// and those worth fetching again (each only once per session).
  Future<({List<String> missing, List<String> stale})> warm(Iterable<String> keys, {required Duration freshFor}) async {
    final missing = <String>[], stale = <String>[];
    await Future.wait(keys.where((k) => !_bodies.containsKey(k)).map((key) async {
      final stored = await _read(key);
      if (stored == null) {
        missing.add(key);
        return;
      }
      _bodies[key] ??= stored.body;
      if (_isStale(stored, freshFor) && _refreshed.add(key)) stale.add(key);
    }));
    return (missing: missing, stale: stale);
  }

  void put(String key, String body) {
    final before = _bodies[key];
    _bodies[key] = body;
    unawaited(_store.write(key, body).catchError((Object _) {}));
    if (before != null && before != body) _announce();
  }

  /// Runs [job] in the background, a few at a time. A failure is ignored:
  /// what is stored stays, and the next launch tries again.
  void refreshLater(Future<void> Function() job) {
    _queue.add(job);
    _pump();
  }

  /// Drops a body that turned out to be unreadable, so that the next call
  /// fetches a new one instead of failing the same way forever.
  void drop(String key) {
    _bodies.remove(key);
    unawaited(_store.delete(key).catchError((Object _) {}));
  }

  Future<void> clear() async {
    _bodies.clear();
    _refreshed.clear();
    try {
      await _store.clear();
    } catch (_) {
      // Nothing stored, or no storage here.
    }
  }

  static bool _isStale(StoredBody stored, Duration freshFor) =>
      DateTime.now().difference(stored.savedAt) >= freshFor;

  Future<StoredBody?> _read(String key) async {
    try {
      return await _store.read(key);
    } catch (_) {
      return null;
    }
  }

  void _pump() {
    while (_active < 3 && _queue.isNotEmpty) {
      final job = _queue.removeAt(0);
      _active++;
      unawaited(_run(job).whenComplete(() {
        _active--;
        _pump();
      }));
    }
  }

  Future<void> _run(Future<void> Function() job) async {
    await _gate;
    try {
      await job();
    } catch (_) {
      // See refreshLater.
    }
  }

  void _announce() {
    _announceTimer ??= Timer(const Duration(seconds: 1), () {
      _announceTimer = null;
      revision.value++;
    });
  }
}
