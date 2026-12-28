import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../logic/progress.dart';
import '../models/library_item.dart';
import '../theme/app_theme.dart';
import 'cover.dart';
import 'pulled_book.dart';
import 'spine_colors.dart';
import 'spine_design.dart';
import 'spine_painter.dart';

/// The colours of a title: from its cover if it was ever loaded, or else what
/// AniList says, or else a cloth.
SpineColors colorsOf(TitleInfo info, SpineColors? fromCover) =>
    fromCover ?? SpineColors.tryHex(info.color) ?? SpineColors.cloth(info.title);

/// The back of a title, at a given size.
class Spine extends StatelessWidget {
  final TitleInfo info;
  final Size size;
  final double progress;

  const Spine({super.key, required this.info, required this.size, this.progress = 1});

  @override
  Widget build(BuildContext context) {
    final wall = context.colorBackground;
    return CoverBuilder(
      url: info.coverUrl,
      builder: (context, image, colors) => CustomPaint(
        size: size,
        painter: SpinePainter(
          design: SpineDesign.of(
            title: info.title,
            author: info.author,
            colors: colorsOf(info, colors),
            hasCover: CoverColors.hasCover(info.coverUrl),
            size: size,
          ),
          cover: image,
          progress: progress,
          wall: wall,
        ),
      ),
    );
  }
}

/// A book standing on a shelf. Taking it out leaves its place empty.
class SpineBook extends StatelessWidget {
  final LibraryItem item;
  final TitleInfo info;

  /// Height of the shelf's tallest book.
  final double shelf;

  /// Coloured up to the last page read, with a marker there.
  final bool showProgress;

  /// For the last of a row: leans on the others.
  final bool leaning;
  final String semanticLabel;

  const SpineBook({
    super.key,
    required this.item,
    required this.info,
    required this.shelf,
    required this.semanticLabel,
    this.showProgress = false,
    this.leaning = false,
  });

  static Size sizeOf(LibraryItem item, TitleInfo info, double shelf) =>
      Size(spineThickness(totalCount(item, info)), spineHeight(info.title, shelf));

  @override
  Widget build(BuildContext context) {
    final size = sizeOf(item, info, shelf), total = totalCount(item, info);
    final progress = !showProgress ? 1.0 : (total == null ? 0.0 : (readCount(item) / total).clamp(0.0, 1.0));
    Widget book = Stack(
      clipBehavior: Clip.none,
      children: [
        RepaintBoundary(child: Spine(info: info, size: size, progress: progress)),
        if (showProgress)
          Positioned(
            right: -6,
            bottom: (size.height * progress - 4).clamp(2, size.height - 12),
            child: Container(
              width: 11,
              height: 9,
              decoration: BoxDecoration(
                color: context.colorAccent,
                borderRadius: const BorderRadius.horizontal(right: Radius.circular(2)),
                boxShadow: const [BoxShadow(color: Color(0x4D000000), blurRadius: 1, offset: Offset(0, 1))],
              ),
            ),
          ),
      ],
    );
    if (leaning) {
      const angle = -.13;
      book = Padding(
        // The room its top takes over the book before it.
        padding: EdgeInsets.only(left: size.height * math.sin(-angle) - 4, right: 4),
        child: Transform.rotate(angle: angle, alignment: Alignment.bottomRight, child: book),
      );
    }
    return Semantics(
      button: true,
      label: semanticLabel,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => openItem(context, item, info, spine: size),
        child: TakenOut(id: item.docId, child: book),
      ),
    );
  }
}

/// A book lying flat, title up.
class FlatSpine extends StatelessWidget {
  final TitleInfo info;
  final double thickness;
  final double length;

  const FlatSpine({super.key, required this.info, required this.thickness, required this.length});

  @override
  Widget build(BuildContext context) =>
      RotatedBox(quarterTurns: 1, child: RepaintBoundary(child: Spine(info: info, size: Size(thickness, length))));
}

/// A volume of a manga on its shelf.
class VolumeSpine extends StatelessWidget {
  final TitleInfo info;
  final int number;

  /// Null when the series isn't over: nobody knows how many there will be.
  final int? total;
  final bool read;

