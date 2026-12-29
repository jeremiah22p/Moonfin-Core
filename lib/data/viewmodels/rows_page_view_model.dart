import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:server_core/server_core.dart' show ImageApi, MediaServerClient;

import '../../l10n/current_app_localizations.dart';
import '../../preference/user_preferences.dart';
import '../../ui/screens/home/home_row_source.dart';
import '../../ui/screens/home/home_view_model.dart';
import '../../ui/util/dusk_labels.dart';
import '../models/aggregated_item.dart';
import '../models/home_row.dart';
import '../services/row_data_source.dart';
import '../services/user_data_sync.dart';
import '../utils/blocked_ratings.dart';

/// One row of a [RowsPageViewModel]: what it asks the server for.
@immutable
class RowsPageQuery {
  const RowsPageQuery({
    required this.id,
    required this.title,
    required this.types,
    this.parentId,
    this.favorites = false,
    this.unwatched = false,
    this.sortBy = 'SortName',
    this.descending = false,
    this.pages = false,
    this.rowType = HomeRowType.pluginDynamic,
  });

  final String id;
  final String title;
  final List<String> types;
  final String? parentId;
  final bool favorites;
  final bool unwatched;
  final String sortBy;
  final bool descending;

  /// Whether the row goes on loading as it's scrolled. The rest are a short
  /// pick from the top of their order.
  final bool pages;
  final HomeRowType rowType;

  /// The rows of the library page for [libraryId], after Continue Watching.
  static List<RowsPageQuery> library(String libraryId, String name) => [
    RowsPageQuery(
      id: 'page_top_$libraryId',
      title: 'Top Picks',
      types: _titles,
      parentId: libraryId,
      unwatched: true,
      sortBy: 'CommunityRating,SortName',
      descending: true,
    ),
    RowsPageQuery(
      id: 'page_new_$libraryId',
      title: currentAppLocalizations().recentlyAdded,
      types: _titles,
      parentId: libraryId,
      sortBy: 'DateLastContentAdded,SortName',
      descending: true,
    ),
    RowsPageQuery(
      id: 'page_all_$libraryId',
      title: 'All $name',
      types: _titles,
      parentId: libraryId,
      pages: true,
    ),
  ];

  /// The rows of My Dusk, after Currently Watching.
  static List<RowsPageQuery> mine() => const [
    RowsPageQuery(
      id: 'page_my_list',
      title: DuskLabels.list,
      types: DuskLabels.listTypes,
      favorites: true,
      pages: true,
      rowType: HomeRowType.favorites,
    ),
  ];

  static const _titles = ['Series', 'Movie'];
}

/// The rows of a page that looks like Home but holds one library, or
/// what's yours. They always take All rows' look.
class RowsPageViewModel extends ChangeNotifier implements HomeRowSource {
  RowsPageViewModel({
    required MediaServerClient client,
    required UserPreferences prefs,
    required List<RowsPageQuery> queries,
    this.resumeFrom,
    this.resumeAll = false,
  }) : _client = client,
       _prefs = prefs,
       _queries = queries {
    userDataSync.addListener(_onUserDataChanged);
  }

  static const _pageSize = 20;

  final MediaServerClient _client;
  final UserPreferences _prefs;
  final List<RowsPageQuery> _queries;

  /// The library a Continue Watching row leads the page with, if any.
  final String? resumeFrom;

  /// Whether the page leads with what's being watched in every library.
  final bool resumeAll;

  List<HomeRow> _rows = const [];
  @override
  List<HomeRow> get rows => _rows;

  bool _isLoading = true;
  @override
  bool get isLoading => _isLoading;

  Object? _error;
  Object? get error => _error;

  /// How far into the server's list each row has read. The ratings filter can
  /// leave a row with fewer cards than that.
  final _read = <String, int>{};
  final _paging = <String>{};
  int _generation = 0;
  bool _disposed = false;

  String get _serverId => _client.baseUrl;

  Future<void> load() async {
    final generation = ++_generation;
    _isLoading = true;
    _error = null;
    notifyListeners();

    Object? failure;
    Future<HomeRow?> orNull(Future<HomeRow?> row) async {
      try {
        return await row;
      } catch (e) {
        failure = e;
        debugPrint('[RowsPage] Failed to load a row: $e');
        return null;
      }
    }

    final resume = resumeFrom;
    final loaded = await Future.wait([
      if (resume != null || resumeAll) orNull(_loadResume(resume)),
      for (final query in _queries) orNull(_loadRow(query)),
    ]);
    if (_disposed || generation != _generation) return;
    final fresh = [
      for (final row in loaded)
        if (row != null && row.items.isNotEmpty) row,
    ];
    // A reload that failed leaves the page as it was.
    if (failure == null || _rows.isEmpty) _rows = fresh;
    if (_rows.isEmpty) _error = failure;
    _isLoading = false;
    notifyListeners();
  }

