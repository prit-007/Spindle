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
    unawaited(
      CommandPaletteDialog.show(
        context,
        controller: widget.controller,
        onOpenSearch: () => setState(() {
          _nowPlayingOpen = false;
          _openAlbum = null;
          _index = 2;
        }),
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
    setState(() => _openAlbum = (title: title, tracks: tracks));
  }

  void _handleBack() {
    if (_nowPlayingOpen) {
      setState(() => _nowPlayingOpen = false);
      return;
    }
    if (_openAlbum != null) {
      setState(() => _openAlbum = null);
      return;
    }
    if (_index != 0) {
      setState(() => _index = 0);
      return;
    }
    unawaited(widget.onRootBack?.call());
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
        onBack: () => setState(() => _openAlbum = null),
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
        2 => SearchView(controller: widget.controller),
        _ => SettingsView(controller: widget.controller),
      };
    }

    final content = Column(
      children: [
        Expanded(
          child: AnimatedSwitcher(
            duration: disableAnimations
                ? Duration.zero
                : const Duration(milliseconds: 240),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, animation) {
              final isAlbum = child.key is ValueKey<String> &&
                  (child.key as ValueKey<String>).value.startsWith('album:');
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
        MiniPlayer(
          controller: widget.controller,
          onOpenNowPlaying: () => setState(() => _nowPlayingOpen = true),
        ),
      ],
    );

    final shellRoot = compact
        ? FScaffold(
            key: const ValueKey('shell_root'),
            header: FHeader(
              title: Text(_openAlbum?.title ?? _destinations[_index].label),
            ),
            footer: FBottomNavigationBar(
              index: _index,
              onChange: (index) => setState(() {
                _index = index;
                _openAlbum = null;
              }),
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
                      label: Text(destination.label),
                      selected: _index == index && _openAlbum == null,
                      onPress: () => setState(() {
                        _index = index;
                        _openAlbum = null;
                      }),
                    ),
                  ),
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
                        onClose: () =>
                            setState(() => _nowPlayingOpen = false),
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
