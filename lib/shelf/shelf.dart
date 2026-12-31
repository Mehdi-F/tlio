import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Space kept above the books, for the tall ones and for the shadow of the
/// shelf over them.
const shelfHeadroom = 24.0;
const boardHeight = 38.0;
const shelfMargin = 20.0;

/// A plank seen from the front.
class WoodPainter extends CustomPainter {
  final bool dark;

  const WoodPainter({required this.dark});

  static List<Color> tones(bool dark) => dark
      ? const [Color(0xFF7A5636), Color(0xFF5F4027), Color(0xFF442C1A)]
      : const [Color(0xFFE2BE8E), Color(0xFFC99A62), Color(0xFFA87643)];

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final [light, middle, low] = tones(dark);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = ui.Gradient.linear(
            Offset.zero, Offset(0, size.height), [light, middle, low], [0, math.min(.4, 5 / size.height), 1]),
    );
    canvas.save();
    canvas.clipRect(rect);
    // The grain: long lines, almost level.
    final dim = Paint()..color = const Color(0x1A3C1E05), bright = Paint()..color = const Color(0x12FFE6BE);
    final slope = size.width * .024;
    for (var y = -slope; y < size.height + slope; y += 11) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y + slope), dim);
      canvas.drawLine(Offset(0, y + 5.5), Offset(size.width, y + 5.5 + slope), bright);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(WoodPainter old) => old.dark != dark;
}

/// The front of a shelf, bare.
class Plank extends StatelessWidget {
  final Widget child;

  const Plank({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minHeight: boardHeight),
        decoration: const BoxDecoration(
          boxShadow: [BoxShadow(color: Color(0x57000000), blurRadius: 9, offset: Offset(0, 6), spreadRadius: -3)],
        ),
        child: CustomPaint(
          painter: WoodPainter(dark: context.isDarkMode),
          child: Padding(padding: const EdgeInsets.symmetric(horizontal: shelfMargin, vertical: 6), child: child),
        ),
      );
}

/// The label on the front of a shelf, like in a library.
class ShelfLabel extends StatelessWidget {
  final String text;

  const ShelfLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Semantics(
        header: true,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
          decoration: BoxDecoration(
            color: context.isDarkMode ? const Color(0xFFEDE8DC) : const Color(0xFFFBFAF6),
            borderRadius: BorderRadius.circular(2),
            boxShadow: const [
              BoxShadow(color: Color(0x47000000), spreadRadius: 1),
              BoxShadow(color: Color(0x59000000), blurRadius: 2, offset: Offset(0, 1)),
            ],
          ),
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: displayStyle(17, color: const Color(0xFF1B2126)),
          ),
        ),
      );
}

/// The front of a shelf, with its label.
class ShelfBoard extends StatelessWidget {
  final String? label;
  final String? trailing;
  final VoidCallback? onTap;

  const ShelfBoard({super.key, this.label, this.trailing, this.onTap});

  @override
  Widget build(BuildContext context) {
    final label = this.label, trailing = this.trailing;
    final onWood = context.isDarkMode ? const Color(0xFFF3E3CF) : const Color(0xFF2B1A0B);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Plank(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            if (label != null) Flexible(child: ShelfLabel(label)),
            if (trailing != null)
              Container(
                padding: const EdgeInsets.only(left: 12),
                // The label always keeps some room.
                constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .62),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        trailing,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: onWood, fontWeight: FontWeight.w600, fontSize: 14),
                      ),
                    ),
                    if (onTap != null) Icon(Icons.chevron_right, size: 18, color: onWood),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Whatever stands on a shelf, and the shelf.
class Shelf extends StatelessWidget {
  final String? label;
  final String? trailing;
  final VoidCallback? onTap;

  /// Height of the tallest book.
  final double height;
  final Widget child;

  /// False for the top one: nothing above it casts a shadow.
  final bool shaded;
  final Key? boardKey;

