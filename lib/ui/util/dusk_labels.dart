import '../widgets/modern_row.dart' show usesTvRows;

/// What the TV app calls its own pages. Changing a name here changes it
/// everywhere.
abstract final class DuskLabels {
  /// The page with what's being watched and My List.
  static const mine = 'Night Shelf';
  static const categories = 'Categories';

  /// The row of what's started and up next.
  static const watching = 'Currently Watching';
  static const hideFromWatching = 'Hide from Currently Watching';

  static const list = 'My List';
  static const addToList = 'Add to My List';
  static const removeFromList = 'Remove from My List';
  static const emptyList =
      'Nothing here yet. Pick My List on a show to save it for later.';

  static const exitTitle = 'Leave Dusk?';
  static const exitMessage = 'Everything will be right where you left it.';
  static const exitStay = 'Stay';
  static const exitLeave = 'Leave';

  /// What My List holds. The server keeps them as its favorites.
  static const listTypes = ['Series', 'Movie', 'BoxSet', 'Season', 'Episode'];

  /// Whether [type] is saved to My List here, rather than being a favorite as
  /// a person or a song is.
  static bool savesToList(String? type) =>
      usesTvRows && listTypes.contains(type);
}
