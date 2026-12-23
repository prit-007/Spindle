import 'dart:async';
import 'dart:io';

import 'package:core_domain/core_domain.dart';
import 'package:smtc_windows/smtc_windows.dart' as smtc;

/// Unified OS media-control bridge.
///
/// Feeds a single [AudioEngine.stateStream] into the platform media shell:
/// * Android/iOS/macOS — `audio_service` (wired in `AudioServiceHandler`)
/// * Linux — `audio_service_mpris`
/// * Windows — `smtc_windows` (`SystemMediaTransportControls`)
///
/// Button presses from the OS (media keys, lock screen, taskbar) are routed
/// back into the engine so one state pipeline powers every platform.
class PlatformMediaBridge {
  /// Creates the bridge for [engine]. Windows SMTC is only created on Windows.
  ///
  /// [trackResolver] optionally resolves a domain [Track] from a track id so
  /// Windows SMTC can show title/artist/artwork. When omitted only the id is
  /// shown.
  PlatformMediaBridge(
    this._engine, {
    this.trackResolver,
    this.onWarning,
    this._isWindowsOverride,
    this._initializeSmtc,
    this._createSmtc,
  });

  final AudioEngine _engine;
  final Track? Function(String trackId)? trackResolver;
  final void Function(String message)? onWarning;
  final bool? _isWindowsOverride;
  final Future<void> Function()? _initializeSmtc;
  final smtc.SMTCWindows Function()? _createSmtc;

  static bool _rustLibInitialized = false;

  smtc.SMTCWindows? _smtc;
  StreamSubscription<PlaybackSnapshot>? _stateSub;
  StreamSubscription<smtc.PressedButton>? _buttonSub;
  bool _disposed = false;

  /// Initializes the platform media session and begins mirroring engine state.
  ///
  /// Must be called after the Flutter binding is initialized. Safe to call on
  /// non-Windows platforms (becomes a no-op for SMTC there).
  Future<void> initialize() async {
    if (_disposed) return;

    if (_isWindowsOverride ?? Platform.isWindows) {
      await _initWindows();
    }

    if (_disposed) return;
    _stateSub = _engine.stateStream.listen(_syncMetadata);
  }

  Future<void> _initWindows() async {
    try {
      if (_initializeSmtc != null) {
        await _initializeSmtc();
      } else if (!_rustLibInitialized) {
        await smtc.SMTCWindows.initialize();
        _rustLibInitialized = true;
      }

      if (_disposed) return;

      _smtc = _createSmtc != null
          ? _createSmtc()
          : smtc.SMTCWindows(
              config: const smtc.SMTCConfig(
                playEnabled: true,
                pauseEnabled: true,
                stopEnabled: true,
                nextEnabled: true,
                prevEnabled: true,
                fastForwardEnabled: false,
                rewindEnabled: false,
              ),
              metadata: const smtc.MusicMetadata(),
            );
    } on Object catch (error) {
      _smtc = null;
      onWarning?.call('Windows SMTC unavailable: $error');
      return;
    }

    _buttonSub = _smtc!.buttonPressStream.listen((button) {
      switch (button) {
        case smtc.PressedButton.play:
          unawaited(_engine.play());
        case smtc.PressedButton.pause:
          unawaited(_engine.pause());
        case smtc.PressedButton.stop:
          unawaited(_engine.stop());
        case smtc.PressedButton.next:
          unawaited(_engine.skipToNext());
        case smtc.PressedButton.previous:
          unawaited(_engine.skipToPrevious());
        default:
          break;
      }
    });
  }

  /// Pushes [snapshot] into the platform media session.
  void _syncMetadata(PlaybackSnapshot snap) {
    final smtcInstance = _smtc;
    if (smtcInstance == null || _disposed) return;

    unawaited(
      smtcInstance.setPlaybackStatus(
        snap.isPlaying
            ? smtc.PlaybackStatus.playing
            : smtc.PlaybackStatus.paused,
      ),
    );

    final trackId = snap.trackId;
    if (trackId != null && trackResolver != null) {
      final track = trackResolver!(trackId);
      if (track != null) {
        unawaited(
          smtcInstance.updateMetadata(
            smtc.MusicMetadata(
              title: track.title,
              artist: track.artist,
              album: track.album,
              thumbnail:
                  track.thumbnailUri?.toString() ??
                  track.artworkUri?.toString(),
            ),
          ),
        );
      }
    }
  }

  /// Releases the platform media session and subscriptions.
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await _stateSub?.cancel();
    await _buttonSub?.cancel();
    final smtcInstance = _smtc;
    _smtc = null;
    if (smtcInstance != null) {
      try {
        await smtcInstance.dispose();
        if (_initializeSmtc == null) {
          _rustLibInitialized = false;
        }
      } on Object catch (error) {
        onWarning?.call('Windows SMTC dispose warning: $error');
      }
    }
  }
}
