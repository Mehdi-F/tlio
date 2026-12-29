import 'dart:convert';
import 'dart:math' show min;
import 'package:http/http.dart' as http;
import '../config/anilist_config.dart';
import '../config/constants.dart';
import '../exceptions/app_exception.dart';
import '../logic/volumes_of_parts.dart';
import '../models/manga_models.dart';
import 'api_cache.dart';

class MangaService {
  final http.Client _client;
  final ApiCache _cache;

  MangaService({http.Client? client, ApiCache? cache})
      : _client = client ?? http.Client(),
        _cache = cache ?? ApiCache();

  static const _requestTimeout = AppConstants.requestTimeout;
  static const _detailsFreshFor = Duration(days: 1);

  /// AniList's limit for one page of results.
  static const _batchSize = 50;

  Future<void> clearCache() => _cache.clear();

  Future<Map<String, dynamic>> _query(String query, Map<String, dynamic> variables, String errorLabel) async {
    try {
      final response = await _client
          .post(
            Uri.parse(AniListConfig.endpoint),
            headers: {'Content-Type': 'application/json', 'Accept': 'application/json'},
            body: jsonEncode({'query': query, 'variables': variables}),
          )
          .timeout(_requestTimeout);
      if (response.statusCode != 200) {
        throw AniListException('$errorLabel failed', statusCode: response.statusCode);
      }
      return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    } on AniListException {
      rethrow;
    } catch (e) {
      throw AniListException('$errorLabel failed: $e');
    }
  }

  // Counted up when the answer has to hold something more.
  static String _detailsKey(int id) => 'al:details3:$id';

  /// Gets every title of a library ready with as few requests as possible.
  ///
  /// AniList only allows a few dozen requests a minute, so asking for each
  /// series on its own left part of a large library without titles. Returns
  /// once the ones never seen before are there; older ones are refreshed in
  /// the background.
  Future<void> prefetch(Iterable<int> ids) async {
    final byKey = {for (final id in ids) _detailsKey(id): id};
    final found = await _cache.warm(byKey.keys, freshFor: _detailsFreshFor);
    for (final batch in _batches([for (final k in found.stale) byKey[k]!])) {
      _cache.refreshLater(() => _fetchBatch(batch));
    }
    await Future.wait([
      for (final batch in _batches([for (final k in found.missing) byKey[k]!]))
        // A failed batch isn't the end: getDetails asks for its titles again.
        _fetchBatch(batch).catchError((Object _) {}),
    ]);
  }

  static Iterable<List<int>> _batches(List<int> ids) sync* {
    for (var i = 0; i < ids.length; i += _batchSize) {
      yield ids.sublist(i, min(i + _batchSize, ids.length));
    }
  }

  Future<void> _fetchBatch(List<int> ids) async {
    final json = await _query(_batchQuery, {'ids': ids}, 'Get manga details');
    for (final media in json['data']?['Page']?['media'] as List<dynamic>? ?? const []) {
      _cache.put(_detailsKey((media as Map<String, dynamic>)['id'] as int), jsonEncode(media));
    }
  }

  static const _searchQuery = r'''
    query ($search: String) {
      Page(page: 1, perPage: 20) {
        media(search: $search, type: MANGA) {
          id
          title { romaji english }
          coverImage { extraLarge color }
          volumes
        }
      }
    }
  ''';

  static const _detailsFields = '''
        id
        title { romaji english }
        coverImage { extraLarge color }
        bannerImage
        description(asHtml: false)
        status
        volumes
        chapters
        genres
  ''';

  static const _detailsQuery = '''
    query (\$id: Int) {
      Media(id: \$id, type: MANGA) { $_detailsFields }
    }
  ''';

  static const _batchQuery = '''
    query (\$ids: [Int]) {
      Page(page: 1, perPage: 50) {
        media(id_in: \$ids, type: MANGA) { $_detailsFields }
      }
    }
  ''';

  /// Search is not cached, same rationale as `BookService.search`.
  Future<List<MangaSearchResult>> search(String query) async =>
      _results(await _query(_searchQuery, {'search': query}, 'Search'));

  static List<MangaSearchResult> _results(Map<String, dynamic> json) => [
        for (final m in json['data']?['Page']?['media'] as List<dynamic>? ?? const [])
          MangaSearchResult.fromJson(m as Map<String, dynamic>),
      ];

  Future<MangaDetails> getDetails(int id) async {
    final key = _detailsKey(id);
    final body = await _cache.get(key, freshFor: _detailsFreshFor, fetch: () async {
      final json = await _query(_detailsQuery, {'id': id}, 'Get manga details');
      final media = json['data']?['Media'];
      if (media == null) throw AniListException('Unknown manga $id');
      return jsonEncode(media);
    });
    try {
      return MangaDetails.fromJson(jsonDecode(body) as Map<String, dynamic>);
    } catch (e) {
      _cache.drop(key);
      throw AniListException('Get manga details: unreadable answer ($e)');
    }
  }

  /// How many volumes of [manga] are out, or null if nobody knows. Never
  /// fails.
  ///
  /// AniList only fills the number in once a series is over, and not even
  /// then for those it splits into parts. MangaBaka follows several
  /// catalogues, knows the series by their AniList numbers, and counts the
  /// volumes as they come out.
  Future<int?> volumesOut(MangaDetails manga) async {
    if (volumesOfParts[manga.id] ?? manga.volumes case final known?) return known;
    try {
      final body = await _cache.get(
        'mb:volumes:${manga.id}',
        freshFor: const Duration(days: 2),
        fetch: () async => jsonEncode({'volumes': await _askMangaBaka(manga.id)}),
      );
      return (jsonDecode(body) as Map<String, dynamic>)['volumes'] as int?;
    } catch (_) {
      return null;
    }
  }

  /// The number of volumes of a series that is over, or null: it isn't, or
  /// nobody knows.
  Future<int?> finalVolumes(int id) async {
    final details = await getDetails(id);
    return details.ongoing ? null : volumesOut(details);
  }

  Future<int?> _askMangaBaka(int id) async {
    final response =
        await _client.get(Uri.parse('https://api.mangabaka.org/v1/source/anilist/$id')).timeout(_requestTimeout);
    if (response.statusCode == 404) return null;
    if (response.statusCode != 200) {
      throw AniListException('MangaBaka failed', statusCode: response.statusCode);
    }
    final json = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    for (final series in (json['data'] as Map<String, dynamic>?)?['series'] as List<dynamic>? ?? const []) {
      final volumes = int.tryParse('${(series as Map<String, dynamic>)['final_volume']}');
      if (volumes != null && volumes > 0) return volumes;
    }
    return null;
  }

  static const _discoverQuery = r'''
    query ($sort: [MediaSort]) {
      Page(page: 1, perPage: 15) {
        media(type: MANGA, sort: $sort) {
          id
          title { romaji english }
          coverImage { extraLarge color }
          volumes
        }
      }
    }
  ''';

  Future<List<MangaSearchResult>> discover({required String sort}) async {
    final body = await _cache.get(
      'al:discover:$sort',
      freshFor: const Duration(hours: 12),
      fetch: () async => jsonEncode(await _query(_discoverQuery, {'sort': [sort]}, 'Discover manga')),
    );
    return _results(jsonDecode(body) as Map<String, dynamic>);
  }
}
