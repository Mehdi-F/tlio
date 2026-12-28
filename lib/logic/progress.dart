import '../models/library_item.dart';

/// What the catalogues know about a title of the library.
class TitleInfo {
  final String title;
  final String? coverUrl;

  /// Pages of a book, or volumes of a manga; null when nobody knows.
  final int? total;
  final bool isComic;
  final String? author;

  /// A wide picture of a manga, when AniList has one.
  final String? bannerUrl;

  /// The main colour of the cover according to AniList, `#e4a15d`.
  final String? color;

  const TitleInfo({
    required this.title,
    required this.coverUrl,
    required this.total,
    this.isComic = false,
    this.author,
    this.bannerUrl,
    this.color,
  });
}

/// Pages or volumes read so far.
int readCount(LibraryItem item) => (item.type == 'manga' ? item.volumesRead : item.pagesRead) ?? 0;

/// Pages or volumes in all, or null if unknown.
///
/// For a book, the number kept with the item wins: the user may have
/// corrected it for their own edition. For a manga the catalogue wins, since
/// the number saved when the series was added may have grown since.
int? totalCount(LibraryItem item, TitleInfo? info) =>
    item.type == 'manga' ? info?.total ?? item.volumesTotal : item.pagesTotal ?? info?.total;

bool isStarted(LibraryItem item) => readCount(item) > 0;

bool isFinished(LibraryItem item, TitleInfo? info) {
  final total = totalCount(item, info);
  return total != null && total > 0 && readCount(item) >= total;
}

bool isComic(LibraryItem item, TitleInfo? info) =>
    item.type == 'comic' || (item.type == 'book' && (info?.isComic ?? false));

/// When something in [item] was last actually read, or null if never. Not
/// `addedAt`: adding a title to the library isn't reading it.
DateTime? lastReadAt(LibraryItem item) {
  if (!isStarted(item)) return null;
  DateTime? latest;
  for (final date in item.volumeReadAt.values) {
    if (latest == null || date.isAfter(latest)) latest = date;
  }
  return latest ?? item.lastActivityAt;
}
