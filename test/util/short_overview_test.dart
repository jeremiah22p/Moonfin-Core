import 'package:flutter_test/flutter_test.dart';
import 'package:moonfin/util/overview_text.dart';

void main() {
  group('shortOverview', () {
    test('keeps the whole sentences that fit', () {
      expect(
        shortOverview('One short line. Another one. A third.', maxChars: 30),
        'One short line. Another one.',
      );
    });

    test('skips an opening line that only credits the source', () {
      expect(
        shortOverview(
          'Based on a manga series written by A and illustrated by B. '
          'Will dreams of keeping a promise.',
        ),
        'Will dreams of keeping a promise.',
      );
      expect(shortOverview('Based on a manga.'), 'Based on a manga.');
    });

    test('cuts a long first sentence at a word', () {
      final short = shortOverview('word ' * 80, maxChars: 40);
      expect(short.length, lessThanOrEqualTo(40));
      expect(short, endsWith('word\u2026'));
    });

    test('does not stop at a title such as Dr.', () {
      expect(
        shortOverview('Dr. Senku wakes up alone. He gets to work.'),
        'Dr. Senku wakes up alone. He gets to work.',
      );
    });

    test('has nothing to say about nothing', () {
      expect(shortOverview(null), '');
      expect(shortOverview('  '), '');
    });
  });

  test('mainGenre prefers a real genre over a tag', () {
    expect(mainGenre(['fictional location', 'Anime', 'action']), 'Action');
    expect(mainGenre(['Animation', 'Comedy']), 'Comedy');
    expect(mainGenre(['Animation']), 'Animation');
    expect(mainGenre(['anime']), 'Anime');
    expect(mainGenre([]), isNull);
  });
}
