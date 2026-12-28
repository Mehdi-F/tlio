import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../l10n/localization_context.dart';
import '../logic/progress.dart';
import '../models/library_item.dart';
import '../screens/book_detail_screen.dart';
import '../screens/manga_detail_screen.dart';
import '../theme/app_theme.dart';
import 'cover.dart';
import 'spine_book.dart';
import 'spine_design.dart';

/// Where a book was when it was touched.
class BookOrigin {
  final Rect rect;

  /// Its size on the shelf if it showed its back, or null if its cover.
  final Size? spine;

  const BookOrigin(this.rect, this.spine);
}

final _taken = ValueNotifier<String?>(null);

/// Hides a book while it is off its shelf.
class TakenOut extends StatelessWidget {
  final String id;
  final Widget child;

  const TakenOut({super.key, required this.id, required this.child});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: _taken,
        child: child,
        builder: (context, taken, child) => Visibility.maintain(visible: taken != id, child: child!),
      );
}

/// Opens the page of a title of the library. [context] is the book's own:
/// it comes off the shelf from there. [spine] is its size, if it shows its
/// back.
void openItem(BuildContext context, LibraryItem item, TitleInfo? info, {Size? spine, bool fly = true}) => _open(
      context,
      item.type == 'manga'
          ? MangaDetailScreen(libraryItem: item, info: info)
          : BookDetailScreen(libraryItem: item, info: info),
      spine: spine,
      id: item.docId,
      fly: fly,
    );

/// Opens the page of a title that may not be in the library. [context] is
/// its cover's own, or [fly] is false.
void openPreview(
  BuildContext context, {
  required String type,
  required String sourceId,
  TitleInfo? info,
  bool fly = true,
}) =>
    _open(
      context,
      type == 'manga'
          ? MangaDetailScreen.preview(id: int.parse(sourceId), info: info)
          : BookDetailScreen.preview(id: sourceId, info: info),
      fly: fly,
    );

void _open(BuildContext context, Widget page, {Size? spine, String? id, bool fly = true}) {
  final box = context.findRenderObject();
  final origin = fly && box is RenderBox && box.attached && box.hasSize
      ? BookOrigin(box.localToGlobal(Offset.zero) & box.size, spine)
      : null;
  final route = PageRouteBuilder<void>(
    settings: RouteSettings(arguments: origin),
    transitionDuration: const Duration(milliseconds: 560),
    reverseTransitionDuration: const Duration(milliseconds: 360),
    pageBuilder: (_, _, _) => page,
    transitionsBuilder: (_, _, _, child) => child,
  );
  if (spine != null) {
    _taken.value = id;
    // Back in its place once the page is gone, not when it starts to leave.
    unawaited(route.completed.whenComplete(() {
      if (_taken.value == id) _taken.value = null;
    }));
  }
  Navigator.of(context).push(route);
}

/// Everything on a title's page but the book itself: comes in once the book
/// is on its way.
class AroundTheBook extends StatelessWidget {
  final Widget child;

  /// From when, between 0 and 1.
  final double from;

  const AroundTheBook({super.key, required this.child, this.from = .4});

  @override
  Widget build(BuildContext context) {
    final animation = ModalRoute.of(context)?.animation;
    if (animation == null) return child;
    return FadeTransition(
      opacity: CurvedAnimation(parent: animation, curve: Interval(from, 1, curve: Curves.easeOut)),
      child: child,
    );
  }
}

/// The book taken off its shelf, turning to show its cover. Meant to be the
/// first thing of a scrolling page, [top] under the top of the screen.
class PulledBook extends StatelessWidget {
  final TitleInfo info;
  final int? pages;
  final double top;

  const PulledBook({super.key, required this.info, required this.pages, required this.top});

  static double heightFor(Size screen) => (screen.height * .36).clamp(170.0, 290.0);

  static const _turned = 32 * math.pi / 180;

