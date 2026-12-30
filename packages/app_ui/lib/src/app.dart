import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_displaymode/flutter_displaymode.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp, ThemeData;
import 'package:app_ui/src/widgets/studio_page_route.dart';

import 'package:app_ui/src/l10n/app_localizations.dart';
import 'package:app_ui/src/logging/app_logger.dart';
import 'package:app_ui/src/logging/error_handler.dart';
import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/screens/onboarding_view.dart'
    show OnboardingView, StoragePermissionState;
import 'package:app_ui/src/screens/logs_view.dart';
import 'package:app_ui/src/shell/adaptive_shell.dart';
import 'package:app_ui/src/theme/studio_dark_theme.dart';

/// Quiet window after a resume before non-urgent work (display-mode reapply,
/// accent refresh) runs. The first frame after a resume is competing with the
/// OS window animation and keyboard warm-up, so doing background work there
/// shows up directly as dropped frames.
const Duration resumedWorkDelay = Duration(milliseconds: 250);

class MusicPlayerApp extends StatefulWidget {
  const MusicPlayerApp({
    super.key,
    this.controller,
    this.onDispose,
    this.onRootBack,
    this.onResumed,
  });

  final PlayerController? controller;
  final Future<void> Function()? onDispose;
  final Future<void> Function()? onRootBack;

  /// Extra non-urgent work to run once the post-resume quiet window elapses.
  final Future<void> Function()? onResumed;

  @override
  State<MusicPlayerApp> createState() => _MusicPlayerAppState();
}

