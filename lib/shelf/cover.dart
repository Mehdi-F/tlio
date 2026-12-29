import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cover_sources.dart';
import 'spine_colors.dart';

/// Where covers come from. Tests put their own in.
ImageProvider Function(String url) coverProvider = _fromNetwork;

ImageProvider _fromNetwork(String url) => CachedNetworkImageProvider(url);

/// Large enough for a shelf, small enough to keep a whole library in memory.
const _shelfHeight = 480;

/// For the one book taken off it, or a picture spread over several.
const _pulledHeight = 900;

ImageProvider _sized(String url, [int height = _shelfHeight]) =>
    ResizeImage.resizeIfNeeded(null, height, coverProvider(CoverSources.best(url)));

/// The colours read from each cover, kept between launches: a spine has the
/// right ones from the first frame, before its cover has even loaded.
class CoverColors {
  CoverColors._();

  static const _key = 'cover_colors', _betterKey = 'cover_sources', _most = 1500;
  static final Map<String, SpineColors> _known = {};
  static Timer? _saving;

  static Future<void> restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = jsonDecode(prefs.getString(_key) ?? '{}') as Map<String, dynamic>;
      for (final e in stored.entries) {
        if (SpineColors.fromJson(e.value) case final colors?) _known[e.key] ??= colors;
      }
      CoverSources.restore(jsonDecode(prefs.getString(_betterKey) ?? '{}') as Map<String, dynamic>);
    } catch (e) {
      debugPrint('Cover colours not restored: $e');
    }
  }

  static SpineColors? of(String? url) => _known[url];

  /// Covers that didn't load since the app started.
  static final Set<String> _missing = {};

  /// Whether a picture of this title can be hoped for.
  static bool hasCover(String? url) => url != null && !_missing.contains(url);

  static void _keep(String url, SpineColors colors) {
    if (_known.length >= _most) _known.remove(_known.keys.first);
    _known[url] = colors;
    _saveSoon();
  }

  static void _saveSoon() {
    _saving ??= Timer(const Duration(seconds: 2), () async {
      _saving = null;
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_key, jsonEncode({for (final e in _known.entries) e.key: e.value.toJson()}));
        await prefs.setString(_betterKey, jsonEncode(CoverSources.toJson()));
      } catch (e) {
        debugPrint('Cover colours not saved: $e');
      }
    });
  }

  /// The cover at [url] and its colours, for drawing outside of a widget. The
  /// picture is the caller's to dispose of. Null when it can't be loaded.
  static Future<ui.Image?> load(String url, {bool large = false}) async {
    final stream = _sized(url, large ? _pulledHeight : _shelfHeight).resolve(ImageConfiguration.empty);
    final done = Completer<ui.Image?>();
    final listener = ImageStreamListener((info, _) {
      if (!done.isCompleted) done.complete(info.image.clone());
      info.dispose();
    }, onError: (_, _) {
      if (!done.isCompleted) done.complete(null);
    });
    stream.addListener(listener);
    final image = await done.future;
    stream.removeListener(listener);
    if (image != null && !_known.containsKey(url)) await _read(url, image);
    return image;
  }

  static Future<SpineColors?> _read(String url, ui.Image image) async {
    const w = SpineColors.sampleWidth, h = SpineColors.sampleHeight;
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
      Paint()..filterQuality = FilterQuality.medium,
    );
    final picture = recorder.endRecording();
    try {
      final small = await picture.toImage(w, h);
      try {
        final data = await small.toByteData();
        final colors = data == null ? null : SpineColors.fromPixels(data.buffer.asUint8List());
        if (colors != null) _keep(url, colors);
        return colors;
      } finally {
        small.dispose();
      }
    } catch (e) {
      // A browser refuses to give out the pixels of some sites' images.
      debugPrint('Cover colours not read: $e');
      return null;
    } finally {
      picture.dispose();
    }
  }
}

/// Loads a cover (or any picture) for painting, along with its colours.
class CoverBuilder extends StatefulWidget {
  final String? url;

  /// Whether the colours are wanted as well.
  final bool withColors;

  /// In full size, when it is spread wider than a book.
  final bool large;
  final Widget Function(BuildContext context, ui.Image? image, SpineColors? colors) builder;

  const CoverBuilder({super.key, required this.url, this.withColors = true, this.large = false, required this.builder});

  @override
  State<CoverBuilder> createState() => _CoverBuilderState();
}

class _CoverBuilderState extends State<CoverBuilder> {
  ImageStream? _stream;
  ImageInfo? _info;
  SpineColors? _colors;
  late final ImageStreamListener _listener = ImageStreamListener(_onImage, onError: _onError);

  @override
  void initState() {
    super.initState();
    CoverSources.found.addListener(_onFound);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolve();
  }

  @override
  void didUpdateWidget(CoverBuilder old) {
    super.didUpdateWidget(old);
    if (old.url != widget.url) {
      _info?.dispose();
      _info = null;
      _resolve();
    }
  }

  void _onFound() => setState(_resolve);

