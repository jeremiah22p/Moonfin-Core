import 'dart:async';

import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:moonfin_design/moonfin_design.dart';
import 'package:playback_core/playback_core.dart';
import 'package:server_core/server_core.dart' show MediaServerClient;

import '../../../data/models/home_row.dart';
import '../../../data/repositories/mdblist_repository.dart';
import '../../../data/repositories/media_bar_repository.dart';
import '../../../data/services/media_server_client_factory.dart';
import '../../../data/utils/merged_copies.dart';
import '../../../data/viewmodels/media_bar_view_model.dart';
import '../../../data/viewmodels/rows_page_view_model.dart';
import '../../../l10n/app_localizations.dart';
import '../../../preference/user_preferences.dart';
import '../../navigation/destinations.dart';
import '../../navigation/route_lifecycle_observer.dart';
import '../../util/dusk_labels.dart';
import '../../util/error_message.dart';
import '../../widgets/modern_row.dart';
import '../../widgets/navigation_layout.dart';
import '../../widgets/quick_return_wrapper.dart';
import '../home/home_backdrop.dart';
import '../home/home_row_selection.dart';
import '../home/home_screen.dart';
import 'favorites_screen.dart';
import 'library_browse_screen.dart';

/// A movie or show library on a TV, laid out like Home. Everything else keeps
/// the grid.
class LibraryRowsPage extends StatefulWidget {
  const LibraryRowsPage({super.key, required this.libraryId, this.serverId});

  final String libraryId;
  final String? serverId;

  @override
  State<LibraryRowsPage> createState() => _LibraryRowsPageState();
}

class _LibraryRowsPageState extends State<LibraryRowsPage> {
  late final MediaServerClient _client =
      GetIt.instance<MediaServerClientFactory>().clientForServerOrActive(
        widget.serverId,
      );

  /// The library's name once it's known to be one of shows or movies, or null
  /// for one that keeps the grid.
  late final Future<String?> _name = _loadName();

  Future<String?> _loadName() async {
    // A library merged from several servers has no id to ask for.
    if (!usesTvRows || mergedLibraryType(widget.libraryId) != null) return null;
    try {
      final view = await _client.itemsApi.getItem(widget.libraryId);
      final type = view['CollectionType']?.toString().toLowerCase();
      if (type != 'tvshows' && type != 'movies') return null;
      return view['Name']?.toString() ?? '';
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<String?>(
    future: _name,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        // The menu is up from the start, so only what's under it changes.
        return usesTvRows
            ? Scaffold(
                backgroundColor: AppColorScheme.background,
                body: NavigationLayout(
                  activeRoute: Destinations.library(widget.libraryId),
                  pinTopToolbar: true,
                  child: const SizedBox.expand(),
                ),
              )
            : _grid();
      }
      final name = snapshot.data;
      if (name == null) return _grid();
      return RowsPage(
        client: _client,
        route: Destinations.library(widget.libraryId),
        queries: RowsPageQuery.library(widget.libraryId, name),
        libraryId: widget.libraryId,
      );
    },
  );

  Widget _grid() => LibraryBrowseScreen(
    libraryId: widget.libraryId,
    serverId: widget.serverId,
  );
}

/// My Dusk on a TV, laid out like Home: what's being watched, then My List.
/// Favorites everywhere else.
class FavoritesPage extends StatelessWidget {
  const FavoritesPage({super.key});

  @override
  Widget build(BuildContext context) => usesTvRows
      ? RowsPage(
          client: GetIt.instance<MediaServerClient>(),
          route: Destinations.allFavorites,
          queries: RowsPageQuery.mine(),
        )
      : const FavoritesScreen();
}

/// A page with Home's banner, rows and cards, holding one library's titles or
/// what's yours.
class RowsPage extends StatefulWidget {
  const RowsPage({
    super.key,
    required this.client,
    required this.route,
    required this.queries,
    this.libraryId,
  });

  final MediaServerClient client;
  final String route;
  final List<RowsPageQuery> queries;

  /// The library the page holds, or null for My Dusk.
  final String? libraryId;

  @override
  State<RowsPage> createState() => _RowsPageState();
}

class _RowsPageState extends State<RowsPage> with RouteAware {
  final _prefs = GetIt.instance<UserPreferences>();
  final _rowsKey = GlobalKey<HomeRowListState>();
  final _isScrolledToTop = ValueNotifier(true);
  final _hoverPaused = ValueNotifier(false);
  bool _onTop = true;
  late final _selection = HomeRowSelection(isOnTop: () => _onTop);

