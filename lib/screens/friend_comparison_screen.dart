import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../l10n/localization_context.dart';
import '../logic/friend_comparison.dart';
import '../logic/progress.dart';
import '../logic/volumes.dart';
import '../models/library_item.dart';
import '../models/reader.dart';
import '../providers/auth_provider.dart';
import '../providers/library_provider.dart';
import '../providers/readers_provider.dart';
import '../providers/titles_provider.dart';
import '../services/library_service.dart';
import '../services/manga_service.dart';
import '../shelf/cover.dart';
import '../shelf/pulled_book.dart';
import '../shelf/shelf.dart';
import '../shelf/spine_book.dart';
import '../shelf/spine_colors.dart';
import '../shelf/spine_painter.dart';
import '../theme/app_theme.dart';
import '../utils/concurrency.dart';
import '../widgets/follow_button.dart';

/// Two libraries side by side: what each has finished, where both are in what
/// they share, and what one has that the other doesn't.
class FriendComparisonScreen extends StatefulWidget {
  final Reader reader;

  const FriendComparisonScreen({super.key, required this.reader});

  @override
  State<FriendComparisonScreen> createState() => _FriendComparisonScreenState();
}

class _FriendComparisonScreenState extends State<FriendComparisonScreen> {
  /// Null until it is read.
  List<LibraryItem>? _theirs;

  /// What is known of the titles only they have.
  Map<String, TitleInfo> _infos = const {};

  /// One's own library when the page opened.
  Set<String> _mineAtFirst = const {};
  bool _error = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    // Everything off context before the first await: the page may be gone by
    // the time the library is there.
    final library = context.read<LibraryService>(), titles = context.read<TitlesProvider>();
    final manga = context.read<MangaService>();
    final mine = {for (final i in context.read<LibraryProvider>().items) i.docId};
    if (_error) setState(() => _error = false);
    try {
      final theirs = await library.watchLibrary(widget.reader.uid).first;
      final unknown = [for (final i in theirs) if (!mine.contains(i.docId)) i], infos = <String, TitleInfo>{};
      try {
        await manga.prefetch([
          for (final i in unknown)
            if (i.type == 'manga') ?int.tryParse(i.sourceId),
        ]);
      } catch (_) {
        // Each one is asked for below anyway.
      }
      final all = forEachBounded(unknown, 8, (item) async {
        try {
          infos[item.docId] = await titles.infoOf(item);
        } catch (_) {
          // Left out.
        }
      });
      // The pile only falls once: better with all its books. Slow ones join
      // it later.
      await all.timeout(const Duration(seconds: 2), onTimeout: () {});
      if (!mounted) return;
      setState(() {
        _mineAtFirst = mine;
        _theirs = theirs;
        _infos = infos;
      });
      await all;
      if (mounted) setState(() {});
    } catch (e) {
      debugPrint('Comparison: $e');
      if (mounted) setState(() => _error = true);
    }
  }

  void _add(LibraryItem theirs) {
    final messenger = ScaffoldMessenger.of(context), failed = context.tr('common.saveFailed');
    final added = context.read<LibraryService>().addToLibrary(
          uid: context.read<AuthProvider>().user!.uid,
          sourceId: theirs.sourceId,
          type: theirs.type,
          source: theirs.source,
          volumesTotal: theirs.volumesTotal,
        );
    unawaited(added.saved.catchError((Object _) {
      messenger.showSnackBar(SnackBar(content: Text(failed)));
    }));
  }

  @override
  Widget build(BuildContext context) {
    final name = readerName(context, widget.reader);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('compare.title').replaceAll('{name}', name))),
      body: RefreshIndicator(onRefresh: _load, child: _body(context, _shortName(name))),
    );
  }

  Widget _body(BuildContext context, String name) {
    final theirs = _theirs;
    if (_error) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [_Note(context.tr('compare.error'))],
      );
    }
    if (theirs == null) return const ShelvesSkeleton();

    final mine = context.watch<LibraryProvider>().items, titles = context.watch<TitlesProvider>();
    final both = {for (final i in theirs) i.docId};
    final added = {
      for (final i in mine)
        if (both.contains(i.docId) && !_mineAtFirst.contains(i.docId)) i.docId,
    };
    final c = compareLibraries(
      mine: mine,
      theirs: theirs,
      infoOf: (item) => titles[item] ?? _infos[item.docId],
      setApart: added,
    );
    final books = [for (final t in c.common) if (!t.isManga) t];
    String withName(String key) => context.tr(key).replaceAll('{name}', name);

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 28),
      children: [
        _Piles(
          mine: c.mine,
          theirs: c.theirs,
          name: name,
          myPhoto: context.watch<ReadersProvider>().me?.photoUrl,
          photo: widget.reader.photoUrl,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(shelfMargin, 16, shelfMargin, 20),
          child: Column(
            children: [
              if (c.mine.pages + c.theirs.pages > 0)
                _Totals(mine: c.mine.pages, theirs: c.theirs.pages, label: context.tr('profile.pagesRead')),
              if (c.mine.volumes + c.theirs.volumes > 0)
                _Totals(mine: c.mine.volumes, theirs: c.theirs.volumes, label: context.tr('profile.volumesRead')),
            ],
          ),
        ),
        if (c.common.isEmpty) _Note(context.tr('compare.noCommon')),
        if (books.isNotEmpty) _CommonBooks(books: books, name: name),
        for (final t in c.common)
          if (t.isManga) _CommonSeries(key: ValueKey(t.mine.docId), series: t, name: name),
        if (c.onlyTheirs.isNotEmpty)
          _Covers(label: withName('compare.onlyTheirs'), titles: c.onlyTheirs, owned: added, onAdd: _add),
        if (c.onlyMine.isNotEmpty) _Covers(label: withName('compare.onlyMine'), titles: c.onlyMine),
      ],
    );
  }
}

