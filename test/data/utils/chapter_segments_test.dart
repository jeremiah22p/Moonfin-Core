import 'package:flutter_test/flutter_test.dart';
import 'package:moonfin/data/models/media_segment.dart';
import 'package:moonfin/data/utils/chapter_segments.dart';

/// The segments of an episode [runtime] seconds long with [chapters] named by
/// their start, as (type, start, end) in seconds.
List<(MediaSegmentType, int, int)> read(
  int runtime,
  Map<int, String> chapters,
) => [
  for (final s in segmentsFromChapters('ep', [
    for (final MapEntry(:key, :value) in chapters.entries)
      {'Name': value, 'StartPositionTicks': key * 10000000},
  ], Duration(seconds: runtime)))
    (s.type, s.start.inSeconds, s.end.inSeconds),
];

void main() {
  test('an opening is skipped, and credits before a preview run to the end', () {
    expect(
      read(1513, {
        0: 'Avant',
        67: 'OP',
        157: 'Part A',
        860: 'Part B',
        1412: 'ED',
        1502: 'Next',
      }),
      [
        (MediaSegmentType.intro, 67, 157),
        (MediaSegmentType.outro, 1412, 1513),
      ],
    );
  });

  test('Intro is the scene before a named opening', () {
    expect(
      read(1440, {
        0: 'Intro',
        38: 'OP',
        128: 'Part A',
        1335: 'ED',
        1425: 'Preview',
      }).first,
      (MediaSegmentType.intro, 38, 128),
    );
  });

  test('Intro is the opening when nothing else is', () {
    expect(
      read(1428, {
        0: 'Part 1',
        334: 'Intro',
        412: 'Part 2',
        1319: 'Credits',
        1408: 'Epilogue',
      }),
      [
        (MediaSegmentType.intro, 334, 412),
        (MediaSegmentType.outro, 1319, 1408),
      ],
    );
  });

  test('a finale playing its opening last has credits, not an opening', () {
    expect(
      read(1440, {
        0: 'Intro',
        269: 'Part A',
        902: 'Part B',
        1335: 'OP',
        1425: 'Preview',
      }),
      [(MediaSegmentType.outro, 1335, 1440)],
    );
  });

  test('the next episode is offered at a preview after a last scene', () {
    expect(
      read(1448, {
        0: 'Prologue',
        111: 'Opening',
        201: 'Part A',
        1329: 'Ending',
        1419: 'Epilogue',
        1425: 'Preview',
      }),
      [
        (MediaSegmentType.intro, 111, 201),
        (MediaSegmentType.outro, 1329, 1419),
        (MediaSegmentType.outro, 1425, 1448),
      ],
    );
  });

  test('plain numbered chapters say nothing', () {
    expect(read(1440, {0: 'Chapter 1', 300: 'Chapter 2'}), isEmpty);
    expect(read(1440, {}), isEmpty);
  });
}
