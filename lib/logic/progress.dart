import '../models/library_item.dart';

/// What the catalogues know about a title of the library.
class TitleInfo {
  final String title;
  final String? coverUrl;

  /// Pages of a book, or volumes of a manga out so far; null when nobody
  /// knows.
  final int? total;

  /// A manga with more volumes to come: having read them all isn't having
  /// finished it.
  final bool ongoing;
  final bool isComic;
  final String? author;

  /// The covers of a manga's volumes, by number. Some can be missing.
  final Map<int, String> volumeCovers;

  /// The main colour of the cover according to AniList, `#e4a15d`.
  final String? color;

  const TitleInfo({
    required this.title,
    required this.coverUrl,
    required this.total,
    this.isComic = false,
    this.ongoing = false,
    this.author,
    this.volumeCovers = const {},
    this.color,
  });

  TitleInfo withVolumes(int? total, Map<int, String> covers) => TitleInfo(
        title: title,
        coverUrl: coverUrl,
        total: total,
        isComic: isComic,
        ongoing: ongoing,
        author: author,
        volumeCovers: covers,
        color: color,
      );
}

/// The cover to show for volume [number]: its own if there is one.
String? volumeCover(TitleInfo info, int number) => info.volumeCovers[number] ?? info.coverUrl;

/// Pages or volumes read so far.
int readCount(LibraryItem item) => (item.type == 'manga' ? item.volumesRead : item.pagesRead) ?? 0;

/// Pages or volumes in all, or null if unknown.
///
/// The number the reader gave wins: editions differ. For a manga, the one
/// saved when the series was added comes last, since it may have grown.
int? totalCount(LibraryItem item, TitleInfo? info) => item.type == 'manga'
    ? item.volumesOwn ?? info?.total ?? item.volumesTotal
    : item.pagesTotal ?? info?.total;

bool isStarted(LibraryItem item) => readCount(item) > 0;

bool isFinished(LibraryItem item, TitleInfo? info) {
  if (info?.ongoing ?? false) return false;
  final total = totalCount(item, info);
  return total != null && total > 0 && readCount(item) >= total;
}

/// The day a finished book was finished. The app only records it since version
/// 2.1: before, the last change made to the book has to do.
DateTime finishedOn(LibraryItem item) => item.finishedAt ?? item.lastActivityAt ?? item.addedAt;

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
