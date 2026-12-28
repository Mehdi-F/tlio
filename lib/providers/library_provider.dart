import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/library_item.dart';
import '../services/library_service.dart';

class LibraryProvider extends ChangeNotifier {
  final LibraryService _libraryService;
  StreamSubscription<List<LibraryItem>>? _subscription;
  List<LibraryItem> _items = const [];
  String? _uid;
  bool _loaded = false;

  LibraryProvider(this._libraryService);

  List<LibraryItem> get items => _items;

  /// False until the first snapshot: until then an empty [items] doesn't mean
  /// an empty library.
  bool get isLoaded => _loaded;

  LibraryItem? find(String type, String sourceId) {
    for (final i in _items) {
      if (i.type == type && i.sourceId == sourceId) return i;
    }
    return null;
  }

  void watch(String uid) {
    if (_uid == uid && _subscription != null) return;
    _subscription?.cancel();
    _uid = uid;
    _loaded = false;
    _subscription = _libraryService.watchLibrary(uid).listen(
      (items) {
        _items = items;
        _loaded = true;
        notifyListeners();
      },
      // Keep whatever was last shown; Firestore retries by itself.
      onError: (Object e) => debugPrint('Library stream error: $e'),
    );
  }

  /// Called on sign-out. The old listener used to stay (and die on the
  /// permission error that follows), and signing back in with the same
  /// account never subscribed again: the library was frozen until a restart.
  void stop([String? uid]) {
    // A newer session may already be watching.
    if (uid != null && uid != _uid) return;
    _subscription?.cancel();
    _subscription = null;
    _uid = null;
    _items = const [];
    _loaded = false;
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
