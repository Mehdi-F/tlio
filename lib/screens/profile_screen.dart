import 'dart:math' as math;

import 'package:firebase_auth/firebase_auth.dart' show User;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../l10n/localization_context.dart';
import '../logic/progress.dart';
import '../logic/reading_goal.dart';
import '../models/library_item.dart';
import '../providers/auth_provider.dart';
import '../providers/library_provider.dart';
import '../providers/readers_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/titles_provider.dart';
import '../services/link_service.dart';
import '../shelf/pulled_book.dart';
import '../shelf/shelf.dart';
import '../shelf/spine_book.dart';
import '../shelf/spine_design.dart';
import '../theme/app_theme.dart';
import '../utils/account_name.dart';
import '../widgets/app_page_route.dart';
import '../widgets/surprise_me_sheet.dart';
import 'books_screen.dart';
import 'friends_screen.dart';
import 'settings_screen.dart';
import 'year_recap_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    context.watch<SettingsProvider>(); // the language
    final library = context.watch<LibraryProvider>();
    final titles = context.watch<TitlesProvider>();
    if (!library.isLoaded || !titles.isReady) return const Scaffold(body: ShelvesSkeleton());
    return _ProfileBody(items: library.items, titles: titles, user: context.watch<AuthProvider>().user);
  }
}

class _ProfileBody extends StatefulWidget {
  final List<LibraryItem> items;
  final TitlesProvider titles;
  final User? user;

  const _ProfileBody({required this.items, required this.titles, required this.user});

  @override
  State<_ProfileBody> createState() => _ProfileBodyState();
}

class _ProfileBodyState extends State<_ProfileBody> {
  Stream<Map<int, int>>? _goals;

  @override
  void initState() {
    super.initState();
    final uid = widget.user?.uid;
    if (uid != null) _goals = context.read<LinkService>().watchReadingGoals(uid);
  }

