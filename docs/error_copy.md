# Error Copy Guidelines

Every user-facing error message in the app follows a three-part structure:

1. **What happened** (plain language, no stack traces or raw exception types in release builds)
2. **Why** (if known)
3. **One concrete action**

Centralized source of truth: `packages/core_domain/lib/src/errors/error_copy.dart` (`ErrorCopy.forCategory`).

| `FailureCategory` | What happened | Why | Action |
| --- | --- | --- | --- |
| `token` | Couldn't play this track. | Your session token has expired or is missing. | Sign in again in Sources. |
| `forbidden` | This source blocked the request. | Access was denied by the server or plugin allowlist. | Check your account permissions or plugin settings. |
| `expired` | The audio link expired. | Temporary stream URLs time out after a while. | Tap Retry to fetch a fresh link. |
| `timeout` | The connection timed out. | The server took too long to respond. | Check your connection and try again. |
| `rateLimit` | Too many requests right now. | The source is temporarily limiting traffic. | Wait a moment or switch to another source. |
| `network` | Couldn't reach this source. | No working network connection or the server is down. | Check your internet connection and retry. |
| `decoder` | Couldn't decode this audio file. | The file may be damaged or in an unsupported format. | Try another version or skip to the next track. |
| `unavailable` | This track is no longer available. | It may have been moved, deleted, or removed from the source. | Rescan your library or try another source. |
| `unknown` | Playback ran into an unexpected problem. | The source returned an unrecognized error. | Try again or switch to another source. |
