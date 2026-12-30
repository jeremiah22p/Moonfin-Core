import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/widgets.dart';
import 'package:get_it/get_it.dart';
import 'package:server_core/server_core.dart';

import '../../preference/user_preferences.dart';
import '../../ui/widgets/mediabar/media_bar_layout.dart';
import '../../util/image_fetch_priority.dart';
import '../models/aggregated_item.dart';
import '../models/gallery_detail.dart';
import '../models/media_bar_slide_item.dart';
import '../models/media_bar_state.dart';
import '../repositories/mdblist_repository.dart';
import '../repositories/media_bar_repository.dart';
import '../services/media_bar_cache_store.dart';
import '../services/plugin_sync_service.dart';

class MediaBarViewModel extends ChangeNotifier {
  final MediaBarRepository _repository;
  final MdbListRepository _mdbListRepository;
  final UserPreferences _prefs;
  final MediaServerClient _client;
  final MediaBarCacheStore _cache;

  /// Holds one title at a time instead of a set to page through. The next one
  /// comes with [showNext].
  final bool _oneTitle;

  /// With [_oneTitle], every title in the order they'll be shown. The one on
  /// screen is last, so it comes around again after all the others.
  List<MediaBarSlideItem> _queue = const [];

  /// Keeps another page's saved slides apart from Home's.
  final String _cacheScope;

  MediaBarState _state = const MediaBarLoading();
  MediaBarState get state => _state;

  final _ratings = <String, Map<String, double>>{};
  final _galleryDetails = <String, GalleryDetail>{};
  final _galleryDetailInFlight = <String>{};
  final _ratingsInFlight = <String>{};
  bool _isLoading = false;
  bool _reloadAfterLoad = false;
  int _loadGeneration = 0;

  String get baseUrl => _client.baseUrl;

  late String _lastMode;
  late String _lastContentType;
  late String _lastItemCount;
  late String _lastSources;
  late bool _lastDrawsRatings;
  PluginSyncService? _sync;
  bool _lastPluginAvailable = false;

  List<MediaBarSlideItem> get items =>
      _state is MediaBarReady ? (_state as MediaBarReady).items : const [];

  Map<String, double> ratingsFor(String itemId) => _ratings[itemId] ?? const {};

  // Outside titles aren't on the server, so there is no item to read.
  bool _isExternal(String itemId) =>
      items.any((item) => item.itemId == itemId && item.isExternal);

  Future<void> ensureRatings(String itemId) async {
    if (itemId.isEmpty) return;
    if (!_prefs.get(UserPreferences.mediaBarEnableAdditionalRatings)) return;
    if (!drawnMediaBarStyle(_prefs).drawsRatings) return;
    if (_ratings.containsKey(itemId)) return;
    if (!_ratingsInFlight.add(itemId)) return;
    try {
      final item = items.where((i) => i.itemId == itemId).firstOrNull;
      if (item == null) return;
      await _loadItemRatings(item);
      if (_ratings.containsKey(itemId)) {
        notifyListeners();
      }
    } finally {
      _ratingsInFlight.remove(itemId);
    }
  }

  GalleryDetail? galleryDetailFor(String itemId) => _galleryDetails[itemId];

  Future<void> ensureGalleryDetail(String itemId) async {
    if (itemId.isEmpty) return;
    if (_galleryDetails.containsKey(itemId)) return;
    if (_isExternal(itemId)) return;
    if (!_galleryDetailInFlight.add(itemId)) return;

    try {
      final raw = await _client.itemsApi.getItem(itemId);
      if (raw.isEmpty) return;
      final aggregated = AggregatedItem(
        id: itemId,
        serverId: raw['ServerId']?.toString() ?? '',
        rawData: raw,
      );
      _galleryDetails[itemId] = GalleryDetail.fromItem(itemId, aggregated);
      notifyListeners();
    } catch (_) {
    } finally {
      _galleryDetailInFlight.remove(itemId);
    }
  }

