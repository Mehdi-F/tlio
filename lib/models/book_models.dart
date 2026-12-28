import 'package:flutter/foundation.dart' show kIsWeb;
import '../logic/progress.dart';
import '../shelf/cover_sources.dart';
import '../utils/html_utils.dart';

String? _isbnFrom(Map<String, dynamic> info) {
  final identifiers = (info['industryIdentifiers'] as List<dynamic>? ?? []).cast<Map<String, dynamic>>();
  for (final type in ['ISBN_13', 'ISBN_10']) {
    for (final identifier in identifiers) {
      if (identifier['type'] == type) return identifier['identifier'] as String?;
    }
  }
  return null;
}

/// The cover of a volume, as large as Google has it.
///
/// The address it gives in its answers is that of a thumbnail 128 pixels
/// wide, blurry on any phone. This one gives up to the size asked for, and
/// the thumbnail when there is nothing better.
///
/// Browsers can't read Google's covers from another site, but they can read
/// Open Library's: the web build takes those, by ISBN, when there is one.
String? _coverUrl(String id, Map<String, dynamic>? images, String? isbn) {
  if (kIsWeb && isbn != null) return openLibraryCover(isbn);
  if (images?['thumbnail'] == null) return null;
  final google = 'https://books.google.com/books/publisher/content/images/frontcover/$id?fife=w600-h900&source=gbs_api';
  if (isbn != null) CoverSources.offer(google, openLibraryCover(isbn));
  return google;
}

// Without `default=false`, a cover it doesn't have comes back as a blank
// image instead of an error, and hides our own.
String openLibraryCover(String isbn) => 'https://covers.openlibrary.org/b/isbn/$isbn-L.jpg?default=false';

List<String> _isbnsFrom(Map<String, dynamic> info) {
  final identifiers = (info['industryIdentifiers'] as List<dynamic>? ?? []).cast<Map<String, dynamic>>();
  return [
    for (final identifier in identifiers)
      if (identifier['type'] == 'ISBN_13' || identifier['type'] == 'ISBN_10') identifier['identifier'] as String,
  ];
}

class BookSearchResult {
  final String id;
  final String title;
  final List<String> authors;
  final String? thumbnailUrl;

  /// Every ISBN-10/13 the volume lists — lets a scanned barcode be matched
  /// to its exact edition among search results.
  final List<String> isbns;

  BookSearchResult({
    required this.id,
    required this.title,
    required this.authors,
    required this.thumbnailUrl,
    this.isbns = const [],
  });

  TitleInfo get info => TitleInfo(title: title, coverUrl: thumbnailUrl, total: null, author: authors.firstOrNull);

  factory BookSearchResult.fromJson(Map<String, dynamic> json) {
    final info = json['volumeInfo'] as Map<String, dynamic>? ?? {};
    final images = info['imageLinks'] as Map<String, dynamic>?;
    return BookSearchResult(
      id: json['id'] as String,
      title: info['title'] as String? ?? 'Sans titre',
      authors: (info['authors'] as List<dynamic>? ?? []).cast<String>(),
      thumbnailUrl: _coverUrl(json['id'] as String, images, _isbnFrom(info)),
      isbns: _isbnsFrom(info),
    );
  }
}

class BookDetails {
  final String id;
  final String title;
  final List<String> authors;
  final String description;
  final int? pageCount;
  final String? thumbnailUrl;
  final List<String> categories;

  BookDetails({
    required this.id,
    required this.title,
    required this.authors,
    required this.description,
    required this.pageCount,
    required this.thumbnailUrl,
    required this.categories,
  });

  static final _comicWords = RegExp(r'comic|graphic novel|bandes? dessin', caseSensitive: false);

  /// Whether Google files it under comics. Nothing in the app ever asked, so
  /// every BD was stored as a book and the BD tab stayed empty.
  bool get isComic => categories.any(_comicWords.hasMatch);

  TitleInfo get info => TitleInfo(
        title: title,
        coverUrl: thumbnailUrl,
        total: pageCount,
        isComic: isComic,
        author: authors.firstOrNull,
      );

  factory BookDetails.fromJson(Map<String, dynamic> json) {
    final info = json['volumeInfo'] as Map<String, dynamic>? ?? {};
    final images = info['imageLinks'] as Map<String, dynamic>?;
    return BookDetails(
      id: json['id'] as String,
      title: info['title'] as String? ?? 'Sans titre',
      authors: (info['authors'] as List<dynamic>? ?? []).cast<String>(),
      description: stripHtml(info['description'] as String? ?? ''),
      pageCount: (info['pageCount'] as num?)?.toInt(),
      thumbnailUrl: _coverUrl(json['id'] as String, images, _isbnFrom(info)),
      categories: (info['categories'] as List<dynamic>? ?? []).cast<String>(),
    );
  }
}
