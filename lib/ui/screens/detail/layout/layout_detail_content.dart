import 'package:flutter/material.dart';
import 'package:moonfin_design/moonfin_design.dart';

import '../../../../data/models/aggregated_item.dart';
import '../../../../data/viewmodels/item_detail_view_model.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../preference/detail_section_layout.dart';
import '../../../../preference/preference_constants.dart';
import '../../../../preference/user_preferences.dart';
import '../../../../util/platform_detection.dart';
import '../../../layout_tree/layout_focus.dart';
import '../../../layout_tree/layout_scrim.dart';
import '../../../layout_tree/layout_tree_view.dart';
import '../../../layout_tree/screen_layout.dart';
import '../../../widgets/bottom_nav/bottom_navbar.dart';
import '../../../widgets/modern_row.dart' show usesTvRows;
import '../../../widgets/navigation_layout.dart';
import '../../../widgets/seerr/seerr_facts.dart';
import '../detail_hold.dart';
import '../detail_layout_metrics.dart';
import '../detail_page.dart';
import '../spotlight/spotlight_images.dart';
import '../stage/stage_detail_content.dart';
import 'detail_layout.dart';
import 'detail_tab_strip.dart';

/// The detail page laid out by the active theme's tree. It has Stage's
/// parts, as blocks the tree places, and D-pad focus moves between them the
/// way the tree is built.
class LayoutDetailContent extends StageDetailContent {
  final LayoutContainer root;

  const LayoutDetailContent({
    super.key,
    required this.root,
    required super.viewModel,
    required super.prefs,
    required super.backdropUrl,
    super.selectedMediaSourceId,
    required super.onSelectedMediaSourceChanged,
    super.initialFocusNode,
    super.autoPlay,
    required super.actionsExpanded,
    required super.onActionsExpandedChanged,
    super.onToggleNavbar,
    super.onCollapseBiography,
    super.onPlayFromChapter,
  });

  @override
  State<LayoutDetailContent> createState() => _LayoutDetailContentState();
}

