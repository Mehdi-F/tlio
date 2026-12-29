// The app with sample data and in-memory services, shared by the pictures of
// the screens (test_screens/) and the interaction tests (test/screens/).
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:firebase_auth/firebase_auth.dart' show User, UserCredential, UserInfo;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:tlio/main.dart' show AuthGate;
import 'package:tlio/models/library_item.dart';
import 'package:tlio/models/reader.dart';
import 'package:tlio/providers/auth_provider.dart';
import 'package:tlio/providers/connectivity_provider.dart';
import 'package:tlio/providers/library_provider.dart';
import 'package:tlio/providers/readers_provider.dart';
import 'package:tlio/providers/settings_provider.dart';
import 'package:tlio/providers/titles_provider.dart';
import 'package:tlio/services/api_cache.dart';
import 'package:tlio/services/auth_service.dart';
import 'package:tlio/services/body_store.dart';
import 'package:tlio/services/book_service.dart';
import 'package:tlio/services/library_service.dart';
import 'package:tlio/services/link_service.dart';
import 'package:tlio/services/manga_service.dart';
import 'package:tlio/shelf/cover.dart';
import 'package:tlio/shelf/launch_intro.dart';
import 'package:tlio/shelf/spine_colors.dart';
import 'package:tlio/sound/sound_output.dart';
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
  List<UserInfo> get providerData => const [];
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
  FakeLibraryService(this.items, {this.offline = false, this.firstSnapshot, this.ofOthers = const {}});

  List<LibraryItem> items;
  bool offline;

  /// The libraries of other readers.
  final Map<String, List<LibraryItem>> ofOthers;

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
        if (uid != sampleUser.uid) return controller.add(ofOthers[uid] ?? const []);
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
  Future<void> updateBookProgress({
    required String uid,
    required String docId,
    required int pagesRead,
    required DateTime? finishedAt,
  }) =>
      _edit(docId,
          (i) => i.copyWith(pagesRead: pagesRead, lastActivityAt: DateTime.now(), finishedAt: () => finishedAt));

  @override
  Future<void> setPagesTotal({required String uid, required String docId, required int pagesTotal}) =>
      _edit(docId, (i) => i.copyWith(pagesTotal: pagesTotal));

  @override
  Future<void> setVolumesOwn({required String uid, required String docId, required int? volumes}) =>
      _edit(docId, (i) => i.copyWith(volumesOwn: () => volumes));

  @override
  Future<void> markVolumes({
    required String uid,
    required String docId,
    required Map<int, DateTime?> volumes,
    required int volumesRead,
  }) =>
      _edit(
        docId,
        (i) => i.copyWith(
          volumesRead: volumesRead,
          lastActivityAt: DateTime.now(),
          volumeReadAt: {
            for (final e in i.volumeReadAt.entries)
              if (!volumes.containsKey(int.parse(e.key))) e.key: e.value,
            for (final e in volumes.entries) '${e.key}': ?e.value,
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

/// Readers and follows in memory. [refused] is what Firestore does when the
/// rules say no.
class FakeLinkService implements LinkService {
  FakeLinkService({this.goal, List<Reader> others = const [], this.refused = false})
      : readers = [Reader(uid: sampleUser.uid, name: sampleUser.displayName), ...others];

  final int? goal;
  bool refused;
  List<Reader> readers;

  /// Accepted or not, by who follows whom.
  final follows = <(String, String), bool>{};
  final _changes = StreamController<void>.broadcast();

  Reader reader(String uid) => readers.firstWhere((r) => r.uid == uid);

  Future<void> _change(void Function() edit) async {
    if (refused) throw Exception('permission-denied');
    edit();
    _changes.add(null);
  }

  Stream<T> _watch<T>(T Function() now) => Stream.multi((controller) {
        controller.add(now());
        final changes = _changes.stream.listen((_) => controller.add(now()));
        controller.onCancel = changes.cancel;
      });

  @override
  Future<void> ensureProfile({required String uid, String? displayName, String? photoUrl}) async {}
  @override
  Stream<Map<int, int>> watchReadingGoals(String uid) => Stream.value({DateTime.now().year: ?goal});
  @override
  Stream<List<Reader>> watchReaders() => _watch(() => readers);
  @override
  Stream<Map<String, FollowState>> watchFollowing(String uid) => _watch(() => {
        for (final MapEntry(key: (from, to), value: accepted) in follows.entries)
          if (from == uid) to: accepted ? FollowState.following : FollowState.asked,
      });
  @override
  Stream<Map<String, FollowState>> watchFollowers(String uid) => _watch(() => {
        for (final MapEntry(key: (from, to), value: accepted) in follows.entries)
          if (to == uid) from: accepted ? FollowState.following : FollowState.asked,
      });
  @override
  Future<void> follow({required String from, required Reader to}) =>
      _change(() => follows[(from, to.uid)] = !to.isPrivate);
  @override
  Future<void> accept({required String from, required String to}) => _change(() => follows[(from, to)] = true);
  @override
  Future<void> unfollow({required String from, required String to}) => _change(() => follows.remove((from, to)));
  @override
  Future<void> setPrivate({required String uid, required bool private, Iterable<String> waiting = const []}) =>
      _change(() {
        readers = [
          for (final r in readers)
            r.uid == uid ? Reader(uid: uid, name: r.name, photoUrl: r.photoUrl, isPrivate: private) : r,
        ];
        if (!private) {
          for (final from in waiting) {
            follows[(from, uid)] = true;
          }
        }
      });
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

typedef BookData = (String title, String author, int? pages, String category);
typedef SeriesData = (String title, int? volumes, String? picture);

/// Books in the public domain, for the pictures of the screens. Their covers
/// (test_screens/covers) were drawn for the occasion.
const sampleBooks = <String, BookData>{
  'le-comte-de-monte-cristo': ('Le Comte de Monte-Cristo', 'Alexandre Dumas', 1400, 'Fiction'),
  'germinal': ('Germinal', 'Émile Zola', 590, 'Fiction'),
  'vingt-mille-lieues-sous-les-mers': ('Vingt mille lieues sous les mers', 'Jules Verne', 620, 'Fiction'),
  'candide': ('Candide', 'Voltaire', 180, 'Fiction'),
  'madame-bovary': ('Madame Bovary', 'Gustave Flaubert', 530, 'Fiction'),
  'nana': ('Nana', 'Émile Zola', 500, 'Fiction'),
  'bel-ami': ('Bel-Ami', 'Guy de Maupassant', 440, 'Fiction'),
  'dracula': ('Dracula', 'Bram Stoker', 610, 'Fiction'),
  'le-horla': ('Le Horla', 'Guy de Maupassant', 130, 'Fiction'),
  'notre-dame-de-paris': ('Notre-Dame de Paris', 'Victor Hugo', 940, 'Fiction'),
  'cyrano-de-bergerac': ('Cyrano de Bergerac', 'Edmond Rostand', 320, 'Fiction'),
  'poil-de-carotte': ('Poil de Carotte', 'Jules Renard', 190, 'Fiction'),
  'les-miserables': ('Les Misérables', 'Victor Hugo', 1900, 'Fiction'),
  'le-rouge-et-le-noir': ('Le Rouge et le Noir', 'Stendhal', 640, 'Fiction'),
  'au-bonheur-des-dames': ('Au Bonheur des Dames', 'Émile Zola', 540, 'Fiction'),
  'frankenstein': ('Frankenstein', 'Mary Shelley', 330, 'Fiction'),
  'orgueil-et-prejuges': ('Orgueil et Préjugés', 'Jane Austen', 480, 'Fiction'),
  'l-ile-au-tresor': ("L'Île au trésor", 'R. L. Stevenson', 300, 'Fiction'),
  'le-tour-du-monde-en-80-jours': ('Le Tour du monde en 80 jours', 'Jules Verne', 310, 'Fiction'),
  'alice-au-pays-des-merveilles': ('Alice au pays des merveilles', 'Lewis Carroll', 200, 'Fiction'),
  'la-machine-a-explorer-le-temps': ('La Machine à explorer le temps', 'H. G. Wells', 160, 'Fiction'),
  'la-dame-aux-camelias': ('La Dame aux camélias', 'Alexandre Dumas fils', 260, 'Fiction'),
  'therese-raquin': ('Thérèse Raquin', 'Émile Zola', 280, 'Fiction'),
  'une-vie': ('Une vie', 'Guy de Maupassant', 300, 'Fiction'),
  'quatrevingt-treize': ('Quatrevingt-treize', 'Victor Hugo', 520, 'Fiction'),
  'le-magicien-doz': ('Le Magicien d’Oz', 'L. Frank Baum', 220, 'Fiction'),
  'peter-pan': ('Peter Pan', 'J. M. Barrie', 240, 'Fiction'),
  'le-fantome-de-lopera': ('Le Fantôme de l’Opéra', 'Gaston Leroux', 420, 'Fiction'),
  'carmilla': ('Carmilla', 'J. Sheridan Le Fanu', 140, 'Fiction'),
  'arsene-lupin-gentleman-cambrioleur': ('Arsène Lupin, gentleman cambrioleur', 'Maurice Leblanc', 310, 'Fiction'),
  'le-mystere-de-la-chambre-jaune': ('Le Mystère de la chambre jaune', 'Gaston Leroux', 340, 'Fiction'),
  'le-chien-des-baskerville': ('Le Chien des Baskerville', 'Arthur Conan Doyle', 270, 'Fiction'),
  'les-cimes-bleues': ('Les Cimes bleues', 'Anonyme', 64, 'Comics & Graphic Novels'),
  'radio-minuit': ('Radio Minuit', 'Anonyme', 56, 'Comics & Graphic Novels'),
  'le-potager-de-mars': ('Le Potager de Mars', 'Anonyme', 120, 'Comics & Graphic Novels'),
};

/// Invented.
const sampleManga = <int, SeriesData>{
  11: ('Vents du Nord', 12, 'vents'),
  12: ('Kiyo et la marée', 5, 'maree'),
  13: ('Atelier Zéro', null, 'atelier'),
  14: ('Le Clan des brumes', 8, null),
  15: ('Fosse 9', 6, null),
  16: ('Grue 47', null, null),
};

/// Google Books and AniList with a handful of titles.
class FakeCatalogue {
  FakeCatalogue()
      : books = const {
          'germinal': ('Germinal', 'Émile Zola', 590, 'Fiction'),
          'horla': ('Le Horla', 'Guy de Maupassant', null, 'Fiction'),
          'cimes': ('Les Cimes bleues', 'Anonyme', 64, 'Comics & Graphic Novels'),
        },
        manga = const {1: ('Vents du Nord', 12, null), 2: ('Atelier Zéro', null, null)},
        ongoing = {2},
        published = {},
        pictures = false;

  FakeCatalogue.sample()
      : books = sampleBooks,
        manga = sampleManga,
        ongoing = {13, 16},
        published = {13: 26, 16: 5},
        pictures = true;

  final Map<String, BookData> books;
  final Map<int, SeriesData> manga;
  final bool pictures;

  /// Series with volumes to come.
  final Set<int> ongoing;

  /// What MangaBaka knows: volumes out so far.
  final Map<int, int> published;

  /// How long MangaBaka takes.
  Duration countDelay = Duration.zero;

  /// Titles Google can't give at the moment.
  final failing = <String>{};
  Duration delay = Duration.zero;
  int requests = 0;

  static String fileOf(String title) => title
      .toLowerCase()
      .replaceAll(RegExp('[éèê]'), 'e')
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-');

  Map<String, dynamic> _book(String id) {
    final (title, author, pages, category) = books[id]!;
    return {
      'id': id,
      'volumeInfo': {
        'title': title,
        'authors': [author],
        'pageCount': pages,
        'categories': [category],
        'description': 'Un court résumé, comme les catalogues en donnent, pour voir la place qu\'il prend sous le livre.',
        if (pictures) 'imageLinks': {'thumbnail': 'http://books.google.com/books/content?id=$id&zoom=1&edge=curl'},
      },
    };
  }

  Map<String, dynamic> _series(int id) {
    final (title, volumes, _) = manga[id]!;
    return {
      'id': id,
      'title': {'romaji': title},
      'volumes': volumes,
      'status': ongoing.contains(id) ? 'RELEASING' : 'FINISHED',
      'coverImage': {'extraLarge': pictures ? 'https://covers.test/${fileOf(title)}.jpg' : null, 'color': '#a9446b'},
      'description': 'Un court résumé.',
    };
  }

  /// As MangaBaka lists them. Six drawings a series, over and over.
  Map<String, dynamic> _volumeCovers(int series) {
    final (_, volumes, picture) = manga[series]!;
    return {
      'data': [
        if (pictures && picture != null)
          for (var v = 1; v <= (volumes ?? published[series] ?? 0); v++)
            {
              'index_numeric': v,
              'note': null,
              'content_rating': 'safe',
              'image': {
                'x350': {'x2': 'https://covers.test/tome-$picture-${(v - 1) % 6 + 1}.jpg'},
              },
            },
      ],
      'pagination': {'next': null},
    };
  }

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
    if (request.url.host == 'api.mangabaka.org') {
      if (countDelay > Duration.zero) await Future<void>.delayed(countDelay);
      if (id == 'images') return json(_volumeCovers(int.parse(request.url.pathSegments[2])));
      final volumes = published[int.parse(id)];
      return json({
        'status': 200,
        'data': {
          'series': [
            {'id': int.parse(id), 'title': 'x', 'final_volume': volumes == null ? null : '$volumes'},
          ],
        },
      });
    }
    if (id == 'volumes') {
      // Each section of Explorer gets its own few books.
      final all = books.keys.toList(), start = stableHash(request.url.query) % all.length;
      return json({'items': [for (var i = 0; i < math.min(7, all.length); i++) _book(all[(start + i) % all.length])]});
    }
    if (failing.contains(id) || !books.containsKey(id)) return http.Response('{}', 404);
    return json(_book(id));
  });
}

String _fileFor(Uri url) {
  final last = url.pathSegments.last;
  return last.endsWith('.jpg') ? last : '$last.jpg';
}

/// Covers from this folder instead of the network.
void useSampleCovers() {
  final images = <String, ImageProvider>{};
  coverProvider = (url) => images[url] ??=
      MemoryImage(File('test_screens/covers/${_fileFor(Uri.parse(url))}').readAsBytesSync());
}

Future<void> loadTestFonts() async {
  const families = {
    'Barlow': ['Barlow-Medium', 'Barlow-SemiBold', 'Barlow-Bold'],
    'BarlowCondensed': ['BarlowCondensed-ExtraBold'],
    'DMSerifDisplay': ['DMSerifDisplay-Regular'],
    'Bitter': ['Bitter-Bold'],
    'JosefinSans': ['JosefinSans-Bold'],
  };
  for (final e in families.entries) {
    final loader = FontLoader(e.key);
    for (final f in e.value) {
      loader.addFont(Future.value(ByteData.sublistView(File('assets/fonts/$f.ttf').readAsBytesSync())));
    }
    await loader.load();
  }
  final root = Platform.environment['FLUTTER_ROOT'];
  final icons = File('$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (root != null && icons.existsSync()) {
    await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync())))).load();
  }
}

