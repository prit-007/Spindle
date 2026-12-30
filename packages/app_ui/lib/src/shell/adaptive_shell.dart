import 'dart:async';

import 'package:core_domain/core_domain.dart';
import 'package:flutter/gestures.dart'
    show PointerDeviceKind, kBackMouseButton, kForwardMouseButton;
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

import 'package:app_ui/src/performance_monitor.dart';
import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/screens/album_view.dart';
import 'package:app_ui/src/screens/artist_view.dart';
import 'package:app_ui/src/screens/home_view.dart';
import 'package:app_ui/src/screens/library_view.dart';
import 'package:app_ui/src/screens/now_playing_view.dart';
import 'package:app_ui/src/screens/plugins_view.dart';
import 'package:app_ui/src/screens/radio_screen.dart';
import 'package:app_ui/src/screens/search_view.dart';
import 'package:app_ui/src/screens/settings_view.dart';
import 'package:app_ui/src/screens/settings_subpages.dart';
import 'package:app_ui/src/theme/studio_motion.dart';
import 'package:app_ui/src/widgets/studio_page_route.dart';
import 'package:app_ui/src/widgets/command_palette_dialog.dart';
import 'package:app_ui/src/widgets/desktop_inspector.dart';
import 'package:app_ui/src/widgets/keyboard_shortcuts_overlay.dart';
import 'package:app_ui/src/widgets/library_folders_dialog.dart';
import 'package:app_ui/src/widgets/mini_player.dart';
import 'package:app_ui/src/widgets/player_sheet_container.dart';
import 'package:app_ui/src/widgets/up_next_queue_sheet.dart';
import 'package:app_ui/src/window_size_class.dart';

enum _SecondaryRoute { none, radio, plugins }

typedef _NavEntry = ({
  int tabIndex,
  _SecondaryRoute secondary,
  ({String title, List<Track> tracks})? album,
});

class AdaptiveShell extends StatefulWidget {
  const AdaptiveShell({required this.controller, this.onRootBack, super.key});

  final PlayerController controller;
  final Future<void> Function()? onRootBack;

  @override
  State<AdaptiveShell> createState() => _AdaptiveShellState();
}

