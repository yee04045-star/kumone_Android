import 'settings_page.dart';
import '../widgets/first_launch_notice.dart';
import '../widgets/top_tab_chrome.dart';
import '../widgets/source_notice.dart';
import '../widgets/status_bar_scroll_top.dart';
import 'package:flutter/cupertino.dart';
import '../widgets/glass_side_navigation.dart';
import '../widgets/shell_chrome_transition.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/player/player_controller.dart';
import '../../core/api/netease_api.dart';
import '../../core/storage/account_store.dart';
import '../../core/storage/settings_store.dart';
import '../widgets/common.dart';
import '../widgets/liquid_surface.dart';
import '../widgets/original_player_theme.dart';
import '../theme/app_theme.dart';
import 'home_page.dart';
import 'explore_page.dart';
import 'search_page.dart';
import 'library_page.dart';
import 'now_playing_page.dart';
import 'queue_page.dart';

class _ContentNavigatorObserver extends NavigatorObserver {
  final ValueChanged<bool> onFullscreenChanged;
  final List<Route<dynamic>> _routes = [];

  _ContentNavigatorObserver(this.onFullscreenChanged);

  void removeDetailsImmediately(NavigatorState navigator) {
    final details = _routes.where((route) => !route.isFirst).toList().reversed;
    for (final route in details) {
      if (route.navigator == navigator) navigator.removeRoute(route);
    }
  }

  PageRoute<dynamic>? get currentPage => _routes.whereType<PageRoute<dynamic>>().lastOrNull;

  bool get atRoot => _routes.whereType<PageRoute<dynamic>>().length <= 1;

  bool _isFullscreen(Route<dynamic>? route) =>
      route?.settings.name == '/now-playing' ||
      route?.settings.name == '/wallpaper-crop' ||
      route?.settings.name == '/settings';

  void _sync() {
    // Popups above the player must not bring the mini player back prematurely.
    final page = _routes.whereType<PageRoute<dynamic>>().lastOrNull;
    onFullscreenChanged(_isFullscreen(page) ||
        _routes.any((route) => route.settings.name == '/settings'));
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _routes.add(route);
    _sync();
    super.didPush(route, previousRoute);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _routes.remove(route);
    if (_isFullscreen(route) && route is TransitionRoute<dynamic>) {
      // Keep shell chrome hidden until the vertically dismissed player is gone.
      route.completed.then((_) => _sync());
    } else {
      _sync();
    }
    super.didPop(route, previousRoute);
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _routes.remove(route);
    _sync();
    super.didRemove(route, previousRoute);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    final index = oldRoute == null ? -1 : _routes.indexOf(oldRoute);
    if (index >= 0) {
      if (newRoute == null) {
        _routes.removeAt(index);
      } else {
        _routes[index] = newRoute;
      }
    }
    _sync();
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
  }
}

class AppShell extends StatefulWidget {
  static void selectTab(BuildContext context, int index) =>
      context.findAncestorStateOfType<_AppShellState>()?._setTab(index);

  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int tab = 0;
  final _tabReselection = TabReselection();
  final _navigatorKeys = List.generate(4, (_) => GlobalKey<NavigatorState>());
  GlobalKey<NavigatorState> get _contentNavigatorKey => _navigatorKeys[tab];
  final _fullscreenByTab = List.filled(4, false);
  late final ValueNotifier<int> _tabNotifier = ValueNotifier<int>(0);
  late final _contentObservers = List.generate(4, (index) =>
      _ContentNavigatorObserver((fullscreen) {
        if (!mounted) return;
        _fullscreenByTab[index] = fullscreen;
        if (tab == index) setState(() => _isNowPlayingFullscreen = fullscreen);
      }));
  bool _isNowPlayingFullscreen = false;
  bool _navigationExpanded = true;

  final _pages = const [
    HomePage(),
    ExplorePage(),
    SearchPage(),
    LibraryPage(),
  ];

