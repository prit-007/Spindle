import 'dart:async';

import 'package:app_ui/src/widgets/oauth_web_view.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Dialog for OAuth login flows (YouTube Music, etc.).
///
/// Opens a webview with [loginUrl] and completes [completer] when the
/// redirect URL contains an OAuth response (code, access_token, or error).
class LoginDialog extends StatefulWidget {
  /// Creates a [LoginDialog].
  const LoginDialog({
    super.key,
    required this.loginUrl,
    required this.completer,
  });

  /// The OAuth authorization URL to load.
  final Uri loginUrl;

  /// Completer resolved with the redirect [Uri] when an OAuth response is
  /// detected.
  final Completer<Uri?> completer;

  /// Shows the login dialog and completes when an OAuth response is received.
  static Future<Uri?> show(BuildContext context, Uri loginUrl) {
    final completer = Completer<Uri?>();
    showFSheet<Uri?>(
      context: context,
      side: FLayout.btt,
      builder: (context) =>
          OAuthWebView(initialUrl: loginUrl, completer: completer),
    );
    return completer.future;
  }

  @override
  State<LoginDialog> createState() => LoginDialogState();
}

class LoginDialogState extends State<LoginDialog> {
  @override
  Widget build(BuildContext context) {
    return OAuthWebView(
      initialUrl: widget.loginUrl,
      completer: widget.completer,
    );
  }
}
