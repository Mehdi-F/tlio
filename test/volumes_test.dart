import 'package:flutter_test/flutter_test.dart';
import 'package:tlio/logic/volumes.dart';
import 'package:tlio/logic/progress.dart';

import '../test_screens/harness.dart' show series;

void main() {
  final now = DateTime(2026, 12, 28);

  test('caught up with a series that goes on, one has not finished it', () {
    const over = TitleInfo(title: 'x', coverUrl: null, total: 4);
    const goingOn = TitleInfo(title: 'x', coverUrl: null, total: 4, ongoing: true);
    expect(isFinished(series(1, read: 4), over), isTrue);
    expect(isFinished(series(1, read: 4), goingOn), isFalse);
    expect(totalCount(series(1, read: 4).copyWith(volumesOwn: () => 6), over), 6);
  });

  test('an unread volume brings along those skipped just before it', () {
    expect(volumesTouched(series(1, read: 7), 9, now), {8: now, 9: now});
    expect(volumesTouched(series(1), 1, now), {1: now});
  });

  test('a read one is only taken back alone', () {
    expect(volumesTouched(series(1, read: 7), 3, now), {3: null});
  });

  test('the count follows', () {
    final after = applyVolumes(series(1, read: 3), {2: null, 4: now, 5: now});
    expect(after.item.volumeReadAt.keys, unorderedEquals(['1', '3', '4', '5']));
    expect(after.item.volumesRead, 4);
  });

  test('how many volumes stand on the shelf', () {
    expect(volumesShown({1, 2}, 12), 12);
    expect(volumesShown({1, 2}, null), 3);
    // The catalogue is behind.
    expect(volumesShown({1, 2, 3}, 2), 3);
    expect(nextVolume({1, 2}, 2), isNull);
    expect(nextVolume({1, 2}, null), 3);
    expect(volumesShown({1, 2}, 26, ongoing: true), 26);
    expect(volumesShown({for (var i = 1; i <= 26; i++) i}, 26, ongoing: true), 27);
    expect(nextVolume({for (var i = 1; i <= 26; i++) i}, 26, ongoing: true), 27);
  });

  test('pictures are always whole, whatever the number of volumes', () {
    for (final width in const [27.0, 33.0, 40.0]) {
      for (var shown = 1; shown <= 130; shown++) {
        final counts = <int>[];
        for (var n = 1; n <= shown; n++) {
          final slot = pictureSlot(n, shown, width / 132);
          if (slot.index == 0) counts.add(slot.count);
          expect(slot.index, lessThan(slot.count));
        }
        expect(counts.fold(0, (a, b) => a + b), shown, reason: '$shown');
      }
    }
  });

  test('a cover spreads over three or four volumes', () {
    List<int> parts(int shown, double width) => [
          for (var n = 1; n <= shown; n++)
            if (pictureSlot(n, shown, width / 132) case (index: 0, :final count)) count,
        ];
    expect(parts(1, 40), [1]);
    expect(parts(3, 40), [3]);
    expect(parts(4, 40), [4]);
    expect(parts(5, 40), [3, 2]);
    expect(parts(8, 40), [3, 3, 2]);
    expect(parts(12, 27), [4, 4, 4]);
  });

  test('the cover of a volume that is there, or that of the series', () {
    const info = TitleInfo(title: 'x', coverUrl: 'series', total: 9, volumeCovers: {2: 'two', 4: 'four'});
    expect(pictureFor(info, 1, 3), 'two');
    expect(pictureFor(info, 4, 6), 'four');
    expect(pictureFor(info, 7, 9), 'series');
  });
}
