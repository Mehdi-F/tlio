// The app with sample data and in-memory services, for the screen tests.
import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart' show User, UserCredential;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:tlio/main.dart' show AuthGate;
import 'package:tlio/models/library_item.dart';
import 'package:tlio/providers/auth_provider.dart';
import 'package:tlio/providers/connectivity_provider.dart';
import 'package:tlio/providers/library_provider.dart';
import 'package:tlio/providers/settings_provider.dart';
import 'package:tlio/providers/titles_provider.dart';
import 'package:tlio/services/api_cache.dart';
import 'package:tlio/services/auth_service.dart';
import 'package:tlio/services/body_store.dart';
import 'package:tlio/services/book_service.dart';
import 'package:tlio/services/library_service.dart';
import 'package:tlio/services/link_service.dart';
import 'package:tlio/services/manga_service.dart';
import 'package:tlio/theme/app_theme.dart';

class _FakeUser implements User {
  @override
  String get uid => 'u1';
  @override
  String? get displayName => 'Camille';
  @override
  String? get email => 'camille@example.com';
  @override
  String? get photoURL => null;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final sampleUser = _FakeUser();

class FakeAuthService implements AuthService {
  FakeAuthService({bool signedIn = true}) : _user = signedIn ? sampleUser : null;

  User? _user;
  final _changes = StreamController<User?>.broadcast();

  void change(User? user) {
    _user = user;
    _changes.add(user);
  }

  @override
  Stream<User?> get authStateChanges => _changes.stream;
  @override
  User? get currentUser => _user;
  @override
  Future<UserCredential?> signInWithGoogle() async => throw Exception('popup closed');
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Keeps the library in memory and reports each change at once, as Firestore
/// does. While [offline], writes show up but never complete, as Firestore's
/// do too.
class FakeLibraryService implements LibraryService {
  FakeLibraryService(this.items, {this.offline = false, this.firstSnapshot});

  List<LibraryItem> items;
  bool offline;

  /// Holds the first snapshot back until it completes.
  final Future<void>? firstSnapshot;
  int listeners = 0;
  final _updates = StreamController<List<LibraryItem>>.broadcast();

  LibraryItem item(String docId) => items.firstWhere((i) => i.docId == docId);

  Future<void> _write(List<LibraryItem> after) {
    items = after;
    _updates.add(items);
    return offline ? Completer<void>().future : Future.value();
  }

  Future<void> _edit(String docId, LibraryItem Function(LibraryItem) edit) =>
      _write([for (final i in items) i.docId == docId ? edit(i) : i]);

  @override
  Stream<List<LibraryItem>> watchLibrary(String uid) => Stream.multi((controller) async {
        listeners++;
        StreamSubscription<List<LibraryItem>>? updates;
        controller.onCancel = () {
          listeners--;
          updates?.cancel();
        };
        if (firstSnapshot != null) await firstSnapshot;
        controller.add(items);
        updates = _updates.stream.listen(controller.add);
      });

  @override
  ({LibraryItem item, Future<void> saved}) addToLibrary({
    required String uid,
    required String sourceId,
    required String type,
    required String source,
    int? pagesTotal,
    int? volumesTotal,
  }) {
    final item = LibraryItem(
      docId: LibraryItem.buildDocId(sourceId: sourceId, type: type),
      sourceId: sourceId,
      type: type,
      source: source,
      status: 'reading',
      addedAt: DateTime.now(),
      pagesTotal: pagesTotal,
      volumesTotal: volumesTotal,
    );
    return (item: item, saved: put(uid: uid, item: item));
  }

  @override
  Future<void> put({required String uid, required LibraryItem item}) =>
      _write([...items.where((i) => i.docId != item.docId), item]);

  @override
  Future<void> updateBookProgress({required String uid, required String docId, required int pagesRead}) =>
      _edit(docId, (i) => i.copyWith(pagesRead: pagesRead, lastActivityAt: DateTime.now()));

  @override
  Future<void> setPagesTotal({required String uid, required String docId, required int pagesTotal}) =>
      _edit(docId, (i) => i.copyWith(pagesTotal: pagesTotal));

  @override
  Future<void> markVolumeRead({
    required String uid,
    required String docId,
    required int volume,
    required DateTime? readAt,
    required int volumesRead,
  }) =>
      _edit(
        docId,
        (i) => i.copyWith(
          volumesRead: volumesRead,
          lastActivityAt: DateTime.now(),
          volumeReadAt: {
            for (final e in i.volumeReadAt.entries)
              if (e.key != '$volume') e.key: e.value,
            '$volume': ?readAt,
          },
        ),
      );

  @override
  Future<void> toggleFavorite({required String uid, required String docId, required bool favorite}) =>
      _edit(docId, (i) => i.copyWith(favorite: favorite, favoritedAt: DateTime.now()));

