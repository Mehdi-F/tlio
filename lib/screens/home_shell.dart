import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../l10n/localization_context.dart';
import '../providers/readers_provider.dart';
import '../providers/settings_provider.dart';
import '../shelf/shelf.dart';
import '../widgets/offline_banner.dart';
import 'books_screen.dart';
import 'manga_screen.dart';
import 'explorer_screen.dart';
import 'profile_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  /// How many times each tab was opened; those never opened aren't built.
  final _visits = [1, 0, 0, 0];

  @override
  Widget build(BuildContext context) {
    context.watch<SettingsProvider>();
    return Scaffold(
      body: Column(
        children: [
          const OfflineBanner(),
          Expanded(
            child: IndexedStack(
              index: _index,
              children: [
                BooksScreen(visit: _visits[0]),
                if (_visits[1] > 0) MangaScreen(visit: _visits[1]) else const SizedBox.shrink(),
                if (_visits[2] > 0) const ExplorerScreen() else const SizedBox.shrink(),
                if (_visits[3] > 0) const ProfileScreen() else const SizedBox.shrink(),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: ShelfTabs(
        labels: [
          context.tr('nav.books'),
          context.tr('nav.manga'),
          context.tr('nav.explore'),
          context.tr('nav.profile'),
        ],
        selected: _index,
        // Somebody is waiting for an answer.
        marked: {if (context.select((ReadersProvider r) => r.requests.isNotEmpty)) 3},
        onSelected: (i) => setState(() {
          if (i != _index) _visits[i]++;
          _index = i;
        }),
      ),
    );
  }
}