/// The first name, as short as a label needs it.
String _shortName(String name) {
  final first = name.trim().split(RegExp(r'\s+')).first;
  return first.length > 12 ? '${first.substring(0, 11)}…' : first;
}

class _Note extends StatelessWidget {
  final String text;

  const _Note(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(32, 12, 32, 32),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(color: context.colorTextSecondary, fontSize: 15),
        ),
      );
}

// ------------------------------------------------------------- finished titles

/// All that each has finished, in two piles. They fall into place, book after
/// book.
class _Piles extends StatefulWidget {
  final ReaderTotals mine;
  final ReaderTotals theirs;
  final String name;
  final String? myPhoto;
  final String? photo;

  const _Piles({required this.mine, required this.theirs, required this.name, this.myPhoto, this.photo});

  @override
  State<_Piles> createState() => _PilesState();
}

class _PilesState extends State<_Piles> with SingleTickerProviderStateMixin {
  /// Height of the taller pile, when it has more than a few books.
  static const _height = 258.0, _thickest = 24.0;

  late final _fall = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_fall.isDismissed) MediaQuery.disableAnimationsOf(context) ? _fall.value = 1 : _fall.forward();
  }

  @override
  void dispose() {
    _fall.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final most = math.max(widget.mine.finished.length, widget.theirs.finished.length);
    final thickness = math.min(_thickest, _height / math.max(most, 1));
    Widget pile(ReaderTotals totals, String name, String? photo, Color color, {required bool own}) => Expanded(
          child: _Pile(
            titles: totals.finished,
            name: name,
            photo: photo,
            color: color,
            own: own,
            thickness: thickness,
            fall: _fall,
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(shelfMargin, 10, shelfMargin, 0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              pile(widget.mine, context.tr('compare.you'), widget.myPhoto, context.colorAccent, own: true),
              const SizedBox(width: 14),
              pile(widget.theirs, widget.name, widget.photo, context.colorOther, own: false),
            ],
          ),
        ),
        Plank(
          child: Row(
            children: [
              for (final name in [context.tr('compare.you'), widget.name])
                Expanded(child: Center(child: ShelfLabel(name))),
            ],
          ),
        ),
      ],
    );
  }
}

class _Pile extends StatelessWidget {
  final List<ReaderTitle> titles;
  final String name;
  final String? photo;
  final Color color;

  /// Whether the books are one's own.
  final bool own;
  final double thickness;
  final Animation<double> fall;

  const _Pile({
    required this.titles,
    required this.name,
    required this.photo,
    required this.color,
    required this.own,
    required this.thickness,
    required this.fall,
  });

  /// Below this a title can't be read any more.
  static const _readable = 15.0;

