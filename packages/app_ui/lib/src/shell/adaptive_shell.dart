import 'dart:async';

import 'package:core_domain/core_domain.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

import 'package:app_ui/src/performance_monitor.dart';
import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/screens/album_view.dart';
import 'package:app_ui/src/screens/home_view.dart';
import 'package:app_ui/src/screens/library_view.dart';
import 'package:app_ui/src/widgets/section_morph_route.dart';
import 'package:app_ui/src/screens/now_playing_view.dart';
import 'package:app_ui/src/screens/plugins_view.dart';
import 'package:app_ui/src/screens/radio_screen.dart';
import 'package:app_ui/src/screens/search_view.dart';
import 'package:app_ui/src/screens/settings_view.dart';
import 'package:app_ui/src/widgets/command_palette_dialog.dart';
import 'package:app_ui/src/widgets/desktop_inspector.dart';
import 'package:app_ui/src/widgets/mini_player.dart';
import 'package:app_ui/src/window_size_class.dart';

class AdaptiveShell extends StatefulWidget {
  const AdaptiveShell({
    required this.controller,
    this.onRootBack,
    super.key,
  });

  final PlayerController controller;
  final Future<void> Function()? onRootBack;

  @override
  State<AdaptiveShell> createState() => _AdaptiveShellState();
}

class _AdaptiveShellState extends State<AdaptiveShell> {
  static const _destinations = <({String label, IconData icon})>[
    (label: 'Home', icon: FLucideIcons.house),
    (label: 'Library', icon: FLucideIcons.libraryBig),
    (label: 'Search', icon: FLucideIcons.search),
    (label: 'Radio', icon: FLucideIcons.radio),
    (label: 'Plugins', icon: FLucideIcons.blocks),
    (label: 'Settings', icon: FLucideIcons.settings),
  ];

  int _index = 0;
  bool _nowPlayingOpen = false;
  ({String title, List<Track> tracks})? _openAlbum;

