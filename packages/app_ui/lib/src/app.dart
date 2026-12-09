import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp;

import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/shell/adaptive_shell.dart';
import 'package:app_ui/src/theme/studio_dark_theme.dart';

class MusicPlayerApp extends StatefulWidget {
  const MusicPlayerApp({
    super.key,
    this.controller,
    this.onDispose,
    this.onRootBack,
  });

  final PlayerController? controller;
  final Future<void> Function()? onDispose;
  final Future<void> Function()? onRootBack;

  @override
  State<MusicPlayerApp> createState() => _MusicPlayerAppState();
}

class _MusicPlayerAppState extends State<MusicPlayerApp>
    with WidgetsBindingObserver {
  late final PlayerController _controller;
  late final bool _ownsController;
  bool _bridgeDisposed = false;

  void _disposeBridgeOnce() {
    if (_bridgeDisposed) return;
    _bridgeDisposed = true;
    unawaited(widget.onDispose?.call());
  }

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ?? PlayerController();
    _ownsController = widget.controller == null;
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    // Dispose the OS media bridge only when the app actually detaches/exits,
    // never on inactive/paused (screen lock or app switch while playing).
    if (state == AppLifecycleState.detached) {
      _disposeBridgeOnce();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_ownsController) {
      _controller.dispose();
    }
    _disposeBridgeOnce();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 840;
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final theme = buildStudioDarkTheme(
          touch: compact,
          preset: _controller.themePreset,
        );
        return MaterialApp(
          title: 'Music Player',
          debugShowCheckedModeBanner: false,
          theme: theme.toApproximateMaterialTheme(),
          localizationsDelegates: FLocalizations.localizationsDelegates,
          supportedLocales: FLocalizations.supportedLocales,
          builder: (context, child) {
            return FTheme(
              data: theme,
              child: child ?? const SizedBox.shrink(),
            );
          },
          home: AdaptiveShell(
            controller: _controller,
            onRootBack: widget.onRootBack,
          ),
        );
      },
    );
  }
}