  const Shelf({
    super.key,
    this.label,
    this.trailing,
    this.onTap,
    required this.height,
    required this.child,
    this.shaded = true,
    this.boardKey,
  });

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: shaded
            ? LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [context.colorDeep, context.colorBackground],
                stops: [0, math.min(1, 46 / (height + shelfHeadroom))],
              )
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: height + shelfHeadroom, child: child),
          ShelfBoard(key: boardKey, label: label, trailing: trailing, onTap: onTap),
        ],
      ),
    );
  }
}

/// Books in a row, that scrolls sideways when there are many.
class ShelfRow extends StatelessWidget {
  final int count;
  final IndexedWidgetBuilder builder;
  final double gap;
  final ScrollController? controller;

  const ShelfRow({super.key, required this.count, required this.builder, this.gap = 2, this.controller});

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      controller: controller,
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(shelfMargin, shelfHeadroom - 8, shelfMargin, 0),
      itemCount: count,
      separatorBuilder: (_, _) => SizedBox(width: gap),
      itemBuilder: (context, i) => Align(alignment: Alignment.bottomCenter, child: builder(context, i)),
    );
  }
}

/// Empty shelves, while the library loads.
class ShelvesSkeleton extends StatelessWidget {
  const ShelvesSkeleton({super.key});

  @override
  Widget build(BuildContext context) => ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top + 72),
        children: [
          for (var i = 0; i < 4; i++) Shelf(height: i == 0 ? 212 : 186, shaded: i > 0, child: const SizedBox()),
        ],
      );
}

/// The title of a tab, with what goes on its right.
class ShelfHeader extends StatelessWidget {
  final String title;
  final List<Widget> actions;

  const ShelfHeader({super.key, required this.title, this.actions = const []});

  @override
  Widget build(BuildContext context) => SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(shelfMargin, 12, 12, 0),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: displayStyle(36)),
                  ),
                ),
                ...actions,
                const SizedBox(width: 8),
              ],
            ),
          ),
        ),
      );
}

/// Two or three choices side by side.
class ShelfSegments extends StatelessWidget {
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelected;

  const ShelfSegments({super.key, required this.labels, required this.selected, required this.onSelected});

  @override
  Widget build(BuildContext context) => DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border: Border.all(color: context.colorSurfaceVariant),
          borderRadius: BorderRadius.circular(8),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (i, label) in labels.indexed)
                Semantics(
                  button: true,
                  selected: i == selected,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onSelected(i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      constraints: const BoxConstraints(minHeight: 44),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      color: i == selected ? context.colorTextPrimary : context.colorTextPrimary.withValues(alpha: 0),
                      child: Text(
                        label,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                          color: i == selected ? context.colorBackground : context.colorTextSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
}

/// The four tabs, by name: no icon says "Manga" better than the word.
class ShelfTabs extends StatelessWidget {
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelected;

  /// Tabs with something waiting in them.
  final Set<int> marked;

  const ShelfTabs({
    super.key,
    required this.labels,
    required this.selected,
    required this.onSelected,
    this.marked = const {},
  });

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: context.colorBackground,
          border: Border(top: BorderSide(color: context.colorSurfaceVariant)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
            child: Row(
              children: [
                for (final (i, label) in labels.indexed)
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: i == selected,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onSelected(i),
                        child: SizedBox(
                          height: 58,
                          child: Center(
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              curve: Curves.easeOutCubic,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                              decoration: BoxDecoration(
                                color: i == selected ? context.colorAccent : context.colorAccent.withValues(alpha: 0),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: MediaQuery.withClampedTextScaling(
                                maxScaleFactor: 1.2,
                                child: Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    Text(
                                      label,
                                      maxLines: 1,
                                      style: displayStyle(
                                        17,
                                        color: i == selected ? context.colorOnAccent : context.colorTextSecondary,
                                      ),
                                    ),
                                    if (marked.contains(i))
                                      Positioned(
                                        key: const ValueKey('mark'),
                                        right: -10,
                                        top: -3,
                                        child: CircleAvatar(
                                          radius: 4,
                                          backgroundColor: i == selected ? context.colorOnAccent : context.colorAccent,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
}
