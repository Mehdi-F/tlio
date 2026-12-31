import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tlio/models/reader.dart';

import '../../test_screens/harness.dart';

const _alex = Reader(uid: 'alex', name: 'Alex');
const _dominique = Reader(uid: 'dominique', name: 'Dominique', isPrivate: true);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({'settings_language': 'fr'}));

  final library = FakeLibraryService([book('germinal', pagesRead: 100)], ofOthers: {
    'alex': [book('germinal', pagesRead: 500), series(1, read: 3)],
    'dominique': [book('horla', pagesRead: 40)],
  });

  Future<void> open(WidgetTester tester, FakeLinkService links, String page) async {
    await start(tester, sampleApp(library: library, links: links));
    await tester.tap(find.text('Profil'));
    await settle(tester);
    await tester.tap(find.text(page));
    await settle(tester);
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await settle(tester);
  }

  testWidgets('a public library is open to all, and followed at once', (tester) async {
    final links = FakeLinkService(others: const [_alex, _dominique]);
    await open(tester, links, 'Amis');
    expect(find.text('500 pages, 3 tomes'), findsOneWidget);
    expect(find.text('Profil privé'), findsOneWidget);
    expect(find.text('Sa bibliothèque'), findsOneWidget);
    await tap(tester, 'Suivre');
    expect(links.follows, {('u1', 'alex'): true});
    expect(find.text('Suivi'), findsOneWidget);
    await tap(tester, 'Sa bibliothèque');
    expect(onShelf('Germinal'), findsOneWidget);
    await tap(tester, 'Suivi');
    expect(links.follows, isEmpty);
    expect(onShelf('Germinal'), findsOneWidget);
    await close(tester);
  });

  testWidgets('a private library opens once the request is accepted', (tester) async {
    final links = FakeLinkService(others: const [_dominique]);
    await open(tester, links, 'Amis');
    expect(find.text('Sa bibliothèque'), findsNothing);
    await tap(tester, 'Demander à suivre');
    expect(links.follows, {('u1', 'dominique'): false});
    expect(find.text('Sa bibliothèque'), findsNothing);
    await tap(tester, 'Annuler la demande');
    expect(links.follows, isEmpty);
    await tap(tester, 'Demander à suivre');
    await links.accept(from: 'u1', to: 'dominique');
    await settle(tester);
    expect(find.text('40 pages, 0 tome'), findsOneWidget);
    await tap(tester, 'Sa bibliothèque');
    expect(onShelf('Le Horla'), findsOneWidget);

    // Leaving closes it, after a question.
    await tap(tester, 'Suivi');
    await tap(tester, 'Annuler');
    expect(onShelf('Le Horla'), findsOneWidget);
    await tap(tester, 'Suivi');
    await tap(tester, 'Ne plus suivre');
    expect(onShelf('Le Horla'), findsNothing);
    expect(find.textContaining('Ce profil est privé'), findsOneWidget);
    await close(tester);
  });

  testWidgets('requests are announced, accepted, turned down and taken back', (tester) async {
    final links = FakeLinkService(others: const [_alex, _dominique])
      ..follows[('alex', 'u1')] = false
      ..follows[('dominique', 'u1')] = false;
    await links.setPrivate(uid: 'u1', private: true);
    await start(tester, sampleApp(library: library, links: links));
    final mark = find.byKey(const ValueKey('mark'));
    expect(mark, findsOneWidget);
    await tap(tester, 'Profil');
    expect(find.text('2 demandes à accepter'), findsOneWidget);
    await tap(tester, 'Amis');
    await tester.tap(find.text('Accepter').first);
    await settle(tester);
    expect(links.follows[('alex', 'u1')], isTrue);
    await tap(tester, 'Refuser');
    expect(links.follows.keys, [('alex', 'u1')]);
    expect(find.text('Demandes'), findsNothing);
    expect(find.text('Te suivent'), findsOneWidget);
    await tap(tester, 'Retirer');
    await tester.tap(find.widgetWithText(FilledButton, 'Retirer'));
    await settle(tester);
    expect(links.follows, isEmpty);
    await tester.pageBack();
    await settle(tester);
    expect(mark, findsNothing);
    await close(tester);
  });

  testWidgets('the setting closes the profile, and opening it accepts who was waiting', (tester) async {
    final links = FakeLinkService(others: const [_alex, _dominique])..follows[('alex', 'u1')] = true;
    await open(tester, links, 'Paramètres');
    expect(find.text('Les autres lecteurs de Tlio peuvent voir ta bibliothèque.'), findsOneWidget);
    await tap(tester, 'Profil privé');
    expect(links.reader('u1').isPrivate, isTrue);
    expect(find.textContaining('Seules les personnes que tu acceptes'), findsOneWidget);
    // Those who were there stay.
    expect(links.follows[('alex', 'u1')], isTrue);
    await links.follow(from: 'dominique', to: links.reader('u1'));
    await settle(tester);
    expect(links.follows[('dominique', 'u1')], isFalse);
    await tap(tester, 'Profil privé');
    expect(links.reader('u1').isPrivate, isFalse);
    expect(links.follows[('dominique', 'u1')], isTrue);
    await close(tester);
  });

  testWidgets('says so when a change is refused', (tester) async {
    await open(tester, FakeLinkService(others: const [_alex], refused: true), 'Amis');
    await tap(tester, 'Suivre');
    expect(find.textContaining("Ça n'a pas marché"), findsOneWidget);
    expect(find.text('Suivre'), findsOneWidget);
    await close(tester);
  });

  testWidgets('alone, the page says it', (tester) async {
    await open(tester, FakeLinkService(), 'Amis');
    expect(find.text("Personne d'autre n'a encore ouvert Tlio."), findsOneWidget);
    await close(tester);
  });

  testWidgets('two libraries side by side, and a book taken from the other', (tester) async {
    final mine = FakeLibraryService(
      [book('germinal', pagesRead: 295), book('cimes', pagesRead: 64), series(1, read: 5)],
      ofOthers: {
        'alex': [book('germinal', pagesRead: 590), series(1, read: 8), book('horla', pagesRead: 40)],
      },
    );
    await start(tester, sampleApp(library: mine, links: FakeLinkService(others: const [_alex])));
    for (final text in ['Profil', 'Amis', 'Sa bibliothèque', 'Comparer nos bibliothèques']) {
      await tester.tap(find.text(text));
      await settle(tester, 20);
    }
    expect(find.text('Toi et Alex'), findsOneWidget);
    // One title finished each: the comic, and Germinal.
    expect(find.bySemanticsLabel('Toi, 1 titre terminé'), findsOneWidget);
    expect(find.bySemanticsLabel('Alex, 1 titre terminé'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^Germinal, Toi 50.%, Alex Fini')), findsOneWidget);
    expect(find.text("Alex a 3 tomes d'avance"), findsOneWidget);
    expect(find.bySemanticsLabel('Vents du Nord, 5, Toi, 5'), findsOneWidget);
    expect(find.bySemanticsLabel('Vents du Nord, 8, Alex, 8'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Chez toi, pas chez Alex'), 200,
        scrollable: find.byWidgetPredicate((w) => w is Scrollable && w.axis == Axis.vertical).last);
    await settle(tester);
    expect(find.text('Chez Alex, pas chez toi'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Ajouter Le Horla'));
    await settle(tester);
    expect(mine.items.map((i) => i.sourceId), contains('horla'));
    // It stays where it was, with a tick.
    expect(find.bySemanticsLabel(RegExp('Le Horla est dans ta bibliothèque')), findsOneWidget);
    await close(tester);
  });
}
