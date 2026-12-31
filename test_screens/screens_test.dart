// Renders the main screens with sample data into test_screens/goldens/*.png
// (run with --update-goldens). Used to review the design without a device;
// not part of the regular `flutter test` run.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tlio/logic/year_recap.dart';
import 'package:tlio/models/library_item.dart';
import 'package:tlio/models/reader.dart';
import 'package:tlio/recap/recap_film.dart';
import 'package:tlio/recap/recap_story.dart';
import 'package:tlio/recap/recap_words.dart';
import 'package:tlio/services/book_service.dart';
import 'package:tlio/services/manga_service.dart';
import 'package:tlio/shelf/launch_intro.dart';
import 'package:tlio/sound/sound_output.dart';

import 'harness.dart';

List<LibraryItem> _library() => [
      book('le-comte-de-monte-cristo', pagesRead: 868, daysAgo: 0),
      book('germinal', pagesRead: 142, daysAgo: 2),
      book('vingt-mille-lieues-sous-les-mers', pagesRead: 496, daysAgo: 3),
      book('candide', pagesRead: 60, daysAgo: 4),
      for (final id in const [
        'madame-bovary', 'nana', 'bel-ami', 'dracula', 'le-horla', 'notre-dame-de-paris', 'cyrano-de-bergerac', //
        'poil-de-carotte', 'arsene-lupin-gentleman-cambrioleur', 'les-cimes-bleues',
      ])
        book(id),
      for (final (i, id) in const [
        'les-miserables', 'le-rouge-et-le-noir', 'au-bonheur-des-dames', 'frankenstein', 'orgueil-et-prejuges', //
        'l-ile-au-tresor', 'le-tour-du-monde-en-80-jours', 'la-machine-a-explorer-le-temps',
      ].indexed)
        book(id, pagesRead: sampleBooks[id]!.$3, daysAgo: 20 + i, favorite: i % 3 == 0),
      series(11, read: 7),
      series(12, read: 2),
      series(13, read: 9),
      series(14, read: 0),
    ];

/// Another taste, and further in some of the same books.
List<LibraryItem> _alex() => [
      book('le-comte-de-monte-cristo', pagesRead: 1400, daysAgo: 4),
      book('germinal', pagesRead: 470, daysAgo: 1),
      book('vingt-mille-lieues-sous-les-mers', pagesRead: 180, daysAgo: 9),
      book('candide'),
      for (final (i, id) in const [
        'le-fantome-de-lopera', 'peter-pan', 'therese-raquin', 'le-chien-des-baskerville', 'carmilla', //
        'le-rouge-et-le-noir', 'les-miserables', 'la-dame-aux-camelias', 'le-magicien-doz', 'une-vie',
        'le-mystere-de-la-chambre-jaune', 'alice-au-pays-des-merveilles',
      ].indexed)
        book(id, pagesRead: sampleBooks[id]!.$3, daysAgo: 10 + i),
      book('quatrevingt-treize', pagesRead: 90),
      series(11, read: 12),
      series(12, read: 3),
      series(13, read: 14),
      series(15, read: 2),
    ];

const _others = ['alex', 'dominique', 'sacha', 'charlie'];

