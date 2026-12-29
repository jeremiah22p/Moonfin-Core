import '../models/media_segment.dart';

final _opening = RegExp(r'^(op|opening)\b|^op\d', caseSensitive: false);
final _intro = RegExp(r'^intro(duction)?\b', caseSensitive: false);
final _ending = RegExp(
  r'^(ed|ending|credits|end credits|closing|outro)\b|^ed\d',
  caseSensitive: false,
);
final _preview = RegExp(r'^(preview|next)\b', caseSensitive: false);
final _recap = RegExp(r'^(recap|previously)\b', caseSensitive: false);

/// The opening, recap and credits of a video, read from its chapter names, for
/// a server that marks none itself. Anime releases nearly always name them.
///
/// Credits with only a preview after them run to the end of the video, since
/// nothing of the episode is left. Credits with a scene after them stop there.
List<MediaSegment> segmentsFromChapters(
  String itemId,
  List<Map<String, dynamic>> chapters,
  Duration runtime,
) {
  if (chapters.length < 2 || runtime <= Duration.zero) return const [];
  final parts = [
    for (final chapter in chapters)
      (
        name: chapter['Name']?.toString().trim() ?? '',
        start: Duration(
          microseconds:
              ((chapter['StartPositionTicks'] as num?)?.toInt() ?? 0) ~/ 10,
        ),
      ),
  ]..sort((a, b) => a.start.compareTo(b.start));

  Duration endOf(int i) => i + 1 < parts.length ? parts[i + 1].start : runtime;
  final late = runtime * 0.6;
  bool within(int i, int minSeconds, int maxSeconds) {
    final length = (endOf(i) - parts[i].start).inSeconds;
    return length >= minSeconds && length <= maxSeconds;
  }

  // Where the previews that close the video begin.
  var tail = parts.length;
  while (tail > 0 && _preview.hasMatch(parts[tail - 1].name)) {
    tail--;
  }
  // "Intro" is the opening in some releases and the scene before it in others,
  // which name the opening as well.
  final hasOpening = parts.any(
    (p) => _opening.hasMatch(p.name) && p.start < late,
  );

  final segments = <MediaSegment>[];
  void add(MediaSegmentType type, Duration start, Duration end) =>
      segments.add(
        MediaSegment(
          id: 'chapter-${segments.length}-${start.inMilliseconds}',
          itemId: itemId,
          type: type,
          start: start,
          end: end,
        ),
      );

  var creditsEndIt = false;
  for (var i = 0; i < parts.length; i++) {
    final (:name, :start) = parts[i];
    final isLate = start >= late;
    // A finale can play the opening over its credits.
    if (isLate && (_ending.hasMatch(name) || _opening.hasMatch(name))) {
      if (!within(i, 20, 300)) continue;
      final endsIt = i + 1 >= tail;
      creditsEndIt = creditsEndIt || endsIt;
      add(MediaSegmentType.outro, start, endsIt ? runtime : endOf(i));
    } else if (!isLate &&
        (_opening.hasMatch(name) || (!hasOpening && _intro.hasMatch(name)))) {
      if (within(i, 20, 150)) add(MediaSegmentType.intro, start, endOf(i));
    } else if (!isLate && _recap.hasMatch(name) && within(i, 10, 300)) {
      add(MediaSegmentType.recap, start, endOf(i));
    }
  }
  // A preview after a last scene is where the next episode is offered.
  if (!creditsEndIt && tail > 0 && tail < parts.length) {
    add(MediaSegmentType.outro, parts[tail].start, runtime);
  }
  return segments;
}