  MediaBarViewModel(
    this._repository,
    this._mdbListRepository,
    this._prefs,
    this._client, {
    MediaBarCacheStore? cache,
    String cacheScope = '',
    bool oneTitle = false,
  }) : _oneTitle = oneTitle,
       _cache = cache ?? _defaultCache(cacheScope, oneTitle: oneTitle),
       _cacheScope = cacheScope {
    _lastMode = UserPreferences.normalizeMediaBarMode(
      _prefs.effectiveMediaBarMode,
    );
    _lastContentType = _prefs.get(UserPreferences.mediaBarContentType);
    _lastItemCount = _prefs.get(UserPreferences.mediaBarItemCount);
    _lastSources = _sources();
    _lastDrawsRatings = drawnMediaBarStyle(_prefs).drawsRatings;
    _prefs.addListener(_onPrefsChanged);
    if (GetIt.instance.isRegistered<PluginSyncService>()) {
      _sync = GetIt.instance<PluginSyncService>();
      _lastPluginAvailable = _sync!.pluginAvailable;
      _sync!.addListener(_onPluginChanged);
    }
  }

  static MediaBarCacheStore _defaultCache(
    String scope, {
    required bool oneTitle,
  }) => oneTitle
      // Kept long enough to know what was up last time after a break, and in
      // a file per kind of page so a library doesn't lose Home's place.
      ? MediaBarCacheStore(
          fileName: scope.isEmpty
              ? 'media_bar_cache.json'
              : 'media_bar_page_cache.json',
          maxAge: const Duration(days: 30),
        )
      : MediaBarCacheStore();

  // The bar can load before Moonbase answers its ping, and picked outside
  // lists need Moonbase, so they get another go once it does.
  void _onPluginChanged() {
    final available = _sync!.pluginAvailable;
    if (available == _lastPluginAvailable) return;
    _lastPluginAvailable = available;
    if (available &&
        _prefs.get(UserPreferences.mediaBarExternalLists).isNotEmpty) {
      load(force: true);
    }
  }

  /// Everything that picks which titles the bar draws from, and the new
  /// release banner those titles carry.
  String _sources() => [
    ...[
      UserPreferences.mediaBarSourceType,
      UserPreferences.mediaBarSortOrder,
      UserPreferences.mediaBarLibraryIds,
      UserPreferences.mediaBarCollectionIds,
      UserPreferences.mediaBarExcludedGenres,
      UserPreferences.mediaBarExternalLists,
      UserPreferences.blockedParentalRatings,
    ].map(_prefs.get),
    _prefs.get(UserPreferences.mediaBarNewReleaseBanner),
    _prefs.get(UserPreferences.mediaBarNewReleaseDays),
    _prefs.get(UserPreferences.mediaBarNewReleaseKinds),
    _prefs.get(UserPreferences.mediaBarNewMovieDays),
    _prefs.get(UserPreferences.mediaBarNewMovieDetail),
    _prefs.get(UserPreferences.mediaBarFollowedFirst),
    _prefs.get(UserPreferences.hideWatchedInRecentRows),
    _prefs.get(UserPreferences.recentlyReleasedSeriesType),
  ].join('|');

  void _onPrefsChanged() {
    // A theme's tree can take the bar over from a style that draws no ratings
    // without anything reloading, so the slides look theirs up then.
    final drawsRatings = drawnMediaBarStyle(_prefs).drawsRatings;
    if (drawsRatings && !_lastDrawsRatings) _loadRatings(items);
    _lastDrawsRatings = drawsRatings;
    final mode = UserPreferences.normalizeMediaBarMode(
      _prefs.effectiveMediaBarMode,
    );
    final contentType = _prefs.get(UserPreferences.mediaBarContentType);
    final itemCount = _prefs.get(UserPreferences.mediaBarItemCount);
    final sources = _sources();

    if (mode != _lastMode ||
        contentType != _lastContentType ||
        itemCount != _lastItemCount ||
        sources != _lastSources) {
      _lastMode = mode;
      _lastContentType = contentType;
      _lastItemCount = itemCount;
      _lastSources = sources;
      load(force: true);
    }
  }

  bool _disposed = false;

