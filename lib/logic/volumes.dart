import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../l10n/localization_context.dart';
import '../models/library_item.dart';
import 'progress.dart';

/// [item] with [volumes] read on a date, or not read (null).
({LibraryItem item, Map<int, DateTime?> changes}) applyVolumes(LibraryItem item, Map<int, DateTime?> volumes) {
  final after = {
    for (final e in item.volumeReadAt.entries)
      if (!volumes.containsKey(int.tryParse(e.key))) e.key: e.value,
    for (final e in volumes.entries) '${e.key}': ?e.value,
  };
  return (
    item: item.copyWith(volumeReadAt: after, volumesRead: after.length, lastActivityAt: DateTime.now()),
    changes: volumes,
  );
}

/// What touching [volume] on the shelf means. One reads in order, so an
/// unread volume brings along those skipped before it; a read one is only
/// taken back alone.
Map<int, DateTime?> volumesTouched(LibraryItem item, int volume, DateTime now) {
  final read = item.volumeReadAt;
  if (read.containsKey('$volume')) return {volume: null};
  final last = read.keys.map(int.tryParse).nonNulls.where((n) => n < volume).fold(0, math.max);
  return {for (var n = last + 1; n <= volume; n++) n: now};
}

/// The volume to read next, or null when there is none left, or none yet.
int? nextVolume(Set<int> read, int? total, {bool ongoing = false}) {
  final next = read.fold(0, math.max) + 1;
  return total != null && next > total && !ongoing ? null : next;
}

/// How many volumes to show: all those that are out. When nobody knows, or
/// when one has caught up with a series that goes on, one more than the last
/// read: the catalogue can be behind the bookshop.
int volumesShown(Set<int> read, int? total, {bool ongoing = false}) {
  final last = read.fold(0, math.max);
  if (total == null) return last + 1;
  return math.max(total, ongoing ? last + 1 : last);
}

/// Which picture volume [number] belongs to when [shown] stand in a row, and
/// its place in it.
///
/// A picture is a cover, upright, spread over a few volumes: as many as it
/// takes to see most of it, going by [ratio], the width of one volume's part
/// compared to its height. Always whole pictures: cut before its end, one
/// would never look complete.
({int index, int count}) pictureSlot(int number, int shown, double ratio) {
  final all = math.max(shown, number), pictures = (all * ratio / _pictureRatio).round().clamp(1, all);
  final least = all ~/ pictures, larger = all % pictures;
  var before = 0;
  for (var p = 0; p < pictures; p++) {
    final count = least + (p < larger ? 1 : 0);
    if (number <= before + count) return (index: number - 1 - before, count: count);
    before += count;
  }
  return (index: 0, count: 1); // not reached: the parts add up to [all]
}

/// The best width of a picture, compared to its height. A little more than a
/// cover's (.7): its middle matters more than its top and bottom.
const _pictureRatio = .95;

/// The cover spread over volumes [first] to [last]: the first of theirs
/// anybody has, or the one of the series.
String? pictureFor(TitleInfo info, int first, int last) {
  for (var n = first; n <= last; n++) {
    if (info.volumeCovers[n] case final url?) return url;
  }
  return info.coverUrl;
}

String volumesText(BuildContext context, int read, int? total, {bool ongoing = false}) => total == null
    ? context.trCount('manga.volumesOnly', read)
    : context
        .trCount(ongoing ? 'manga.volumesOut' : 'manga.volumesOf', read)
        .replaceAll('{total}', '$total');

String volumeLabel(BuildContext context, int volume, bool read) =>
    '${context.tr('manga.volume').replaceAll('{n}', '$volume')}, '
    '${context.tr(read ? 'manga.volumeRead' : 'manga.volumeUnread')}';