  @override
  Future<void> removeFromLibrary({required String uid, required String docId}) =>
      _write([for (final i in items) if (i.docId != docId) i]);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeLinkService implements LinkService {
  @override
  Future<void> ensureProfile({required String uid, String? displayName, String? email, String? photoUrl}) async {}
  @override
  Stream<Map<int, int>> watchReadingGoals(String uid) => Stream.value(const {});
  @override
  Future<Map<String, dynamic>?> findOtherUser(String myEmail) async => null;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Google Books and AniList with a handful of titles.
class FakeCatalogue {
  /// Titles Google can't give at the moment.
  final failing = <String>{};
  Duration delay = Duration.zero;
  int requests = 0;

  static const books = {
    'germinal': ('Germinal', 'Émile Zola', 590, 'Fiction'),
    'horla': ('Le Horla', 'Guy de Maupassant', null, 'Fiction'),
    'cimes': ('Les Cimes bleues', 'Anonyme', 64, 'Comics & Graphic Novels'),
  };
  static const manga = {1: ('Vents du Nord', 12), 2: ('Atelier Zéro', null)};

  static Map<String, dynamic> _book(String id) {
    final (title, author, pages, category) = books[id]!;
    return {
      'id': id,
      'volumeInfo': {
        'title': title,
        'authors': [author],
        'pageCount': pages,
        'categories': [category],
        'description': 'Un résumé.',
      },
    };
  }

  static Map<String, dynamic> _series(int id) => {
        'id': id,
        'title': {'romaji': manga[id]!.$1},
        'volumes': manga[id]!.$2,
        'description': 'Un résumé.',
      };

  late final http.Client client = MockClient((request) async {
    requests++;
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    http.Response json(Object body) => http.Response.bytes(utf8.encode(jsonEncode(body)), 200,
        headers: {'content-type': 'application/json; charset=utf-8'});
    if (request.method == 'POST') {
      final variables = (jsonDecode(request.body) as Map)['variables'] as Map;
      if (variables['id'] case final int id) return json({'data': {'Media': _series(id)}});
      final ids = (variables['ids'] as List?)?.cast<int>() ?? manga.keys;
      return json({'data': {'Page': {'media': [for (final id in ids) _series(id)]}}});
    }
    final id = request.url.pathSegments.last;
    if (id == 'volumes') return json({'items': [for (final b in books.keys) _book(b)]});
    if (failing.contains(id) || !books.containsKey(id)) return http.Response('{}', 404);
    return json(_book(id));
  });
}

LibraryItem book(String id, {int? pagesRead, int? pagesTotal, int daysAgo = 1}) => LibraryItem(
      docId: 'book_$id',
      sourceId: id,
      type: 'book',
      source: 'googlebooks',
      status: 'reading',
      addedAt: DateTime.now().subtract(const Duration(days: 60)),
      pagesRead: pagesRead,
      pagesTotal: pagesTotal,
      lastActivityAt: pagesRead == null ? null : DateTime.now().subtract(Duration(days: daysAgo)),
    );

LibraryItem series(int id, {int read = 0}) => LibraryItem(
      docId: 'manga_$id',
      sourceId: '$id',
      type: 'manga',
      source: 'anilist',
      status: 'reading',
      addedAt: DateTime.now().subtract(const Duration(days: 60)),
      volumesRead: read,
      volumeReadAt: {for (var v = 1; v <= read; v++) '$v': DateTime.now().subtract(Duration(days: 30 - v))},
      lastActivityAt: read == 0 ? null : DateTime.now().subtract(const Duration(days: 2)),
    );

/// The whole app past Firebase. [store] is what the device kept from an
/// earlier launch.
Widget sampleApp({
  required FakeLibraryService library,
  FakeCatalogue? catalogue,
  FakeAuthService? auth,
  BodyStore? store,
}) {
  final client = (catalogue ?? FakeCatalogue()).client;
  return MultiProvider(
    providers: [
      Provider(create: (_) => ApiCache(store: store ?? MemoryBodyStore(), refreshDelay: Duration.zero)),
      Provider(create: (c) => BookService(client: client, cache: c.read<ApiCache>())),
      Provider(create: (c) => MangaService(client: client, cache: c.read<ApiCache>())),
      Provider<LibraryService>.value(value: library),
      Provider<LinkService>(create: (_) => _FakeLinkService()),
      ChangeNotifierProvider(create: (_) => AuthProvider(auth ?? FakeAuthService())),
      ChangeNotifierProvider(create: (_) => SettingsProvider()),
      ChangeNotifierProvider(create: (_) => ConnectivityProvider()),
      ChangeNotifierProvider(create: (c) => LibraryProvider(c.read<LibraryService>())),
      ChangeNotifierProvider(
        create: (c) => TitlesProvider(c.read<BookService>(), c.read<MangaService>(), c.read<ApiCache>()),
      ),
    ],
    child: MaterialApp(theme: buildAppTheme(isDark: true), home: const AuthGate()),
  );
}

// Not pumpAndSettle: the loading placeholders animate for ever.
Future<void> settle(WidgetTester tester, [int tenths = 15]) async {
  for (var i = 0; i < tenths; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Lets timers run out before the test ends.
Future<void> close(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 10));
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 10));
}
