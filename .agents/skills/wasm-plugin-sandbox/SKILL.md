---
name: wasm-plugin-sandbox
description: Guides the sandboxed source-plugin system for the music player. Use when working on plugin manifests, capability validation, WASM/wasmi or QuickJS-NG execution, HTTP/cookie domain allowlists, plugin repository signing, Smart Replace stream failover, or third-party stream resolution.
compatibility: Requires Flutter and a WASM/JS runtime (wasmi or QuickJS-NG >= 0.12.0).
---

# WASM / JS Plugin Sandbox

## When to use

- `packages/plugin_host` changes.
- Plugin manifest schema, capability checks, signatures.
- Smart Replace failover, remote stream resolution, plugin repos.

## Plugin contract

Implement `MusicProviderPlugin` from `PLAN.md`:

- `manifest` — id, version, declared capabilities, allowed domains.
- `searchTracks`, `resolveStream`, `fetchLyrics`, `fetchChartOrFeed`.

## Capabilities (Bloomee-style)

Validate declared capabilities explicitly: content resolver, chart provider,
lyrics provider, search suggestion, content importer. Reject undeclared calls.

## Security rules

- Run untrusted plugin code **off** the UI isolate, in a WASM (`wasmi`) or
  QuickJS-NG sandbox.
- Enforce CPU and memory budgets per call; kill on timeout.
- HTTP and WebView cookie hosts must be domain-allowlisted in the manifest.
  Any request outside declared origins throws a security error.
- No unrestricted filesystem access. No raw sockets.
- Verify plugin repository indexes with Ed25519 signatures before loading.
- Never bundle Deno; if YouTube is supported, it stays external or uses
  QuickJS-NG `>= 0.12.0`.

## Smart Replace failover

On HTTP 403/410/timeout:

1. Try alternates by ISRC.
2. Fall back to normalized `title + artist + ±2 s duration`.
3. Swap the stream without halting the queue; keep position.

## Procedure

1. Write failing security/behavior tests with mock WASM/HTTP fixtures (Red):
   undeclared domain must throw, 403 must trigger replace, malformed `Lyricsfile`
   must be rejected safely.
2. Implement minimally (Green).
3. Run `verify_all.sh`.

## Done checklist

- [ ] Undeclared-domain access rejected with a typed security error.
- [ ] Execution budgets enforced.
- [ ] Signature verification on repository indexes.
- [ ] Smart Replace covers ISRC and metadata fallback.
- [ ] Untrusted code never runs on the UI isolate.
