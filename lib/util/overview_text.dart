
import 'package:jellyfin_preference/jellyfin_preference.dart';
import '../data/models/aggregated_item.dart';
import '../preference/detail_section_layout.dart';
import '../preference/user_preferences.dart';

final _htmlTag = RegExp(r'<\/?[a-z0-9]*\b[^>]*>', caseSensitive: false);
final _htmlEntity = RegExp(
  r'&(#x?[0-9a-f]+|[a-z][a-z0-9]*);',
  caseSensitive: false,
);

const _namedEntities = {
  'amp': '&',
  'lt': '<',
  'gt': '>',
  'quot': '"',
  'apos': "'",
  'nbsp': ' ',
};

/// Strips HTML tags and decodes named and numeric entities to their
/// characters. Unknown entities are left as is rather than dropped, so real
/// text is never silently removed. Null or empty input returns an empty string.
String cleanOverview(String? input) {
  if (input == null || input.isEmpty) return '';
  final withoutTags = input.replaceAll(_htmlTag, '');
  return withoutTags.replaceAllMapped(_htmlEntity, (match) {
    final entity = match[1]!.toLowerCase();
    if (entity.startsWith('#x')) {
      final code = int.tryParse(entity.substring(2), radix: 16);
      return code == null ? match[0]! : String.fromCharCode(code);
    }
    if (entity.startsWith('#')) {
      final code = int.tryParse(entity.substring(1));
      return code == null ? match[0]! : String.fromCharCode(code);
    }
    return _namedEntities[entity] ?? match[0]!;
  });
}

final _credit = RegExp(
  r'^(based on|adapted from|an adaptation of|adaptation of)\b',
  caseSensitive: false,
);
final _sentenceEnd = RegExp(r'[.!?]+["\u201d\u2019]?(?=\s)');
final _abbreviation = RegExp(
  r'(^|\s)(dr|mr|mrs|ms|st|vs|no|jr|sr|vol)\.$',
  caseSensitive: false,
);

/// [input] cut down to the few lines a banner or a card has room for: as many
/// whole sentences as fit in [maxChars], or the first one cut at a word. An
/// opening line that only says what the show is based on is skipped, since it
/// says nothing about the story.
String shortOverview(String? input, {int maxChars = 150}) {
  final text = cleanOverview(input).replaceAll(RegExp(r'\s+'), ' ').trim();
  if (text.isEmpty) return '';

  final sentences = <String>[];
  var start = 0;
  for (final end in _sentenceEnd.allMatches(text)) {
    final sentence = text.substring(start, end.end).trim();
    if (_abbreviation.hasMatch(sentence)) continue;
    sentences.add(sentence);
    start = end.end;
  }
  final rest = text.substring(start).trim();
  if (rest.isNotEmpty) sentences.add(rest);
  if (sentences.length > 1 && _credit.hasMatch(sentences.first)) {
    sentences.removeAt(0);
  }

  var short = sentences.first;
  for (final sentence in sentences.skip(1)) {
    if (short.length + 1 + sentence.length > maxChars) break;
    short = '$short $sentence';
  }
  if (short.length <= maxChars) return short;
  final cut = short.lastIndexOf(' ', maxChars - 1);
  final kept = short.substring(0, cut > 0 ? cut : maxChars - 1);
  return '${kept.replaceAll(RegExp(r'[\s,;:.\-]+$'), '')}\u2026';
}

const _knownGenres = {
  'action',
  'adventure',
  'animation',
  'biography',
  'comedy',
  'crime',
  'documentary',
  'drama',
  'family',
  'fantasy',
  'history',
  'horror',
  'music',
  'mystery',
  'psychological',
  'romance',
  'sci-fi',
  'science fiction',
  'slice of life',
  'sports',
  'supernatural',
  'thriller',
  'war',
  'western',
};

/// The one genre a short info line names. Anime metadata mixes tags such as
/// "fictional location" in with the genres, so a known genre goes first, and
/// "Animation" only when nothing says more.
String? mainGenre(List<String> genres) {
  String? pick;
  for (final genre in genres) {
    final key = genre.trim().toLowerCase();
    if (!_knownGenres.contains(key)) continue;
    if (key != 'animation') {
      pick = genre;
      break;
    }
    pick ??= genre;
  }
  pick ??= genres.firstOrNull;
  final name = pick?.trim() ?? '';
  return name.isEmpty ? null : name[0].toUpperCase() + name.substring(1);
}

/// The overview a details page shows for [item], with its markup stripped, or
/// null when it has none or the viewer hid it.
String? detailOverview(
  AggregatedItem item,
  UserPreferences prefs, {
  bool isSeerr = false,
}) {
  if (hidesMediaDescription(
    itemType: item.type,
    prefs: prefs,
    isSeerr: isSeerr,
  )) {
    return null;
  }
  final overview = cleanOverview(item.overview).trim();
  return overview.isEmpty ? null : overview;
}

/// The tagline a details page shows for [item], or null when it has none or
/// the Tagline section is off.
String? detailTagline(AggregatedItem item, DetailSectionVisibility sections) {
  if (!sections.shows(DetailSection.tagline)) return null;
  final tagline = item.tagline?.trim();
  return tagline == null || tagline.isEmpty ? null : tagline;
}

/// The biography a person's page shows, with its markup stripped, or null
/// when they have none or the Biography section is off.
String? detailBiography(
  AggregatedItem item,
  DetailSectionVisibility sections,
) {
  if (!sections.shows(DetailSection.biography)) return null;
  final biography = cleanOverview(item.overview).trim();
  return biography.isEmpty ? null : biography;
}

/// Whether the plot summary is being held back from someone avoiding spoilers
/// or opting out of descriptions on video detail pages. Kids Mode hides it on
/// every video page, Seerr ones included, and never on other pages.
bool hidesMediaDescription({
  required String? itemType,
  UserPreferences? prefs,
  bool? hideMediaDescription,
  bool isSeerr = false,
}) {
  if (prefs == null) {
    return !isSeerr &&
        (hideMediaDescription ?? false) &&
        (itemType == 'Movie' || itemType == 'Episode');
  }
  final kids = prefs.get(UserPreferences.kidsModeEnabled);
  if (isSeerr && !kids) return false;
  return switch (itemType) {
    'Movie' =>
      kids ||
          _resolvedHideFlag(
            prefs,
            UserPreferences.hideDetailsMediaDescriptionMovie,
          ),
    'Series' =>
      kids || prefs.get(UserPreferences.hideDetailsMediaDescriptionShow),
    'Season' =>
      kids || prefs.get(UserPreferences.hideDetailsMediaDescriptionSeason),
    'Episode' =>
      kids ||
          _resolvedHideFlag(
            prefs,
            UserPreferences.hideDetailsMediaDescriptionEpisode,
          ),
    'BoxSet' =>
      kids || prefs.get(UserPreferences.hideDetailsMediaDescriptionBoxSet),
    _ => false,
  };
}

bool _resolvedHideFlag(UserPreferences prefs, Preference<bool> pref) =>
    prefs.containsPreference(pref)
        ? prefs.get(pref)
        : prefs.get(UserPreferences.hideDetailsMediaDescription);
