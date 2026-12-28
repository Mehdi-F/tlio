import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../l10n/localization_context.dart';
import '../models/library_item.dart';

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

/// The volume to read next, or null when there is none left.
int? nextVolume(Set<int> read, int? total) {
  final next = read.fold(0, math.max) + 1;
  return total != null && next > total ? null : next;
}

/// How many volumes to show: all of them, or one more than the last read
/// when the series goes on. Never fewer than were read: the catalogue can be
/// behind.
int volumesShown(Set<int> read, int? total) {
  final last = read.fold(0, math.max);
  return total == null ? last + 1 : math.max(total, last);
}

String volumesText(BuildContext context, int read, int? total) => total == null
    ? context.trCount('manga.volumesOnly', read)
    : context.trCount('manga.volumesOf', read).replaceAll('{total}', '$total');

String volumeLabel(BuildContext context, int volume, bool read) =>
    '${context.tr('manga.volume').replaceAll('{n}', '$volume')}, '
    '${context.tr(read ? 'manga.volumeRead' : 'manga.volumeUnread')}';