  /// The one to read next.
  final bool next;
  final Size size;
  final String semanticLabel;
  final VoidCallback onTap;

  const VolumeSpine({
    super.key,
    required this.info,
    required this.number,
    required this.total,
    required this.read,
    required this.next,
    required this.size,
    required this.semanticLabel,
    required this.onTap,
  });

  /// Volumes sharing the picture [number] is part of. Long series go through
  /// it again and again: stretched over sixty volumes, there would be nothing
  /// to see.
  static ({int index, int count}) slot(int number, int? total) {
    const n = VolumePainter.perPicture;
    if (total != null && total <= n + 2) return (index: number - 1, count: total);
    return (index: (number - 1) % n, count: n);
  }

  @override
  Widget build(BuildContext context) {
    final wall = context.colorBackground;
    final place = slot(number, total);
    return Semantics(
      button: true,
      label: semanticLabel,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: TweenAnimationBuilder<double>(
          // Pushed up, then back into place, each time it changes.
          key: ValueKey(read),
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 260),
          builder: (context, t, child) => Transform.translate(
            offset: Offset(0, -9 * math.sin(t * math.pi) * (1 - t)),
            child: child,
          ),
          child: RepaintBoundary(
            child: CoverBuilder(
              url: info.bannerUrl ?? info.coverUrl,
              withColors: false,
              builder: (context, image, _) => CustomPaint(
                size: size,
                painter: VolumePainter(
                  picture: image,
                  colors: colorsOf(info, CoverColors.of(info.coverUrl)),
                  index: place.index,
                  count: place.count,
                  number: number,
                  read: read,
                  wall: wall,
                ),
                foregroundPainter: next ? _NextPainter(context.colorAccent) : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A dashed outline.
class _NextPainter extends CustomPainter {
  final Color color;

  const _NextPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) => paintDashes(canvas, Offset.zero & size, color, 2);

  @override
  bool shouldRepaint(_NextPainter old) => old.color != color;
}

void paintDashes(Canvas canvas, Rect rect, Color color, double width) {
  final path = Path()..addRRect(RRect.fromRectAndRadius(rect.deflate(width / 2), const Radius.circular(3)));
  final paint = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width;
  for (final metric in path.computeMetrics()) {
    for (var d = 0.0; d < metric.length; d += 9) {
      canvas.drawPath(metric.extractPath(d, d + 5), paint);
    }
  }
}

/// A book shown from the front, as new ones are.
class FaceOut extends StatelessWidget {
  final TitleInfo info;
  final double width;
  final VoidCallback onTap;

  /// Null hides the button.
  final bool? owned;
  final VoidCallback? onAdd;
  final String? addLabel;

  const FaceOut({
    super.key,
    required this.info,
    required this.width,
    required this.onTap,
    this.owned,
    this.onAdd,
    this.addLabel,
  });

  static double heightFor(double width) => width * 1.5;

  @override
  Widget build(BuildContext context) {
    final owned = this.owned;
    return SizedBox(
      width: width,
      height: heightFor(width),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: Semantics(
              button: true,
              label: [info.title, ?info.author].join(', '),
              excludeSemantics: true,
              child: GestureDetector(
                onTap: onTap,
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    boxShadow: [BoxShadow(color: Color(0x66000000), blurRadius: 3, offset: Offset(0, 2))],
                  ),
                  child: CoverFront(url: info.coverUrl, title: info.title, author: info.author),
                ),
              ),
            ),
          ),
          if (owned != null)
            Positioned(
              right: 0,
              bottom: 0,
              child: Semantics(
                button: !owned,
                label: addLabel,
                excludeSemantics: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: owned ? null : onAdd,
                  child: Container(
                    width: 48,
                    height: 48,
                    alignment: Alignment.bottomRight,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      width: 32,
                      height: 32,
                      margin: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        color: owned ? const Color(0xFFFBFAF6) : context.colorAccent,
                        borderRadius: BorderRadius.circular(4),
                        boxShadow: const [BoxShadow(color: Color(0x73000000), blurRadius: 3, offset: Offset(0, 1))],
                      ),
                      child: Icon(
                        owned ? Icons.check : Icons.add,
                        size: 20,
                        color: owned ? AppColors.lightAccent : context.colorOnAccent,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