/// What a page laid out by a tree shares: focus through the tree, the
/// buttons, the poster and the backdrop, and the scrolling page around the
/// blocks.
abstract class LayoutPageState<T extends LayoutDetailContent>
    extends StagePageState<T>
    with LayoutTreeFocus<T> {
  @override
  bool get scrollsAtOnce => true;

  @override
  LayoutContainer get focusTree => widget.root;

  bool _focusedFirst = false;
  String? _personBackdropFor;
  String? _personBackdrop;

  /// Most people have no backdrop of their own, so a person's page borrows
  /// one of their titles' backdrops, picked once per person.
  @override
  String? ownBackdropUrl(AggregatedItem item) {
    final own = super.ownBackdropUrl(item);
    if (own != null || item.type != 'Person') return own;
    if (_personBackdropFor != item.id || _personBackdrop == null) {
      _personBackdrop = randomPersonLocalBackdrop(widget.viewModel);
      _personBackdropFor = item.id;
    }
    return _personBackdrop;
  }

  /// With no button holding the page's first focus, such as a Seerr title
  /// with nothing left to request, focus starts on the first stop down the
  /// tree once there's one.
  void focusFirstStopWithoutButtons(Map<String, List<FocusNode>> stops) {
    if (_focusedFirst ||
        PlatformDetection.useMobileUi ||
        !widget.viewModel.actionsSettled) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _focusedFirst) return;
      final focused = FocusManager.instance.primaryFocus;
      if (widget.initialFocusNode?.context?.mounted == true ||
          (focused != null && focused is! FocusScopeNode)) {
        _focusedFirst = true;
        return;
      }
      for (final id in widget.root.blockIds) {
        final stop = stops[id]?.firstOrNull;
        final at = stop?.context;
        if (stop != null && at != null && at.mounted) {
          _focusedFirst = true;
          stop.requestFocus();
          // The whole row the stop starts, scrolled only as far as it takes,
          // so the title stays on screen.
          return reveal(
            Scrollable.maybeOf(at, axis: Axis.horizontal)?.context ?? at,
          );
        }
      }
    });
  }

  @override
  FocusNode stopEntry(FocusNode node) => entryFor(node);

  @override
  void focusStop(FocusNode stop) => goTo(stop);

  /// With nothing in the tree that way, Up goes to a toolbar along the top
  /// and the way to a sidebar goes to the sidebar.
  @override
  bool leaveTree(TraversalDirection direction) {
    if (NavigationLayout.focusNavbarNotifier.value == null) return false;
    if (direction == TraversalDirection.up && navbarIsTop) {
      toNavbar();
      return true;
    }
    final towardSidebar =
        direction ==
        (Directionality.of(context) == TextDirection.rtl
            ? TraversalDirection.right
            : TraversalDirection.left);
    if (towardSidebar &&
        widget.prefs.get(UserPreferences.navbarPosition) ==
            NavbarPosition.left) {
      toSidebar();
      return true;
    }
    return false;
  }

  /// [blocks] laid out by the tree on a scrolling page over the backdrop,
  /// with each focusable block's [stops] from top to bottom. [root] stands in
  /// for the theme's own tree.
  Widget treePage(
    AggregatedItem item,
    Map<String, Widget> blocks,
    Map<String, List<FocusNode>> stops, {
    required bool landscape,
    LayoutContainer? root,
  }) {
    final tree = root ?? widget.root;
    // Rewired with the page, since which sections exist depends on what
    // loaded.
    wireBlocks(blocks.keys.toSet(), stops);
    final top = stageTopInset(context);
    final side = stageLeadingInset(
      context,
      landscape: landscape,
      prefs: widget.prefs,
    );
    final page = SingleChildScrollView(
      controller: pageScroll,
      padding: EdgeInsets.fromLTRB(
        side,
        top,
        landscape ? 48 : side,
        bottomNavContentPadding(context, landscape ? 48 : 32),
      ),
      child: LayoutTreeView(
        root: tree,
        blocks: blocks,
        fill: detailsFillBlocks,
        previewScreen: item.type == 'Person' ? 'person' : 'details',
      ),
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        if (tree.blockIds.contains('backdrop'))
          ColoredBox(color: AppColorScheme.background)
        else ...[
          pageBackdrop(
            item,
            widget.backdropUrl,
            landscape: landscape,
            scrim: landscape ? LayoutScrim.start : LayoutScrim.flat,
          ),
          if (landscape) ...[
            // The foot fades into the page, where the rows start.
            scrimLayer(LayoutScrim.bottom, AppColorScheme.background),
            // Further down, the rows run over the picture, so it steps back.
            ListenableBuilder(
              listenable: pageScroll,
              builder: (context, child) {
                final offset = pageScroll.hasClients ? pageScroll.offset : 0.0;
                return Opacity(
                  opacity: (offset / 320).clamp(0.0, 0.85),
                  child: child,
                );
              },
              child: ColoredBox(color: AppColorScheme.background),
            ),
          ],
        ],
        if (landscape) page else DetailHold(child: page),
      ],
    );
  }

  Map<String, Widget> sectionBlocks(
    Map<String, List<DetailPageSection>> focusable,
    bool landscape,
  ) => {
    for (final MapEntry(:key, :value) in focusable.entries)
      key: focusBlock(key, stack(value, landscape)),
  };

  Map<String, List<FocusNode>> sectionStops(
    Map<String, List<DetailPageSection>> focusable,
  ) => {
    for (final MapEntry(:key, :value) in focusable.entries)
      key: [for (final s in value) ?s.node],
  };

  Widget stack(List<DetailPageSection> parts, bool landscape) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 0; i < parts.length; i++) ...[
        if (i > 0) SizedBox(height: detailRowGap(landscape: landscape)),
        parts[i].child,
      ],
    ],
  );

  @override
  void moveUp(FocusNode node) => stepStop(node, -1);

  @override
  void moveDown(FocusNode node) => stepStop(node, 1);

  @override
  KeyEventResult rowEndRight(FocusNode node) {
    final id = blockOf(node);
    if (id != null) leaveBlock(id, TraversalDirection.right);
    return KeyEventResult.handled;
  }

  /// Up from a circle goes to the button above it. Up from the top line of
  /// buttons leaves the block.
  void _onUpProxyFocus(bool focused) {
    if (!focused) return;
    final play = widget.initialFocusNode;
    final from = lastActionFocus;
    final origin = from != null && from.context?.mounted == true ? from : play;
    if (origin != play && origin != null) {
      final above = actionNeighbor(origin, down: false);
      if (above != null) return above.requestFocus();
    }
    // Nothing above, so focus goes back rather than staying on the proxy.
    if (!leaveBlock(
      'actions',
      TraversalDirection.up,
      origin: focusRect(origin),
    )) {
      origin?.requestFocus();
    }
  }

  // A narrow cell stacks the circles under a full width Play, the way Stage
  // does beside its poster.
  Widget actions(bool landscape) => LayoutBuilder(
    builder: (context, constraints) => stageActions(
      landscape: landscape,
      fullWidthPrimary: constraints.maxWidth < detailsNarrowActions,
      rowMaxWidth: landscape ? constraints.maxWidth : null,
      onUpProxyFocus: _onUpProxyFocus,
      downOut: () => leaveBlock('actions', TraversalDirection.down),
      onArrowRightAtEnd: () => leaveBlock('actions', TraversalDirection.right),
      onArrowLeftAtStart: () => leaveBlock('actions', TraversalDirection.left),
    ),
  );

  Widget poster(AggregatedItem item, bool landscape) => layoutFixedWidth(
    stagePosterWidth(MediaQuery.sizeOf(context), landscape: landscape),
    (width) => posterFor(item, width, key: const ValueKey('layout-poster')),
  );

  /// The backdrop as a block of its own, filling an overlay or standing as a
  /// wide picture anywhere else.
  Widget placedBackdrop(AggregatedItem item, bool landscape) => layoutPicture(
    pageBackdrop(
      item,
      widget.backdropUrl,
      landscape: landscape,
      scrim: layoutScrimOf(widget.root.block('backdrop'), LayoutScrim.flat),
      alignment: layoutPositionOf(widget.root.block('backdrop')),
    ),
  );
}

