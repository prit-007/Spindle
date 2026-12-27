import 'dart:async';

import 'package:app_ui/src/widgets/oauth_web_view.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Dialog for Discord OAuth login.
///
/// Opens a webview with [loginUrl] and completes [completer] when the
/// redirect URL contains an OAuth response (code, access_token, or error).
class DiscordLoginDialog extends StatefulWidget {
  /// Creates a [DiscordLoginDialog].
  const DiscordLoginDialog({
    super.key,
    required this.loginUrl,
    required this.completer,
  });

  /// The OAuth authorization URL to load.
  final Uri loginUrl;

  /// Completer resolved with the redirect [Uri] when an OAuth response is
  /// detected.
  final Completer<Uri?> completer;

  /// Shows the Discord login dialog and completes when an OAuth response is
  /// received.
  static Future<Uri?> show(BuildContext context, Uri loginUrl) {
    final completer = Completer<Uri?>();
    showFSheet<Uri?>(
      context: context,
      side: FLayout.btt,
      builder: (context) =>
          DiscordLoginDialog(loginUrl: loginUrl, completer: completer),
    );
    return completer.future;
  }

  @override
  State<DiscordLoginDialog> createState() => DiscordLoginDialogState();
}

class DiscordLoginDialogState extends State<DiscordLoginDialog> {
  @override
  Widget build(BuildContext context) {
    return OAuthWebView(
      initialUrl: widget.loginUrl,
      completer: widget.completer,
    );
  }
}