  @override
  Widget build(BuildContext context) {
    final label = context.trCount('compare.finished', titles.length);
    return LayoutBuilder(
      builder: (context, box) => Column(
        children: [
          Semantics(
            container: true,
            label: '$name, ${titles.length} $label',
            excludeSemantics: true,
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(shape: BoxShape.circle, color: color),
                  child: ReaderAvatar(photoUrl: photo, radius: 22),
                ),
                const SizedBox(height: 4),
                AnimatedBuilder(
                  animation: fall,
                  builder: (context, _) => Text(
                    '${(titles.length * Curves.easeOut.transform(fall.value)).round()}',
                    style: displayStyle(38, color: color),
                  ),
                ),
                Text(label, style: TextStyle(color: context.colorTextSecondary, fontSize: 14)),
                const SizedBox(height: 8),
              ],
            ),
          ),
          for (final (i, t) in titles.indexed) _falling(titles.length - 1 - i, _book(t, i, box.maxWidth)),
        ],
      ),
    );
  }

  /// The [place]th from the bottom comes down after those under it.
  Widget _falling(int place, Widget book) => AnimatedBuilder(
        animation: fall,
        child: book,
        builder: (context, child) {
          final t = ((fall.value - place / titles.length * .65) / .35).clamp(0.0, 1.0);
          return Opacity(
            opacity: t > 0 ? 1 : 0,
            child: Transform.translate(offset: Offset(0, -70 * (1 - Curves.easeOutCubic.transform(t))), child: child),
          );
        },
      );

  Widget _book(ReaderTitle title, int place, double width) {
    final hash = stableHash(title.info.title);
    final length = (width - 12 - const [0, 13, 5, 18, 9][hash % 5]).floorToDouble();
    // Nobody piles books up perfectly straight.
    return Padding(
      padding: EdgeInsets.only(left: const [3.0, 9.0, 0.0, 6.0, 12.0][(hash ~/ 5 + place) % 5]),
      child: thickness < _readable
          ? _Strip(info: title.info, size: Size(length, thickness))
          : Builder(
              builder: (context) => Semantics(
                button: true,
                label: title.info.title,
                excludeSemantics: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => own
                      ? openItem(context, title.item, title.info)
                      : openPreview(context, type: title.item.type, sourceId: title.item.sourceId, info: title.info),
                  child: FlatSpine(info: title.info, thickness: thickness, length: length),
                ),
              ),
            ),
    );
  }
}

/// A book of a pile too tall for titles: its colour.
class _Strip extends StatelessWidget {
  final TitleInfo info;
  final Size size;

  const _Strip({required this.info, required this.size});

  @override
  Widget build(BuildContext context) => CoverBuilder(
        url: info.coverUrl,
        builder: (context, _, colors) => CustomPaint(size: size, painter: _StripPainter(colorsOf(info, colors).main)),
      );
}

class _StripPainter extends CustomPainter {
  final Color color;

  const _StripPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = color);
    // Lit from above, like the others.
    canvas.save();
    canvas.translate(size.width, 0);
    canvas.rotate(math.pi / 2);
    paintSpineLight(canvas, size.flipped);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_StripPainter old) => old.color != color;
}

/// The same figure for both.
class _Totals extends StatelessWidget {
  final int mine;
  final int theirs;
  final String label;

  const _Totals({required this.mine, required this.theirs, required this.label});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Expanded(
              child: Text(
                context.number(mine),
                textAlign: TextAlign.right,
                style: displayStyle(25, color: context.colorAccent),
              ),
            ),
            SizedBox(
              width: 132,
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(color: context.colorTextSecondary, fontSize: 14),
              ),
            ),
            Expanded(child: Text(context.number(theirs), style: displayStyle(25, color: context.colorOther))),
          ],
        ),
      );
}

// ------------------------------------------------------------- books in common

/// The books both have, each with two markers: how far one is on the left,
/// how far the other is on the right.
class _CommonBooks extends StatefulWidget {
  final List<CommonTitle> books;
  final String name;

  const _CommonBooks({required this.books, required this.name});

  @override
  State<_CommonBooks> createState() => _CommonBooksState();
}

class _CommonBooksState extends State<_CommonBooks> {
  static const _height = 194.0, _gap = 25.0, _panel = 146.0;

  /// The one the figures are about.
  String? _chosen;

