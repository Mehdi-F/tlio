import 'package:flutter_test/flutter_test.dart';
import 'package:tlio/logic/volumes.dart';

import '../test_screens/harness.dart' show series;

void main() {
  final now = DateTime(2026, 12, 28);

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
  });
}
