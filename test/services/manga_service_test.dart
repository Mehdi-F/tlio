import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tlio/models/manga_models.dart';
import 'package:tlio/services/api_cache.dart';
import 'package:tlio/services/body_store.dart';
import 'package:tlio/services/manga_service.dart';

/// MangaBaka's answers for one series, whose number there is 7.
MangaService serviceWith(
  Map<String, List<Map<String, Object?>>> covers, {
  int? volumes,
  int status = 200,
  List<Uri>? asked,
}) {
  final client = MockClient((request) async {
    asked?.add(request.url);
    if (request.url.path.contains('source/anilist')) {
      return http.Response(
          jsonEncode({
            'data': {
              'series': [
                {'id': 7, 'final_volume': volumes == null ? null : '$volumes'},
              ],
            },
          }),
          status);
    }
    final query = request.url.queryParameters, page = int.parse(query['page']!);
    final all = covers[query['language']] ?? const [], from = (page - 1) * 50;
    return http.Response(
        jsonEncode({
          'data': all.skip(from).take(50).toList(),
          'pagination': {'next': from + 50 < all.length ? 'more' : null},
        }),
        status);
  });
  return MangaService(client: client, cache: ApiCache(store: MemoryBodyStore(), refreshDelay: Duration.zero));
}

Map<String, Object?> cover(num volume, String url, {String? note, String rating = 'safe'}) => {
      'index_numeric': volume,
      'note': note,
      'content_rating': rating,
      'image': {
        'x350': {'x1': 'small-$url', 'x2': url},
      },
    };

final _manga = MangaDetails(
  id: 1, title: 'x', coverUrl: 'series', description: '', volumes: null, chapters: null, genres: [], ongoing: true, //
);

void main() {
  test('the usual edition of each volume, over as many pages as it takes', () async {
    final service = serviceWith({
      'ja': [
        cover(1, 'special', note: 'Limited edition'),
        cover(1, 'one'),
        cover(2, 'two'),
        cover(2, 'also two', note: 'Digital'),
        cover(2.5, 'extra'),
        cover(3, 'not for everyone', rating: 'erotica'),
        for (var v = 4; v <= 70; v++) cover(v, 'v$v'),
      ],
    }, volumes: 70);
    final covers = await service.volumeCovers(_manga);
    expect(covers[1], 'one');
    expect(covers[2], 'two');
    expect(covers.containsKey(3), isFalse);
    expect(covers[70], 'v70');
    expect(covers, hasLength(69));
    expect(await service.volumesOut(_manga), 70);
  });

  test('the English edition when the Japanese one has too few', () async {
    final service = serviceWith({
      'ja': [cover(1, 'ja1')],
      'en': [for (var v = 1; v <= 9; v++) cover(v, 'en$v')],
    }, volumes: 10);
    expect((await service.volumeCovers(_manga))[1], 'en1');
  });

  test('a refusal leaves the shelf without them, and is not remembered', () async {
    final asked = <Uri>[], service = serviceWith(const {}, status: 429, asked: asked);
    expect(await service.volumeCovers(_manga), isEmpty);
    expect(await service.volumesOut(_manga), isNull);
    expect(asked, hasLength(2));
  });
}