  @override
  Widget build(BuildContext context) {
    final books = widget.books;
    final chosen = books.where((b) => b.mine.docId == _chosen).firstOrNull ?? books.first;
    final widths = [for (final b in books) SpineBook.sizeOf(b.mine, b.info, _height).width];
    final all = widths.fold(0.0, (a, b) => a + b) + _gap * (books.length - 1) + 2 * shelfMargin;
    return Shelf(
      label: context.tr('compare.books'),
      trailing: context.trCount('compare.titles', books.length),
      height: _height + 8,
      child: LayoutBuilder(
        builder: (context, box) {
          final row = ShelfRow(
            count: books.length,
            gap: _gap,
            builder: (context, i) => _spine(context, books[i], chosen: books[i] == chosen),
          );
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: all <= box.maxWidth - _panel
                    ? row
                    // There are more: they fade out instead of being cut.
                    : ShaderMask(
                        blendMode: BlendMode.dstIn,
                        shaderCallback: (rect) => const LinearGradient(
                          colors: [Color(0xFF000000), Color(0xFF000000), Color(0x00000000)],
                          stops: [0, .86, 1],
                        ).createShader(rect),
                        child: row,
                      ),
              ),
              SizedBox(width: _panel, child: _figures(context, chosen)),
            ],
          );
        },
      ),
    );
  }

  Widget _spine(BuildContext context, CommonTitle book, {required bool chosen}) {
    final size = SpineBook.sizeOf(book.mine, book.info, _height);
    Widget? marker(LibraryItem item, Color color, {required bool left}) {
      final share = shareRead(item, book.info);
      if (share == null || !isStarted(item)) return null;
      return Positioned(
        left: left ? -9 : null,
        right: left ? null : -9,
        bottom: (size.height * share - 5).clamp(2, size.height - 13),
        child: Container(
          width: 17,
          height: 11,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.horizontal(
              left: Radius.circular(left ? 2 : 0),
              right: Radius.circular(left ? 0 : 2),
            ),
            boxShadow: const [BoxShadow(color: Color(0x4D000000), blurRadius: 1, offset: Offset(0, 1))],
          ),
        ),
      );
    }

    return Builder(
      builder: (context) => Semantics(
        button: true,
        selected: chosen,
        label: '${book.info.title}, ${context.tr('compare.you')} ${_level(context, book.mine, book.info)}, '
            '${widget.name} ${_level(context, book.theirs, book.info)}',
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => chosen
              ? openItem(context, book.mine, book.info, spine: size)
              : setState(() => _chosen = book.mine.docId),
          child: AnimatedSlide(
            // Pulled out a little.
            offset: Offset(0, chosen && widget.books.length > 1 ? -8 / size.height : 0),
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                ?marker(book.mine, context.colorAccent, left: true),
                ?marker(book.theirs, context.colorOther, left: false),
                TakenOut(id: book.mine.docId, child: RepaintBoundary(child: Spine(info: book.info, size: size))),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _figures(BuildContext context, CommonTitle book) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => openItem(context, book.mine, book.info, fly: false),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 0, shelfMargin, 14),
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.2,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Flexible(
                  child: Text(
                    book.info.title,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: displayStyle(20),
                  ),
                ),
                const SizedBox(height: 8),
                _Level(_level(context, book.mine, book.info), context.tr('compare.you'), context.colorAccent),
                _Level(_level(context, book.theirs, book.info), widget.name, context.colorOther),
              ],
            ),
          ),
        ),
      );
}

/// 62 %, or as much as is known.
String _level(BuildContext context, LibraryItem item, TitleInfo info) {
  if (!isStarted(item)) return context.tr('compare.notStarted');
  if (isFinished(item, info)) return context.tr('compare.done');
  final share = shareRead(item, info);
  if (share == null) return context.trCount('books.pagesOnly', readCount(item));
  final percent = math.max(1, (share * 100).floor());
  return context.currentLanguage == 'fr' ? '$percent\u00a0%' : '$percent%';
}

class _Level extends StatelessWidget {
  final String level;
  final String who;
  final Color color;

  const _Level(this.level, this.who, this.color);

  @override
  Widget build(BuildContext context) => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text.rich(
          TextSpan(
            children: [
              TextSpan(text: level, style: displayStyle(27, color: color, height: 1.15)),
              TextSpan(text: '  $who', style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 15)),
            ],
          ),
          maxLines: 1,
        ),
      );
}

