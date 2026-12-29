import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/localization_context.dart';
import '../logic/year_recap.dart';
import '../providers/auth_provider.dart';
import '../providers/library_provider.dart';
import '../recap/recap_film.dart';
import '../recap/recap_story.dart';
import '../recap/recap_words.dart';
import '../recap/scene.dart';
import '../recap/stage.dart';
import '../services/book_service.dart';
import '../services/link_service.dart';
import '../services/manga_service.dart';
import '../theme/app_theme.dart';

/// The date the recap goes by; tests set their own.
@visibleForTesting
DateTime Function() recapClock = DateTime.now;

/// The year that has just ended for the whole of January, the current one
/// otherwise.
int currentRecapYear() {
  final now = recapClock();
  return now.month == 1 ? now.year - 1 : now.year;
}

/// When the recap shows on the profile: from December 26 to the end of
/// January, like Showtime's.
bool isRecapSeason() {
  final now = recapClock();
  return (now.month == 12 && now.day >= 26) || now.month == 1;
}

class YearRecapScreen extends StatefulWidget {
  final int year;

  const YearRecapScreen({super.key, required this.year});

  @override
  State<YearRecapScreen> createState() => _YearRecapScreenState();
}

class _YearRecapScreenState extends State<YearRecapScreen> {
  RecapStory? _story;
  List<RecapScene>? _scenes;
  String? _message;

  @override
  void initState() {
    super.initState();
    // The words depend on the language, only known once the screen is built.
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _discard(_story, _scenes);
    super.dispose();
  }

  void _discard(RecapStory? story, List<RecapScene>? scenes) {
    for (final scene in scenes ?? const <RecapScene>[]) {
      scene.dispose();
    }
    story?.dispose();
    Stage.forget();
  }

  Future<void> _load() async {
    final user = context.read<AuthProvider>().user, links = context.read<LinkService>();
    final words = RecapWords(context, widget.year);
    final reader = (user?.displayName ?? '').trim().split(' ').first;
    // The recap does without a goal that can't be read.
    final goal = user == null
        ? Future<int?>.value()
        : links
            .watchReadingGoals(user.uid)
            .first
            .then<int?>((goals) => goals[widget.year])
            .timeout(const Duration(seconds: 3), onTimeout: () => null)
            .catchError((Object _) => null);
    try {
      final recap = await computeYearRecap(
        items: context.read<LibraryProvider>().items,
        bookService: context.read<BookService>(),
        mangaService: context.read<MangaService>(),
        year: widget.year,
        goal: await goal,
      );
      if (!mounted) return;
      if (recap.isEmpty) return setState(() => _message = 'recap.empty');
      final story = await RecapStory.prepare(recap, words: words, reader: reader);
      final scenes = await scenesOf(story);
      if (!mounted) return _discard(story, scenes);
      setState(() {
        _story = story;
        _scenes = scenes;
      });
    } catch (e) {
      debugPrint('Recap failed: $e');
      if (mounted) setState(() => _message = 'recap.error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final scenes = _scenes, message = _message;
    void close() => Navigator.of(context).pop();
    if (scenes != null) {
      return Scaffold(
        backgroundColor: const Color(0xFF101A17),
        // Shaped like a phone on a wide screen.
        body: Center(
          child: LayoutBuilder(
            builder: (context, box) => SizedBox(
              width: box.maxWidth > 520 ? (box.maxHeight * .6).clamp(340.0, 520.0) : box.maxWidth,
              child: RecapFilm(scenes: scenes, onClose: close),
            ),
          ),
        ),
      );
    }
    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (message == null) ...[
                      const CircularProgressIndicator(),
                      const SizedBox(height: 20),
                    ],
                    Text(
                      context.tr(message ?? 'recap.loading'),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: context.colorTextSecondary, fontSize: 16),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              top: 6,
              right: 6,
              child: IconButton(
                icon: const Icon(Icons.close),
                tooltip: context.tr('recap.close'),
                onPressed: close,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