/// One tab of a details page on a TV, and the blocks it shows.
typedef _DetailTab = ({String id, String label, List<String> blocks});

/// The blocks that stay above the tabs: the picture, the title and the
/// buttons.
const _heroBlocks = {
  'backdrop',
  'poster',
  'title',
  'info',
  'overview',
  'actions',
};

class _LayoutDetailContentState extends LayoutPageState<LayoutDetailContent> {
  /// Where the tabs come to rest once the viewer moves down to them, as a
  /// share of the screen's height. It leaves room for a show's seasons and
  /// episodes under them, so nothing below the tabs has to scroll.
  static const _tabsRestAt = 0.2;

  final _tabsKey = GlobalKey();

  /// The tab the viewer picked. The first one is open until they pick.
  String? _pickedTab;

  /// The page's tree while its sections are tabs, or null when they run down
  /// the page the way the theme laid them out.
  LayoutContainer? _tabTree;

  /// The way into each block under the tabs, top one first.
  List<FocusNode> _openTabStops = const [];

  /// Row titles that would only repeat the open tab.
  Set<String> _tabTitles = const {};

  ItemDetailViewModel get _vm => widget.viewModel;

  @override
  LayoutContainer get focusTree => _tabTree ?? widget.root;

  @override
  String sectionTitle(String title) =>
      _tabTitles.contains(title) ? '' : super.sectionTitle(title);