  Future<void> _editGoal(BuildContext context, int year, int? current) async {
    final uid = widget.user?.uid;
    if (uid == null) return;
    // Captured before the dialog's await, like every write in this app.
    final links = context.read<LinkService>();
    final controller = TextEditingController(text: current?.toString() ?? '');
    // `null` = cancelled, `0` = remove, anything else = the new goal.
    final result = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.tr('goal.title').replaceAll('{year}', '$year')),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(helperText: context.tr('goal.dialogHint')),
          onSubmitted: (v) => Navigator.of(dialogContext).pop(int.tryParse(v.trim())),
        ),
        actions: [
          if (current != null)
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(0),
              child: Text(context.tr('goal.remove')),
            ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(context.tr('common.cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(int.tryParse(controller.text.trim())),
            child: Text(context.tr('common.save')),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result == null || result < 0) return;
    await links.setReadingGoal(uid: uid, year: year, goal: result == 0 ? null : result);
  }

  Future<void> _editDisplayName(BuildContext context, String currentName) async {
    final controller = TextEditingController(text: currentName);
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.tr('dialog.editProfileName')),
        content: TextField(controller: controller, autofocus: true),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.tr('common.cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: Text(context.tr('common.save')),
          ),
        ],
      ),
    );
    if (name != null && name.isNotEmpty && context.mounted) {
      final links = context.read<LinkService>(), uid = widget.user?.uid;
      await context.read<AuthProvider>().updateDisplayName(name);
      // The others see it at once, not at the next launch.
      if (uid != null) await links.ensureProfile(uid: uid, displayName: name);
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.items, titles = widget.titles, user = widget.user;
    final requests = context.watch<ReadersProvider>().requests.length;
    final rawEmail = user?.email?.split('@').first.trim();
    final displayName =
        accountName(user) ?? (rawEmail != null && rawEmail.isNotEmpty ? rawEmail : context.tr('profile.title'));

    List<ShelvedTitle> favorites(bool Function(LibraryItem) kind) => [
          for (final i in items)
            if (i.favorite && kind(i)) shelved(context, i, titles),
        ]..sort((a, b) =>
            (b.item.favoritedAt ?? b.item.addedAt).compareTo(a.item.favoritedAt ?? a.item.addedAt));

    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.only(bottom: 28),
        children: [
          ShelfHeader(
            title: displayName,
            actions: [
              PopupMenuButton<void>(
                icon: const Icon(Icons.more_vert),
                color: context.colorSurface,
                itemBuilder: (context) => [
                  PopupMenuItem(
                    onTap: () => _editDisplayName(this.context, displayName),
                    child: Text(context.tr('profile.editName')),
                  ),
                  PopupMenuItem(
                    onTap: () => context.read<AuthProvider>().signOut(),
                    child: Text(context.tr('profile.signOut')),
                  ),
                ],
              ),
            ],
          ),
          StreamBuilder<Map<int, int>>(
            stream: _goals,
            builder: (context, snapshot) {
              final year = DateTime.now().year, goal = snapshot.data?[year];
              return _YearPile(
                year: year,
                goal: goal,
                // Until the goal is known, an unset one isn't offered.
                goalKnown: snapshot.hasData,
                items: items,
                titles: titles,
                onEditGoal: () => _editGoal(context, year, goal),
              );
            },
          ),
          _favorites(context.tr('profile.booksFavorite'),
              favorites((i) => i.type != 'manga' && !isComic(i, titles[i]))),
          _favorites(context.tr('profile.comicsFavorite'), favorites((i) => isComic(i, titles[i]))),
          _favorites(context.tr('profile.mangaFavorite'), favorites((i) => i.type == 'manga')),
          const SizedBox(height: 18),
          _Link(
            icon: Icons.casino_outlined,
            title: context.tr('surprise.cardTitle'),
            subtitle: context.tr('surprise.cardSubtitle'),
            onTap: () => showSurpriseMeSheet(context),
          ),
          if (isRecapSeason())
            _Link(
              icon: Icons.auto_awesome,
              title: context.tr('recap.cardTitle').replaceAll('{year}', '${currentRecapYear()}'),
              subtitle: context.tr('recap.cardSubtitle'),
              onTap: () => Navigator.of(context)
                  .push(appRoute(builder: (_) => YearRecapScreen(year: currentRecapYear()))),
            ),
          _Link(
            icon: Icons.people_outline,
            title: context.tr('profile.friends'),
            subtitle: requests == 0 ? null : context.trCount('friends.waiting', requests),
            urgent: true,
            onTap: () => Navigator.of(context).push(appRoute(builder: (_) => const FriendsScreen())),
          ),
          _Link(
            icon: Icons.settings_outlined,
            title: context.tr('settings.title'),
            onTap: () => Navigator.of(context).push(appRoute(builder: (_) => const SettingsScreen())),
          ),
        ],
      ),
    );
  }

  Widget _favorites(String title, List<ShelvedTitle> favorites) {
    if (favorites.isEmpty) return const SizedBox.shrink();
    const width = 106.0;
    return Shelf(
      label: title,
      height: FaceOut.heightFor(width),
      child: ShelfRow(
        count: favorites.length,
        gap: 14,
        builder: (context, i) => Builder(
          builder: (context) => FaceOut(
            key: ValueKey(favorites[i].item.docId),
            info: favorites[i].info,
            width: width,
            onTap: () => openItem(context, favorites[i].item, favorites[i].info),
          ),
        ),
      ),
    );
  }
}

/// What was read this year, piled up, with the room left for the goal.
class _YearPile extends StatelessWidget {
  final int year;
  final int? goal;
  final bool goalKnown;
  final List<LibraryItem> items;
  final TitlesProvider titles;
  final VoidCallback onEditGoal;

  const _YearPile({
    required this.year,
    required this.goal,
    required this.goalKnown,
    required this.items,
    required this.titles,
    required this.onEditGoal,
  });

  /// More would push everything else off the screen.
  static const _most = 11;

  /// Thickness of a page and of a manga volume, in centimetres.
  static const _page = .0055, _volume = 1.5;

