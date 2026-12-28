import 'package:flutter/foundation.dart';

/// Second addresses for covers that turn out to be tiny.
///
/// For some books Google only has a thumbnail, while Open Library has a
/// proper picture of the same edition.
class CoverSources {
  CoverSources._();

  static final Map<String, String> _others = {};
  static final Map<String, String> _better = {};

  /// Ticks when a better picture was found.
  static final ValueNotifier<int> found = ValueNotifier(0);

  /// Under this width, a cover looks blurry once off its shelf.
  static const smallest = 200;

  /// [other] may be tried if [url] is too small.
  static void offer(String url, String other) => _others.putIfAbsent(url, () => other);

  /// Where to really take [url] from.
  static String best(String url) => _better[url] ?? url;

  /// The other address of [url], given only once.
  static String? takeOther(String url) => _better.containsKey(url) ? null : _tried.add(url) ? _others[url] : null;
  static final Set<String> _tried = {};

  static void keep(String url, String better) {
    _better[url] = better;
    found.value++;
  }

  static Map<String, String> toJson() => Map.of(_better);

  static void restore(Map<String, dynamic> stored) {
    for (final e in stored.entries) {
      if (e.value case final String better) _better[e.key] ??= better;
    }
  }
}
