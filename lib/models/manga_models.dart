import '../logic/progress.dart';
import '../utils/html_utils.dart';

class MangaSearchResult {
  final int id;
  final String title;
  final String? coverUrl;
  final int? volumes;
  final String? color;

  MangaSearchResult({
    required this.id,
    required this.title,
    required this.coverUrl,
    required this.volumes,
    this.color,
  });

  TitleInfo get info => TitleInfo(title: title, coverUrl: coverUrl, total: volumes, color: color);

  factory MangaSearchResult.fromJson(Map<String, dynamic> json) {
    final title = json['title'] as Map<String, dynamic>? ?? {};
    final cover = json['coverImage'] as Map<String, dynamic>?;
    return MangaSearchResult(
      id: json['id'] as int,
      title: (title['english'] as String?) ?? (title['romaji'] as String?) ?? 'Sans titre',
      coverUrl: cover?['large'] as String?,
      volumes: json['volumes'] as int?,
      color: cover?['color'] as String?,
    );
  }
}

class MangaDetails {
  final int id;
  final String title;
  final String? coverUrl;
  final String description;
  final int? volumes;
  final int? chapters;
  final List<String> genres;
  final String? bannerUrl;
  final String? color;

  TitleInfo get info =>
      TitleInfo(title: title, coverUrl: coverUrl, total: volumes, bannerUrl: bannerUrl, color: color);

  MangaDetails({
    required this.id,
    required this.title,
    required this.coverUrl,
    required this.description,
    required this.volumes,
    required this.chapters,
    required this.genres,
    this.bannerUrl,
    this.color,
  });

  factory MangaDetails.fromJson(Map<String, dynamic> json) {
    final title = json['title'] as Map<String, dynamic>? ?? {};
    final cover = json['coverImage'] as Map<String, dynamic>?;
    return MangaDetails(
      id: json['id'] as int,
      title: (title['english'] as String?) ?? (title['romaji'] as String?) ?? 'Sans titre',
      coverUrl: cover?['large'] as String?,
      description: stripHtml((json['description'] as String?) ?? ''),
      volumes: json['volumes'] as int?,
      chapters: json['chapters'] as int?,
      genres: (json['genres'] as List<dynamic>? ?? []).cast<String>(),
      bannerUrl: json['bannerImage'] as String?,
      color: cover?['color'] as String?,
    );
  }
}