  /// Whether the screen is wide enough (≥1200dp) for the desktop inspector.
  bool _isLargeScreen(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= 1200;

  /// Tabs are built the first time they are opened, so startup does not pay
  /// for the Library, Search, Plugins and Settings trees.
  final Set<int> _visitedTabs = <int>{0};

  late final PerformanceMonitor _performanceMonitor;

  @override
  void initState() {
    super.initState();
    _performanceMonitor = PerformanceMonitor(logger: widget.controller.logger)
      ..addListener(_onPerformanceChanged);
  }

  void _onPerformanceChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  void _openCommandPalette() {
    widget.controller.logger.info('Navigation: opened command palette');
    unawaited(
      CommandPaletteDialog.show(
        context,
        controller: widget.controller,
        onOpenSearch: () {
          widget.controller.logger.info('Navigation: opened Search');
          widget.controller.setNowPlayingVisible(false);
          _setNowPlaying(false);
          setState(() {
            _openAlbum = null;
            _index = 2;
            _visitedTabs.add(2);
          });
        },
      ),
    );
  }

  @override
  void dispose() {
    _performanceMonitor
      ..removeListener(_onPerformanceChanged)
      ..dispose();
    super.dispose();
  }

  void _openAlbumView(String title, List<Track> tracks, [Rect? _]) {
    widget.controller.logger.info('Navigation: opened album "$title"');
    // Keep album as an in-shell state swap so tab ticker/hero modes remain
    // deterministic (and tests/pumpAndSettle are stable).
    setState(() => _openAlbum = (title: title, tracks: tracks));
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
    if (_index != 0) {
      widget.controller.logger.info('Navigation: back to Home');
      setState(() => _index = 0);
      return;
    }
    widget.controller.logger.info('Navigation: back at root');
    unawaited(widget.onRootBack?.call());
  }

  void _openTab(int index, String label) {
    if (index != _index || _nowPlayingOpen) {
      HapticFeedback.selectionClick();
    }
    widget.controller.logger.info('Navigation: opened $label');
    widget.controller.setNowPlayingVisible(false);
    _setNowPlaying(false);
    setState(() {
      _index = index;
      _openAlbum = null;
      _visitedTabs.add(index);
    });
  }

  Widget _buildTabRoot(int index) {
    return switch (index) {
      0 => HomeView(
        controller: widget.controller,
        onOpenAlbum: _openAlbumView,
      ),
      1 => LibraryView(
        controller: widget.controller,
        onOpenAlbum: _openAlbumView,
      ),
      2 => SearchView(
        controller: widget.controller,
        onOpenAlbum: _openAlbumView,
      ),
      3 => RadioScreen(controller: widget.controller),
      4 => PluginsView(controller: widget.controller),
      _ => SettingsView(
        controller: widget.controller,
        onOpenPlugins: () => _openTab(4, 'Plugins'),
      ),
    };
  }

  Future<void> _openNowPlaying({Rect? sourceRect}) async {
    if (_nowPlayingOpen) return;
    HapticFeedback.selectionClick();
    widget.controller.logger.info('Navigation: opened Now Playing');
    widget.controller.setNowPlayingVisible(true);
    setState(() => _nowPlayingOpen = true);
    final navigator = Navigator.maybeOf(context);
    if (navigator == null) return;
    await navigator.push(
      SectionMorphRoute<void>(
        sourceRect: sourceRect,
        sourceRadius: 20,
        reducedMotion: _performanceMonitor.liteMode,
        destinationBuilder: (_) => NowPlayingView(
          controller: widget.controller,
          liteMode: _performanceMonitor.liteMode,
          onOpenAlbum: (albumTitle, tracks) {
            HapticFeedback.selectionClick();
            widget.controller.setNowPlayingVisible(false);
            setState(() => _nowPlayingOpen = false);
            _openAlbumView(albumTitle, tracks);
          },
          onClose: () {
            widget.controller.setNowPlayingVisible(false);
            setState(() => _nowPlayingOpen = false);
            Navigator.of(context).pop();
          },
        ),
      ),
    );
    if (mounted) {
      widget.controller.setNowPlayingVisible(false);
      setState(() => _nowPlayingOpen = false);
    }
  }

  void _setNowPlaying(bool open) {
    if (open) {
      unawaited(_openNowPlaying());
    } else {
      if (!_nowPlayingOpen) return;
      widget.controller.setNowPlayingVisible(false);
      setState(() => _nowPlayingOpen = false);
      Navigator.maybeOf(context)?.pop();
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
                  title: _openAlbum?.title ?? _destinations[_index].label,
                  controller: widget.controller,
                  onBack: _openAlbum != null
                      ? () => setState(() => _openAlbum = null)
                      : null,
                ),
              Expanded(
                child: body,
              ),
            ],
          ),
        ),
        // Inspector panel on the right.
        Expanded(
          flex: 1,
          child: DesktopInspector(controller: widget.controller),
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

    final width = size.width;
    final sizeClass = windowSizeClassFor(width);
    final compact =
        sizeClass == WindowSizeClass.compact ||
        sizeClass == WindowSizeClass.medium;

    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    // Tabs keep their state alive in an IndexedStack but only the selected one
    // is onstage. Unvisited tabs are never built, so their subtrees cost
    // nothing until the person opens them.
    final tabs = IndexedStack(
      key: const Key('shell_indexed_stack'),
      index: _openAlbum == null ? _index : null,
      children: [
        for (var i = 0; i < _destinations.length; i++)
          TickerMode(
            key: Key('shell_tab_ticker_$i'),
            enabled: i == _index && !_nowPlayingOpen && _openAlbum == null,
            child: _visitedTabs.contains(i)
                // Only the visible tab may contribute heroes: two alive tabs
                // can show the same artwork and would collide on the tag.
                ? HeroMode(
                    enabled: i == _index && _openAlbum == null,
                    child: _buildTabRoot(i),
                  )
                : const SizedBox.shrink(),
          ),
      ],
    );

    // The album is a sibling of the tabs so it can own its ticker mode and
    // keep the (background) tabs from ticking while it is open.
    final Widget body = Stack(
      fit: StackFit.expand,
      children: [
        tabs,
        TickerMode(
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
                          title: _openAlbum?.title ?? _destinations[_index].label,
                          controller: widget.controller,
                          onBack: _openAlbum != null
                              ? () => setState(() => _openAlbum = null)
                              : null,
                        ),
                      Expanded(
                        child: body,
                      ),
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
            controller: widget.controller,
            onOpenNowPlaying: (sourceRect) => _openNowPlaying(sourceRect: sourceRect),
          ),
        ),
      ],
    );

    final shellRoot = compact
        ? FScaffold(
            key: const ValueKey('shell_root'),
            childPad: false,
            footer: FBottomNavigationBar(
              index: _index,
              onChange: (index) =>
                  _openTab(index, _destinations[index].label),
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
            sidebar: FSidebar(
              header: const Padding(
                padding: EdgeInsets.fromLTRB(16, 20, 16, 12),
                child: Text(
                  'Music Player',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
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
                      icon: Icon(destination.icon),
                      label: index == 3 &&
                              widget.controller.activePluginCount > 0
                          ? Row(
                              children: [
                                Text(destination.label),
                                const Spacer(),
                                FBadge(
                                  variant: FBadgeVariant.secondary,
                                  child: Text(
                                    '${widget.controller.activePluginCount} active',
                                  ),
                                ),
                              ],
                            )
                          : Text(destination.label),
                      selected: _index == index && _openAlbum == null,
                      onPress: () => _openTab(index, destination.label),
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
            header: FHeader(
              title: Text(_openAlbum?.title ?? _destinations[_index].label),
            ),
            child: content,
          );

    bool isTextInputFocused() {
      final ctx = FocusManager.instance.primaryFocus?.context;
      if (ctx == null) return false;
      return ctx.widget is EditableText ||
          ctx.findAncestorWidgetOfExactType<EditableText>() != null;
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _handleBack();
        }
      },
      child: CallbackShortcuts(
        bindings: <ShortcutActivator, VoidCallback>{
          const SingleActivator(LogicalKeyboardKey.space): () {
            if (!isTextInputFocused()) {
              unawaited(widget.controller.togglePlay());
            }
          },
          const SingleActivator(LogicalKeyboardKey.keyM): () {
            if (!isTextInputFocused()) {
              widget.controller.toggleMute();
            }
          },
          const SingleActivator(LogicalKeyboardKey.arrowLeft): () {
            if (!isTextInputFocused()) {
              final target = widget.controller.playback.position -
                  const Duration(seconds: 5);
              unawaited(
                widget.controller.seek(
                  target.isNegative ? Duration.zero : target,
                ),
              );
            }
          },
          const SingleActivator(LogicalKeyboardKey.arrowRight): () {
            if (!isTextInputFocused()) {
              final duration =
                  widget.controller.currentTrack?.duration ?? Duration.zero;
              final target = widget.controller.playback.position +
                  const Duration(seconds: 5);
              unawaited(
                widget.controller.seek(
                  duration > Duration.zero && target > duration
                      ? duration
                      : target,
                ),
              );
            }
          },
          const SingleActivator(LogicalKeyboardKey.keyK, control: true):
              _openCommandPalette,
          const SingleActivator(LogicalKeyboardKey.keyK, meta: true):
              _openCommandPalette,
        },
        child: Focus(
          autofocus: true,
          child: Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(
            child: TickerMode(
              enabled: !_nowPlayingOpen,
              child: shellRoot,
            ),
          ),
        ],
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