// ------------------------------------------------------------- manga in common

/// The volumes of a series both have, with a flag on the last one each read.
class _CommonSeries extends StatefulWidget {
  final CommonTitle series;
  final String name;

  const _CommonSeries({super.key, required this.series, required this.name});

  @override
  State<_CommonSeries> createState() => _CommonSeriesState();
}

typedef _Flag = ({int volume, String text, Color color, Color ink});

class _CommonSeriesState extends State<_CommonSeries> {
  static const _height = 128.0, _gap = 2.0, _narrowest = 27.0, _widest = 40.0;

  /// Height of a flag and its pole, and what a second one on top adds.
  static const _pole = 9.0, _flagRoom = 36.0, _second = 27.0;

  ScrollController? _scroll;

  @override
  void dispose() {
    _scroll?.dispose();
    super.dispose();
  }

  /// Who is ahead.
  String _where(BuildContext context) {
    final mine = widget.series.mine, theirs = widget.series.theirs, info = widget.series.info;
    final done = (isFinished(mine, info), isFinished(theirs, info)), ahead = lastVolume(theirs) - lastVolume(mine);
    final text = switch (done) {
      (true, true) => context.tr('compare.bothDone'),
      (true, false) => context.tr('compare.youDone'),
      (false, true) => context.tr('compare.theyDone'),
      _ when ahead > 0 => context.trCount('compare.theyLead', ahead),
      _ when ahead < 0 => context.trCount('compare.youLead', -ahead),
      _ when lastVolume(mine) == 0 => context.tr('compare.neither'),
      _ => context.tr('compare.same'),
    };
    return text.replaceAll('{name}', widget.name);
  }

