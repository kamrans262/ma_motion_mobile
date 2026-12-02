import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/ma_svg_asset.dart';
import '../../application/artwork_discovery_controller.dart';
import '../../domain/discovery_artwork.dart';
import '../../domain/discovery_query.dart';
import '../widgets/discovery_artwork_tile.dart';
import '../widgets/discovery_layout_metrics.dart';
import '../widgets/maker_bottom_navigation.dart';

class MakerArtworkDiscoveryScreen extends ConsumerStatefulWidget {
  const MakerArtworkDiscoveryScreen({
    super.key,
    this.onArtworkTap,
    this.onFilterTap,
    this.onSavedTap,
    this.onSettingsTap,
    this.onBottomNavigationTap,
    this.includeOwnArtworks = false,
    this.settingsSemanticsLabel = 'Maker settings',
  });

  final ValueChanged<DiscoveryArtwork>? onArtworkTap;
  final VoidCallback? onFilterTap;
  final VoidCallback? onSavedTap;
  final VoidCallback? onSettingsTap;
  final bool includeOwnArtworks;
  final String settingsSemanticsLabel;

  /// Kept for compatibility with the existing Maker navigation contract.
  final ValueChanged<int>? onBottomNavigationTap;

  @override
  ConsumerState<MakerArtworkDiscoveryScreen> createState() =>
      _MakerArtworkDiscoveryScreenState();
}

