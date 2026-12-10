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
import 'package:app_ui/src/screens/now_playing_view.dart';
import 'package:app_ui/src/screens/plugins_view.dart';
import 'package:app_ui/src/screens/search_view.dart';
import 'package:app_ui/src/screens/settings_view.dart';
import 'package:app_ui/src/widgets/command_palette_dialog.dart';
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
    (label: 'Plugins', icon: FLucideIcons.blocks),
    (label: 'Settings', icon: FLucideIcons.settings),
  ];

  int _index = 0;
  bool _nowPlayingOpen = false;
  ({String title, List<Track> tracks})? _openAlbum;
  late final PerformanceMonitor _performanceMonitor;

  @override
  void initState() {
    super.initState();
    _performanceMonitor = PerformanceMonitor()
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
          setState(() {
            _nowPlayingOpen = false;
            _openAlbum = null;
            _index = 2;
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

  void _openAlbumView(String title, List<Track> tracks) {
    widget.controller.logger.info('Navigation: opened album "$title"');
    setState(() => _openAlbum = (title: title, tracks: tracks));
  }

  void _handleBack() {
    if (_nowPlayingOpen) {
      widget.controller.logger.info('Navigation: closed Now Playing');
      setState(() => _nowPlayingOpen = false);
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
    setState(() {
      _index = index;
      _openAlbum = null;
      _nowPlayingOpen = false;
    });
  }

  void _setNowPlaying(bool open) {
    if (_nowPlayingOpen == open) return;
    HapticFeedback.selectionClick();
    widget.controller.logger.info(
      'Navigation: ${open ? 'opened' : 'closed'} Now Playing',
    );
    setState(() => _nowPlayingOpen = open);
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
    final Widget body;
    if (_openAlbum != null) {
      body = AlbumView(
        controller: widget.controller,
        albumTitle: _openAlbum!.title,
        tracks: _openAlbum!.tracks,
        onBack: () {
          widget.controller.logger.info('Navigation: closed album view');
          setState(() => _openAlbum = null);
        },
      );
    } else {
      body = switch (_index) {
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
        3 => PluginsView(controller: widget.controller),
        _ => SettingsView(
          controller: widget.controller,
          onOpenPlugins: () => _openTab(3, 'Plugins'),
        ),
      };
    }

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
                  child: AnimatedSwitcher(
                    duration: disableAnimations
                        ? Duration.zero
                        : const Duration(milliseconds: 240),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder: (child, animation) {
                      final isAlbum = child.key is ValueKey<String> &&
                          (child.key as ValueKey<String>)
                              .value
                              .startsWith('album:');
                      final slide = Tween<Offset>(
                        begin: isAlbum
                            ? const Offset(0.08, 0)
                            : const Offset(0, 0.02),
                        end: Offset.zero,
                      ).animate(animation);
                      return FadeTransition(
                        opacity: animation,
                        child: SlideTransition(position: slide, child: child),
                      );
                    },
                    child: KeyedSubtree(
                      key: ValueKey(
                        _openAlbum != null
                            ? 'album:${_openAlbum!.title}'
                            : 'tab:$_index',
                      ),
                      child: body,
                    ),
                  ),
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
            onOpenNowPlaying: () => _setNowPlaying(true),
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
              child: Offstage(
                offstage: _nowPlayingOpen,
                child: IgnorePointer(
                  ignoring: _nowPlayingOpen,
                  child: ExcludeSemantics(
                    excluding: _nowPlayingOpen,
                    child: shellRoot,
                  ),
                ),
              ),
            ),
          ),
          AnimatedSwitcher(
            duration: disableAnimations
                ? Duration.zero
                : (_performanceMonitor.liteMode
                    ? const Duration(milliseconds: 190)
                    : const Duration(milliseconds: 380)),
            switchInCurve: Curves.easeInOutCubic,
            switchOutCurve: Curves.easeInOutCubic,
            transitionBuilder: (child, animation) {
              final slide = Tween<Offset>(
                begin: const Offset(0, 0.12),
                end: Offset.zero,
              ).animate(animation);
              return FadeTransition(
                opacity: animation,
                child: SlideTransition(position: slide, child: child),
              );
            },
            child: _nowPlayingOpen
                ? RepaintBoundary(
                    key: const ValueKey('now_playing_root'),
                    child: FScaffold(
                      childPad: false,
                      child: NowPlayingView(
                        controller: widget.controller,
                        liteMode: _performanceMonitor.liteMode,
                        onOpenAlbum: (albumTitle, tracks) {
                          HapticFeedback.selectionClick();
                          setState(() => _nowPlayingOpen = false);
                          _openAlbumView(albumTitle, tracks);
                        },
                        onClose: () => _setNowPlaying(false),
                      ),
                    ),
                  )
                : const SizedBox.shrink(key: ValueKey('now_playing_closed')),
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
