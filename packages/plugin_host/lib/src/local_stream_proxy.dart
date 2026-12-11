import 'dart:async';
import 'dart:io';

/// Describes a proxied audio stream served over loopback HTTP with Range support.
final class ProxiedStreamSource {
  /// Creates a proxied stream source.
  const ProxiedStreamSource({
    required this.totalBytes,
    required this.readRange,
    this.contentType = 'audio/mpeg',
  });

  /// Total decoded byte length when known.
  final int totalBytes;

  /// Reads decrypted/stitched bytes for `[start, endExclusive)`.
  final Future<List<int>> Function(int start, int endExclusive) readRange;

  /// MIME type reported in `Content-Type`.
  final String contentType;
}

/// Loopback HTTP proxy (`127.0.0.1:<port>/proxy/<streamId>`) supporting HTTP
/// `Range` (`206 Partial Content`) for custom-decrypted or chunk-stitched streams.
class LocalStreamProxy {
  HttpServer? _server;
  final Map<String, ProxiedStreamSource> _streams = {};

  /// Port the proxy is listening on, or `null` before [start].
  int? get port => _server?.port;

  /// Computes the preroll start timestamp when resuming at a non-zero offset
  /// so the container decoder receives an init segment + preroll (~10 s early)
  /// (P2.7).
  static Duration seekPrerollStart(
    Duration resumeAt, {
    Duration preroll = const Duration(seconds: 10),
  }) {
    if (resumeAt <= Duration.zero) return Duration.zero;
    final shifted = resumeAt - preroll;
    return shifted.isNegative ? Duration.zero : shifted;
  }

  /// Starts the loopback HTTP server on an ephemeral port.
  Future<int> start() async {
    if (_server != null) return _server!.port;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _server = server;
    unawaited(_serve(server));
    return server.port;
  }

  /// Registers [source] under [streamId] and returns its loopback [Uri].
  Future<Uri> registerStream(
    String streamId,
    ProxiedStreamSource source,
  ) async {
    final boundPort = await start();
    _streams[streamId] = source;
    return Uri.parse('http://127.0.0.1:$boundPort/proxy/$streamId');
  }

  /// Removes [streamId] from the proxy registry.
  void unregisterStream(String streamId) {
    _streams.remove(streamId);
  }

  /// Closes the loopback HTTP server and clears registered streams.
  Future<void> dispose() async {
    _streams.clear();
    final server = _server;
    _server = null;
    if (server != null) {
      await server.close(force: true);
    }
  }

  Future<void> _serve(HttpServer server) async {
    await for (final request in server) {
      unawaited(_handleRequest(request));
    }
  }

  Future<void> _handleRequest(HttpRequest request) async {
    final segments = request.uri.pathSegments;
    if (segments.length != 2 || segments[0] != 'proxy') {
      request.response.statusCode = HttpStatus.notFound;
      await request.response.close();
      return;
    }
    final source = _streams[segments[1]];
    if (source == null) {
      request.response.statusCode = HttpStatus.notFound;
      await request.response.close();
      return;
    }

    final total = source.totalBytes;
    final rangeHeader = request.headers.value(HttpHeaders.rangeHeader);
    var start = 0;
    var end = total > 0 ? total - 1 : 0;
    var isPartial = false;

    if (rangeHeader != null && rangeHeader.startsWith('bytes=')) {
      final spec = rangeHeader.substring('bytes='.length).split('-');
      final parsedStart = int.tryParse(spec[0].trim());
      final parsedEnd =
          spec.length > 1 ? int.tryParse(spec[1].trim()) : null;
      if (parsedStart != null) {
        start = parsedStart.clamp(0, total > 0 ? total - 1 : 0);
        end = parsedEnd != null
            ? parsedEnd.clamp(start, total > 0 ? total - 1 : 0)
            : (total > 0 ? total - 1 : 0);
        isPartial = true;
      }
    }

    final response = request.response;
    response.headers.set(HttpHeaders.acceptRangesHeader, 'bytes');
    response.headers.set(HttpHeaders.contentTypeHeader, source.contentType);

    if (total <= 0) {
      response.statusCode = HttpStatus.ok;
      response.contentLength = 0;
      await response.close();
      return;
    }

    final endExclusive = end + 1;
    final bytes = await source.readRange(start, endExclusive);
    response.statusCode =
        isPartial ? HttpStatus.partialContent : HttpStatus.ok;
    if (isPartial) {
      response.headers.set(
        HttpHeaders.contentRangeHeader,
        'bytes $start-$end/$total',
      );
    }
    response.contentLength = bytes.length;
    response.add(bytes);
    await response.close();
  }
}