class _MakerArtworkDiscoveryScreenState
    extends ConsumerState<MakerArtworkDiscoveryScreen> {
  static const int _discoveryPerPage = 48;

  late final TextEditingController _searchController;
  late final FocusNode _searchFocusNode;
  late final ScrollController _scrollController;

  Timer? _searchDebounce;
  bool _searchOpen = false;
  bool _initialLoadScheduled = false;
  bool _toolbarVisible = true;
  bool _refreshing = false;
  int _columnCount = 2;

  @override
  void initState() {
    super.initState();

    final initialSearch = ref
        .read(artworkDiscoveryControllerProvider)
        .query
        .search;

    _searchController = TextEditingController(text: initialSearch);
    _searchFocusNode = FocusNode();
    _scrollController = ScrollController(
      onAttach: (position) {
        position.isScrollingNotifier.addListener(_handleScrollingChange);
      },
      onDetach: (position) {
        position.isScrollingNotifier.removeListener(_handleScrollingChange);
      },
    )..addListener(_handleScroll);
    _searchOpen = initialSearch.isNotEmpty;
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    _searchFocusNode.dispose();
    _scrollController
      ..removeListener(_handleScroll)
      ..dispose();
    super.dispose();
  }

  void _handleScrollingChange() {
    if (!_scrollController.hasClients ||
        _scrollController.position.isScrollingNotifier.value ||
        _toolbarVisible ||
        !mounted) {
      return;
    }

    // Wait for the drag and any ballistic scrolling to finish.
    setState(() => _toolbarVisible = true);
  }

  void _handleScroll() {
    if (!_scrollController.hasClients) return;

    // Only hide the toolbar once the artwork grid actually moves.
    if (_scrollController.position.isScrollingNotifier.value &&
        _scrollController.position.pixels > 0 &&
        _toolbarVisible &&
        mounted) {
      setState(() => _toolbarVisible = false);
    }

    if (!_refreshing &&
        _scrollController.position.pixels > 0 &&
        _scrollController.position.extentAfter < 520) {
      unawaited(
        ref.read(artworkDiscoveryControllerProvider.notifier).loadMore(),
      );
    }
  }

  Future<void> _refreshDiscovery() async {
    if (_refreshing) return;
    _refreshing = true;
    _searchDebounce?.cancel();

    try {
      await _applySearch(_searchController.text);
    } finally {
      _refreshing = false;
    }
  }

  void _scheduleInitialLoad(
    ArtworkDiscoveryState state,
    DiscoveryQuery filters,
  ) {
    if ((state.meta.currentPage != null &&
            state.query.includeOwnArtworks == widget.includeOwnArtworks) ||
        state.isLoadingInitial ||
        _initialLoadScheduled) {
      return;
    }

    _initialLoadScheduled = true;

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;

      await ref
          .read(artworkDiscoveryControllerProvider.notifier)
          .loadInitial(
            query: filters.withSearch(_searchController.text)
                .withOwnedArtworks(widget.includeOwnArtworks),
            perPage: _discoveryPerPage,
          );

      if (mounted) {
        _initialLoadScheduled = false;
      }
    });
  }

  void _toggleSearch() {
    if (_searchOpen) {
      _searchDebounce?.cancel();
      _searchFocusNode.unfocus();
      final hadSearch = _searchController.text.isNotEmpty;
      _searchController.clear();

      setState(() {
        _searchOpen = false;
      });

      if (hadSearch) {
        unawaited(_applySearch(''));
      }
      return;
    }

    setState(() {
      _searchOpen = true;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _searchFocusNode.requestFocus();
      }
    });
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(
      const Duration(milliseconds: 300),
      () => _applySearch(value),
    );
  }

  Future<void> _applySearch(String value) {
    final filters = ref.read(discoveryQueryProvider);
    return ref
        .read(artworkDiscoveryControllerProvider.notifier)
        .loadInitial(
          query: filters.withSearch(value)
              .withOwnedArtworks(widget.includeOwnArtworks),
          perPage: _discoveryPerPage,
        );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(artworkDiscoveryControllerProvider);
    final filters = ref.watch(discoveryQueryProvider);
    final filterCount = filters.activeFilterCount;

    _scheduleInitialLoad(state, filters);
    // Never briefly display private Maker artwork while switching to the
    // Appreciator/public grid backed by the same discovery controller.
    final visibleState = state.query.includeOwnArtworks == widget.includeOwnArtworks
        ? state
        : const ArtworkDiscoveryState(isLoadingInitial: true);

    return Scaffold(
      key: const Key('maker_artwork_discovery_screen'),
      backgroundColor: AppColors.artworkNavBackground,
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final metrics = DiscoveryLayoutMetrics.fromWidth(
              constraints.maxWidth,
            );

            return Column(
              children: [
                ClipRect(
                  child: AnimatedAlign(
                    key: const Key('discovery_top_bar_visibility'),
                    duration: const Duration(milliseconds: 160),
                    curve: Curves.easeOut,
                    alignment: Alignment.topCenter,
                    heightFactor: _toolbarVisible ? 1 : 0,
                    child: SizedBox(
                      height: metrics.toolbarHeight,
                      child: ColoredBox(
                        color: AppColors.artworkNavBackground,
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: metrics.gridHorizontalPadding,
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              _ToolbarSvgButton(
                                buttonKey: const Key('discovery_search_button'),
                                iconKey: _searchOpen
                                    ? const Key('discovery_search_close_icon')
                                    : const Key('discovery_search_svg'),
                                assetName: 'assets/search.svg',
                                fallbackAssetName: 'assets/icons/search.svg',
                                materialIcon: _searchOpen
                                    ? Icons.close_rounded
                                    : null,
                                tooltip: _searchOpen
                                    ? 'Close search'
                                    : 'Search artwork',
                                size: metrics.toolbarIconSize,
                                barHeight: metrics.toolbarHeight,
                                alignment: _searchOpen
                                    ? Alignment.centerRight
                                    : Alignment.center,
                                onPressed: _toggleSearch,
                              ),
                              if (_searchOpen) ...[
                                const SizedBox(width: 2),
                                SizedBox(
                                  width: (constraints.maxWidth * 0.34)
                                      .clamp(112.0, 150.0)
                                      .toDouble(),
                                  height: 40,
                                  child: TextField(
                                    key: const Key('discovery_inline_search'),
                                    controller: _searchController,
                                    focusNode: _searchFocusNode,
                                    onChanged: _onSearchChanged,
                                    textInputAction: TextInputAction.search,
                                    textAlignVertical: TextAlignVertical.top,
                                    style: const TextStyle(
                                      fontFamily: AppTextStyles.fontFamily,
                                      fontSize: 14,
                                      height: 1,
                                      fontWeight: FontWeight.w400,
                                      color: AppColors.primary,
                                    ),
                                    cursorColor: AppColors.primary,
                                    decoration: InputDecoration(
                                      isDense: true,
                                      hintText: 'Artist name...',
                                      hintStyle: TextStyle(
                                        fontFamily: AppTextStyles.fontFamily,
                                        fontSize: 14,
                                        height: 1,
                                        color: AppColors.primary.withValues(
                                          alpha: 0.50,
                                        ),
                                      ),
                                      contentPadding: const EdgeInsets.only(
                                        left: 0,
                                        right: 4,
                                        top: 14,
                                        bottom: 4,
                                      ),
                                      border: const UnderlineInputBorder(
                                        borderSide: BorderSide(
                                          color: AppColors.primary,
                                          width: 1,
                                        ),
                                      ),
                                      enabledBorder: const UnderlineInputBorder(
                                        borderSide: BorderSide(
                                          color: AppColors.primary,
                                          width: 1,
                                        ),
                                      ),
                                      focusedBorder: const UnderlineInputBorder(
                                        borderSide: BorderSide(
                                          color: AppColors.primary,
                                          width: 1.2,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const Spacer(),
                              ] else
                                const Spacer(),
                              Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  _ToolbarSvgButton(
                                    buttonKey: const Key(
                                      'discovery_filter_button',
                                    ),
                                    iconKey: const Key('discovery_filter_svg'),
                                    assetName: 'assets/MA_FilterIcon_3.svg',
                                    tooltip: 'Filter artwork',
                                    size: 24,
                                    useFilterPainter: true,
                                    barHeight: metrics.toolbarHeight,
                                    alignment: Alignment.center,
                                    onPressed: widget.onFilterTap ?? () {},
                                  ),
                                  if (filterCount > 0)
                                    Positioned(
                                      right: -5,
                                      bottom: metrics.toolbarIconSize - 2,
                                      child: Container(
                                        key: const Key('active_filter_badge'),
                                        constraints: const BoxConstraints(
                                          minWidth: 18,
                                          minHeight: 18,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 4,
                                        ),
                                        decoration: const BoxDecoration(
                                          color: AppColors.primary,
                                          shape: BoxShape.circle,
                                        ),
                                        alignment: Alignment.center,
                                        child: Text(
                                          '$filterCount',
                                          style: const TextStyle(
                                            fontFamily:
                                                AppTextStyles.fontFamily,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.black,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                ColoredBox(
                  color: AppColors.artworkNavBackground,
                  child: SizedBox(
                    key: const Key('discovery_controls_grid_gap'),
                    height: metrics.controlsToGridGap,
                  ),
                ),
                Expanded(
                  child: ColoredBox(
                    color: AppColors.artworkNavBackground,
                    child: _DiscoveryBody(
                      state: visibleState,
                      scrollController: _scrollController,
                      horizontalPadding: 20,
                      gridSpacing: metrics.gridSpacing,
                      columnCount: _columnCount,
                      onArtworkTap: widget.onArtworkTap,
                      onRefresh: _refreshDiscovery,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
      bottomNavigationBar: MakerBottomNavigation(
        selectedColumnCount: _columnCount,
        onSavedTap:
            widget.onSavedTap ?? () => widget.onBottomNavigationTap?.call(0),
        onColumnCountSelected: (columnCount) {
          if (_columnCount == columnCount) return;

          setState(() {
            _columnCount = columnCount;
          });
        },
        onSettingsTap:
            widget.onSettingsTap ?? () => widget.onBottomNavigationTap?.call(4),
        settingsSemanticsLabel: widget.settingsSemanticsLabel,
      ),
    );
  }
}

class _FilterToolbarIconPainter extends CustomPainter {
  const _FilterToolbarIconPainter();

  static const double _viewBoxWidth = 25.7;
  static const double _viewBoxHeight = 28.1;
  static const double _lineStrokeWidth = 1.2;
  static const double _circleRadius = 2.1;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(
      size.width / _viewBoxWidth,
      size.height / _viewBoxHeight,
    );
    final offsetX = (size.width - (_viewBoxWidth * scale)) / 2;
    final offsetY = (size.height - (_viewBoxHeight * scale)) / 2;

    double x(double value) => offsetX + (value * scale);
    double y(double value) => offsetY + (value * scale);

    final linePaint = Paint()
      ..color = AppColors.primary
      ..style = PaintingStyle.stroke
      ..strokeWidth = _lineStrokeWidth
      ..strokeCap = StrokeCap.round;

    final circlePaint = Paint()
      ..color = AppColors.primary
      ..style = PaintingStyle.fill;

    for (final lineX in <double>[3.6, 12.9, 22.1]) {
      canvas.drawLine(
        Offset(x(lineX), y(2.2)),
        Offset(x(lineX), y(25.9)),
        linePaint,
      );
    }

    for (final center in <(double, double)>[
      (3.6, 7.3),
      (12.9, 18.5),
      (22.1, 11.2),
    ]) {
      canvas.drawCircle(
        Offset(x(center.$1), y(center.$2)),
        _circleRadius,
        circlePaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _FilterToolbarIconPainter oldDelegate) => false;
}

class _ToolbarSvgButton extends StatelessWidget {
  const _ToolbarSvgButton({
    required this.buttonKey,
    required this.iconKey,
    required this.assetName,
    this.fallbackAssetName,
    required this.tooltip,
    required this.size,
    required this.barHeight,
    required this.alignment,
    required this.onPressed,
    this.materialIcon,
    this.useFilterPainter = false,
  });

  final Key buttonKey;
  final Key iconKey;
  final String assetName;
  final String? fallbackAssetName;
  final String tooltip;
  final double size;
  final double barHeight;
  final Alignment alignment;
  final VoidCallback onPressed;
  final IconData? materialIcon;
  final bool useFilterPainter;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: InkResponse(
          key: buttonKey,
          onTap: onPressed,
          radius: 28,
          splashFactory: NoSplash.splashFactory,
          splashColor: Colors.transparent,
          highlightColor: Colors.transparent,
          hoverColor: Colors.transparent,
          focusColor: Colors.transparent,
          child: SizedBox(
            width: 48,
            height: barHeight,
            child: Padding(
              // The close icon and the inline search field must share
              // the same vertical center. Only the SVG artwork needs
              // compensation for its transparent viewBox margins.
              padding: materialIcon == null
                  ? EdgeInsets.only(top: 20 - size / 8, bottom: 4 - size / 8)
                  : EdgeInsets.zero,
              child: Align(
                alignment: alignment,
                child: materialIcon == null
                    ? SizedBox(
                        key: iconKey,
                        width: size,
                        height: size,
                        child: useFilterPainter
                            ? const CustomPaint(
                                painter: _FilterToolbarIconPainter(),
                              )
                            : MaSvgAsset(
                                assetName: assetName,
                                fallbackAssetName: fallbackAssetName,
                                fit: BoxFit.contain,
                                color: AppColors.primary,
                              ),
                      )
                    : SizedBox(
                        key: iconKey,
                        width: size,
                        height: size,
                        child: Icon(
                          materialIcon,
                          size: size,
                          color: AppColors.primary,
                        ),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DiscoveryBody extends ConsumerWidget {
  const _DiscoveryBody({
    required this.state,
    required this.scrollController,
    required this.horizontalPadding,
    required this.gridSpacing,
    required this.columnCount,
    required this.onArtworkTap,
    required this.onRefresh,
  });

  final ArtworkDiscoveryState state;
  final ScrollController scrollController;
  final double horizontalPadding;
  final double gridSpacing;
  final int columnCount;
  final ValueChanged<DiscoveryArtwork>? onArtworkTap;
  final Future<void> Function() onRefresh;

  Widget _refreshable(Widget child) {
    return RefreshIndicator(
      color: AppColors.primary,
      backgroundColor: AppColors.artworkNavBackground,
      onRefresh: onRefresh,
      child: child,
    );
  }

  Widget _refreshableMessage(Widget child) {
    return _refreshable(
      LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: SizedBox(height: constraints.maxHeight, child: child),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (state.isLoadingInitial && state.items.isEmpty && state.meta.currentPage == null) {
      return _refreshableMessage(const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      ));
    }

    if (state.errorMessage != null && state.items.isEmpty) {
      return _refreshableMessage(Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                state.errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: AppTextStyles.fontFamily,
                  fontSize: 15,
                  color: AppColors.mutedText,
                ),
              ),
              const SizedBox(height: 18),
              OutlinedButton(
                key: const Key('discovery_retry_button'),
                onPressed: () {
                  unawaited(onRefresh());
                },
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  side: const BorderSide(color: AppColors.primary),
                ),
                child: const Text('Try again'),
              ),
            ],
          ),
        ),
      ));
    }

    if (state.items.isEmpty) {
      return _refreshableMessage(const Center(
        child: Text(
          'No artwork matches these filters.',
          style: TextStyle(
            fontFamily: AppTextStyles.fontFamily,
            fontSize: 15,
            color: AppColors.mutedText,
          ),
        ),
      ));
    }

    return _refreshable(Padding(
      key: const Key('discovery_grid_padding'),
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
      child: GridView.builder(
        key: const Key('maker_artwork_discovery_grid'),
        controller: scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        itemCount: state.items.length,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columnCount,
          mainAxisSpacing: gridSpacing,
          crossAxisSpacing: gridSpacing,
          childAspectRatio: 1,
        ),
        itemBuilder: (context, index) {
          final artwork = state.items[index];

          return DiscoveryArtworkTile(
            artwork: artwork,
            onTap: () => onArtworkTap?.call(artwork),
          );
        },
      ),
    ));
  }
}