  @override
  Future<void> refresh({
    bool preserveExisting = true,
    bool newMediaBar = false,
  }) {
    if (!preserveExisting) _rows = const [];
    return load();
  }

  /// What's been started and the next episodes of its shows, in one library or
  /// all of them,
  /// one card for each show, as Home has it.
  Future<HomeRow?> _loadResume(String? libraryId) async {
    final source = RowDataSource(_client);
    final (resume, nextUp) = await (
      libraryId == null
          ? source.loadResume(_serverId)
          : source.loadLibraryResume(libraryId, _serverId),
      libraryId == null
          ? source.loadNextUp(_serverId)
          : source.loadLibraryNextUp(libraryId, _serverId),
    ).wait;
    final items = HomeViewModel.onePerShow(
      HomeViewModel.appendNewArrivals(const [], [
        ..._prefs.filterContinueWatching(resume.items),
        ..._prefs.filterNextUp(nextUp.items),
      ]),
    );
    return resume.copyWith(
      items: items,
      totalCount: items.length,
      followsAllRows: true,
    );
  }

  Future<HomeRow?> _loadRow(RowsPageQuery query) async {
    final page = await _fetch(query, 0);
    _read[query.id] = page.read;
    return HomeRow(
      id: query.id,
      title: query.title,
      rowType: query.rowType,
      items: page.items,
      totalCount: query.pages && page.read < page.total
          ? page.total
          : page.items.length,
      followsAllRows: true,
    );
  }

  Future<({List<AggregatedItem> items, int read, int total})> _fetch(
    RowsPageQuery query,
    int startIndex,
  ) async {
    final response = await _client.itemsApi.getItems(
      parentId: query.parentId,
      includeItemTypes: query.types,
      isFavorite: query.favorites ? true : null,
      filters: query.unwatched ? const ['IsUnplayed'] : null,
      sortBy: query.sortBy,
      sortOrder: query.descending ? 'Descending' : 'Ascending',
      recursive: true,
      collapseBoxSetItems: false,
      startIndex: startIndex,
      limit: _pageSize,
      fields: RowDataSource.cardFields,
      enableImageTypes: RowDataSource.cardImageTypes,
      imageTypeLimit: 1,
    );
    final raw = (response['Items'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final filter = activeParentalFilter;
    final read = startIndex + raw.length;
    return (
      items: [
        for (final data in raw)
          if (!filter.isBlockedOrUnrated(data['OfficialRating']?.toString()))
            AggregatedItem(
              id: data['Id']?.toString() ?? '',
              serverId: _serverId,
              rawData: data,
            ),
      ],
      read: read,
      // An empty page is the end, whatever count came with it.
      total: raw.isEmpty
          ? read
          : (response['TotalRecordCount'] as num?)?.toInt() ?? read,
    );
  }

  @override
  Future<void> loadMoreForRow(int rowIndex) async {
    if (rowIndex < 0 || rowIndex >= _rows.length) return;
    final row = _rows[rowIndex];
    if (!row.hasMore) return;
    final query = _queries.where((q) => q.id == row.id).firstOrNull;
    if (query == null || !query.pages || !_paging.add(row.id)) return;
    final generation = _generation;
    try {
      final page = await _fetch(query, _read[row.id] ?? row.items.length);
      if (_disposed || generation != _generation) return;
      final index = _rows.indexWhere((r) => r.id == row.id);
      if (index < 0) return;
      _read[row.id] = page.read;
      final seen = {for (final item in _rows[index].items) item.id};
      final items = [
        ..._rows[index].items,
        for (final item in page.items)
          if (seen.add(item.id)) item,
      ];
      _rows = List.of(_rows)
        ..[index] = _rows[index].copyWith(
          items: items,
          totalCount: page.read < page.total ? page.total : items.length,
        );
      notifyListeners();
    } catch (e) {
      debugPrint('[RowsPage] Failed to load more for ${row.id}: $e');
    } finally {
      _paging.remove(row.id);
    }
  }

  /// Repaints watched marks and progress in place after playing something.
  void _onUserDataChanged() {
    List<HomeRow>? rows;
    for (var i = 0; i < _rows.length; i++) {
      final patched = userDataSync.applyAll(_rows[i].items);
      if (identical(patched, _rows[i].items)) continue;
      rows ??= List.of(_rows);
      rows[i] = _rows[i].copyWith(items: patched);
    }
    if (rows == null) return;
    _rows = rows;
    notifyListeners();
  }

  @override
  ImageApi imageApiForServer(String serverId) => _client.imageApi;

  @override
  bool get hasDeferredSections => false;

  @override
  void loadSectionsNear(Iterable<HomeRow> nearRows) {}

  @override
  void dispose() {
    _disposed = true;
    userDataSync.removeListener(_onUserDataChanged);
    super.dispose();
  }
}