  @override
  Widget build(BuildContext context) {
    final goal = this.goal;
    bool finished(LibraryItem i) => isFinished(i, titles[i]);
    final done = readingGoalProgress(items: items, isFinished: finished, year: year);
    final left = goal == null ? 0 : math.max(0, goal - done);

    var height = 0.0;
    final pile = <({ShelvedTitle title, DateTime at, double thickness})>[];
    for (final i in items) {
      final title = shelved(context, i, titles);
      if (i.type == 'manga') {
        // A series lies there as one block, as thick as what was read of it.
        final dates = i.volumeReadAt.values.where((d) => d.year == year).toList()..sort();
        if (dates.isEmpty) continue;
        height += dates.length * _volume;
        pile.add((title: title, at: dates.last, thickness: math.min(24 + dates.length * 2.5, 54)));
      } else {
        final at = finishedOn(i), pages = totalCount(i, title.info);
        if (at.year != year || !finished(i)) continue;
        height += (pages ?? 0) * _page;
        pile.add((title: title, at: at, thickness: spineThickness(pages) * .66 + 7));
      }
    }
    pile.sort((a, b) => b.at.compareTo(a.at));
    final shown = pile.take(_most).toList(), gaps = math.min(left, shown.length > 8 ? 2 : 3);
    final pages = items.where((i) => i.type != 'manga').fold(0, (n, i) => n + readCount(i));
    final volumes = items.where((i) => i.type == 'manga').fold(0, (n, i) => n + readCount(i));

    final trailing = goal == null
        ? (goalKnown ? context.tr('profile.setGoal') : null)
        : left == 0
            ? context.tr('goal.reached')
            : context.trCount('profile.left', left);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(shelfMargin, 14, shelfMargin, 0),
          child: LayoutBuilder(
            builder: (context, box) {
              final longest = math.min(box.maxWidth - 112, 260.0);
              return Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  SizedBox(
                    width: longest,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (var i = 0; i < gaps; i++) _Gap(width: longest * .82),
                        for (final (i, b) in shown.indexed)
                          Padding(
                            padding: EdgeInsets.only(left: _shift(b.title.info.title, i)),
                            child: _Lying(
                              title: b.title,
                              thickness: b.thickness,
                              length: longest - 18 - const [0, 14, 6, 20, 10][b.title.info.title.length % 5],
                            ),
                          ),
                        if (shown.isEmpty)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(8, 14, 8, 18),
                            child: Text(
                              context.tr('profile.pileEmpty').replaceAll('{year}', '$year'),
                              style: TextStyle(color: context.colorTextSecondary),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _Figure(
                            value: goal == null
                                ? '$done'
                                : context
                                    .tr('profile.ofGoal')
                                    .replaceAll('{done}', '$done')
                                    .replaceAll('{goal}', '$goal'),
                            label: context.tr('profile.readIn').replaceAll('{year}', '$year'),
                            strong: true,
                          ),
                          if (height >= 1) _Figure(value: '${height.round()} cm', label: context.tr('profile.stacked')),
                          _Figure(value: context.number(pages), label: context.tr('profile.pagesInAll')),
                          if (volumes > 0)
                            _Figure(value: context.number(volumes), label: context.tr('profile.volumesInAll')),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        ShelfBoard(
          label: context.tr('profile.pile').replaceAll('{year}', '$year'),
          trailing: trailing,
          onTap: goalKnown ? onEditGoal : null,
        ),
      ],
    );
  }

  /// Nobody piles books up perfectly straight.
  static double _shift(String title, int place) => const [4.0, 12.0, 0.0, 8.0, 16.0][(title.length * 3 + place) % 5];
}

/// A book of the pile.
class _Lying extends StatelessWidget {
  final ShelvedTitle title;
  final double thickness;
  final double length;

  const _Lying({required this.title, required this.thickness, required this.length});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: bookLabel(context, title),
        excludeSemantics: true,
        child: GestureDetector(
          onTap: () => openItem(context, title.item, title.info),
          child: FlatSpine(info: title.info, thickness: thickness, length: length),
        ),
      );
}

/// Room for a book not read yet.
class _Gap extends StatelessWidget {
  final double width;

  const _Gap({required this.width});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 0, 0, 3),
        child: CustomPaint(size: Size(width, 20), painter: _GapPainter(context.colorTextSecondary)),
      );
}

class _GapPainter extends CustomPainter {
  final Color color;

  const _GapPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) =>
      paintDashes(canvas, Offset.zero & size, color.withValues(alpha: .7), 1.5);

  @override
  bool shouldRepaint(_GapPainter old) => old.color != color;
}

class _Figure extends StatelessWidget {
  final String value;
  final String label;
  final bool strong;

  const _Figure({required this.value, required this.label, this.strong = false});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.2,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(value, maxLines: 1, style: displayStyle(25, color: strong ? context.colorAccent : null)),
              ),
              Text(label, style: TextStyle(fontSize: 13.5, height: 1.2, color: context.colorTextSecondary)),
            ],
          ),
        ),
      );
}

class _Link extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;

  /// The subtitle asks for something.
  final bool urgent;
  final VoidCallback onTap;

  const _Link({required this.icon, required this.title, required this.onTap, this.subtitle, this.urgent = false});

  @override
  Widget build(BuildContext context) => ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: shelfMargin),
        leading: Icon(icon, color: context.colorAccent),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: subtitle == null
            ? null
            : Text(
                subtitle!,
                style: urgent
                    ? TextStyle(color: context.colorAccent, fontWeight: FontWeight.w600)
                    : TextStyle(color: context.colorTextSecondary),
              ),
        trailing: Icon(Icons.chevron_right, color: context.colorTextSecondary),
        onTap: onTap,
      );
}