void main() {
  setUpAll(() async {
    await loadTestFonts();
    useSampleCovers();
  });

  // Pictures are decoded outside the test's fake time.
  Future<void> load(WidgetTester tester, [int rounds = 6]) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  Future<void> shot(WidgetTester tester, String name) async =>
      expectLater(find.byKey(const ValueKey('shot')), matchesGoldenFile('goldens/$name.png'));

  Future<void> start(
    WidgetTester tester, {
    required bool dark,
    double height = 800,
    bool intro = false,
    FakeLinkService? links,
  }) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = Size(390 * 1.6, height * 1.6);
    tester.view.devicePixelRatio = 1.6;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(sampleApp(
      library: FakeLibraryService(_library(), ofOthers: {for (final uid in _others) uid: uid == 'alex' ? _alex() : _library()}),
      catalogue: FakeCatalogue.sample(),
      dark: dark,
      links: links ?? FakeLinkService(goal: 24),
      intro: intro,
    ));
  }

  for (final dark in const [false, true]) {
    final suffix = dark ? 'dark' : 'light';

    testWidgets('tabs, $suffix', (tester) async {
      await start(tester, dark: dark);
      await load(tester, 10);
      await shot(tester, '1-livres-$suffix');
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -420));
      await load(tester);
      await shot(tester, '2-livres-bas-$suffix');
      await tester.tap(find.text('Manga'));
      await load(tester);
      await shot(tester, '3-manga-$suffix');
      await tester.tap(find.text('Explorer'));
      await load(tester);
      await shot(tester, '4-explorer-$suffix');
      await tester.tap(find.text('Profil'));
      await load(tester);
      await shot(tester, '5-profil-$suffix');
      await close(tester);
    });

    testWidgets('pages, $suffix', (tester) async {
      await start(tester, dark: dark);
      await load(tester, 10);
      final book = find.bySemanticsLabel(RegExp('^Le Comte'));
      await tester.tap(book.first);
      await tester.pump();
      for (final (i, ms) in const [70, 90, 110, 130].indexed) {
        await tester.pump(Duration(milliseconds: ms));
        await shot(tester, '6-sortie-${i + 1}-$suffix');
      }
      await load(tester);
      await shot(tester, '7-livre-$suffix');
      await tester.pageBack();
      await load(tester);
      await tester.tap(find.text('Manga'));
      await load(tester);
      await tester.tap(find.text('7 tomes sur 12'));
      await load(tester);
      await shot(tester, '8-serie-$suffix');
      await close(tester);
    });

    testWidgets('list, shelf in full and search, $suffix', (tester) async {
      await start(tester, dark: dark);
      await load(tester, 10);
      await tester.tap(find.text('Liste'));
      await load(tester);
      await shot(tester, '9-liste-$suffix');
      await tester.tap(find.text('Étagère'));
      await load(tester);
      await tester.tap(find.textContaining('10 livres'));
      await load(tester);
      await shot(tester, '10-etagere-entiere-$suffix');
      await tester.pageBack();
      await load(tester);
      await tester.tap(find.text('Explorer'));
      await load(tester);
      await tester.enterText(find.byType(TextField), 'zola');
      await load(tester);
      await shot(tester, '11-recherche-$suffix');
      await close(tester);
    });

    testWidgets('everything else, $suffix', (tester) async {
      await start(tester, dark: dark, height: 700);
      await load(tester, 10);
      await tester.tap(find.byIcon(Icons.sort));
      await load(tester, 3);
      await shot(tester, '12-tri-$suffix');
      await tester.tapAt(const Offset(200, 60));
      await load(tester, 3);
      await tester.tap(find.text('Manga'));
      await load(tester);
      await tester.tap(find.byIcon(Icons.history));
      await load(tester);
      await shot(tester, '13-tomes-lus-$suffix');
      await tester.pageBack();
      await load(tester, 3);
      await tester.tap(find.text('Profil'));
      await load(tester);
      for (final (i, text) in const ['Surprends-moi', 'Paramètres'].indexed) {
        final target = find.text(text);
        if (target.evaluate().isEmpty) {
          await tester.dragFrom(const Offset(200, 500), const Offset(0, -900));
          await load(tester, 3);
        }
        if (target.evaluate().isEmpty) continue;
        await tester.ensureVisible(target);
        await load(tester, 2);
        await tester.tap(target);
        await load(tester);
        await shot(tester, '14-$i-$suffix');
        if (i == 0) {
          await tester.tapAt(const Offset(200, 40));
        } else {
          tester.state<NavigatorState>(find.byType(Navigator).first).pop();
        }
        await load(tester, 3);
      }
      await close(tester);
    });

    testWidgets('readers, $suffix', (tester) async {
      final links = FakeLinkService(goal: 24, others: const [
        Reader(uid: 'alex', name: 'Alex'),
        Reader(uid: 'dominique', name: 'Dominique', isPrivate: true),
        Reader(uid: 'sacha', name: 'Sacha', isPrivate: true),
        Reader(uid: 'charlie', name: 'Charlie'),
      ]);
      links.follows.addAll({
        ('u1', 'alex'): true, ('u1', 'sacha'): false, ('alex', 'u1'): true, ('dominique', 'u1'): false, //
      });
      await links.setPrivate(uid: 'u1', private: true);
      await start(tester, dark: dark, height: 1150, links: links);
      await load(tester, 10);
      await tester.tap(find.text('Profil'));
      await load(tester);
      await shot(tester, '16-profil-$suffix');
      await tester.ensureVisible(find.text('Amis'));
      await load(tester, 2);
      await tester.tap(find.text('Amis'));
      await load(tester);
      await shot(tester, '17-amis-$suffix');
      await tester.tap(find.text('Sa bibliothèque').first);
      await load(tester);
      await shot(tester, '18-lecteur-$suffix');
      await close(tester);
    });

    testWidgets('two libraries, $suffix', (tester) async {
      await start(tester, dark: dark, height: 1900, links: FakeLinkService(others: const [Reader(uid: 'alex', name: 'Alex')]));
      await load(tester, 10);
      for (final text in ['Profil', 'Amis', 'Sa bibliothèque', 'Comparer nos bibliothèques']) {
        await tester.tap(find.text(text).first);
        if (text.startsWith('Comparer')) {
          await load(tester, 2);
          await shot(tester, '19-comparer-0-$suffix');
        }
        await load(tester);
      }
      await load(tester);
      await shot(tester, '19-comparer-1-$suffix');
      await close(tester);
    });

    testWidgets('sign in, $suffix', (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(390 * 1.6, 700 * 1.6);
      tester.view.devicePixelRatio = 1.6;
      addTearDown(tester.view.reset);
      final auth = FakeAuthService(signedIn: false);
      await tester.pumpWidget(sampleApp(library: FakeLibraryService([]), auth: auth, dark: dark));
      auth.change(null);
      await load(tester);
      await shot(tester, '15-connexion-$suffix');
      await close(tester);
    });

    testWidgets('opening, $suffix', (tester) async {
      await start(tester, dark: dark, intro: true);
      await tester.pump();
      var at = 0;
      for (final ms in const [450, 700, 1000, 1330, 2200]) {
        await tester.pump(Duration(milliseconds: ms - at));
        at = ms;
        await shot(tester, '0-ouverture-${'$ms'.padLeft(4, '0')}-$suffix');
      }
      await load(tester, 1);
      while (find.bySemanticsLabel(RegExp('^Germinal')).evaluate().isEmpty && at < 6000) {
        await tester.pump(const Duration(milliseconds: 16));
        at += 16;
        if (tester.widgetList<CustomPaint>(find.byType(CustomPaint)).any((w) =>
            w.painter is IntroPainter && (w.painter! as IntroPainter).landing > 0)) {
          break;
        }
      }
      for (final (i, ms) in const [200, 130, 130].indexed) {
        await tester.pump(Duration(milliseconds: ms));
        await shot(tester, '0-ouverture-9$i-$suffix');
      }
      await close(tester);
    });
  }

  // Several instants of each scene, on a phone with bars at the top and the
  // bottom.
  testWidgets('the film of the year', (tester) async {
    SoundDeck.create = SilentDeck.new;
    SharedPreferences.setMockInitialValues({});
    tester.view
      ..physicalSize = const Size(384 * 2, 832 * 2)
      ..devicePixelRatio = 2
      ..padding = const FakeViewPadding(top: 64, bottom: 60);
    addTearDown(tester.view.reset);
    final catalogue = FakeCatalogue.sample();
    await tester.pumpWidget(sampleApp(library: FakeLibraryService(const []), catalogue: catalogue));
    await settle(tester);
    final context = tester.element(find.byType(Scaffold).first);
    final words = RecapWords(context, 2026), navigator = Navigator.of(context);
    final books = context.read<BookService>(), manga = context.read<MangaService>();
    final scenes = await tester.runAsync(() async {
      final recap = await computeYearRecap(
          items: yearOfReading(2026), bookService: books, mangaService: manga, year: 2026, goal: 40);
      return scenesOf(await RecapStory.prepare(recap, words: words, reader: 'Camille'));
    });
    navigator.push<void>(MaterialPageRoute(builder: (_) => RecapFilm(scenes: scenes!, onClose: () {})));
    await settle(tester, 6);
    final film = tester.state<RecapFilmState>(find.byType(RecapFilm));
    const instants = [
      [1.6, 3.95, 7.0], [2.6, 5.2, 12.0], [2.0, 6.8, 8.2, 11.5], [1.0, 2.8, 7.5], //
      [.8, 3.9, 9.5], [.5, 2.4, 6.35, 14.0], [6.0],
    ];
    for (final (scene, times) in instants.indexed) {
      for (final (i, t) in times.indexed) {
        film.showAt(scene, t);
        await tester.pump();
        await shot(tester, 'r-$scene-$i');
      }
    }
    // What it takes to draw a frame, here and now.
    for (final (i, scene) in scenes!.indexed) {
      final watch = Stopwatch()..start();
      for (var k = 0; k < 60; k++) {
        film.showAt(i, scene.duration * k / 60);
        await tester.pump();
      }
      debugPrint('FRAME scene $i: ${(watch.elapsedMicroseconds / 60000).toStringAsFixed(1)} ms');
    }
    await close(tester);
  });
}