  /// A page's own bar goes away with it, which can be while it still loads.
  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _prefs.removeListener(_onPrefsChanged);
    _sync?.removeListener(_onPluginChanged);
    super.dispose();
  }

  Future<void> load({
    BuildContext? context,
    bool preserveCurrent = true,
    bool force = false,
  }) async {
    if (_state is! MediaBarLoading && !force) return;
    if (_isLoading) {
      // A forced load asks for different titles than the one running, so it
      // runs once that one is done rather than being dropped.
      _reloadAfterLoad = _reloadAfterLoad || force;
      return;
    }
    _isLoading = true;
    final loadGeneration = ++_loadGeneration;
    var previousReady = _state is MediaBarReady
        ? _state as MediaBarReady
        : null;
    final cacheKey = _cacheKey();
    if (!preserveCurrent || previousReady == null) {
      _state = const MediaBarLoading();
      notifyListeners();
    }

    final fresh = _repository.loadItems();
    try {
      var fromCache = false;
      if (previousReady == null) {
        // The saved slides are read while the load runs. A load that fails
        // first still reaches the await below.
        fresh.ignore();
        final cached = await _cache.read(cacheKey, _client.accessToken);
        if (cached != null &&
            loadGeneration == _loadGeneration &&
            _state is MediaBarLoading) {
          fromCache = true;
          if (_oneTitle) {
            _present(cached.first, cached);
            previousReady = MediaBarReady([cached.first]);
            unawaited(_saveForNextStart(cacheKey, _queue));
          } else {
            previousReady = MediaBarReady(cached);
            _state = previousReady;
            notifyListeners();
            _keepLookupsFor(cached);
            _loadRatings(cached);
          }
        }
      }

      final nextState = await fresh;
      if (loadGeneration != _loadGeneration || _reloadAfterLoad) return;

      if (_oneTitle && nextState is MediaBarReady) {
        _presentFresh(
          nextState.items,
          cacheKey,
          // What's up now stays up, unless it was replaced on purpose.
          showing: _showing ?? previousReady?.items.firstOrNull,
          mayBeLeftOut: fromCache && _isRandomSource,
        );
        return;
      }

      // A new random draw would swap the slide out from under the viewer, so
      // it waits on disk for the next start instead.
      if (fromCache && nextState is MediaBarReady && _isRandomSource) {
        unawaited(_saveForNextStart(cacheKey, nextState.items));
        return;
      }

      if (nextState is MediaBarError &&
          previousReady != null &&
          preserveCurrent) {
        _state = previousReady;
      } else {
        _state = nextState;
      }

      notifyListeners();

      if (_state is MediaBarReady) {
        _keepLookupsFor((_state as MediaBarReady).items);
        _loadRatings((_state as MediaBarReady).items);
        _loadNewReleases((_state as MediaBarReady).items, cacheKey);
      }
    } finally {
      _isLoading = false;
      if (_reloadAfterLoad) {
        _reloadAfterLoad = false;
        load(force: true);
      }
    }
  }

  MediaBarSlideItem? get _showing => items.firstOrNull;

  /// Puts [item] up on its own and sends it to the back of [all].
  void _present(MediaBarSlideItem item, List<MediaBarSlideItem> all) {
    _queue = [
      for (final other in all)
        if (other.itemId != item.itemId) other,
      item,
    ];
    _state = MediaBarReady([item]);
    notifyListeners();
    _keepLookupsFor([item]);
    _loadRatings([item]);
  }

  /// Takes in a new load without changing the title on screen, unless it isn't
  /// one of the titles anymore. [mayBeLeftOut] is for a random draw, which can
  /// miss a title that's still there.
  void _presentFresh(
    List<MediaBarSlideItem> fresh,
    String cacheKey, {
    required MediaBarSlideItem? showing,
    required bool mayBeLeftOut,
  }) {
    if (fresh.isEmpty) {
      _queue = const [];
      _state = const MediaBarReady([]);
      notifyListeners();
      return;
    }
    final same = showing == null
        ? null
        : fresh.where((item) => item.itemId == showing.itemId).firstOrNull ??
              (mayBeLeftOut ? showing : null);
    if (same != null && _state is MediaBarReady) {
      // New titles go next. The rest keep their turn, so a random draw still
      // goes through all of them before one comes back.
      final byId = {for (final item in fresh) item.itemId: item}
        ..remove(same.itemId);
      final waiting = [
        for (final item in _queue) ?byId.remove(item.itemId),
      ];
      _queue = [...byId.values, ...waiting, same];
    } else {
      _present(same ?? fresh.first, fresh);
    }
    unawaited(_saveForNextStart(cacheKey, _queue));
  }

  /// Moves on to the next title, for each time someone comes back to the app.
  void showNext() {
    if (!_oneTitle || _state is! MediaBarReady || _queue.length < 2) return;
    _present(_queue.first, _queue);
    unawaited(_saveForNextStart(_cacheKey(), _queue));
  }

  bool get _isRandomSource =>
      _prefs.get(UserPreferences.mediaBarSourceType) ==
      UserPreferences.mediaBarSourceRandom;

  String _cacheKey() => [
    if (_cacheScope.isNotEmpty) _cacheScope,
    _client.baseUrl,
    _client.userId,
    _lastMode,
    _lastContentType,
    _lastItemCount,
    _lastSources,
    _prefs.resolveDevicePerformanceTier().name,
  ].join('|');

  Future<List<MediaBarSlideItem>> _withNewReleases(
    List<MediaBarSlideItem> items,
  ) async {
    final releases = await _repository.loadNewReleases(items);
    if (releases.isEmpty) return items;
    return [
      for (final item in items)
        if (releases[item.itemId] case final release?)
          item.withNewRelease(release)
        else
          item,
    ];
  }

  Future<void> _loadNewReleases(
    List<MediaBarSlideItem> items,
    String cacheKey,
  ) async {
    final labeled = await _withNewReleases(items);
    final state = _state;
    if (state is! MediaBarReady || !identical(state.items, items)) return;
    unawaited(_cache.write(cacheKey, labeled, _client.accessToken));
    if (identical(labeled, items)) return;
    _state = MediaBarReady(labeled, labelsOnly: true);
    notifyListeners();
  }

  Future<void> _saveForNextStart(
    String cacheKey,
    List<MediaBarSlideItem> items,
  ) async {
    try {
      final labeled = await _withNewReleases(items);
      if (_oneTitle) {
        // Another title went up while the labels loaded, and saved its own.
        if (!identical(items, _queue)) return;
        _queue = labeled;
        final state = _state;
        if (state is MediaBarReady &&
            !identical(state.items.first, labeled.last) &&
            state.items.first.itemId == labeled.last.itemId) {
          _state = MediaBarReady([labeled.last], labelsOnly: true);
          notifyListeners();
        }
      }
      await _cache.write(cacheKey, labeled, _client.accessToken);
      final first = labeled.first;
      // The next start opens on this slide, so its art is fetched to disk now
      // rather than while someone waits for it.
      for (final url in [
        first.backdropUrl,
        first.logoUrl,
        first.posterUrl,
        first.bannerUrl,
      ]) {
        if (url == null || !url.startsWith('http')) continue;
        final manager = CachedNetworkImageProvider.defaultCacheManager;
        final key = CachedNetworkImageProvider.cacheKeyFor?.call(url) ?? url;
        if (await manager.getFileFromCache(key) != null) continue;
        await manager.downloadFile(
          url,
          key: key,
          authHeaders: artworkFetchHeaders(url, ImageFetchPriority.low),
        );
      }
    } catch (_) {}
  }

  /// Drops the ratings and details of slides [items] no longer holds, so a
  /// reload keeps what the slides that stay already have.
  void _keepLookupsFor(List<MediaBarSlideItem> items) {
    final ids = {for (final item in items) item.itemId};
    _ratings.removeWhere((id, _) => !ids.contains(id));
    _galleryDetails.removeWhere((id, _) => !ids.contains(id));
  }

  Future<void> _loadRatings(List<MediaBarSlideItem> items) => Future.wait([
    for (final item in items)
      if (item.tmdbId != null) ensureRatings(item.itemId),
  ]);

  Future<void> _loadItemRatings(MediaBarSlideItem item) async {
    try {
      final tmdbId = await _mdbListRepository.resolveTmdbId(
        itemId: item.itemId,
        serverId: item.serverId,
        knownTmdbId: item.tmdbId,
      );
      if (tmdbId == null) return;
      final result = await _mdbListRepository.getRatings(
        tmdbId: tmdbId,
        mediaType: item.itemType,
      );
      if (result != null && result.isNotEmpty) {
        _ratings[item.itemId] = result;
      }
    } catch (_) {}
  }
}