  /// The page has two resting places, the title or the tabs, so it glides
  /// between those rather than to whatever took focus.
  void _settle({required bool onTabs}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _tabTree == null || !pageScroll.hasClients) return;
      final position = pageScroll.position;
      var target = 0.0;
      if (onTabs) {
        final page = position.context.storageContext.findRenderObject();
        final tabs = _tabsKey.currentContext?.findRenderObject();
        if (page is! RenderBox || tabs is! RenderBox) return;
        if (!page.attached || !tabs.attached) return;
        final y = tabs.localToGlobal(Offset.zero, ancestor: page).dy;
        target = pageScroll.offset + y - page.size.height * _tabsRestAt;
      }
      target = target.clamp(0.0, position.maxScrollExtent);
      if ((target - pageScroll.offset).abs() < 1) return;
      pageScroll.animateTo(
        target,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  @override
  void goTo(FocusNode? section) {
    // Only a second row under a tab can be past the bottom of the screen.
    final below = section == null ? -1 : _openTabStops.indexOf(section);
    if (_tabTree == null || section == null || below > 0) {
      return super.goTo(section);
    }
    final node = entryFor(section);
    if (node.context?.mounted != true) return;
    node.requestFocus();
    _settle(onTabs: below == 0 || section == pageNode('tabs'));
  }

  @override
  void reveal(BuildContext section) {
    if (_tabTree == null) super.reveal(section);
  }

  Widget _settling(Widget child, {required bool onTabs}) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    onFocusChange: (has) {
      if (has) _settle(onTabs: onTabs);
    },
    child: child,
  );

  /// The tabs this title has something for, in Netflix's order. [present] is
  /// every section that loaded, less the ones the theme put by the title.
  List<_DetailTab> _tabsFor(
    Set<String> present,
    List<(String, String, List<AggregatedItem>)> collection,
    AppLocalizations l10n,
  ) {
    final all = <_DetailTab>[
      (id: 'episodes', label: l10n.episodes, blocks: const ['episodes']),
      (
        id: 'collection',
        label: collectionLabel(collection, l10n),
        blocks: const ['collection'],
      ),
      (id: 'similar', label: l10n.moreLikeThis, blocks: const ['similar']),
      (id: 'extras', label: l10n.extras, blocks: const ['extras']),
      (id: 'cast', label: l10n.detailSectionCast, blocks: const ['cast']),
      (id: 'chapters', label: l10n.chapters, blocks: const ['chapters']),
      (
        id: 'collections',
        label: l10n.collections,
        blocks: const ['collections'],
      ),
      (
        id: 'details',
        label: l10n.details,
        blocks: const [
          'tracks',
          'facts',
          'reviews',
          'seerrFacts',
          'seerrTags',
          'streaming',
          'seerrCollection',
          'seerrRows',
        ],
      ),
    ];
    return [
      for (final (:id, :label, :blocks) in all)
        if (blocks.any(present.contains))
          (
            id: id,
            label: label,
            blocks: [
              for (final b in blocks)
                if (present.contains(b)) b,
            ],
          ),
    ];
  }