  late final _viewModel = RowsPageViewModel(
    client: widget.client,
    prefs: _prefs,
    queries: widget.queries,
    resumeFrom: widget.libraryId,
    resumeAll: widget.libraryId == null,
  );
  late final _mediaBar = MediaBarViewModel(
    PageMediaBarRepository(
      widget.client,
      _prefs,
      parentId: widget.libraryId,
      favoritesOnly: widget.libraryId == null,
    ),
    GetIt.instance<MdbListRepository>(),
    _prefs,
    widget.client,
    cacheScope: widget.route,
  );

  @override
  void initState() {
    super.initState();
    unawaited(_viewModel.load().then((_) => _focusMenuIfEmpty()));
    unawaited(_mediaBar.load());
  }

  /// An empty page has nothing to land on, so the remote starts on the menu.
  void _focusMenuIfEmpty() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_onTop) return;
      if (_viewModel.rows.isEmpty && _viewModel.error == null) {
        NavigationLayout.focusNavbarNotifier.value?.call();
      }
    });
  }

  @override
  void didPushNext() => _onTop = false;

  /// Back from a title or the player, where something may have been watched,
  /// or added to or taken out of My List.
  @override
  void didPopNext() {
    _onTop = true;
    unawaited(_refreshAfterReturn());
  }

  Future<void> _refreshAfterReturn() async {
    // Let the page finish sliding back before its rows change.
    await Future<void>.delayed(const Duration(milliseconds: 300));
    if (GetIt.instance.isRegistered<PlaybackManager>()) {
      try {
        await GetIt.instance<PlaybackManager>().lastStopReport.timeout(
          const Duration(seconds: 2),
          onTimeout: () {},
        );
      } catch (_) {}
    }
    if (!mounted) return;
    final before = _listIds();
    await _viewModel.refresh();
    if (!mounted) return;
    _rowsKey.currentState?.ensureFocusAfterReturnRefresh();
    _focusMenuIfEmpty();
    // A new load draws new slides, so the banner keeps the ones it has until
    // My List itself changes.
    if (widget.libraryId == null && !setEquals(before, _listIds())) {
      unawaited(_mediaBar.load(force: true));
    }
  }

  Set<String> _listIds() => {
    for (final row in _viewModel.rows)
      if (row.rowType == HomeRowType.favorites)
        for (final item in row.items) item.id,
  };

  @override
  void dispose() {
    _selection.dispose();
    _isScrolledToTop.dispose();
    _hoverPaused.dispose();
    _viewModel.dispose();
    _mediaBar.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final backdropStyle = _prefs.resolveHomeBackdropStyle();
    return Scaffold(
      backgroundColor: AppColorScheme.background,
      body: NavigationLayout(
        activeRoute: widget.route,
        showBackButton: true,
        pinTopToolbar: true,
        child: QuickReturnWrapper(
          isAtStart: _isScrolledToTop,
          onReturn: () => _rowsKey.currentState?.returnToTop(),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (backdropStyle != UserPreferences.homeBackdropOff)
                ValueListenableBuilder<String?>(
                  valueListenable: _selection.backdropUrl,
                  builder: (context, url, _) => HomeBackdrop(
                    url: url,
                    blurAmount: _prefs
                        .get(UserPreferences.browsingBackgroundBlurAmount)
                        .toDouble(),
                    style: backdropStyle,
                  ),
                ),
              const HomeGradientScrim(),
              Positioned.fill(
                child: RouteListener(
                  listener: this,
                  child: HomeRowList(
                    key: _rowsKey,
                    viewModel: _viewModel,
                    mediaBarViewModel: _mediaBar,
                    prefs: _prefs,
                    selectedItemNotifier: _selection.item,
                    onItemSelected: _selection.select,
                    isHoverPausedNotifier: _hoverPaused,
                    isScrolledToTopNotifier: _isScrolledToTop,
                    hostRoute: widget.route,
                    emptyBuilder: _buildEmpty,
                    showRowSubtitles: false,
                    onCardChanged: () => unawaited(_refreshAfterReturn()),
                    focusMemoryPrefix: '${widget.route}_',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmpty(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final error = _viewModel.error;
    final mine = widget.libraryId == null;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (error == null && mine) ...[
            Icon(
              Icons.nights_stay_outlined,
              size: 44,
              color: AppColorScheme.onSurface.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 12),
          ],
          Text(
            error != null
                ? describeError(error, l10n)
                : mine
                ? DuskLabels.emptyList
                : l10n.noItems,
            style: TextStyle(
              fontSize: 18,
              color: AppColorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
          if (error != null) ...[
            const SizedBox(height: 16),
            ElevatedButton(
              autofocus: true,
              onPressed: () => _viewModel.refresh(preserveExisting: false),
              child: Text(l10n.retry),
            ),
          ],
        ],
      ),
    );
  }
}