class _AdaptiveShellState extends State<AdaptiveShell>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  static const _destinations = <({String label, IconData icon})>[
    (label: 'Home', icon: FLucideIcons.house),
    (label: 'Library', icon: FLucideIcons.libraryBig),
    (label: 'Search', icon: FLucideIcons.search),
    (label: 'Settings', icon: FLucideIcons.settings),
  ];

  int _index = 0;
  bool _nowPlayingOpen = false;
  ({String title, List<Track> tracks})? _openAlbum;
  _SecondaryRoute _secondaryRoute = _SecondaryRoute.none;
  final List<_NavEntry> _navHistory = <_NavEntry>[
    (tabIndex: 0, secondary: _SecondaryRoute.none, album: null),
  ];
  int _historyCursor = 0;
  bool _sourcesExpanded = true;
  bool _stationsExpanded = true;

  bool get _canGoBack =>
      _historyCursor > 0 ||
      _openAlbum != null ||
      _secondaryRoute != _SecondaryRoute.none;

  bool get _canGoForward => _historyCursor < _navHistory.length - 1;

  bool _isTextInputFocused() {
    final ctx = FocusManager.instance.primaryFocus?.context;
    if (ctx == null) return false;
    return ctx.widget is EditableText ||
        ctx.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  void _pushHistory(_NavEntry entry) {
    final current = _navHistory[_historyCursor];
    if (current.tabIndex == entry.tabIndex &&
        current.secondary == entry.secondary &&
        current.album?.title == entry.album?.title) {
      return;
    }
    if (_historyCursor < _navHistory.length - 1) {
      _navHistory.removeRange(_historyCursor + 1, _navHistory.length);
    }
    _navHistory.add(entry);
    if (_navHistory.length > 50) {
      _navHistory.removeAt(0);
    }
    _historyCursor = _navHistory.length - 1;
  }

  void _applyHistoryEntry(_NavEntry entry) {
    widget.controller.setNowPlayingVisible(false);
    _setNowPlaying(false);
    setState(() {
      _index = entry.tabIndex;
      _secondaryRoute = entry.secondary;
      _openAlbum = entry.album;
      _visitedTabs.add(entry.tabIndex);
    });
  }

  String _entryLabel(_NavEntry entry) {
    if (entry.album != null) return entry.album!.title;
    return switch (entry.secondary) {
      _SecondaryRoute.radio => 'Radio',
      _SecondaryRoute.plugins => 'Plugins',
      _SecondaryRoute.none => _destinations[entry.tabIndex].label,
    };
  }

  void _goBack() {
    if (_nowPlayingOpen) {
      widget.controller.logger.info('Navigation: closed Now Playing');
      _setNowPlaying(false);
      return;
    }
    if (_historyCursor > 0) {
      _historyCursor -= 1;
      final entry = _navHistory[_historyCursor];
      widget.controller.logger.info(
        'Navigation: back to ${_entryLabel(entry)}',
      );
      _applyHistoryEntry(entry);
      return;
    }
    if (_openAlbum != null || _secondaryRoute != _SecondaryRoute.none) {
      widget.controller.logger.info('Navigation: closed sub-view');
      setState(() {
        _openAlbum = null;
        _secondaryRoute = _SecondaryRoute.none;
      });
    }
  }

  void _goForward() {
    if (_historyCursor >= _navHistory.length - 1) return;
    _historyCursor += 1;
    final entry = _navHistory[_historyCursor];
    widget.controller.logger.info(
      'Navigation: forward to ${_entryLabel(entry)}',
    );
    _applyHistoryEntry(entry);
  }

  /// Album requested from inside Now Playing, opened once the route's pop
  /// transition has finished so the tab tree is not rebuilt mid-animation.
  ({String title, List<Track> tracks})? _pendingAlbumAfterPop;
  ({String artistName, List<Track> tracks})? _pendingArtistAfterPop;

  /// Whether the screen is wide enough (≥840dp) for the desktop inspector.
  bool _isLargeScreen(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final layoutClass = consoleLayoutClassFor(size);
    return layoutClass != ConsoleLayoutClass.compactLandscape &&
        size.width >= 840;
  }

  bool _inspectorVisible = true;
  final ValueNotifier<int> _inspectorTabNotifier = ValueNotifier<int>(0);

  /// Tabs are built the first time they are opened, so startup does not pay
  /// for the Library, Search, Plugins and Settings trees.
  final Set<int> _visitedTabs = <int>{0};

  late final AnimationController _sheetController;
  final GlobalKey _miniPlayerKey = GlobalKey();
  final GlobalKey _shellStackKey = GlobalKey();
  Rect _collapsedSheetRect = Rect.zero;
  bool _sheetMounted = false;
  bool _closingSheet = false;
  bool _sheetOpenQueueOnInit = false;

  late final PerformanceMonitor _performanceMonitor;
  final FocusNode _shellFocusNode = FocusNode();
  final List<FocusNode> _sidebarFocusNodes = List.generate(
    _destinations.length,
    (_) => FocusNode(),
  );

  @override
  void initState() {
    super.initState();
    _sheetController = AnimationController(vsync: this, value: 0.0)
      ..addStatusListener(_onSheetStatusChanged);
    _performanceMonitor = PerformanceMonitor(logger: widget.controller.logger)
      ..addListener(_onPerformanceChanged);
    WidgetsBinding.instance.addObserver(this);
    widget.controller.recoveryToastListenable.addListener(_onRecoveryToast);
    widget.controller.dontRecommendUndoListenable.addListener(
      _onDontRecommendUndo,
    );
    HardwareKeyboard.instance.addHandler(_handleGlobalKey);
  }

  BuildContext? _toasterContext;

  void _onRecoveryToast() {
    final event = widget.controller.recoveryToastListenable.value;
    final ctx = _toasterContext;
    if (!mounted || event == null || ctx == null || !ctx.mounted) return;
    showFToast(
      context: ctx,
      title: Text(event.message),
      duration: const Duration(seconds: 4),
    );
  }

  void _onDontRecommendUndo() {
    final event = widget.controller.dontRecommendUndoListenable.value;
    final ctx = _toasterContext;
    if (!mounted || event == null || ctx == null || !ctx.mounted) return;
    showFToast(
      context: ctx,
      title: const Text('Removed from recommendations'),
      suffixBuilder: (toastCtx, entry) => FButton(
        key: const Key('dont_recommend_undo_btn'),
        size: FButtonSizeVariant.xs,
        variant: FButtonVariant.ghost,
        onPress: () {
          entry.dismiss();
          widget.controller.undoDontRecommend(event.track);
        },
        child: const Text('Undo'),
      ),
      duration: const Duration(seconds: 4),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      unawaited(widget.controller.flushQueueCheckpoint());
    }
  }

  bool _handleGlobalKey(KeyEvent event) {
    if (event is! KeyDownEvent) return false;
    final isPrimaryMod =
        HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed;
    final isAlt = HardwareKeyboard.instance.isAltPressed;
    final route = ModalRoute.of(context);
    final isCurrentRoute = route == null || route.isCurrent;

    if (event.logicalKey == LogicalKeyboardKey.keyK && isPrimaryMod) {
      if (!mounted || _nowPlayingOpen || !isCurrentRoute) return false;
      unawaited(_openCommandPalette());
      return true;
    }
    if (!mounted || !isCurrentRoute) {
      if (mounted &&
          isAlt &&
          event.logicalKey == LogicalKeyboardKey.arrowLeft &&
          !_nowPlayingOpen &&
          !_commandPaletteOpen) {
        final nav = Navigator.maybeOf(context);
        if (nav != null && nav.canPop()) {
          nav.pop();
          return true;
        }
      }
      return false;
    }

    if (isAlt && event.logicalKey == LogicalKeyboardKey.arrowLeft) {
      _goBack();
      return true;
    }
    if (isAlt && event.logicalKey == LogicalKeyboardKey.arrowRight) {
      _goForward();
      return true;
    }
    if (isPrimaryMod && !_isTextInputFocused()) {
      switch (event.logicalKey) {
        case LogicalKeyboardKey.digit1:
          _openTab(0, _destinations[0].label);
          return true;
        case LogicalKeyboardKey.digit2:
          _openTab(1, _destinations[1].label);
          return true;
        case LogicalKeyboardKey.digit3:
        case LogicalKeyboardKey.keyF:
          _openTab(2, _destinations[2].label);
          return true;
        case LogicalKeyboardKey.digit4:
          _openTab(3, _destinations[3].label);
          return true;
        case LogicalKeyboardKey.keyI:
          if (_isLargeScreen(context)) {
            setState(() => _inspectorVisible = !_inspectorVisible);
            return true;
          }
      }
    }
    if (event.logicalKey == LogicalKeyboardKey.f1 && !_isTextInputFocused()) {
      unawaited(KeyboardShortcutsOverlay.show(context));
      return true;
    }
    if (event.logicalKey == LogicalKeyboardKey.escape &&
        !_nowPlayingOpen &&
        (_openAlbum != null || _secondaryRoute != _SecondaryRoute.none)) {
      _goBack();
      return true;
    }
    if (!_isTextInputFocused() && !_nowPlayingOpen && !_commandPaletteOpen) {
      final isShift = HardwareKeyboard.instance.isShiftPressed;
      if (!isPrimaryMod &&
          !isAlt &&
          !isShift &&
          event.logicalKey == LogicalKeyboardKey.space) {
        unawaited(widget.controller.togglePlay());
        return true;
      }
      if (!isPrimaryMod &&
          !isAlt &&
          !isShift &&
          event.logicalKey == LogicalKeyboardKey.keyM) {
        widget.controller.toggleMute();
        return true;
      }
      if (isShift && event.logicalKey == LogicalKeyboardKey.arrowLeft) {
        final target =
            widget.controller.playback.position - const Duration(seconds: 5);
        unawaited(
          widget.controller.seek(target.isNegative ? Duration.zero : target),
        );
        return true;
      }
      if (isShift && event.logicalKey == LogicalKeyboardKey.arrowRight) {
        final duration =
            widget.controller.currentTrack?.duration ?? Duration.zero;
        final target =
            widget.controller.playback.position + const Duration(seconds: 5);
        unawaited(
          widget.controller.seek(
            duration > Duration.zero && target > duration ? duration : target,
          ),
        );
        return true;
      }
      if (isShift && event.logicalKey == LogicalKeyboardKey.arrowUp) {
        widget.controller.setVolume(
          (widget.controller.volume + 0.05).clamp(0.0, 1.0),
        );
        return true;
      }
      if (isShift && event.logicalKey == LogicalKeyboardKey.arrowDown) {
        widget.controller.setVolume(
          (widget.controller.volume - 0.05).clamp(0.0, 1.0),
        );
        return true;
      }
    }
    return false;
  }

  void _onPerformanceChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  bool _commandPaletteOpen = false;

  Future<void> _openCommandPalette() async {
    if (_commandPaletteOpen) return;
    _commandPaletteOpen = true;
    widget.controller.logger.info('Navigation: opened command palette');
    try {
      await CommandPaletteDialog.show(
        context,
        controller: widget.controller,
        onOpenSearch: () {
          widget.controller.logger.info('Navigation: opened Search');
          widget.controller.setNowPlayingVisible(false);
          _setNowPlaying(false);
          setState(() {
            _openAlbum = null;
            _secondaryRoute = _SecondaryRoute.none;
            _index = 2;
            _visitedTabs.add(2);
            _pushHistory((
              tabIndex: 2,
              secondary: _SecondaryRoute.none,
              album: null,
            ));
          });
        },
        onOpenRadio: _openRadio,
        onOpenPlugins: _openPlugins,
        onManageFolders: widget.controller.canManageLibraryFolders
            ? () => LibraryFoldersDialog.show(
                context,
                controller: widget.controller,
              )
            : null,
        onToggleInspector: _isLargeScreen(context)
            ? () => setState(() => _inspectorVisible = !_inspectorVisible)
            : null,
      );
    } finally {
      _commandPaletteOpen = false;
    }
    if (mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _shellFocusNode.requestFocus();
        }
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.controller.recoveryToastListenable.removeListener(_onRecoveryToast);
    widget.controller.dontRecommendUndoListenable.removeListener(
      _onDontRecommendUndo,
    );
    HardwareKeyboard.instance.removeHandler(_handleGlobalKey);
    _shellFocusNode.dispose();
    for (final node in _sidebarFocusNodes) {
      node.dispose();
    }
    _sheetController
      ..removeStatusListener(_onSheetStatusChanged)
      ..dispose();
    _inspectorTabNotifier.dispose();
    _performanceMonitor
      ..removeListener(_onPerformanceChanged)
      ..dispose();
    super.dispose();
  }

  void _openAlbumView(String title, List<Track> tracks, [Rect? _]) {
    widget.controller.logger.info('Navigation: opened album "$title"');
    // Keep album as an in-shell state swap so tab ticker/hero modes remain
    // deterministic (and tests/pumpAndSettle are stable).
    setState(() {
      _secondaryRoute = _SecondaryRoute.none;
      _openAlbum = (title: title, tracks: tracks);
      _pushHistory((
        tabIndex: _index,
        secondary: _SecondaryRoute.none,
        album: _openAlbum,
      ));
    });
  }

  void _openRadio() {
    HapticFeedback.selectionClick();
    widget.controller.logger.info('Navigation: opened Radio');
    widget.controller.setNowPlayingVisible(false);
    _setNowPlaying(false);
    setState(() {
      _openAlbum = null;
      _secondaryRoute = _SecondaryRoute.radio;
      _pushHistory((
        tabIndex: _index,
        secondary: _SecondaryRoute.radio,
        album: null,
      ));
    });
  }

  void _openPlugins() {
    HapticFeedback.selectionClick();
    widget.controller.logger.info('Navigation: opened Plugins');
    widget.controller.setNowPlayingVisible(false);
    _setNowPlaying(false);
    setState(() {
      _openAlbum = null;
      _secondaryRoute = _SecondaryRoute.plugins;
      _pushHistory((
        tabIndex: _index,
        secondary: _SecondaryRoute.plugins,
        album: null,
      ));
    });
  }

  String _currentShellTitle() {
    if (_openAlbum != null) return _openAlbum!.title;
    return switch (_secondaryRoute) {
      _SecondaryRoute.radio => 'Radio',
      _SecondaryRoute.plugins => 'Plugins',
      _SecondaryRoute.none => _destinations[_index].label,
    };
  }

  void _handleBack() {
    if (_nowPlayingOpen) {
      widget.controller.logger.info('Navigation: closed Now Playing');
      _setNowPlaying(false);
      return;
    }
    if (_openAlbum != null) {
      widget.controller.logger.info('Navigation: closed album view');
      setState(() => _openAlbum = null);
      return;
    }
    if (_secondaryRoute != _SecondaryRoute.none) {
      widget.controller.logger.info('Navigation: closed secondary view');
      setState(() => _secondaryRoute = _SecondaryRoute.none);
      return;
    }
    if (_index != 0) {
      widget.controller.logger.info('Navigation: back to Home');
      setState(() => _index = 0);
      return;
    }
    widget.controller.logger.info('Navigation: back at root');
    unawaited(widget.onRootBack?.call());
  }

  void _openTab(int index, String label) {
    if (index != _index ||
        _nowPlayingOpen ||
        _secondaryRoute != _SecondaryRoute.none) {
      HapticFeedback.selectionClick();
    }
    widget.controller.logger.info('Navigation: opened $label');
    widget.controller.setNowPlayingVisible(false);
    _setNowPlaying(false);
    setState(() {
      _index = index;
      _openAlbum = null;
      _secondaryRoute = _SecondaryRoute.none;
      _visitedTabs.add(index);
      _pushHistory((
        tabIndex: index,
        secondary: _SecondaryRoute.none,
        album: null,
      ));
    });
  }

  Widget _buildTabRoot(int index) {
    return switch (index) {
      0 => HomeView(
        controller: widget.controller,
        onOpenAlbum: _openAlbumView,
        onOpenRadio: _openRadio,
      ),
      1 => LibraryView(
        controller: widget.controller,
        onOpenAlbum: _openAlbumView,
        onPickFolders: widget.controller.canManageLibraryFolders
            ? () => LibraryFoldersDialog.show(
                context,
                controller: widget.controller,
              )
            : null,
      ),
      2 => SearchView(
        controller: widget.controller,
        onOpenAlbum: _openAlbumView,
      ),
      _ => SettingsView(
        controller: widget.controller,
        onOpenPlugins: _openPlugins,
        useHubLayout: true,
      ),
    };
  }

  Rect _measureMiniPlayerRect() {
    final stackBox =
        _shellStackKey.currentContext?.findRenderObject() as RenderBox?;
    final miniBox =
        _miniPlayerKey.currentContext?.findRenderObject() as RenderBox?;
    if (stackBox != null &&
        stackBox.hasSize &&
        miniBox != null &&
        miniBox.hasSize) {
      final topLeft = miniBox.localToGlobal(Offset.zero, ancestor: stackBox);
      return topLeft & miniBox.size;
    }
    return Rect.zero;
  }

  void _onSheetStatusChanged(AnimationStatus status) {
    if (_closingSheet &&
        (status == AnimationStatus.completed ||
            status == AnimationStatus.dismissed) &&
        _sheetMounted) {
      _finishNowPlayingClose();
    }
  }

  Future<void> _openNowPlaying({bool openQueueSheet = false}) async {
    if (_nowPlayingOpen && !_closingSheet) return;
    HapticFeedback.selectionClick();
    widget.controller.logger.info('Navigation: opened Now Playing');
    widget.controller.setNowPlayingVisible(true);
    final measuredRect = _measureMiniPlayerRect();
    setState(() {
      _collapsedSheetRect = measuredRect;
      _sheetOpenQueueOnInit = openQueueSheet;
      _sheetMounted = true;
      _closingSheet = false;
      _nowPlayingOpen = true;
    });
    final reducedMotion =
        _performanceMonitor.liteMode ||
        (mounted && MediaQuery.disableAnimationsOf(context));
    if (reducedMotion) {
      _sheetController.value = 1.0;
      return;
    }
    final sim = SpringSimulation(
      StudioMotion.playerSheetSpring,
      _sheetController.value,
      1.0,
      0.0,
    );
    await _sheetController.animateWith(sim);
  }

  void _closeNowPlayingRoute() {
    if ((!_sheetMounted && !_nowPlayingOpen) || _closingSheet) return;
    _closingSheet = true;
    final reducedMotion =
        _performanceMonitor.liteMode ||
        (mounted && MediaQuery.disableAnimationsOf(context));
    if (reducedMotion) {
      _sheetController.value = 0.0;
      _finishNowPlayingClose();
      return;
    }
    final sim = SpringSimulation(
      StudioMotion.playerSheetSpring,
      _sheetController.value,
      0.0,
      -1.5,
    );
    unawaited(_sheetController.animateWith(sim));
  }

  void _handleSheetDragUpdate(DragUpdateDetails details) {
    final stackBox =
        _shellStackKey.currentContext?.findRenderObject() as RenderBox?;
    final height = stackBox != null && stackBox.hasSize
        ? stackBox.size.height
        : 720.0;
    if (height <= 0) return;
    final delta = details.primaryDelta ?? 0.0;
    _sheetController.value = (_sheetController.value - (delta / height)).clamp(
      0.0,
      1.0,
    );
  }

  void _handleSheetDragEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0.0;
    if (velocity > 500 || _sheetController.value < 0.72) {
      _closeNowPlayingRoute();
    } else {
      _closingSheet = false;
      final sim = SpringSimulation(
        StudioMotion.playerSheetSpring,
        _sheetController.value,
        1.0,
        (-velocity / 800.0).clamp(-4.0, 4.0),
      );
      unawaited(_sheetController.animateWith(sim));
    }
  }

  void _finishNowPlayingClose() {
    final pendingAlbum = _pendingAlbumAfterPop;
    final pendingArtist = _pendingArtistAfterPop;
    _pendingAlbumAfterPop = null;
    _pendingArtistAfterPop = null;
    widget.controller.setNowPlayingVisible(false);
    setState(() {
      _sheetMounted = false;
      _closingSheet = false;
      _sheetOpenQueueOnInit = false;
      _nowPlayingOpen = false;
      if (pendingAlbum != null) {
        _openAlbum = pendingAlbum;
      }
    });
    if (pendingArtist != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.of(context).push(
          StudioPageRoute<void>(
            builder: (_) => ArtistView(
              controller: widget.controller,
              artistName: pendingArtist.artistName,
              tracks: pendingArtist.tracks,
              onOpenAlbum: _openAlbumView,
            ),
          ),
        );
      });
    }
  }

  void _setNowPlaying(bool open) {
    if (open) {
      unawaited(_openNowPlaying());
    } else {
      if (!_nowPlayingOpen) return;
      // The state restore happens after the pop animation in
      // `_finishNowPlayingClose`, keeping offstage tabs frozen mid-transition.
      _closeNowPlayingRoute();
    }
  }

  /// Desktop inspector panel shown alongside the main tab content on large
  /// screens (≥1200dp). Provides quick access to lyrics and the up-next queue
  /// without leaving the current tab.
  Widget _desktopContent(BuildContext context, bool compact, Widget body) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Main tab content takes the majority of the width.
        Expanded(
          flex: 3,
          child: Column(
            children: [
              if (compact)
                _ImmersiveTopHeader(
                  key: const Key('immersive_shell_header'),
                  title: _currentShellTitle(),
                  controller: widget.controller,
                  onBack:
                      _openAlbum != null ||
                          _secondaryRoute != _SecondaryRoute.none
                      ? () => setState(() {
                          _openAlbum = null;
                          _secondaryRoute = _SecondaryRoute.none;
                        })
                      : null,
                ),
              Expanded(child: body),
            ],
          ),
        ),
        // Inspector panel on the right.
        if (_inspectorVisible)
          SizedBox(
            width: MediaQuery.sizeOf(context).width >= 1200 ? 340 : 280,
            child: DesktopInspector(
              controller: widget.controller,
              tabNotifier: _inspectorTabNotifier,
              onClose: () => setState(() => _inspectorVisible = false),
              onOpenAlbum: _openAlbumView,
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    if (size.width < 32 || size.height < 32) {
      // Android can emit an initial 0x0 frame before viewport metrics arrive;
      // forui's ItemContentLayout subtracts 30px padding and throws on w=0.
      return ColoredBox(color: context.theme.colors.background);
    }

    final layoutClass = consoleLayoutClassFor(size);
    final isCompactLandscape =
        layoutClass == ConsoleLayoutClass.compactLandscape;
    final compact = !isCompactLandscape && size.width < 840;

    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    // Tabs keep their state alive in a FadeIndexedStack-style Stack so incoming
    // and outgoing tabs crossfade smoothly without snapping in 1 frame.
    final tabsActive =
        _openAlbum == null && _secondaryRoute == _SecondaryRoute.none;
    final tabs = Stack(
      key: const Key('shell_indexed_stack'),
      fit: StackFit.expand,
      children: [
        for (var i = 0; i < _destinations.length; i++)
          _AnimatedTabSlot(
            active: tabsActive && i == _index,
            visited: _visitedTabs.contains(i),
            disableAnimations: disableAnimations,
            child: TickerMode(
              key: Key('shell_tab_ticker_$i'),
              enabled: i == _index && !_nowPlayingOpen && tabsActive,
              // Only the visible tab may contribute heroes: two alive tabs
              // can show the same artwork and would collide on the tag.
              child: HeroMode(
                enabled: i == _index && tabsActive,
                child: _visitedTabs.contains(i)
                    ? _buildTabRoot(i)
                    : const SizedBox.shrink(),
              ),
            ),
          ),
      ],
    );

    // The album / secondary views are siblings of the tabs so they can own
    // their ticker mode and keep background tabs from ticking while open.
    final Widget body = Stack(
      fit: StackFit.expand,
      children: [
        tabs,
        ListenableBuilder(
          listenable: widget.controller.settingsListenable,
          builder: (context, _) {
            final rel = widget.controller.availableUpdate;
            if (!widget.controller.hasUnnotifiedUpdate || rel == null) {
              return const SizedBox.shrink();
            }
            return Positioned(
              top: 12,
              right: 16,
              left: 16,
              child: SafeArea(
                bottom: false,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: FCard(
                      key: const Key('in_app_update_banner'),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        child: Row(
                          children: [
                            const Icon(FLucideIcons.download, size: 16),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Update available: ${rel.tagName}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            FButton(
                              key: const Key('in_app_update_view_btn'),
                              size: FButtonSizeVariant.xs,
                              mainAxisSize: MainAxisSize.min,
                              onPress: () {
                                widget.controller.dismissUpdateNotification();
                                Navigator.of(context).push(
                                  StudioPageRoute<void>(
                                    origin: StudioPageRoute.originFromContext(
                                      context,
                                    ),
                                    builder: (_) => UpdatesSettingsPage(
                                      controller: widget.controller,
                                    ),
                                  ),
                                );
                              },
                              child: const Text('View'),
                            ),
                            const SizedBox(width: 4),
                            FButton.icon(
                              key: const Key('in_app_update_dismiss_btn'),
                              variant: FButtonVariant.ghost,
                              size: FButtonSizeVariant.xs,
                              onPress:
                                  widget.controller.dismissUpdateNotification,
                              child: const Icon(FLucideIcons.x, size: 14),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
        AnimatedSwitcher(
          duration: disableAnimations
              ? Duration.zero
              : const Duration(milliseconds: 240),
          reverseDuration: disableAnimations
              ? Duration.zero
              : const Duration(milliseconds: 200),
          switchInCurve: StudioMotion.fastEffectsCurve,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: _overlayRouteTransition,
          child: KeyedSubtree(
            key: ValueKey('secondary_${_secondaryRoute.name}'),
            child: TickerMode(
              key: const Key('shell_secondary_ticker'),
              enabled:
                  _openAlbum == null &&
                  _secondaryRoute != _SecondaryRoute.none &&
                  !_nowPlayingOpen,
              child: switch (_secondaryRoute) {
                _SecondaryRoute.radio => RadioScreen(
                  controller: widget.controller,
                ),
                _SecondaryRoute.plugins => PluginsView(
                  controller: widget.controller,
                ),
                _SecondaryRoute.none => const SizedBox.shrink(),
              },
            ),
          ),
        ),
        AnimatedSwitcher(
          duration: disableAnimations
              ? Duration.zero
              : const Duration(milliseconds: 240),
          reverseDuration: disableAnimations
              ? Duration.zero
              : const Duration(milliseconds: 200),
          switchInCurve: StudioMotion.fastEffectsCurve,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: _overlayRouteTransition,
          child: KeyedSubtree(
            key: ValueKey(
              _openAlbum == null ? 'album_none' : 'album_${_openAlbum!.title}',
            ),
            child: TickerMode(
              key: const Key('shell_album_ticker'),
              enabled: _openAlbum != null && !_nowPlayingOpen,
              child: _openAlbum == null
                  ? const SizedBox.shrink()
                  : AlbumView(
                      controller: widget.controller,
                      albumTitle: _openAlbum!.title,
                      tracks: _openAlbum!.tracks,
                      onBack: () {
                        widget.controller.logger.info(
                          'Navigation: closed album view',
                        );
                        setState(() => _openAlbum = null);
                      },
                    ),
            ),
          ),
        ),
      ],
    );

    final content = Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: ListenableBuilder(
              listenable: widget.controller,
              builder: (context, _) {
                final primary = context.theme.colors.primary;
                final accent = widget.controller.currentTrack != null
                    ? widget.controller.activeAccentColor(primary)
                    : primary;
                return AnimatedContainer(
                  key: const Key('shell_ambient_wash'),
                  duration: disableAnimations
                      ? Duration.zero
                      : const Duration(milliseconds: 500),
                  curve: Curves.easeInOutCubic,
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(0, -0.85),
                      radius: 1.25,
                      colors: [
                        accent.withValues(
                          alpha: widget.controller.isPlaying ? 0.14 : 0.08,
                        ),
                        accent.withValues(alpha: 0.02),
                        const Color(0x00000000),
                      ],
                      stops: const [0.0, 0.45, 1.0],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        Positioned.fill(
          child: SafeArea(
            bottom: false,
            child: _isLargeScreen(context)
                ? _desktopContent(context, compact, body)
                : Column(
                    children: [
                      if (compact)
                        _ImmersiveTopHeader(
                          key: const Key('immersive_shell_header'),
                          title: _currentShellTitle(),
                          controller: widget.controller,
                          onBack:
                              _openAlbum != null ||
                                  _secondaryRoute != _SecondaryRoute.none
                              ? () => setState(() {
                                  _openAlbum = null;
                                  _secondaryRoute = _SecondaryRoute.none;
                                })
                              : null,
                        ),
                      Expanded(child: body),
                    ],
                  ),
          ),
        ),
        Positioned(
          key: const Key('floating_mini_player_overlay'),
          left: 0,
          right: 0,
          bottom: 0,
          child: MiniPlayer(
            key: _miniPlayerKey,
            controller: widget.controller,
            onOpenNowPlaying: (_) => _openNowPlaying(),
            onToggleLyrics: _isLargeScreen(context)
                ? () {
                    setState(() => _inspectorVisible = true);
                    _inspectorTabNotifier.value = 0;
                  }
                : null,
            onOpenUpNext: () {
              if (_isLargeScreen(context)) {
                setState(() => _inspectorVisible = true);
                _inspectorTabNotifier.value = 1;
              } else {
                unawaited(
                  showQuickUpNextSheet(
                    context: context,
                    controller: widget.controller,
                    onOpenFullQueue: () =>
                        _openNowPlaying(openQueueSheet: true),
                  ),
                );
              }
            },
          ),
        ),
      ],
    );

    final shellRoot = isCompactLandscape
        ? FScaffold(
            key: const ValueKey('shell_root'),
            childPad: false,
            child: Row(
              children: [
                _compactLandscapeRail(context),
                const ColoredBox(
                  color: Color(0xFF242832),
                  child: SizedBox(width: 1, height: double.infinity),
                ),
                Expanded(child: content),
              ],
            ),
          )
        : compact
        ? FScaffold(
            key: const ValueKey('shell_root'),
            childPad: false,
            footer: FBottomNavigationBar(
              index: _index,
              onChange: (index) => _openTab(index, _destinations[index].label),
              children: [
                for (final destination in _destinations)
                  FBottomNavigationBarItem(
                    icon: Icon(destination.icon),
                    label: Text(destination.label),
                  ),
              ],
            ),
            child: content,
          )
        : FScaffold(
            key: const ValueKey('shell_root'),
            sidebar: CallbackShortcuts(
              bindings: {
                const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
                    FocusManager.instance.primaryFocus?.nextFocus(),
                const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
                    FocusManager.instance.primaryFocus?.previousFocus(),
              },
              child: FocusTraversalGroup(
                policy: OrderedTraversalPolicy(),
                child: FSidebar(
                  header: const Padding(
                    padding: EdgeInsets.fromLTRB(16, 20, 16, 12),
                    child: Text(
                      'Music Player',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  children: [
                    for (final (index, destination) in _destinations.indexed)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        child: FSidebarItem(
                          key: Key(
                            'sidebar_item_${destination.label.toLowerCase()}',
                          ),
                          focusNode: _sidebarFocusNodes[index],
                          icon: Icon(destination.icon),
                          label: Text(destination.label),
                          selected:
                              _index == index &&
                              _openAlbum == null &&
                              _secondaryRoute == _SecondaryRoute.none,
                          onPress: () => _openTab(index, destination.label),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 12, 4),
                      child: GestureDetector(
                        key: const Key('sidebar_sources_toggle'),
                        behavior: HitTestBehavior.opaque,
                        onTap: () => setState(
                          () => _sourcesExpanded = !_sourcesExpanded,
                        ),
                        child: Row(
                          children: [
                            Text(
                              'SOURCES',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.2,
                                color: context.theme.colors.mutedForeground,
                              ),
                            ),
                            const Spacer(),
                            Icon(
                              _sourcesExpanded
                                  ? FLucideIcons.chevronDown
                                  : FLucideIcons.chevronRight,
                              size: 13,
                              color: context.theme.colors.mutedForeground,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (_sourcesExpanded)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        child: FSidebarItem(
                          key: const Key('sidebar_item_plugins'),
                          icon: const Icon(FLucideIcons.blocks),
                          label: widget.controller.activePluginCount > 0
                              ? Row(
                                  children: [
                                    const Text('Plugins'),
                                    const Spacer(),
                                    FBadge(
                                      variant: FBadgeVariant.secondary,
                                      child: Text(
                                        '${widget.controller.activePluginCount} active',
                                      ),
                                    ),
                                  ],
                                )
                              : const Text('Plugins'),
                          selected:
                              _secondaryRoute == _SecondaryRoute.plugins &&
                              _openAlbum == null,
                          onPress: _openPlugins,
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 12, 4),
                      child: GestureDetector(
                        key: const Key('sidebar_stations_toggle'),
                        behavior: HitTestBehavior.opaque,
                        onTap: () => setState(
                          () => _stationsExpanded = !_stationsExpanded,
                        ),
                        child: Row(
                          children: [
                            Text(
                              'STATIONS',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.2,
                                color: context.theme.colors.mutedForeground,
                              ),
                            ),
                            const Spacer(),
                            Icon(
                              _stationsExpanded
                                  ? FLucideIcons.chevronDown
                                  : FLucideIcons.chevronRight,
                              size: 13,
                              color: context.theme.colors.mutedForeground,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (_stationsExpanded)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        child: FSidebarItem(
                          key: const Key('sidebar_item_radio'),
                          icon: const Icon(FLucideIcons.radio),
                          label: const Text('Radio'),
                          selected:
                              _secondaryRoute == _SecondaryRoute.radio &&
                              _openAlbum == null,
                          onPress: _openRadio,
                        ),
                      ),
                    if (widget.controller.pinnedItems.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
                        child: Text(
                          'PINNED',
                          key: const Key('sidebar_pinned_header'),
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.2,
                            color: context.theme.colors.mutedForeground,
                          ),
                        ),
                      ),
                      for (final item in widget.controller.pinnedItems)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          child: FSidebarItem(
                            key: Key('sidebar_pinned_$item'),
                            icon: const Icon(FLucideIcons.pin, size: 15),
                            label: Text(
                              item,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            onPress: () => widget.controller.startRadio(),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ),
            header: FHeader.nested(
              title: Text(_currentShellTitle()),
              titleAlignment: Alignment.centerLeft,
              prefixes: [
                FHeaderAction(
                  key: const Key('desktop_back_button'),
                  icon: Icon(
                    FLucideIcons.arrowLeft,
                    color: _canGoBack
                        ? context.theme.colors.foreground
                        : context.theme.colors.mutedForeground.withValues(
                            alpha: 0.4,
                          ),
                  ),
                  semanticsLabel: 'Back',
                  onPress: _canGoBack ? _goBack : null,
                ),
                FHeaderAction(
                  key: const Key('desktop_forward_button'),
                  icon: Icon(
                    FLucideIcons.arrowRight,
                    color: _canGoForward
                        ? context.theme.colors.foreground
                        : context.theme.colors.mutedForeground.withValues(
                            alpha: 0.4,
                          ),
                  ),
                  semanticsLabel: 'Forward',
                  onPress: _canGoForward ? _goForward : null,
                ),
              ],
              suffixes: [
                FHeaderAction(
                  key: const Key('desktop_command_palette_button'),
                  icon: const Icon(FLucideIcons.search),
                  semanticsLabel: 'Search and commands (Ctrl+K)',
                  onPress: () => unawaited(_openCommandPalette()),
                ),
                FHeaderAction(
                  key: const Key('desktop_inspector_toggle_button'),
                  icon: Icon(
                    FLucideIcons.panelRight,
                    color: _inspectorVisible
                        ? context.theme.colors.primary
                        : context.theme.colors.mutedForeground,
                  ),
                  semanticsLabel: 'Toggle inspector (Ctrl+I)',
                  onPress: () =>
                      setState(() => _inspectorVisible = !_inspectorVisible),
                ),
              ],
            ),
            child: content,
          );

    return FToaster(
      child: Builder(
        builder: (toasterCtx) {
          _toasterContext = toasterCtx;
          return PopScope(
            canPop: false,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) {
                _handleBack();
              }
            },
            child: Listener(
              onPointerDown: (event) {
                if (event.kind != PointerDeviceKind.mouse) return;
                if (event.buttons == kBackMouseButton) {
                  _goBack();
                } else if (event.buttons == kForwardMouseButton) {
                  _goForward();
                }
              },
              child: Focus(
                autofocus: true,
                focusNode: _shellFocusNode,
                child: Stack(
                  key: _shellStackKey,
                  fit: StackFit.expand,
                  children: [
                    RepaintBoundary(
                      child: IgnorePointer(
                        ignoring: _nowPlayingOpen,
                        child: TickerMode(
                          enabled: !_nowPlayingOpen,
                          child: shellRoot,
                        ),
                      ),
                    ),
                    if (_sheetMounted)
                      PlayerSheetContainer(
                        progress: _sheetController,
                        collapsedRect: _collapsedSheetRect,
                        onVerticalDragUpdate: _handleSheetDragUpdate,
                        onVerticalDragEnd: _handleSheetDragEnd,
                        expandedChild: NowPlayingView(
                          controller: widget.controller,
                          liteMode: _performanceMonitor.liteMode,
                          openQueueOnInit: _sheetOpenQueueOnInit,
                          onOpenAlbum: (albumTitle, tracks) {
                            HapticFeedback.selectionClick();
                            _pendingAlbumAfterPop = (
                              title: albumTitle,
                              tracks: tracks,
                            );
                            _closeNowPlayingRoute();
                          },
                          onOpenArtist: (artistName, tracks) {
                            HapticFeedback.selectionClick();
                            _pendingArtistAfterPop = (
                              artistName: artistName,
                              tracks: tracks,
                            );
                            _closeNowPlayingRoute();
                          },
                          onClose: _closeNowPlayingRoute,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _compactLandscapeRail(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    final colors = context.theme.colors;
    final items =
        <({String label, IconData icon, bool selected, VoidCallback onTap})>[
          for (final (index, dest) in _destinations.take(3).indexed)
            (
              label: dest.label,
              icon: dest.icon,
              selected:
                  _openAlbum == null &&
                  _secondaryRoute == _SecondaryRoute.none &&
                  _index == index,
              onTap: () => _openTab(index, dest.label),
            ),
          (
            label: 'Radio',
            icon: FLucideIcons.radio,
            selected:
                _openAlbum == null && _secondaryRoute == _SecondaryRoute.radio,
            onTap: _openRadio,
          ),
          (
            label: _destinations[3].label,
            icon: _destinations[3].icon,
            selected:
                _openAlbum == null &&
                _secondaryRoute == _SecondaryRoute.none &&
                _index == 3,
            onTap: () => _openTab(3, _destinations[3].label),
          ),
        ];

    return ColoredBox(
      key: const Key('compact_landscape_nav_rail'),
      color: const Color(0xFF0A0B0E),
      child: Padding(
        padding: EdgeInsets.only(
          left: padding.left,
          top: padding.top + 8,
          bottom: padding.bottom + 8,
        ),
        child: SizedBox(
          width: 64,
          child: SingleChildScrollView(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (final item in items)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Semantics(
                      label: item.label,
                      button: true,
                      selected: item.selected,
                      child: FButton.icon(
                        key: Key('compact_rail_${item.label.toLowerCase()}'),
                        variant: item.selected
                            ? FButtonVariant.secondary
                            : FButtonVariant.ghost,
                        onPress: item.onTap,
                        child: Icon(
                          item.icon,
                          size: 20,
                          color: item.selected
                              ? colors.primary
                              : colors.mutedForeground,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ImmersiveTopHeader extends StatelessWidget {
  const _ImmersiveTopHeader({
    required this.title,
    required this.controller,
    this.onBack,
    super.key,
  });

  final String title;
  final PlayerController controller;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final accent = controller.currentTrack != null
            ? controller.activeAccentColor(colors.primary)
            : colors.primary;
        return CustomPaint(
          painter: _ImmersiveHeaderPainter(
            accent: accent,
            isPlaying: controller.isPlaying,
          ),
          child: SizedBox(
            height: 46,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  if (onBack != null) ...[
                    FButton.icon(
                      variant: FButtonVariant.ghost,
                      size: FButtonSizeVariant.xs,
                      onPress: onBack,
                      child: const Icon(FLucideIcons.chevronLeft, size: 18),
                    ),
                    const SizedBox(width: 6),
                  ],
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                        color: colors.foreground,
                      ),
                    ),
                  ),
                  if (controller.currentTrack != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: controller.isPlaying
                                  ? accent
                                  : colors.mutedForeground,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            controller.isPlaying ? 'LIVE AUDIO' : 'PAUSED',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.8,
                              color: controller.isPlaying
                                  ? accent
                                  : colors.mutedForeground,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ImmersiveHeaderPainter extends CustomPainter {
  const _ImmersiveHeaderPainter({
    required this.accent,
    required this.isPlaying,
  });

  final Color accent;
  final bool isPlaying;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          accent.withValues(alpha: isPlaying ? 0.14 : 0.06),
          accent.withValues(alpha: 0.0),
        ],
      ).createShader(rect);
    canvas.drawRect(rect, paint);
  }

  @override
  bool shouldRepaint(_ImmersiveHeaderPainter oldDelegate) =>
      oldDelegate.accent != accent || oldDelegate.isPlaying != isPlaying;
}

Widget _overlayRouteTransition(Widget child, Animation<double> animation) {
  return FadeTransition(
    opacity: animation,
    child: SlideTransition(
      position: Tween<Offset>(
        begin: const Offset(0, 0.04),
        end: Offset.zero,
      ).animate(animation),
      child: ScaleTransition(
        scale: Tween<double>(begin: 0.95, end: 1.0).animate(animation),
        child: child,
      ),
    ),
  );
}

/// Fade-and-scale tab slot that animates both incoming (including first visit)
/// and outgoing transitions before marking inactive tabs [Offstage].
class _AnimatedTabSlot extends StatefulWidget {
  const _AnimatedTabSlot({
    required this.active,
    required this.visited,
    required this.disableAnimations,
    required this.child,
  });

  final bool active;
  final bool visited;
  final bool disableAnimations;
  final Widget child;

  @override
  State<_AnimatedTabSlot> createState() => _AnimatedTabSlotState();
}

class _AnimatedTabSlotState extends State<_AnimatedTabSlot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _curved;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.disableAnimations
          ? Duration.zero
          : const Duration(milliseconds: 160),
      value: widget.active && !widget.visited
          ? 1.0
          : (widget.active && widget.disableAnimations ? 1.0 : 0.0),
    );
    _curved = CurvedAnimation(
      parent: _controller,
      curve: StudioMotion.fastEffectsCurve,
      reverseCurve: Curves.easeInCubic,
    );
    if (widget.active && _controller.value < 1.0) {
      unawaited(_controller.forward());
    }
  }

  @override
  void didUpdateWidget(covariant _AnimatedTabSlot oldWidget) {
    super.didUpdateWidget(oldWidget);
    _controller.duration = widget.disableAnimations
        ? Duration.zero
        : const Duration(milliseconds: 160);
    if (widget.active && !oldWidget.active) {
      if (widget.disableAnimations) {
        _controller.value = 1.0;
      } else {
        unawaited(_controller.forward());
      }
    } else if (!widget.active && oldWidget.active) {
      if (widget.disableAnimations) {
        _controller.value = 0.0;
      } else {
        unawaited(_controller.reverse());
      }
    }
  }

  @override
  void dispose() {
    _curved.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.visited && !widget.active) {
      return Offstage(offstage: true, child: widget.child);
    }
    return AnimatedBuilder(
      animation: _curved,
      builder: (context, child) {
        final v = _curved.value;
        final offstage = !widget.active && v <= 0.001;
        return Offstage(
          offstage: offstage,
          child: IgnorePointer(
            ignoring: !widget.active,
            child: Opacity(
              opacity: v.clamp(0.0, 1.0),
              child: Transform.scale(scale: 0.985 + (0.015 * v), child: child),
            ),
          ),
        );
      },
      child: widget.child,
    );
  }
}