  /// The theme's tree down to the title and buttons, then the tabs, then what
  /// the open one holds.
  LayoutContainer _treeWithTabs(_DetailTab open) {
    bool isHero(LayoutNode node) => switch (node) {
      LayoutBlock(:final id) => _heroBlocks.contains(id),
      LayoutContainer(:final blockIds) => blockIds.any(_heroBlocks.contains),
    };
    final root = widget.root;
    // Slots of their own, clear of the theme's, since focus goes by them.
    var slot = 1000;
    LayoutBlock block(String id) =>
        LayoutBlock(id: id, path: '${root.path}.${slot++}');
    return LayoutContainer(
      type: LayoutContainerType.column,
      path: root.path,
      gap: LayoutGap.medium,
      children: [
        for (final child in root.children)
          if (isHero(child)) child,
        block('tabs'),
        for (final id in open.blocks) block(id),
        block('tabs-room'),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final item = _vm.item;
    if (item == null) return const SizedBox.shrink();

    final l10n = AppLocalizations.of(context);
    final landscape = detailUsesLandscapeLayout(context);
    final sections = DetailSectionVisibility.of(widget.prefs);
    final placed = widget.root.blockIds;

    final overview = overviewText(item);
    // On a TV the sections are tabs under the title, like Netflix, rather
    // than rows further and further down the page.
    final tabbed = landscape && usesTvRows && !_vm.isSeerrOnly;
    final collection = collectionGroups(_vm, widget.prefs, l10n);
    _tabTitles = tabbed
        ? {
            l10n.moreLikeThis,
            l10n.detailSectionCast,
            l10n.extras,
            l10n.chapters,
            if (collection.length == 1) collection.single.$2,
          }
        : const <String>{};
    final focusable = <String, List<DetailPageSection>>{
      'tracks': [
        ?tracksSection(
          l10n,
          onLeftEdge: landscape
              ? () => leaveBlock('tracks', TraversalDirection.left)
              : null,
        ),
      ],
      'facts': [
        ?factsSection(
          item,
          sections,
          onLeftEdge: () => leaveBlock('facts', TraversalDirection.left),
          onRightEdge: () => leaveBlock('facts', TraversalDirection.right),
        ),
      ],
      'episodes': [?_episodesSection(item, sections, l10n, landscape)],
      'collection': collectionRows(l10n),
      'cast': [?castSection(item, sections, l10n)],
      'extras': extrasRows(sections, l10n),
      'chapters': [?chaptersSection(sections, l10n)],
      'collections': parentCollectionRows(sections),
      'similar': similarRows(sections, l10n),
      'reviews': [?reviewsSection(sections, l10n)],
      'seerrFacts': [?seerrPartSection(SeerrFactsPart.facts, sections, l10n)],
      'seerrTags': [?seerrPartSection(SeerrFactsPart.tags, sections, l10n)],
      'streaming': [
        ?seerrPartSection(SeerrFactsPart.streaming, sections, l10n),
      ],
      'seerrCollection': [?seerrCollectionSection(sections, l10n)],
      'seerrRows': seerrRowSections(sections, l10n),
    }..removeWhere((_, s) => s.isEmpty);

    final blocks = <String, Widget>{
      if (placed.contains('backdrop'))
        'backdrop': placedBackdrop(item, landscape),
      if (placed.contains('poster')) 'poster': poster(item, landscape),
      'title': brandingFor(item, landscape: landscape, sections: sections),
      'info': Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: stageInfo(item, sections),
      ),
      if (overview != null)
        'overview': focusBlock(
          'overview',
          Align(
            alignment: AlignmentDirectional.topStart,
            // Kept off the clear side of the picture.
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: landscape ? 580 : double.infinity,
              ),
              child: stageOverview(
                overview,
                landscape: landscape,
                onArrowLeft: () =>
                    leaveBlock('overview', TraversalDirection.left),
                onArrowRight: () =>
                    leaveBlock('overview', TraversalDirection.right),
              ),
            ),
          ),
        ),
      'actions': focusBlock('actions', actions(landscape)),
      ...sectionBlocks(focusable, landscape),
    };

    final stops = {
      'actions': [?widget.initialFocusNode],
      if (overview != null) 'overview': [pageNode('overview')],
      ...sectionStops(focusable),
    };
    if (_vm.isSeerrOnly) focusFirstStopWithoutButtons(stops);

    final hero = <String>{
      for (final child in widget.root.children)
        ...switch (child) {
          LayoutBlock(:final id) => _heroBlocks.contains(id)
                ? <String>{id}
                : const <String>{},
          LayoutContainer(:final blockIds) =>
            blockIds.any(_heroBlocks.contains) ? blockIds : const <String>{},
        },
    };
    final tabs = tabbed
        ? _tabsFor(
            focusable.keys.toSet().difference(hero),
            collection,
            l10n,
          )
        : const <_DetailTab>[];
    if (tabs.isEmpty) {
      _tabTree = null;
      _openTabStops = const [];
      return treePage(item, blocks, stops, landscape: landscape);
    }