class _MusicPlayerAppState extends State<MusicPlayerApp>
    with WidgetsBindingObserver {
  late final PlayerController _controller;
  late final bool _ownsController;
  bool _bridgeDisposed = false;
  late final AppLogger _logger;
  late final AppErrorHandler _errorHandler;
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  Timer? _resumedWorkTimer;
  FThemeData? _cachedTheme;
  ThemeData? _cachedMaterialTheme;
  bool? _cachedCompact;
  PlayerThemePreset? _cachedPreset;
  Color? _cachedAccent;

  ({FThemeData fTheme, ThemeData materialTheme}) _resolveThemes({
    required bool compact,
    required PlayerThemePreset preset,
    required Color accent,
  }) {
    if (_cachedTheme != null &&
        _cachedMaterialTheme != null &&
        _cachedCompact == compact &&
        _cachedPreset == preset &&
        _cachedAccent == accent) {
      return (fTheme: _cachedTheme!, materialTheme: _cachedMaterialTheme!);
    }
    final fTheme = buildStudioDarkTheme(
      touch: compact,
      preset: preset,
      customAccent: accent,
    );
    final materialTheme = fTheme.toApproximateMaterialTheme();
    _cachedCompact = compact;
    _cachedPreset = preset;
    _cachedAccent = accent;
    _cachedTheme = fTheme;
    _cachedMaterialTheme = materialTheme;
    return (fTheme: fTheme, materialTheme: materialTheme);
  }

  void _disposeBridgeOnce() {
    if (_bridgeDisposed) return;
    _bridgeDisposed = true;
    unawaited(widget.onDispose?.call());
  }

  @override
  void initState() {
    super.initState();
    final provided = widget.controller;
    if (provided != null) {
      _controller = provided;
      _logger = provided.logger;
    } else {
      _logger = AppLogger();
      _controller = PlayerController(logger: _logger);
    }
    _ownsController = provided == null;
    _errorHandler = AppErrorHandler(
      logger: _logger,
      navigatorKey: _navigatorKey,
    )..init();
    unawaited(_requestHighRefreshRate());
    WidgetsBinding.instance.addObserver(this);
  }

  /// Requests a high refresh rate on capable displays so animations and the
  /// waveform seekbar render smoothly. Best-effort: unsupported platforms are
  /// silently ignored and the app keeps running at the default rate.
  Future<void> _requestHighRefreshRate() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    try {
      await FlutterDisplayMode.setHighRefreshRate();
      _logger.info('Display: high refresh rate enabled');
    } on MissingPluginException {
      // Unsupported platform or test environment; keep default refresh rate.
    } on Exception catch (error, stack) {
      _logger.warning('Display: high refresh rate unavailable', error, stack);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    _logger.info('Lifecycle: ${state.name}');
    // Dispose the OS media bridge only when the app actually detaches/exits,
    // never on inactive/paused (screen lock or app switch while playing).
    if (state == AppLifecycleState.detached) {
      _disposeBridgeOnce();
    } else if (state == AppLifecycleState.resumed) {
      _scheduleResumedWork();
    }
  }

  /// Defers non-urgent resume work until after the next frame plus
  /// [resumedWorkDelay], so it never competes with the resume transition.
  void _scheduleResumedWork() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _resumedWorkTimer?.cancel();
      _resumedWorkTimer = Timer(resumedWorkDelay, () {
        if (!mounted) return;
        unawaited(_reapplyResumedState());
      });
    });
    // A resume does not always schedule a frame (e.g. when the app was simply
    // covered), so make sure the post-frame hook actually runs.
    WidgetsBinding.instance.scheduleFrame();
  }

  Future<void> _reapplyResumedState() async {
    // Display mode can reset after a background/foreground cycle on some OEMs.
    unawaited(_requestHighRefreshRate());
    // Artwork may have finished decoding while the app was backgrounded.
    final track = _controller.currentTrack;
    if (track != null) {
      final fallback = _controller.themePreset == PlayerThemePreset.metrolist
          ? const Color(0xFF38BDF8)
          : const Color(0xFFF59E0B);
      _controller.setDynamicAccentColor(
        _controller.activeAccentColor(fallback),
      );
    }
    await widget.onResumed?.call();
  }

  @override
  void dispose() {
    _logger.info('Lifecycle: app disposed');
    _resumedWorkTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _errorHandler.dispose();
    if (_ownsController) {
      _controller.dispose();
    }
    _disposeBridgeOnce();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 840;
    final initialAccent =
        _controller.customAccentColor ??
        (_controller.themePreset == PlayerThemePreset.walkmanRetro
            ? const Color(0xFFF59E0B)
            : const Color(0xFF38BDF8));
    final initialThemes = _resolveThemes(
      compact: compact,
      preset: _controller.themePreset,
      accent: _controller.activeAccentColor(initialAccent),
    );
    return MaterialApp(
      title: 'Spindle',
      debugShowCheckedModeBanner: false,
      navigatorKey: _navigatorKey,
      theme: initialThemes.materialTheme,
      localizationsDelegates: [
        ...FLocalizations.localizationsDelegates,
        AppLocalizations.delegate,
      ],
      supportedLocales: [
        ...FLocalizations.supportedLocales,
        const Locale('en'),
        const Locale('hi'),
        const Locale('gu'),
      ],
      localeResolutionCallback: (locale, supportedLocales) {
        if (locale == null) return const Locale('en');
        for (final supported in supportedLocales) {
          if (supported == locale) return supported;
        }
        for (final supported in supportedLocales) {
          if (supported.languageCode == locale.languageCode) {
            return supported;
          }
        }
        return const Locale('en');
      },
      onGenerateRoute: (settings) {
        if (settings.name == '/logs') {
          return StudioPageRoute<void>(
            builder: (_) => LogsView(logger: _logger),
            settings: settings,
          );
        }
        return null;
      },
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        final isCompact = mq.size.width < 840;
        return ListenableBuilder(
          listenable: _controller,
          builder: (context, inner) {
            final baseAccent =
                _controller.customAccentColor ??
                (_controller.themePreset == PlayerThemePreset.walkmanRetro
                    ? const Color(0xFFF59E0B)
                    : const Color(0xFF38BDF8));
            final targetAccent = _controller.activeAccentColor(baseAccent);
            final themes = _resolveThemes(
              compact: isCompact,
              preset: _controller.themePreset,
              accent: targetAccent,
            );
            return MediaQuery(
              data: mq.copyWith(
                disableAnimations:
                    mq.disableAnimations || _controller.reduceMotion,
              ),
              child: FTheme(
                data: themes.fTheme,
                child: inner ?? const SizedBox.shrink(),
              ),
            );
          },
          child: child,
        );
      },
      home: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) {
          return _controller.isFirstRun
              ? OnboardingView(
                  key: const Key('onboarding_view'),
                  onComplete: () async {
                    await _controller.completeOnboarding();
                  },
                  onRequestStoragePermission: () async {
                    // Simulated permission grant for first-run wiring.
                    // Real platform permission handling is delegated to the
                    // host app's storage permission flow.
                    return StoragePermissionState.granted;
                  },
                  onPickFolder: () async {
                    // Folder picking is handled by the host app's storage
                    // access flow; returning null keeps onboarding completable
                    // via "Skip for now".
                    return null;
                  },
                  onOpenSystemSettings: () async {
                    // Open system settings for storage permission.
                    // Platform-specific channel handled by the host app.
                    return;
                  },
                )
              : AdaptiveShell(
                  controller: _controller,
                  onRootBack: widget.onRootBack,
                );
        },
      ),
    );
  }
}
