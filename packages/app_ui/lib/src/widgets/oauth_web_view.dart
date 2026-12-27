import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// A webview that loads [initialUrl] and completes [completer] when the URL
/// contains an OAuth redirect (code, access_token, or error query params).
///
/// Used for OAuth flows (e.g. YouTube Music, Discord login) where the auth
/// provider redirects back to a custom scheme or localhost URL with the
/// authorization code or token in the query string or fragment.
class OAuthWebView extends StatefulWidget {
  /// Creates an [OAuthWebView].
  ///
  /// [initialUrl] is the OAuth authorization URL to load.
  /// [completer] is completed with the redirect [Uri] when an OAuth response
  /// is detected, or null if the webview is dismissed without a result.
  const OAuthWebView({
    super.key,
    required this.initialUrl,
    required this.completer,
  });

  /// The OAuth authorization URL to load.
  final Uri initialUrl;

  /// Completer resolved with the redirect [Uri] when an OAuth response is
  /// detected, or null if the webview is dismissed without a result.
  final Completer<Uri?> completer;

  @override
  State<OAuthWebView> createState() => OAuthWebViewState();
}

class OAuthWebViewState extends State<OAuthWebView> {
  late final WebViewController _controller;
  late final NavigationDelegate _navigationDelegate;
  void Function(UrlChange)? _onUrlChange;

  @override
  void initState() {
    super.initState();
    _onUrlChange = (change) {
      final url = change.url;
      if (url == null) return;
      final parsed = Uri.tryParse(url);
      if (parsed == null) return;
      final hasCode = parsed.queryParameters.containsKey('code');
      final hasToken =
          parsed.queryParameters.containsKey('access_token');
      final hasError = parsed.queryParameters.containsKey('error');
      if (hasCode || hasToken || hasError) {
        widget.completer.complete(parsed);
      }
    };
    _navigationDelegate = NavigationDelegate(onUrlChange: _onUrlChange);
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(_navigationDelegate)
      ..loadRequest(widget.initialUrl);
  }

  @override
  void dispose() {
    _controller.clearCache();
    super.dispose();
  }

  /// The webview controller, exposed for testing.
  WebViewController get controller => _controller;

  /// The URL change callback, exposed for testing.
  void Function(UrlChange)? get onUrlChange => _onUrlChange;

  @override
  Widget build(BuildContext context) {
    return WebViewWidget(controller: _controller);
  }
}

/// Extracts the OAuth result from a redirect [url].
///
/// Returns the [Uri] if it contains a code, access_token, or error parameter,
/// otherwise returns null.
Uri? resolveOAuthRedirect(String? url) {
  if (url == null) return null;
  final parsed = Uri.tryParse(url);
  if (parsed == null) return null;
  final hasCode = parsed.queryParameters.containsKey('code');
  final hasToken = parsed.queryParameters.containsKey('access_token');
  final hasError = parsed.queryParameters.containsKey('error');
  if (hasCode || hasToken || hasError) {
    return parsed;
  }
  return null;
}
