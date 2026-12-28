import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tlio/screens/login_screen.dart';
import 'package:tlio/services/body_store.dart';
import 'package:tlio/shelf/shelf.dart';

import '../../test_screens/harness.dart';

const _empty = 'Aucun titre dans ta bibliothèque.';

/// A book on its shelf, by the beginning of what a screen reader says of it.
Finder onShelf(String title) => find.bySemanticsLabel(RegExp('^${RegExp.escape(title)}'));

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({'settings_language': 'fr'}));

  Future<void> start(WidgetTester tester, Widget app, [int tenths = 15]) async {
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app);
    await settle(tester, tenths);
  }

  group('launch', () {
    testWidgets('waits for the library instead of saying it is empty', (tester) async {
      final snapshot = Completer<void>();
      final library = FakeLibraryService([book('germinal', pagesRead: 100)], firstSnapshot: snapshot.future);
      await start(tester, sampleApp(library: library));
      expect(find.byType(ShelvesSkeleton), findsOneWidget);
      expect(find.text(_empty), findsNothing);
      snapshot.complete();
      await settle(tester);
      expect(onShelf('Germinal'), findsOneWidget);
      await close(tester);
    });

    testWidgets('an empty library does say so', (tester) async {
      await start(tester, sampleApp(library: FakeLibraryService([])));
      expect(find.text(_empty), findsOneWidget);
      await close(tester);
    });

    testWidgets('the second launch asks the catalogues for nothing', (tester) async {
      final store = MemoryBodyStore(), items = [book('germinal', pagesRead: 100), series(1, read: 3)];
      await start(tester, sampleApp(library: FakeLibraryService(items), store: store));
      await close(tester);
      final second = FakeCatalogue();
      await start(tester, sampleApp(library: FakeLibraryService(items), store: store, catalogue: second), 3);
      expect(onShelf('Germinal'), findsOneWidget);
      expect(second.requests, 0);
      await close(tester);
    });

    testWidgets('a slow title joins the others later, an unknown one is not shown as an id', (tester) async {
      final catalogue = FakeCatalogue()..failing.add('cimes');
      await start(
        tester,
        sampleApp(library: FakeLibraryService([book('germinal'), book('cimes')]), catalogue: catalogue),
      );
      expect(onShelf('Germinal'), findsOneWidget);
      expect(onShelf('Titre indisponible'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('cimes')), findsNothing);
      await close(tester);
    });

    testWidgets('the sign-in screen only shows once the session is known to be closed', (tester) async {
      final auth = FakeAuthService(signedIn: false);
      await start(tester, sampleApp(library: FakeLibraryService([]), auth: auth));
      expect(find.byType(LoginScreen), findsNothing);
      auth.change(null);
      await settle(tester);
      expect(find.byType(LoginScreen), findsOneWidget);
      await tester.tap(find.text('Se connecter avec Google'));
      await settle(tester);
      expect(find.text('Connexion impossible. Réessaie.'), findsOneWidget);
      await close(tester);
    });

    testWidgets('signing out and in again keeps the library alive', (tester) async {
      final auth = FakeAuthService(), library = FakeLibraryService([book('germinal')]);
      await start(tester, sampleApp(library: library, auth: auth));
      auth.change(null);
      await settle(tester);
      expect(library.listeners, 0);
      auth.change(sampleUser);
      await settle(tester);
      expect(onShelf('Germinal'), findsOneWidget);
      library.put(uid: 'u1', item: book('horla'));
      await settle(tester);
      expect(onShelf('Le Horla'), findsOneWidget);
      await close(tester);
    });
  });

  group('a book', () {
    testWidgets('offline, every tap counts at once', (tester) async {
      final library = FakeLibraryService([book('germinal', pagesRead: 100)], offline: true);
      await start(tester, sampleApp(library: library));
      await tester.tap(onShelf('Germinal'));
      await settle(tester);
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.text('+10'));
      }
      await tester.pump();
      expect(find.text('130 pages sur 590'), findsOneWidget);
      expect(library.item('book_germinal').pagesRead, 130);
      await close(tester);
    });

    testWidgets('a number typed and left there is kept', (tester) async {
      final library = FakeLibraryService([book('germinal', pagesRead: 100)]);
      await start(tester, sampleApp(library: library));
      await tester.tap(onShelf('Germinal'));
      await settle(tester);
      await tester.enterText(find.byType(TextField), '240');
      FocusManager.instance.primaryFocus?.unfocus();
      await settle(tester);
      expect(library.item('book_germinal').pagesRead, 240);
      await close(tester);
    });

    testWidgets('without a page count, the reader gives their own', (tester) async {
      final library = FakeLibraryService([book('horla')]);
      await start(tester, sampleApp(library: library));
      await tester.tap(onShelf('Le Horla'));
      await settle(tester);
      expect(find.text('Nombre de pages inconnu.'), findsOneWidget);
      await tester.tap(find.byTooltip('Indiquer le nombre de pages'));
      await settle(tester);
      await tester.enterText(find.byType(TextField).last, '130');
      await tester.tap(find.text('Enregistrer'));
      await settle(tester);
      expect(find.text('0 pages sur 130'), findsOneWidget);
      await tester.tap(find.text('+10'));
      await settle(tester);
      expect(library.item('book_horla').pagesTotal, 130);
      expect(library.item('book_horla').pagesRead, 10);
      await close(tester);
    });

    testWidgets('removing can be undone, progress included', (tester) async {
      final library = FakeLibraryService([book('germinal', pagesRead: 100)]);
      await start(tester, sampleApp(library: library));
      await tester.tap(onShelf('Germinal'));
      await settle(tester);
      await tester.tap(find.byIcon(Icons.more_vert).last);
      await settle(tester);
      await tester.tap(find.text('Retirer de la bibliothèque'));
      await settle(tester);
      expect(library.items, isEmpty);
      expect(find.text(_empty), findsOneWidget);
      await tester.tap(find.text('Annuler'));
      await settle(tester);
      expect(library.item('book_germinal').pagesRead, 100);
      expect(onShelf('Germinal'), findsOneWidget);
      await close(tester);
    });
  });

  group('the manga shelves', () {
    Finder volume(int n) => find.bySemanticsLabel(RegExp('^Vents du Nord, Tome $n,'));

    testWidgets('touching a volume marks it, and those skipped before it, even offline', (tester) async {
      final library = FakeLibraryService([series(1, read: 2)], offline: true);
      await start(tester, sampleApp(library: library));
      await tester.tap(find.text('Manga'));
      await settle(tester);
      expect(find.text('2 tomes sur 12'), findsOneWidget);
      await tester.tap(volume(5));
      await settle(tester, 6);
      expect(find.text('5 tomes sur 12'), findsOneWidget);
      expect(find.text('Tomes 3 à 5 lus.'), findsOneWidget);
      expect(library.item('manga_1').volumeReadAt.keys, containsAll(['1', '2', '3', '4', '5']));
      await tester.tap(find.text('Annuler'));
      await settle(tester, 6);
      expect(library.item('manga_1').volumesRead, 2);
      await close(tester);
    });

    testWidgets('a read volume is taken back alone, and undoing brings its date back', (tester) async {
      final library = FakeLibraryService([series(1, read: 4)]);
      final date = library.item('manga_1').volumeReadAt['3'];
      await start(tester, sampleApp(library: library));
      await tester.tap(find.text('Manga'));
      await settle(tester);
      await tester.tap(volume(3));
      await settle(tester, 6);
      expect(library.item('manga_1').volumeReadAt.keys, unorderedEquals(['1', '2', '4']));
      await tester.tap(find.text('Annuler'));
      await settle(tester, 6);
      expect(library.item('manga_1').volumeReadAt['3'], date);
      await close(tester);
    });

    testWidgets('a series that goes on offers the next volume', (tester) async {
      final library = FakeLibraryService([series(2, read: 9)]);
      await start(tester, sampleApp(library: library));
      await tester.tap(find.text('Manga'));
      await settle(tester);
      expect(find.text('9 tomes lus'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Atelier Zéro, Tome 10, à lire'));
      await settle(tester, 6);
      expect(find.text('10 tomes lus'), findsOneWidget);
      expect(find.bySemanticsLabel('Atelier Zéro, Tome 11, à lire'), findsOneWidget);
      await close(tester);
    });

    Future<FakeLibraryService> openTab(WidgetTester tester, FakeCatalogue catalogue, {int id = 2, int read = 3}) async {
      final library = FakeLibraryService([series(id, read: read)]);
      await start(tester, sampleApp(library: library, catalogue: catalogue));
      await tester.tap(find.text('Manga'));
      await settle(tester);
      return library;
    }

    testWidgets('a series that goes on has a place for every volume out', (tester) async {
      await openTab(tester, FakeCatalogue()..published[2] = 6);
      expect(find.text('3 tomes sur 6 parus'), findsOneWidget);
      expect(find.bySemanticsLabel('Atelier Zéro, Tome 6, à lire'), findsOneWidget);
      expect(find.bySemanticsLabel('Atelier Zéro, Tome 7, à lire'), findsNothing);
      await close(tester);
    });

    testWidgets('having caught up is not having finished', (tester) async {
      final library = await openTab(tester, FakeCatalogue()..published[2] = 4);
      await tester.tap(find.bySemanticsLabel('Atelier Zéro, Tome 4, à lire'));
      await settle(tester, 6);
      expect(library.item('manga_2').volumesRead, 4);
      expect(find.text('Série terminée'), findsNothing);
      // The bookshop may be ahead of the catalogue.
      expect(find.bySemanticsLabel('Atelier Zéro, Tome 5, à lire'), findsOneWidget);
      await close(tester);
    });

    testWidgets('a slow count does not hold the shelf back', (tester) async {
      final catalogue = FakeCatalogue()
        ..published[2] = 6
        ..countDelay = const Duration(seconds: 4);
      await openTab(tester, catalogue);
      expect(find.text('3 tomes lus'), findsOneWidget);
      await settle(tester, 40);
      expect(find.text('3 tomes sur 6 parus'), findsOneWidget);
      await close(tester);
    });

    testWidgets('when nobody knows, the reader says which volume was the last, and can change their mind', (tester) async {
      final library = await openTab(tester, FakeCatalogue()..ongoing.clear());
      await tester.tap(find.text('3 tomes lus'));
      await settle(tester);
      await tester.tap(find.text("C'était le dernier tome"));
      await settle(tester);
      expect(library.item('manga_2').volumesOwn, 3);
      expect(find.text('3 tomes sur 3'), findsWidgets);
      await tester.tap(find.byTooltip('Changer le nombre de tomes'));
      await settle(tester);
      await tester.enterText(find.byType(TextField), '5');
      await tester.tap(find.text('Enregistrer'));
      await settle(tester);
      expect(library.item('manga_2').volumesOwn, 5);
      await tester.tap(find.byTooltip('Changer le nombre de tomes'));
      await settle(tester);
      await tester.enterText(find.byType(TextField), '');
      await tester.tap(find.text('Enregistrer'));
      await settle(tester);
      expect(library.item('manga_2').volumesOwn, isNull);
      await close(tester);
    });

    testWidgets('the shelf opens the series, where each volume counts alone', (tester) async {
      final library = FakeLibraryService([series(1, read: 2)]);
      await start(tester, sampleApp(library: library));
      await tester.tap(find.text('Manga'));
      await settle(tester);
      await tester.tap(find.text('2 tomes sur 12'));
      await settle(tester);
      await tester.tap(find.bySemanticsLabel('Tome 6, à lire'));
      await settle(tester);
      expect(library.item('manga_1').volumeReadAt.keys, unorderedEquals(['1', '2', '6']));
      await close(tester);
    });
  });

  testWidgets('a book goes back to its shelf', (tester) async {
    await start(tester, sampleApp(library: FakeLibraryService([book('germinal', pagesRead: 100)])));
    await tester.tap(onShelf('Germinal'));
    await settle(tester);
    // Its place is empty meanwhile, and the page is on top.
    expect(find.text('100 pages sur 590'), findsOneWidget);
    await tester.tap(find.text("Reposer sur l'étagère"));
    await settle(tester);
    expect(find.text("Reposer sur l'étagère"), findsNothing);
    await tester.tap(onShelf('Germinal'));
    await settle(tester);
    expect(find.text("Reposer sur l'étagère"), findsOneWidget);
    await close(tester);
  });

  testWidgets('BD have their own filter', (tester) async {
    final library = FakeLibraryService([book('germinal'), book('cimes', pagesRead: 20)]);
    await start(tester, sampleApp(library: library));
    expect(onShelf('Germinal'), findsOneWidget);
    await tester.tap(find.text('BD'));
    await settle(tester);
    expect(onShelf('Germinal'), findsNothing);
    expect(onShelf('Les Cimes bleues'), findsOneWidget);
    await close(tester);
  });

  testWidgets('the list says every title in full, and stays the choice', (tester) async {
    final library = FakeLibraryService([book('germinal', pagesRead: 100)]);
    await start(tester, sampleApp(library: library));
    await tester.tap(find.text('Liste'));
    await settle(tester);
    expect(find.text('Germinal'), findsWidgets);
    expect(find.text('100 pages sur 590'), findsOneWidget);
    expect((await SharedPreferences.getInstance()).getBool('books_as_list'), isTrue);
    await close(tester);
  });

  testWidgets('the profile piles up the year and leaves room for the goal', (tester) async {
    final library = FakeLibraryService([book('germinal', pagesRead: 590, daysAgo: 0), series(1, read: 2)]);
    await start(tester, sampleApp(library: library, goal: 40));
    await tester.tap(find.text('Profil'));
    await settle(tester);
    expect(find.text('Camille'), findsOneWidget);
    expect(find.text('Ma pile de ${DateTime.now().year}'), findsOneWidget);
    expect(find.textContaining('sur 40'), findsOneWidget);
    expect(find.textContaining('encore'), findsOneWidget);
    await tester.tap(onShelf('Germinal'));
    await settle(tester);
    expect(find.text('100 %'), findsOneWidget);
    await close(tester);
  });

  testWidgets('Explorer adds a title at once, even offline', (tester) async {
    final library = FakeLibraryService([], offline: true);
    await start(tester, sampleApp(library: library));
    await tester.tap(find.text('Explorer'));
    await settle(tester);
    await tester.tap(find.bySemanticsLabel(RegExp('^Ajouter ')).first);
    await settle(tester);
    expect(library.items, hasLength(1));
    expect(find.bySemanticsLabel(RegExp('est dans ta bibliothèque')), findsWidgets);
    await close(tester);
  });

  group('the opening', () {
    testWidgets('gives way to the library', (tester) async {
      await start(tester, sampleApp(library: FakeLibraryService([book('germinal', pagesRead: 9)]), intro: true), 10);
      expect(find.bySemanticsLabel('The Library Is Open'), findsOneWidget);
      expect(onShelf('Germinal'), findsNothing);
      await settle(tester, 25);
      expect(find.bySemanticsLabel('The Library Is Open'), findsNothing);
      expect(onShelf('Germinal'), findsOneWidget);
      await close(tester);
    });

    testWidgets('a touch skips it', (tester) async {
      await start(tester, sampleApp(library: FakeLibraryService([]), intro: true), 3);
      await tester.tapAt(const Offset(200, 200));
      await settle(tester, 9);
      expect(find.text(_empty), findsOneWidget);
      expect(find.bySemanticsLabel('The Library Is Open'), findsNothing);
      await close(tester);
    });
  });
}