LibraryItem book(String id, {int? pagesRead, int? pagesTotal, int daysAgo = 1, bool favorite = false}) => LibraryItem(
      docId: 'book_$id',
      sourceId: id,
      type: 'book',
      source: 'googlebooks',
      status: 'reading',
      addedAt: DateTime.now().subtract(const Duration(days: 60)),
      pagesRead: pagesRead,
      pagesTotal: pagesTotal,
      favorite: favorite,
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

/// A whole year of reading, for the recap: nothing in November.
List<LibraryItem> yearOfReading(int year) => [
      for (final (month, id) in const [
        (1, 'le-tour-du-monde-en-80-jours'), (1, 'alice-au-pays-des-merveilles'), (2, 'frankenstein'), //
        (3, 'l-ile-au-tresor'), (3, 'carmilla'), (4, 'orgueil-et-prejuges'), (5, 'le-fantome-de-lopera'),
        (6, 'la-machine-a-explorer-le-temps'), (6, 'peter-pan'), (7, 'les-miserables'),
        (8, 'arsene-lupin-gentleman-cambrioleur'), (8, 'le-chien-des-baskerville'),
        (8, 'le-mystere-de-la-chambre-jaune'), (9, 'au-bonheur-des-dames'), (10, 'le-rouge-et-le-noir'),
        (10, 'dracula'), (12, 'cyrano-de-bergerac'), (12, 'le-horla'),
      ])
        book(id, pagesRead: sampleBooks[id]!.$3).copyWith(finishedAt: () => DateTime(year, month, 12)),
      for (final (id, months) in const [
        (11, [2, 2, 2, 4, 4, 8, 8, 8, 8, 8, 12, 12]),
        (12, [3, 3, 6, 6, 6]),
        (13, [5, 5, 9, 9, 9, 10, 10, 10, 10]),
      ])
        series(id).copyWith(
          volumesRead: months.length,
          volumeReadAt: {for (final (i, month) in months.indexed) '${i + 1}': DateTime(year, month, 20)},
        ),
    ];

/// Notes what it is asked to play, and stays quiet.
class SilentDeck implements SoundDeck {
  static final all = <SilentDeck>[];

  SilentDeck() {
    all.add(this);
  }

  /// Bytes loaded.
  int loaded = 0;
  bool playing = false;
  double from = 0;

  @override
  Future<void> load(Uint8List wav) async => loaded = wav.length;
  @override
  Future<void> play({double from = 0}) async {
    playing = true;
    this.from = from;
  }

  @override
  Future<void> pause() async => playing = false;
  @override
  Future<void> dispose() async => playing = false;
}

void _mockConnectivity() {
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/connectivity'), (_) async => ['wifi']);
  messenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/connectivity_status'), (_) async => null);
}

/// The whole app past Firebase. [store] is what the device kept from an
/// earlier launch.
Widget sampleApp({
  required FakeLibraryService library,
  FakeCatalogue? catalogue,
  FakeAuthService? auth,
  BodyStore? store,
  bool dark = true,
  int? goal,
  FakeLinkService? links,
  bool intro = false,
}) {
  _mockConnectivity();
  final client = (catalogue ?? FakeCatalogue()).client;
  return MultiProvider(
    providers: [
      Provider(create: (_) => ApiCache(store: store ?? MemoryBodyStore(), refreshDelay: Duration.zero)),
      Provider(create: (c) => BookService(client: client, cache: c.read<ApiCache>())),
      Provider(create: (c) => MangaService(client: client, cache: c.read<ApiCache>())),
      Provider<LibraryService>.value(value: library),
      Provider<LinkService>.value(value: links ?? FakeLinkService(goal: goal)),
      ChangeNotifierProvider(create: (_) => AuthProvider(auth ?? FakeAuthService())),
      ChangeNotifierProvider(create: (_) => SettingsProvider()),
      ChangeNotifierProvider(create: (_) => ConnectivityProvider()),
      ChangeNotifierProvider(create: (c) => LibraryProvider(c.read<LibraryService>())),
      ChangeNotifierProvider(create: (c) => ReadersProvider(c.read<LinkService>())),
      ChangeNotifierProvider(
        create: (c) => TitlesProvider(c.read<BookService>(), c.read<MangaService>(), c.read<ApiCache>()),
      ),
    ],
    child: RepaintBoundary(
      key: const ValueKey('shot'),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(isDark: dark),
        home: intro
            ? LaunchIntro(isReady: (context) => context.read<TitlesProvider>().isReady, child: const AuthGate())
            : const AuthGate(),
      ),
    ),
  );
}

// Not pumpAndSettle: the loading placeholders animate for ever.
Future<void> settle(WidgetTester tester, [int tenths = 15]) async {
  for (var i = 0; i < tenths; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Opens [app] on a tall phone.
Future<void> start(WidgetTester tester, Widget app, [int tenths = 15]) async {
  tester.view.physicalSize = const Size(390, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(app);
  await settle(tester, tenths);
}

/// A book on its shelf, by the beginning of what a screen reader says of it.
Finder onShelf(String title) => find.bySemanticsLabel(RegExp('^${RegExp.escape(title)}'));

/// Lets timers run out before the test ends.
Future<void> close(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 10));
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 10));
}
