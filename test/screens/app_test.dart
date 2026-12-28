import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tlio/screens/login_screen.dart';
import 'package:tlio/services/body_store.dart';
import 'package:tlio/widgets/skeletons.dart';

import 'harness.dart';

const _empty = 'Aucun titre dans ta bibliothèque.';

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
      expect(find.byType(MediaListSkeleton), findsOneWidget);
      expect(find.text(_empty), findsNothing);
      snapshot.complete();
      await settle(tester);
      expect(find.text('Germinal'), findsOneWidget);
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
      expect(find.text('Germinal'), findsOneWidget);
      expect(second.requests, 0);
      await close(tester);
    });

    testWidgets('a slow title joins the others later, an unknown one is not shown as an id', (tester) async {
      final catalogue = FakeCatalogue()..failing.add('cimes');
      await start(
        tester,
        sampleApp(library: FakeLibraryService([book('germinal'), book('cimes')]), catalogue: catalogue),
      );
      expect(find.text('Germinal'), findsOneWidget);
      expect(find.text('Titre indisponible'), findsOneWidget);
      expect(find.textContaining('cimes'), findsNothing);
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
      expect(find.text('Germinal'), findsOneWidget);
      library.put(uid: 'u1', item: book('horla'));
      await settle(tester);
      expect(find.text('Le Horla'), findsOneWidget);
      await close(tester);
    });
  });

  group('a book', () {
    testWidgets('offline, every tap counts at once', (tester) async {
      final library = FakeLibraryService([book('germinal', pagesRead: 100)], offline: true);
      await start(tester, sampleApp(library: library));
      await tester.tap(find.text('Germinal'));
      await settle(tester);
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.text('+10'));
      }
      await tester.pump();
      expect(find.text('130/590 pages'), findsOneWidget);
      expect(library.item('book_germinal').pagesRead, 130);
      await close(tester);
    });

    testWidgets('a number typed and left there is kept', (tester) async {
      final library = FakeLibraryService([book('germinal', pagesRead: 100)]);
      await start(tester, sampleApp(library: library));
      await tester.tap(find.text('Germinal'));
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
      await tester.tap(find.text('Le Horla'));
      await settle(tester);
      expect(find.text('Nombre de pages inconnu.'), findsOneWidget);
      await tester.tap(find.byTooltip('Indiquer le nombre de pages'));
      await settle(tester);
      await tester.enterText(find.byType(TextField).last, '130');
      await tester.tap(find.text('Enregistrer'));
      await settle(tester);
      expect(find.text('0/130 pages'), findsOneWidget);
      await tester.tap(find.text('+10'));
      await settle(tester);
      expect(library.item('book_horla').pagesTotal, 130);
      expect(library.item('book_horla').pagesRead, 10);
      await close(tester);
    });

    testWidgets('removing can be undone, progress included', (tester) async {
      final library = FakeLibraryService([book('germinal', pagesRead: 100)]);
      await start(tester, sampleApp(library: library));
      await tester.tap(find.text('Germinal'));
      await settle(tester);
      await tester.tap(find.byIcon(Icons.more_vert).last);
      await settle(tester);
      await tester.tap(find.text('Retirer de ma bibliothèque'));
      await settle(tester);
      expect(library.items, isEmpty);
      expect(find.text(_empty), findsOneWidget);
      await tester.tap(find.text('Annuler'));
      await settle(tester);
      expect(library.item('book_germinal').pagesRead, 100);
      expect(find.text('Germinal'), findsOneWidget);
      await close(tester);
    });
  });

  testWidgets('a manga: volumes are marked offline, one by one', (tester) async {
    final library = FakeLibraryService([series(1, read: 2)], offline: true);
    await start(tester, sampleApp(library: library));
    await tester.tap(find.text('Manga').last);
    await settle(tester);
    expect(find.textContaining('2/12'), findsOneWidget);
    await tester.tap(find.text('Vents du Nord').last);
    await settle(tester);
    await tester.tap(find.widgetWithText(FilterChip, '3'));
    await tester.tap(find.widgetWithText(FilterChip, '4'));
    await settle(tester);
    expect(library.item('manga_1').volumesRead, 4);
    expect(library.item('manga_1').volumeReadAt.keys, containsAll(['1', '2', '3', '4']));
    await tester.tap(find.widgetWithText(FilterChip, '3'));
    await settle(tester);
    expect(library.item('manga_1').volumesRead, 3);
    await close(tester);
  });

  testWidgets('the profile has a BD section, and opens the recap without a trap', (tester) async {
    final library = FakeLibraryService([book('germinal'), book('cimes', pagesRead: 20)]);
    await start(tester, sampleApp(library: library));
    tester.view.physicalSize = const Size(390, 2600);
    await tester.tap(find.text('Profil').last);
    await settle(tester);
    expect(find.text('BD'), findsOneWidget);
    expect(find.text('Les Cimes bleues'), findsWidgets);
    await close(tester);
  });

  testWidgets('Explorer adds a title at once, even offline', (tester) async {
    final library = FakeLibraryService([], offline: true);
    await start(tester, sampleApp(library: library));
    await tester.tap(find.text('Explorer').last);
    await settle(tester);
    await tester.tap(find.byIcon(Icons.add).first);
    await settle(tester);
    expect(library.items, hasLength(1));
    await close(tester);
  });
}
