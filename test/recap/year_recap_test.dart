import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tlio/logic/progress.dart';
import 'package:tlio/logic/reading_goal.dart';
import 'package:tlio/logic/year_recap.dart';
import 'package:tlio/models/library_item.dart';
import 'package:tlio/recap/recap_film.dart';
import 'package:tlio/recap/scenes/closing_scene.dart';
import 'package:tlio/recap/scenes/loan_card_scene.dart';
import 'package:tlio/recap/scenes/manga_page_scene.dart';
import 'package:tlio/recap/scenes/thick_book_scene.dart';
import 'package:tlio/screens/year_recap_screen.dart';
import 'package:tlio/services/api_cache.dart';
import 'package:tlio/services/body_store.dart';
import 'package:tlio/services/book_service.dart';
import 'package:tlio/services/manga_service.dart';
import 'package:tlio/sound/sound_output.dart';

import '../../test_screens/harness.dart';

Future<YearRecap> recapOf(List<LibraryItem> items, {int year = 2026}) {
  final catalogue = FakeCatalogue.sample(), cache = ApiCache(store: MemoryBodyStore(), refreshDelay: Duration.zero);
  return computeYearRecap(
    items: items,
    bookService: BookService(client: catalogue.client, cache: cache),
    mangaService: MangaService(client: catalogue.client, cache: cache),
    year: year,
  );
}

void main() {
  group('the figures', () {
    test('of a whole year', () async {
      final recap = await recapOf(yearOfReading(2026));
      expect(recap.books, hasLength(18));
      expect(recap.volumes, 26);
      expect(recap.total, 44);
      expect(recap.pages, 7640);
      expect(recap.thickest!.info.title, 'Les Misérables');
      expect(recap.series.first.info.title, 'Vents du Nord');
      expect(recap.monthly, [2, 4, 4, 3, 3, 5, 1, 8, 4, 6, 0, 4]);
      expect(recap.bestMonth, 7);
      expect((await recapOf(yearOfReading(2025))).isEmpty, isTrue);
    });

    test('a book counts in the year it was finished, not in the one it was last touched', () async {
      final item = book('candide', pagesRead: 180).copyWith(
        finishedAt: () => DateTime(2025, 12, 30),
        lastActivityAt: DateTime(2026, 1, 3),
      );
      expect((await recapOf([item])).isEmpty, isTrue);
      expect((await recapOf([item], year: 2025)).books, hasLength(1));
      expect(readingGoalProgress(items: [item], isFinished: (_) => true, year: 2025), 1);
      // From before the day was recorded.
      expect(finishedOn(item.copyWith(finishedAt: () => null)), DateTime(2026, 1, 3));
    });

    test('a book in progress is left out', () async {
      final item = book('candide', pagesRead: 100).copyWith(lastActivityAt: DateTime(2026, 5));
      expect((await recapOf([item])).isEmpty, isTrue);
    });
  });

  group('the film', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      SilentDeck.all.clear();
      SoundDeck.create = SilentDeck.new;
      recapClock = () => DateTime(2026, 12, 29);
    });
    tearDown(() => recapClock = DateTime.now);

    Future<void> open(WidgetTester tester, List<LibraryItem> items) async {
      tester.view.physicalSize = const Size(390 * 2, 844 * 2);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(sampleApp(library: FakeLibraryService(items), catalogue: FakeCatalogue(), goal: 12));
      await settle(tester);
      await tester.tap(find.text('Profil'));
      await settle(tester, 6);
      await tester.scrollUntilVisible(find.text('Bilan 2026'), 200, scrollable: find.byType(Scrollable).last);
      await tester.tap(find.text('Bilan 2026'));
      // Pictures are drawn outside the test's fake time.
      for (var i = 0; i < 60 && find.byType(RecapFilm).evaluate().isEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
        await tester.pump(const Duration(milliseconds: 20));
      }
      await tester.pump(const Duration(milliseconds: 700));
    }

    Object scene(WidgetTester tester) => tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((p) => p.painter)
        .whereType<ScenePainter>()
        .single
        .scene;

    final read = [
      book('germinal', pagesRead: 590).copyWith(finishedAt: () => DateTime(2026, 3, 2)),
      series(1).copyWith(volumesRead: 2, volumeReadAt: {'1': DateTime(2026, 5, 2), '2': DateTime(2026, 6, 2)}),
    ];

    testWidgets('plays by itself, skips on a tap, and closes', (tester) async {
      await open(tester, read);
      expect(find.byType(RecapFilm), findsOneWidget);
      expect(scene(tester), isA<LoanCardScene>());
      final right = tester.getCenter(find.byType(RecapFilm)) + const Offset(60, 0);
      for (var i = 0; i < 3; i++) {
        await tester.tapAt(right);
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(scene(tester), isA<ThickBookScene>());
      // Left to itself, it goes on.
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(scene(tester), isA<MangaPageScene>());
      for (var i = 0; i < 3; i++) {
        await tester.tapAt(right);
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(scene(tester), isA<ClosingScene>());
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Revoir'));
      await tester.pump(const Duration(milliseconds: 700));
      expect(scene(tester), isA<LoanCardScene>());
      await tester.tap(find.byTooltip('Fermer'));
      await settle(tester);
      expect(find.byType(RecapFilm), findsNothing);
      await close(tester);
    });

    testWidgets('without manga, there is no manga page', (tester) async {
      await open(tester, [read.first]);
      final film = tester.widget<RecapFilm>(find.byType(RecapFilm));
      expect(film.scenes.whereType<MangaPageScene>(), isEmpty);
      expect(film.scenes.whereType<ThickBookScene>(), hasLength(1));
      await close(tester);
    });

    testWidgets('with nothing read, it says so', (tester) async {
      await open(tester, [book('germinal', pagesRead: 12)]);
      expect(find.textContaining('Pas encore de livre'), findsOneWidget);
      await close(tester);
    });
  });
}