  static const _labels = ['推荐', '精选', '搜索', '我的'];
  static const _icons = [
    CupertinoIcons.house_fill,
    CupertinoIcons.square_grid_2x2_fill,
    CupertinoIcons.search,
    CupertinoIcons.person_crop_circle_fill,
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      FirstLaunchNotice.showIfNeeded(context);
      _bootstrap();
    });
  }

  Future<void> _bootstrap() async {
    final account = context.read<AccountStore>();
    final settings = context.read<SettingsStore>();
    final player = context.read<PlayerController>();
    await NeteaseApi.instance.ensureGuestSession();
    await account.bootstrap();
    await player.setQuality(settings.quality);
    await player.setUnblock(settings.unblock);
  }

  void push(Widget page, {bool fullscreen = false}) =>
      _contentNavigatorKey.currentState?.push(
        kumonePageRoute(
          fullscreen ? OriginalPlayerTheme(child: page) : page,
          settings: RouteSettings(name: fullscreen ? '/now-playing' : null),
        ),
      );

  void _setTab(int index) {
    if (tab != index) {
      setState(() {
        tab = index;
        _isNowPlayingFullscreen = _fullscreenByTab[index];
      });
      _tabNotifier.value = index;
    } else {
      final navigator = _contentNavigatorKey.currentState;
      final observer = _contentObservers[index];
      final page = observer.currentPage;
      if (navigator == null || page == null) return;
      _tabReselection.handle(navigator, page,
        atRoot: observer.atRoot,
        scrollChildPage: context.read<SettingsStore>().tabTapToTop,
      );
    }
  }

  @override
  void dispose() {
    _tabNotifier.dispose();
    super.dispose();
  }

  void _showQueue(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const QueuePage(),
    );
  }

  Widget _adaptiveNavigation(BuildContext context) {
    final settings = context.watch<SettingsStore>();
    return KumoneGlassSideNavigation(
      selectedIndex: tab, onChanged: _setTab,
      expanded: settings.keepSideNavigationExpanded || _navigationExpanded,
      onExpand: () => setState(() => _navigationExpanded = true),
      onLeft: settings.sideNavigationOnLeft,
      scale: settings.sideNavigationScale,
      position: settings.sideNavigationPosition,
      expandedPosition: settings.sideNavigationExpandedPosition,
      onPositionChanged: (position, onLeft) {
        settings.saveSideNavigationExpandedPosition(position);
        settings.setSideNavigationOnLeft(onLeft);
      },
      order: settings.sideNavigationOrder,
      labels: _labels,
      icons: [for (var i = 0; i < _icons.length; i++)
        tab == i ? _selectedIcon(i) : _icons[i]],
    );
  }

  IconData _selectedIcon(int i) => const [
        CupertinoIcons.house_fill,
        CupertinoIcons.square_grid_2x2_fill,
        CupertinoIcons.search,
        CupertinoIcons.person_crop_circle_fill,
      ][i];

  Widget _miniPlayer(BuildContext context) {
    return Consumer<PlayerController>(
      builder: (_, player, __) {
        player.onOpenCurrentTrack = () {
          if (mounted && !_isNowPlayingFullscreen) push(const NowPlayingPage(), fullscreen: true);
        };
        final notice = player.sourceNotice;
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
          child: Material(
            color: Colors.transparent,
            type: MaterialType.transparency,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                KumoneSourceNotice(message: notice),
                if (player.currentTrack != null)
                  GlassMiniPlayer(
                    player: player,
                    onOpen: () =>
                        push(const NowPlayingPage(), fullscreen: true),
                    onQueue: () => _showQueue(context),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _transparentBottomNavigation(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final brightness = Theme.of(context).brightness;
    // The tab capsule shares the mini player's optical recipe (its tint,
    // blur and refraction), so the two read as one sheet of glass. Only the
    // bar-tuned shape, highlights and contact shadow are kept.
    final barStyle = KumoneGlassOptics.applyTo(
      brightness == Brightness.dark
          ? LiquidGlassTabBar.defaultDarkStyle
          : LiquidGlassTabBar.defaultStyle,
      brightness,
    );
    return SafeArea(
      top: false,
      child: Padding(
        // Keep the shader/view at full available width. Padding the VIEW
        // itself cropped the swollen capsule at its left/right texture edge.
        padding: const EdgeInsets.only(bottom: 10),
        child: SizedBox(
          // Original layout footprint: preserve both chrome positions and
          // their gap. The full-width shader view retains horizontal headroom.
          height: 64,
          child: LayoutBuilder(builder: (context, constraints) {
            return MediaQuery.removePadding(
              context: context,
              removeBottom: true, // SafeArea above already owns this inset.
              child: Align(alignment: Alignment.bottomCenter, child: LiquidGlassTabBar(
                width: constraints.maxWidth - 28,
                height: 60,
                swell: const LiquidGlassTabBarSwell(
                  grip: 0, damping: 36, releaseDamping: 36),
                margin: EdgeInsets.zero,
                style: barStyle.copyWith(
                    color: (brightness == Brightness.dark ? Colors.black : Colors.white)
                        .withValues(alpha: context.watch<SettingsStore>().chromeBackingOpacity ??
                            KumoneGlassOptics.backingOpacity(brightness)),
                    blur: context.watch<SettingsStore>().chromeBlur),
                selectedIndex: context.watch<SettingsStore>().bottomTabOrder.indexOf(tab),
                onChanged: (index) {
                  // The plain glass fallback also calls onChanged on reselect.
                  final next = context.read<SettingsStore>().bottomTabOrder[index];
                  if (next != tab) _setTab(next);
                },
                onReselected: (index) => _setTab(context.read<SettingsStore>().bottomTabOrder[index]),
                itemStyle: LiquidGlassTabItemStyle(
                  selectedColor: scheme.primary,
                  unselectedColor: scheme.onSurface,
                  iconSize: 28,
                  underGlassIconSize: 30,
                ),
                items: [
                  for (final i in context.watch<SettingsStore>().bottomTabOrder)
                    LiquidGlassTabBarItem(
                      icon: _icons[i],
                      selectedIcon: _selectedIcon(i),
                      label: _labels[i],
                    ),
                ],
              )),
            );
          }),
        ),
      ),
    );
  }

  Widget _wideTopNavigation(BuildContext context) {
    final settings = context.watch<SettingsStore>();
    final dark = Theme.of(context).brightness == Brightness.dark;
    final cs = Theme.of(context).colorScheme;
    const order = [2, 0, 1, 3];
    final observer = _contentObservers[tab];
    final libraryRoot = tab == 3 && observer.atRoot;
    final creating = tab == 3 &&
        observer.currentPage?.settings.name == '/created-playlists';

    void select(int index) {
      if (index == 3 && creating) {
        final pageContext = _contentNavigatorKey.currentContext;
        if (pageContext != null) {
          createPlaylistFromList(pageContext, context.read<AccountStore>());
        }
      } else if (index == 3 && libraryRoot) {
        _contentNavigatorKey.currentState?.push(kumonePageRoute(
          const SettingsPage(),
          settings: const RouteSettings(name: '/settings'),
        ));
      } else {
        _setTab(index);
      }
    }
    return LiquidGlassTabBar(
      singlePassCapsuleBlur: true,
      width: wideTabWidth(MediaQuery.sizeOf(context)), height: 42, margin: EdgeInsets.zero,
      swell: const LiquidGlassTabBarSwell(grip: 0, damping: 36, releaseDamping: 36),
      style: KumoneGlassOptics.applyTo(dark ? LiquidGlassTabBar.defaultDarkStyle : LiquidGlassTabBar.defaultStyle,
        Theme.of(context).brightness).copyWith(blur: settings.chromeBlur,
        // The shell paints the outer shadow separately, outside the clip.
        shadow: const LiquidGlassShadow(visible: false),
        color: (dark ? Colors.black : Colors.white).withValues(alpha:
          settings.chromeBackingOpacity ?? KumoneGlassOptics.backingOpacity(Theme.of(context).brightness))),
      selectedIndex: order.indexOf(tab),
      onChanged: (i) {
        if (order[i] != tab) _setTab(order[i]);
      },
      onReselected: (i) => select(order[i]),
      itemStyle: LiquidGlassTabItemStyle(selectedColor: cs.primary,
        unselectedColor: cs.onSurface, iconSize: 26, underGlassIconSize: 28),
      items: [for (final i in order) LiquidGlassTabBarItem(
        icon: i == 3 && creating ? CupertinoIcons.add
            : i == 3 && libraryRoot ? CupertinoIcons.gear_alt : _selectedIcon(i),
        iconBuilder: i == 3 && !libraryRoot && !creating ? (context, glyph) {
          final url = context.watch<AccountStore>().profile?.avatarUrl;
          return Artwork(url: url, size: 28, radius: 14, circle: true, shadow: false);
        } : null)],
    );
  }

  Widget _compactBottomLayer(BuildContext context) {
    final requested = context.watch<SettingsStore>().bottomChromeOffset;
    // The tab owns a 10px bottom margin; keep at least 4px above system UI.
    final offset = requested.clamp(-24.0, 6.0).toDouble();
    return Transform.translate(offset: Offset(0, offset), child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Existing layout contributes 10 logical pixels; match the
        // reference's 1206px-wide screenshot at the current window width.
        Transform.translate(
          offset: Offset(0, 10 - context.watch<SettingsStore>().miniTabGap *
              MediaQuery.sizeOf(context).width / 1206),
          child: _miniPlayer(context)),
        _transparentBottomNavigation(context),
      ],
    ));
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 600;
        final topTabs = wide && context.watch<SettingsStore>().wideTopTabs;
        final tablet = constraints.maxWidth >= 600 && constraints.maxHeight >= 600;
        final player = context.watch<PlayerController>();
        final hasTrack = player.currentTrack != null;
        final hasNotice = player.sourceNotice != null;
        // The underlying list must not relayout when the player is dismissed.
        final bottomClearance = wide
            ? (hasTrack ? (hasNotice ? (tablet ? 112.0 : 94.0) : (tablet ? 96.0 : 78.0)) : 0.0)
            : (hasTrack ? (hasNotice ? 214.0 : 186.0) : 104.0);
        final wideBottom = _miniPlayer(context);
        return PopScope<void>(
          canPop: false,
          onPopInvokedWithResult: (didPop, result) {
            if (didPop) return;
            final navigator = _contentNavigatorKey.currentState;
            if (navigator != null && navigator.canPop()) {
              navigator.pop();
              return;
            }
            if (tab != 0) {
              _setTab(0);
              return;
            }
            SystemNavigator.pop();
          },
          child: StatusBarScrollTop(
            enabled: context.watch<SettingsStore>().statusBarDoubleTapToTop && !_isNowPlayingFullscreen,
            onDoubleTap: () {
              if (ModalRoute.of(context)?.isCurrent != true) return;
              scrollVisibleRouteToTop(_contentObservers[tab].currentPage);
            },
            child: Scaffold(
            resizeToAvoidBottomInset: false,
            body: NotificationListener<UserScrollNotification>(
              onNotification: (notification) {
                if (wide && !topTabs && !_isNowPlayingFullscreen && _navigationExpanded &&
                    notification.metrics.axis == Axis.vertical &&
                    notification.direction == ScrollDirection.reverse) {
                  setState(() => _navigationExpanded = false);
                }
                return false;
              },
              child: Stack(fit: StackFit.expand, children: [
                KumoneBottomOverlayInset(
                  inset: bottomClearance,
                  child: SafeArea(top: false, bottom: false,
                    child: Padding(padding: EdgeInsets.zero,
                    child: IndexedStack(index: tab, children: [
                      for (var i = 0; i < 4; i++) TickerMode(enabled: tab == i,
                        child: Navigator(
                          key: _navigatorKeys[i], observers: [_contentObservers[i]],
                          onGenerateRoute: (_) => kumonePageRoute<void>(_pages[i]),
                        )),
                    ])),
                  ),
                ),
                Positioned(left: 0, right: 0, bottom: 0,
                  child: KumoneShellChromeTransition(
                    visible: !_isNowPlayingFullscreen,
                    child: wide ? Transform.translate(offset: Offset(0, context.watch<SettingsStore>().bottomChromeOffset.clamp(-24.0, 6.0)), child: wideBottom) : _compactBottomLayer(context))),
                if (topTabs)
                  Positioned(right: 16, top: MediaQuery.paddingOf(context).top + (kToolbarHeight - 42) / 2,
                    width: wideTabWidth(MediaQuery.sizeOf(context)), height: 42,
                    child: MediaQuery.removePadding(context: context,
                      removeTop: true, removeBottom: true,
                      child: KumoneTopTabChrome(
                        visible: !_isNowPlayingFullscreen,
                        child: _wideTopNavigation(context),
                      ),
                    ),
                  ),
                if (wide && !topTabs)
                  Positioned.fill(
                    bottom: hasTrack ? (hasNotice ? 102 : 82) : 0,
                    child: KumoneShellChromeTransition(
                      visible: !_isNowPlayingFullscreen,
                      child: _adaptiveNavigation(context))),
              ]),
            ),
          )),
        );
      },
    );
  }
}
