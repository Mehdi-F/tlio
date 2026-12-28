import 'package:flutter_test/flutter_test.dart';
import 'package:tlio/models/book_models.dart';
import 'package:tlio/shelf/cover_sources.dart';

Map<String, dynamic> _volume(String id, {bool cover = true, String? isbn}) => {
      'id': id,
      'volumeInfo': {
        'title': 'Germinal',
        if (cover) 'imageLinks': {'thumbnail': 'http://books.google.com/books/content?id=$id&zoom=1&edge=curl'},
        if (isbn != null)
          'industryIdentifiers': [
            {'type': 'ISBN_13', 'identifier': isbn},
          ],
      },
    };

void main() {
  test('covers are asked for in full size, not as thumbnails', () {
    final url = BookSearchResult.fromJson(_volume('abc')).thumbnailUrl!;
    expect(url, startsWith('https://books.google.com/books/publisher/content/images/frontcover/abc?'));
    expect(url, contains('fife=w600-h900'));
    expect(url, BookDetails.fromJson(_volume('abc')).thumbnailUrl);
  });

  test('a book Google has no cover for has none', () {
    expect(BookDetails.fromJson(_volume('abc', cover: false)).thumbnailUrl, isNull);
  });

  test('another address is offered for the same edition, and tried only once', () {
    final url = BookDetails.fromJson(_volume('def', isbn: '9782070413119')).thumbnailUrl!;
    expect(CoverSources.best(url), url);
    final other = CoverSources.takeOther(url)!;
    expect(other, contains('9782070413119'));
    expect(CoverSources.takeOther(url), isNull);
    CoverSources.keep(url, other);
    expect(CoverSources.best(url), other);
  });
}
