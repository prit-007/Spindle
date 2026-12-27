# WebView Backend Plan — OAuth Auth Dialogs

**Status:** Deferred (Phase 0 Truth: YouTube cipher/Deno deferred; WebView for plugin/auth token flows is needed now but not yet wired)
**Target:** `packages/app_ui` (Flutter shell only — no Rust, no core_domain changes)

---

## What's Needed

Metrolist uses WebView exclusively for **OAuth auth dialogs** (YouTube Music login, Discord login):
- Loading an external sign-in page
- Capturing the redirect URL containing `code`, `access_token`, or `error`
- Closing the WebView once the redirect is captured

No WebView playback, no JavaScript injection, no cookie persistence beyond the OAuth flow.

## Flutter Approach: `webview_flutter`

Use [`webview_flutter`](https://pub.dev/packages/webview_flutter`) — wraps platform WebViews with no platform-specific Dart code:
- **Android**: `android.webkit.WebView`
- **iOS/macOS**: `WKWebView`
- **Windows**: `WebView2`
- **Linux**: `WebKitGTK`

## Implementation Steps

### 1. Add dependency

`packages/app_ui/pubspec.yaml`:
```yaml
dependencies:
  webview_flutter: ^4.9.0
```

### 2. Create `OAuthWebView` widget

`packages/app_ui/lib/src/widgets/oauth_web_view.dart`:
- Takes `initialUrl` (OAuth authorize URL) + `Completer<Uri?>`
- Creates `WebViewController` with JS enabled
- `onUrlChange` detects `code`, `access_token`, or `error` query params → `Navigator.pop(url)`
- Builds `WebViewWidget(controller: _controller)`
- Extract URL-detection logic into a pure function for unit testing

### 3. Create auth dialogs

`packages/app_ui/lib/src/screens/login_dialog.dart` — YouTube Music / generic OAuth
`packages/app_ui/lib/src/screens/discord_login_dialog.dart` — Discord OAuth

Each:
- Static `show(BuildContext, Uri loginUrl) → Future<Uri?>`
- Wraps `OAuthWebView` in `showDialog`
- Returns captured redirect URI or `null` on cancel/error

### 4. Wire into Settings

`packages/app_ui/lib/src/screens/settings_view.dart`:
- "Connect YouTube Music" button → `LoginDialog.show(context, youtubeAuthUrl)` → exchange code for token via plugin host
- "Connect Discord" button → `DiscordLoginDialog.show(context, discordAuthUrl)`

### 5. Tests

`packages/app_ui/test/widgets/oauth_web_view_test.dart`:
- Navigate to `?code=abc123` → verify `Navigator.pop` with that URI
- Navigate to `?error=access_denied` → verify dismiss with error URI

## Verification Gates (per AGENTS.md)

1. TDD — write failing test first, then implement
2. `dart pub get` (app_ui)
3. `dart format --output=none --set-exit-if-changed .`
4. `flutter analyze --fatal-infos`
5. `flutter test`
6. `core_domain` purity check (no impact — all changes in `app_ui`)

## Platform Notes

- **Linux**: WebKitGTK must be installed on the build/CI machine
- **Windows**: WebView2 Evergreen runtime is typically pre-installed on Windows 10/11
- No platform channels needed for basic OAuth; only if user-agent or cookie-policy customization is required later

---

*Deferred to a future release; not part of v1.3.5-metro.*