  @override
  Widget build(BuildContext context) {
    final route = ModalRoute.of(context), screen = MediaQuery.sizeOf(context);
    final origin = route?.settings.arguments is BookOrigin ? route!.settings.arguments! as BookOrigin : null;
    final onShelf = origin?.spine ?? Size(spineThickness(pages), 200);
    final h = heightFor(screen), w = h * 2 / 3, t = math.min(h * onShelf.width / onShelf.height, h * .32);
    final left = (screen.width - w) / 2 + t * .2;
    final cover = CoverFront(url: info.coverUrl, title: info.title, author: info.author, large: true);
    final back = FittedBox(fit: BoxFit.fill, child: Spine(info: info, size: onShelf));

    return SizedBox(
      height: h,
      child: AnimatedBuilder(
        animation: route?.animation ?? kAlwaysCompleteAnimation,
        builder: (context, _) {
          final animation = route?.animation;
          final leaving = animation?.status == AnimationStatus.reverse;
          final raw = MediaQuery.disableAnimationsOf(context) ? 1.0 : animation?.value ?? 1.0;
          final v = (leaving ? Curves.easeInOutCubic : Curves.easeOutCubic).transform(raw);
          final fromSpine = origin?.spine != null;
          // From where it was: its hinge is its right edge when it shows its
          // back, its left edge when it shows its cover.
          final hinge = origin == null
              ? Offset(left, top + 30)
              : fromSpine
                  ? origin.rect.topRight
                  : origin.rect.topLeft;
          final scale = origin == null ? .92 : origin.rect.height / h;
          final move = Offset.lerp(hinge - Offset(left, top), Offset.zero, v)!;
          final lift = fromSpine ? 34 * math.sin(math.pi * v) * (1 - v) : 0.0;
          final turn = fromSpine ? Curves.easeInOut.transform(((v - .15) / .85).clamp(0, 1)) : v;
          final angle = (fromSpine ? math.pi / 2 : 0) * (1 - turn) + _turned * turn;
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: left,
                top: 0,
                child: Opacity(
                  opacity: origin == null ? v : 1,
                  child: Transform(
                    transform: Matrix4.translationValues(move.dx, move.dy - lift, 0)
                      ..scaleByDouble(_mix(scale, 1, v), _mix(scale, 1, v), 1, 1),
                    child: _Volume(width: w, height: h, thickness: t, angle: angle, cover: cover, spine: back),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  static double _mix(double a, double b, double t) => a + (b - a) * t;
}

/// A cover and a spine joined at the hinge, turned by [angle]: at 90° one
/// only sees the spine, at 0 only the cover.
class _Volume extends StatelessWidget {
  final double width;
  final double height;
  final double thickness;
  final double angle;
  final Widget cover;
  final Widget spine;

  const _Volume({
    required this.width,
    required this.height,
    required this.thickness,
    required this.angle,
    required this.cover,
    required this.spine,
  });

  static Matrix4 _facing(double angle) => Matrix4.identity()
    ..setEntry(3, 2, -1 / 1100)
    ..rotateY(angle);

  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        height: height,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            if (angle > .02)
              Positioned(
                left: -thickness,
                top: 0,
                width: thickness,
                height: height,
                child: Transform(
                  alignment: Alignment.centerRight,
                  transform: _facing(angle - math.pi / 2),
                  child: spine,
                ),
              ),
            if (angle < math.pi / 2 - .01)
              Positioned.fill(
                child: Transform(alignment: Alignment.centerLeft, transform: _facing(angle), child: cover),
              ),
          ],
        ),
      );
}

/// Puts the book back. The arrow at the top and the phone's own gesture do
/// it too, but this one says so, and looks like a button.
class PutBack extends StatelessWidget {
  const PutBack({super.key});

  @override
  Widget build(BuildContext context) => Center(
        child: OutlinedButton(
          onPressed: () => Navigator.of(context).maybePop(),
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            side: BorderSide(color: context.colorTextPrimary, width: 1.5),
          ),
          child: Text(context.tr('detail.putBack')),
        ),
      );
}

/// The page around a pulled book: the wall, the book, then [children].
class TitlePage extends StatelessWidget {
  /// Null while nothing is known yet.
  final TitleInfo? info;
  final int? pages;
  final List<Widget> actions;
  final List<Widget> children;
  final Widget? bottom;

  const TitlePage({
    super.key,
    required this.info,
    required this.pages,
    required this.children,
    this.actions = const [],
    this.bottom,
  });

  @override
  Widget build(BuildContext context) {
    final info = this.info, top = MediaQuery.paddingOf(context).top + kToolbarHeight;
    final animation = ModalRoute.of(context)?.animation ?? kAlwaysCompleteAnimation;
    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) => Scaffold(
        backgroundColor: context.colorBackground
            .withValues(alpha: const Interval(0, .55, curve: Curves.easeOut).transform(animation.value)),
        body: child,
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: ListView(
              // The book flies in from outside its own box.
              clipBehavior: Clip.none,
              padding: EdgeInsets.only(top: top, bottom: MediaQuery.paddingOf(context).bottom + 96),
              children: [
                if (info != null)
                  PulledBook(info: info, pages: pages, top: top)
                else
                  SizedBox(height: PulledBook.heightFor(MediaQuery.sizeOf(context))),
                AroundTheBook(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(shelfSide, 22, shelfSide, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (info != null) ...[
                          Semantics(
                            header: true,
                            child: Text(info.title, textAlign: TextAlign.center, style: displayStyle(28)),
                          ),
                          if (info.author case final author? when author.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(author,
                                textAlign: TextAlign.center, style: TextStyle(color: context.colorTextSecondary)),
                          ],
                        ],
                        ...children,
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            top: 0,
            left: 4,
            right: 4,
            child: AroundTheBook(
              child: SafeArea(
                bottom: false,
                child: SizedBox(
                  height: kToolbarHeight,
                  child: Row(children: [const BackButton(), const Spacer(), ...actions]),
                ),
              ),
            ),
          ),
          if (bottom != null) Positioned(left: 0, right: 0, bottom: 0, child: AroundTheBook(child: bottom!)),
        ],
      ),
    );
  }
}

const shelfSide = 24.0;