  @override
  Widget build(BuildContext context) {
    final info = widget.series.info, item = widget.series.mine;
    final mine = lastVolume(item), theirs = lastVolume(widget.series.theirs), further = math.max(mine, theirs);
    final read = {for (var v = 1; v <= further; v++) v};
    final count = volumesShown(read, totalCount(item, info), ongoing: info.ongoing);
    final you = context.tr('compare.you');
    final flags = <_Flag>[
      if (mine == theirs && mine > 0)
        (
          volume: mine,
          text: '${context.tr('compare.title').replaceAll('{name}', widget.name)}, $mine',
          color: context.colorTextPrimary,
          ink: context.colorBackground,
        )
      else ...[
        if (mine > 0) (volume: mine, text: '$you, $mine', color: context.colorAccent, ink: context.colorOnAccent),
        if (theirs > 0)
          (
            volume: theirs,
            text: '${widget.name}, $theirs',
            color: context.colorOther,
            ink: context.isDarkMode ? const Color(0xFF2A0F06) : const Color(0xFFFFFFFF),
          ),
      ],
    ]..sort((a, b) => a.volume.compareTo(b.volume));

    void open() => openItem(context, item, info);
    return LayoutBuilder(
      builder: (context, box) {
        final room = box.maxWidth - 2 * shelfMargin;
        final width = ((room + _gap) / math.max(count, 1) - _gap).clamp(_narrowest, _widest).floorToDouble();
        final pitch = width + _gap, content = count * pitch - _gap;
        final sizes = [for (final f in flags) _FlagPainter.sizeOf(f.text)];
        final apart = flags.length < 2 ? double.infinity : (flags[1].volume - flags[0].volume) * pitch;
        // Too close to stand side by side: one goes over the other.
        final stacked = flags.length == 2 && apart < (sizes[0].width + sizes[1].width) / 2 + 6;
        double shift(int n) {
          final center = (flags[n].volume - .5) * pitch - _gap / 2, half = sizes[n].width / 2;
          final onShelf = _shift(center, half, content);
          // The lower one makes way for the pole of the other.
          return stacked && n == 0 ? math.min(onShelf, apart - half - 4) : onShelf;
        }

        final flagRoom = flags.isEmpty ? 0.0 : _flagRoom + (stacked ? _second : 0);
        _scroll ??= ScrollController(
          initialScrollOffset: flags.isEmpty
              ? 0
              : math.max(
                  0,
                  math.min(
                    (flags.first.volume + flags.last.volume) / 2 * pitch - pitch / 2 - room / 2,
                    content - room,
                  ),
                ),
        );
        return Shelf(
          label: info.title,
          trailing: _where(context),
          onTap: open,
          height: _height + flagRoom,
          child: ShelfRow(
            controller: _scroll,
            count: count,
            gap: _gap,
            builder: (context, i) => Stack(
              clipBehavior: Clip.none,
              children: [
                VolumeSpine(
                  info: info,
                  number: i + 1,
                  shown: count,
                  read: i < further,
                  next: false,
                  size: Size(width, _height),
                  semanticLabel: [
                    '${info.title}, ${i + 1}',
                    for (final f in flags)
                      if (f.volume == i + 1) f.text,
                  ].join(', '),
                  onTap: open,
                ),
                for (final (n, f) in flags.indexed)
                  if (f.volume == i + 1)
                    Positioned(
                      left: width / 2,
                      top: 0,
                      child: CustomPaint(
                        painter: _FlagPainter(
                          text: f.text,
                          color: f.color,
                          ink: f.ink,
                          pole: _pole + (stacked && n == 1 ? _second : 0),
                          shift: shift(n),
                        ),
                      ),
                    ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// How far to move a flag aside for it to stay on the shelf.
  static double _shift(double center, double half, double content) {
    const edge = shelfMargin - 6;
    if (center - half < -edge) return half - edge - center;
    if (center + half > content + edge) return content + edge - half - center;
    return 0;
  }
}

/// A flag on its pole, drawn upwards from the origin.
class _FlagPainter extends CustomPainter {
  final String text;
  final Color color;
  final Color ink;
  final double pole;
  final double shift;

  const _FlagPainter({
    required this.text,
    required this.color,
    required this.ink,
    required this.pole,
    required this.shift,
  });

  static TextPainter _lay(String text, Color ink) => TextPainter(
        text: TextSpan(text: text, style: displayStyle(15, color: ink, height: 1)),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();

  static final _sizes = <String, Size>{};
  static Size sizeOf(String text) => _sizes[text] ??= () {
        final p = _lay(text, const Color(0xFF000000));
        final size = Size(p.width + 14, 23);
        p.dispose();
        return size;
      }();

  @override
  void paint(Canvas canvas, Size size) {
    final flag = sizeOf(text), paint = Paint()..color = color;
    canvas.drawRect(Rect.fromLTRB(-1, -pole - 2, 1, 0), paint);
    final box = Rect.fromLTWH(shift - flag.width / 2, -pole - flag.height, flag.width, flag.height);
    canvas.drawRRect(RRect.fromRectAndRadius(box, const Radius.circular(3)), paint);
    final p = _lay(text, ink);
    p.paint(canvas, box.center - Offset(p.width / 2, p.height / 2));
    p.dispose();
  }

  @override
  bool shouldRepaint(_FlagPainter old) =>
      old.text != text || old.color != color || old.pole != pole || old.shift != shift;
}

// ------------------------------------------------------- what only one of them has

class _Covers extends StatelessWidget {
  final String label;
  final List<ReaderTitle> titles;

  /// Those added since, and what adds one. Null for one's own books.
  final Set<String> owned;
  final void Function(LibraryItem)? onAdd;

  const _Covers({required this.label, required this.titles, this.owned = const {}, this.onAdd});

  static const _width = 106.0;

  @override
  Widget build(BuildContext context) {
    final onAdd = this.onAdd;
    return Shelf(
      label: label,
      trailing: context.trCount('compare.titles', titles.length),
      height: FaceOut.heightFor(_width),
      child: ShelfRow(
        count: titles.length,
        gap: 14,
        builder: (context, i) {
          final (:item, :info) = titles[i];
          final has = owned.contains(item.docId);
          return Builder(
            builder: (context) => FaceOut(
              key: ValueKey(item.docId),
              info: info,
              width: _width,
              owned: onAdd == null ? null : has,
              addLabel: context.tr(has ? 'explorer.owned' : 'explorer.added').replaceAll('{title}', info.title),
              onAdd: () => onAdd?.call(item),
              onTap: () => onAdd == null
                  ? openItem(context, item, info)
                  : openPreview(context, type: item.type, sourceId: item.sourceId, info: info),
            ),
          );
        },
      ),
    );
  }
}