    final picked = tabs.indexWhere((t) => t.id == _pickedTab);
    final open = tabs[picked < 0 ? 0 : picked];
    final tree = _tabTree = _treeWithTabs(open);
    _openTabStops = [for (final id in open.blocks) ...?stops[id]];
    final tabsNode = pageNode('tabs');
    return treePage(
      item,
      {
        for (final id in hero)
          if (blocks[id] case final block?)
            id: id == 'actions' || id == 'overview'
                ? _settling(block, onTabs: false)
                : block,
        'tabs': focusBlock(
          'tabs',
          KeyedSubtree(
            key: _tabsKey,
            child: _settling(
              DetailTabStrip(
                labels: [for (final t in tabs) t.label],
                selectedIndex: tabs.indexOf(open),
                onChanged: (i) => setState(() => _pickedTab = tabs[i].id),
                focusNode: tabsNode,
                onUp: () => leaveBlock('tabs', TraversalDirection.up),
                onDown: () => leaveBlock('tabs', TraversalDirection.down),
              ),
              onTabs: true,
            ),
          ),
        ),
        for (final id in open.blocks)
          id: _TabFade(
            key: ValueKey('detail-tab-${open.id}-$id'),
            child: _settling(blocks[id]!, onTabs: true),
          ),
        // Lets the tabs reach their resting place however little is under
        // them, so they stay put as the viewer goes from one to the next.
        'tabs-room': SizedBox(height: MediaQuery.sizeOf(context).height * 0.6),
      },
      {
        for (final id in hero)
          if (stops[id] case final own?) id: own,
        'tabs': [tabsNode],
        for (final id in open.blocks)
          if (stops[id] case final own?) id: own,
      },
      landscape: landscape,
      root: tree,
    );
  }

  bool _isShow(AggregatedItem item) =>
      const {'Series', 'Season', 'Episode'}.contains(item.type);

  /// A show's seasons and episodes, an episode's run of episodes, or the
  /// seasons of a show that's only in Seerr as request cards.
  DetailPageSection? _episodesSection(
    AggregatedItem item,
    DetailSectionVisibility sections,
    AppLocalizations l10n,
    bool landscape,
  ) {
    final node = pageNode('episodes');
    if (_vm.isSeerrOnly) {
      if (!_isShow(item)) return null;
      final row = seerrSeasonsRow(node, l10n);
      return row == null ? null : DetailPageSection(node: node, child: row);
    }
    final ownEpisodes = const {'Series', 'Season'}.contains(item.type);
    final showsEpisodes =
        item.type == 'Episode' && sections.shows(DetailSection.moreEpisodes);
    if (!ownEpisodes && !showsEpisodes) return null;
    return stageEpisodes(
      item,
      landscape: landscape,
      onLeftEdge: landscape
          ? () => leaveBlock('episodes', TraversalDirection.left)
          : null,
      onRightEdge: landscape
          ? () => leaveBlock('episodes', TraversalDirection.right)
          : null,
    );
  }
}

/// Eases a tab's content in, so going from one tab to the next doesn't flash.
class _TabFade extends StatefulWidget {
  const _TabFade({super.key, required this.child});

  final Widget child;

  @override
  State<_TabFade> createState() => _TabFadeState();
}

class _TabFadeState extends State<_TabFade>
    with SingleTickerProviderStateMixin {
  late final AnimationController _in = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
  )..forward();
  late final Animation<double> _opacity = CurvedAnimation(
    parent: _in,
    curve: Curves.easeOut,
  );

  @override
  void dispose() {
    _in.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      FadeTransition(opacity: _opacity, child: widget.child);
}
