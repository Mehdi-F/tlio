import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tlio/services/api_cache.dart';
import 'package:tlio/services/body_store.dart';
import 'package:tlio/services/manga_service.dart';

const _day = Duration(days: 1);

StoredBody _old(String body) => StoredBody(body, DateTime.now().subtract(const Duration(days: 30)));

void main() {
  late MemoryBodyStore store;
  setUp(() => store = MemoryBodyStore());
  ApiCache cache() => ApiCache(store: store, refreshDelay: Duration.zero);

  test('fetches once, then answers from the device', () async {
    var fetches = 0;
    Future<String> fetch() async => 'body ${++fetches}';
    final first = cache();
    expect(await Future.wait([first.get('k', freshFor: _day, fetch: fetch), first.get('k', freshFor: _day, fetch: fetch)]),
        ['body 1', 'body 1']);
    // The next launch.
    expect(await cache().get('k', freshFor: _day, fetch: fetch), 'body 1');
    expect(fetches, 1);
  });

  test('an old answer is used at once, and replaced in the background', () async {
    store.entries['k'] = _old('old');
    final c = cache();
    expect(await c.get('k', freshFor: _day, fetch: () async => 'new'), 'old');
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    expect(c.revision.value, 1);
    expect(await c.get('k', freshFor: _day, fetch: () async => 'newer'), 'new');
  });

  test('offline, an old answer still does', () async {
    store.entries['k'] = _old('old');
    final c = cache();
    Future<String> offline() async => throw Exception('offline');
    expect(await c.get('k', freshFor: _day, fetch: offline), 'old');
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(await c.get('k', freshFor: _day, fetch: offline), 'old');
    expect(c.revision.value, 0);
  });

  test('a failure is not remembered', () async {
    final c = cache();
    await expectLater(c.get('k', freshFor: _day, fetch: () async => throw Exception('no')), throwsException);
    expect(await c.get('k', freshFor: _day, fetch: () async => 'yes'), 'yes');
  });

  test('a manga library is asked for in one go, not one request per series', () async {
    final asked = <Map<String, dynamic>>[];
    final client = MockClient((request) async {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      asked.add(body['variables'] as Map<String, dynamic>);
      final ids = (body['variables']['ids'] as List).cast<int>();
      return http.Response.bytes(
        utf8.encode(jsonEncode({
          'data': {
            'Page': {
              'media': [
                for (final id in ids)
                  {'id': id, 'title': {'romaji': 'Série n°$id'}, 'volumes': id == 3 ? 12 : null},
              ],
            },
          },
        })),
        200,
      );
    });
    final manga = MangaService(client: client, cache: cache());
    await manga.prefetch([for (var i = 1; i <= 60; i++) i]);
    expect(asked, hasLength(2));
    expect((await manga.getDetails(3)).volumes, 12);
    expect((await manga.getDetails(60)).title, 'Série n°60');
    expect(asked, hasLength(2));
    // The next launch asks for nothing.
    await MangaService(client: client, cache: cache()).prefetch([1, 2, 3]);
    expect(asked, hasLength(2));
  });
}
