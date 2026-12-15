import 'package:core_data/core_data.dart';
import 'package:test/test.dart';

void main() {
  test(
    'RustIndexerLibrary.load returns null for a missing library path',
    () async {
      // Platform-aware loading must degrade gracefully instead of throwing when
      // the native cdylib is absent (e.g. development environments).
      final lib = RustIndexerLibrary.load(
        libraryPath: '/nonexistent/libaudio_indexer.so',
      );
      expect(lib, isNull);
    },
  );
}
