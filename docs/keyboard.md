# Keyboard Shortcuts

Global shortcuts are handled in `AdaptiveShell` (`packages/app_ui/lib/src/shell/adaptive_shell.dart`) and are ignored when a text input is focused.

| Shortcut | Scope | Action |
| --- | --- | --- |
| `Ctrl+K` / `Cmd+K` | Global | Open Command Palette |
| `Space` | Global (non-text focus) | Play / Pause |
| `M` | Global (non-text focus) | Mute / Unmute |
| `Shift+Left` | Global (non-text focus) | Seek backward 5 seconds |
| `Shift+Right` | Global (non-text focus) | Seek forward 5 seconds |
| `Left` / `Right` | `WaveformSeekbar` (when focused) | Seek backward / forward 5 seconds |
| `Up` / `Down` | Desktop `FSidebar` | Navigate primary destinations |
| `Escape` | Desktop `FSidebar` / Overlays | Dismiss overlay or exit sidebar focus |
