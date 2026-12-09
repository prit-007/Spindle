# ADR-0001: UI Shell — Forui + Bespoke Media Widgets

- **Status:** Accepted
- **Date:** 2026-12-07
- **Deciders:** project owner
- **Supersedes:** PLAN.md "Adaptive Material 3 shell" wording

## Context

The app targets Android, Linux, Windows, macOS, and iOS with a desktop-class
library/queue/lyrics layout and touch-first mobile controls. Material 3 is the
lowest-risk default but its desktop density and ripple defaults are a poor fit
for a 1080p/4K music library. Candidate shells were evaluated against the local
toolchain (Flutter 3.50.2 / Dart 3.14.2) and F-Droid constraints.

Evidence from pub.dev on 2026-12-07:

| Package | Latest | Requires Flutter | Notes |
| --- | --- | --- | --- |
| `forui` | 0.28.1 | >=3.50.0 | Minimal shadcn-style; `FResizable`, context menus, desktop+touch |
| `shadcn_ui` | 0.61.2 | >=3.47.0 | Strong token system, agent skills; large 0.x surface |
| `shadcn_flutter` | 0.0.55 | >=3.47.0 | No Material dependency; loses `Scaffold`/`Icons.*` |
| `una` | 0.1.2 | >=3.50.0 | Published 2026-12-04; heavy transitive deps |
| `mix` | 2.5.0 | >=3.44.0 | Styling framework, not a component kit |

## Decision

1. Use **`forui`** as the single shell/chrome design system, pinned exactly.
2. Build media widgets **bespoke**: waveform seekbar, 10-band EQ curve,
   mini-player, word-synced lyrics via `CustomPainter` / `LeafRenderObjectWidget`,
   driven by `PlaybackSnapshot` and wrapped in `RepaintBoundary`.
3. Use Material **only** for album-art palette extraction
   (`material_color_utilities`, optionally `palette_generator`), executed off the
   UI isolate and cached per album. No Material widgets in the shell.
4. Do not add a second component/styling system (`mix`, `shadcn_*`,
   `fluent_ui`, `macos_ui`).
5. Use Impeller fragment shaders (`.frag`) for animated album-art backgrounds
   instead of the unmaintained `mesh_gradient` package.

## Consequences

- Desktop layout gets real resizable split panes and denser chrome without
  fighting Material defaults.
- We own accessibility, focus traversal, keyboard shortcuts, RTL, text scaling,
  200% scaling, and semantics for the bespoke media widgets. Golden + semantics
  tests are mandatory.
- `forui` is pre-1.0: pin exact, review changelogs, keep shell usage behind
  `packages/app_ui` wrappers so a future swap is contained.
- Flutter is now pinned to >=3.50.2. The F-Droid buildserver toolchain must be
  verified (`foss-license-release-auditor`); if it lags, desktop/Play builds are
  unaffected but F-Droid is blocked until it catches up.
- Material interop for palette extraction adds `material_color_utilities` only,
  not a second widget system.

## Alternatives rejected

- **Material 3:** zero-risk and best a11y defaults, but desktop density/brand
  control were judged insufficient. Kept as fallback if `forui` stalls.
- **`shadcn_ui`:** viable runner-up; larger pre-1.0 surface and more interop
  decisions than `forui` for a layout-heavy media app.
- **`shadcn_flutter`:** dropping Material primitives forces an interop layer and
  two icon systems.
- **`una`:** three days old at evaluation; too much supply-chain/API churn.
- **`mix`:** useful for custom styling but incompatible with adopting a component
  kit; would mean building all chrome ourselves.

## Revisit triggers

- `forui` 1.0 (re-pin and review API changes).
- F-Droid toolchain cannot reach Flutter 3.50 within the release window.
- A required desktop widget (e.g. data table) is missing and cannot be built
  cheaply behind our wrappers.