  void _resolve() {
    final url = widget.url;
    _colors = CoverColors.of(url);
    final stream = url == null ? null : _sized(url, widget.large ? _pulledHeight : _shelfHeight).resolve(createLocalImageConfiguration(context));
    if (stream?.key == _stream?.key) return;
    _stream?.removeListener(_listener);
    _stream = stream?..addListener(_listener);
  }

  void _onImage(ImageInfo info, bool synchronous) {
    void keep() {
      _info?.dispose();
      _info = info;
    }

    synchronous ? keep() : setState(keep);
    final url = widget.url;
    if (url != null && info.image.width < CoverSources.smallest) scheduleMicrotask(() => _lookElsewhere(url));
    if (!widget.withColors || _colors != null || url == null) return;
    unawaited(CoverColors._read(url, info.image).then((colors) {
      if (mounted && colors != null && url == widget.url) setState(() => _colors = colors);
    }));
  }

  /// Tries the other address of a tiny cover, and keeps it if it is better.
  void _lookElsewhere(String url) {
    final other = CoverSources.takeOther(url);
    if (other == null) return;
    final stream = coverProvider(other).resolve(ImageConfiguration.empty);
    late final ImageStreamListener listener;
    listener = ImageStreamListener((info, _) {
      final better = info.image.width >= CoverSources.smallest;
      info.dispose();
      stream.removeListener(listener);
      if (!better) return;
      CoverSources.keep(url, other);
      CoverColors._saveSoon();
    }, onError: (_, _) => stream.removeListener(listener));
    stream.addListener(listener);
  }

  void _onError(Object error, StackTrace? stack) {
    final url = widget.url;
    if (url == null || !CoverColors._missing.add(url) || !mounted) return;
    setState(() {});
  }

  @override
  void dispose() {
    CoverSources.found.removeListener(_onFound);
    _stream?.removeListener(_listener);
    _info?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _info?.image, _colors);
}

/// The front of a book: its cover, or its title on cloth when nobody has a
/// picture of it.
class CoverFront extends StatelessWidget {
  final String? url;
  final String title;
  final String? author;

  /// In full size, for the book taken off its shelf.
  final bool large;

  const CoverFront({super.key, required this.url, required this.title, this.author, this.large = false});

  @override
  Widget build(BuildContext context) {
    final cloth = _Cloth(title: title, author: author);
    final url = this.url;
    return DecoratedBox(
      position: DecorationPosition.foreground,
      // The crease along the hinge.
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0x47000000), Color(0x38FFFFFF), Color(0x29000000), Color(0x00000000)],
          stops: [0, .03, .05, .09],
        ),
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.horizontal(left: Radius.circular(2), right: Radius.circular(3)),
        child: url == null
            ? cloth
            : ValueListenableBuilder(
                valueListenable: CoverSources.found,
                builder: (context, _, _) => Stack(
                  fit: StackFit.expand,
                  children: [
                    _picture(url, _sized(url), cloth),
                    // Comes in over the one already on the shelf.
                    if (large)
                      Image(
                        image: _sized(url, _pulledHeight),
                        fit: BoxFit.cover,
                        filterQuality: FilterQuality.medium,
                        excludeFromSemantics: true,
                        errorBuilder: (_, _, _) => const SizedBox.shrink(),
                      ),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _picture(String url, ImageProvider image, Widget cloth) => Image(
        image: image,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        gaplessPlayback: true,
        excludeFromSemantics: true,
        frameBuilder: (context, child, frame, synchronous) => synchronous
            ? child
            : Stack(fit: StackFit.expand, children: [
                ColoredBox(color: (CoverColors.of(url) ?? SpineColors.cloth(title)).main),
                AnimatedOpacity(
                  opacity: frame == null ? 0 : 1,
                  duration: const Duration(milliseconds: 180),
                  child: child,
                ),
              ]),
        errorBuilder: (context, error, stack) => cloth,
      );
}

class _Cloth extends StatelessWidget {
  final String title;
  final String? author;

  const _Cloth({required this.title, this.author});

  @override
  Widget build(BuildContext context) {
    final colors = SpineColors.cloth(title);
    return LayoutBuilder(
      builder: (context, box) => Container(
        color: colors.main,
        padding: EdgeInsets.all(box.maxWidth * .09),
        child: Container(
          decoration: BoxDecoration(border: Border.all(color: colors.ink.withValues(alpha: .6))),
          padding: EdgeInsets.all(box.maxWidth * .06),
          alignment: Alignment.topLeft,
          child: Text.rich(
            TextSpan(children: [
              TextSpan(text: title),
              if (author case final a? when a.isNotEmpty)
                TextSpan(
                  text: '\n$a',
                  style: TextStyle(fontFamily: 'Barlow', fontWeight: FontWeight.w500, fontSize: box.maxWidth * .075),
                ),
            ]),
            maxLines: 7,
            overflow: TextOverflow.ellipsis,
            textScaler: TextScaler.noScaling,
            style: TextStyle(
              fontFamily: 'BarlowCondensed',
              fontWeight: FontWeight.w800,
              fontSize: box.maxWidth * .14,
              height: 1.12,
              color: colors.ink,
            ),
          ),
        ),
      ),
    );
  }
}
