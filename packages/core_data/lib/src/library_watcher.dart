import 'dart:async';
import 'dart:io';

/// Debounced file-system watcher that detects added, modified, or deleted
/// audio files inside a library root without manual rescans.
final class LibraryFolderWatcher {
  LibraryFolderWatcher({
    required this.onChange,
    this.debounce = const Duration(milliseconds: 650),
  });

  static const Set<String> audioExtensions = {
    '.flac',
    '.mp3',
    '.wav',
    '.ogg',
    '.opus',
    '.m4a',
    '.aac',
    '.alac',
    '.wma',
  };

  final Future<void> Function() onChange;
  final Duration debounce;

  StreamSubscription<FileSystemEvent>? _subscription;
  Timer? _debounceTimer;
  bool _running = false;

  bool get isWatching => _subscription != null;

  static bool isAudioPath(String path) {
    final lower = path.toLowerCase();
    for (final ext in audioExtensions) {
      if (lower.endsWith(ext)) return true;
    }
    return false;
  }

  /// Starts watching [rootPath] recursively if the directory exists.
  void start(String rootPath) {
    stop();
    final dir = Directory(rootPath);
    if (!dir.existsSync()) return;
    _subscription = dir.watch(recursive: true).listen(
      (event) {
        if (!isAudioPath(event.path)) return;
        _debounceTimer?.cancel();
        _debounceTimer = Timer(debounce, () {
          if (_running) return;
          _running = true;
          unawaited(
            onChange().whenComplete(() {
              _running = false;
            }),
          );
        });
      },
      onError: (_) {},
    );
  }

  void stop() {
    _debounceTimer?.cancel();
    _debounceTimer = null;
    unawaited(_subscription?.cancel());
    _subscription = null;
  }
}
