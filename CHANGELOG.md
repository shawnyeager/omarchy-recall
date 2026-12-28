# Changelog

All notable changes to Omarchy Recall are documented in this file.

## [0.4.0] - 2026-12-28

A keyboard-first UI/UX overhaul and modular overlay refactor.

### Added
- **Type-to-filter popovers (`Ctrl+P` / `Ctrl+K`)**: Start typing while Scopes or Actions is open to narrow items live with highlighted matches and instant `Enter` selection.
- **Section jumping & quick-select**: Jump between result groups with `Ctrl+↑` / `Ctrl+↓`, move with `Alt+P` / `Alt+N` / `PgUp` / `PgDn` / `Home` / `End`, and select rows directly with `Alt+1`–`Alt+9`.
- **Line-numbered code preview & match stepping (`Ctrl+G` / `F3`)**: File previews render with a line-number gutter, active-match line band, and `N / M ^G` match counter chip across both code and conversation threads, plus full keyboard scrolling (`Alt+↑/↓`, `Alt+J/K`, `Alt+PgUp/PgDn`, `Alt+Home/End`).
- **Live directory previews**: Selecting a folder previews its contents cleanly in Quick Look.
- **Built-in keyboard shortcuts sheet (`Ctrl+/` or `F1`)**: Accessible from the footer (`Help ^/`) with full keyboard dismissal (`Esc`).
- **Full search-input caret editing**: In-place editing with `←`/`→`, word jumps (`Ctrl+←`/`Ctrl+→`), select all (`Ctrl+A`), delete word (`Ctrl+W` / `Ctrl+Backspace`), clear query (`Ctrl+U`), and copy selection (`Ctrl+C`).

### Changed
- Split `RecallCard.qml` into focused components (`RecallHeader`, `RecallListPane`, `RecallPreviewPane`, `RecallFooter`, `LiveBadge`, `ScrollIndicator`, `ShortcutsOverlay`).
- Dynamically calibrated muted and subtle text opacities against each theme's luminance to preserve WCAG contrast across all dark, light, and high-contrast Omarchy themes (including `vantablack`).
- Refreshed README demo and screenshots in Omarchy's Tokyo Night theme.

### Fixed
- Fixed split-pane right-to-left (RTL) layout mirroring where `RecallPreviewPane` could shift off-screen.
- Prevented mid-word line breaks in wrapped code previews while preserving leading indentation.
- Fixed opaque elevated popover surfaces on translucent and `#000000` themes.

## [0.3.0] - 2026-12-28

### Added
- Selecting a session shows the whole matching message between its neighbors, scrolled to the match, with your search words highlighted.
- `omarchy-recall show` prints a session message with its neighbors as JSON.

### Fixed
- Search covers the first 64 KB of each message, up from 1,400 bytes. On the author's machine the old limit hid 63% of session text. The index is about 25% larger, and multi-word queries take up to twice as long (typically still under 1 ms).
- Messages were skipped when their line in the transcript passed 256 KB (often a pasted image) or when a long system note came first.
- "Copy Message" copies the whole message instead of the first 1,400 bytes.
- Long clipboard entries are searchable and shown up to 64 KB, instead of stopping at 1,400 bytes without saying so.

## [0.2.1] - 2026-12-28

### Fixed
- The Arch package now works. It installed files the overlay never looked for and did not enable the plugin; run `omarchy-recall-setup` once after installing it.
- The Arch package verifies the release tarball's checksum.

## [0.2.0] - 2026-12-27

A rewrite for size: the same app in about 40% less code, with fewer dependencies.

### Changed
- `jq` and the `sqlite3` command-line tool are no longer needed. The runtime helpers use only `python3` and `wl-copy`.
- `omarchy-recall-open` is now Python. An action takes about 27–43 ms to dispatch, up from 3–18 ms.
- `omarchy-recall bench [text] [--runs N]` replaces `bench` and `bench-suite`.
- `@files`-style prefixes work for every scope, and `f` and `c` are accepted as `--kind` values.
- The Actions menu opens with its first action highlighted.
- Benchmarks in the docs are re-measured; the 20 µs scoped-query figure published with 0.1.0 did not reproduce.

### Fixed
- `Ctrl+F` on an image now opens the file manager when the Actions menu is open.
- A malformed T3 Code request no longer hides every live agent.
- A failed clipboard copy now shows a notification.

## [0.1.0] - 2026-12-27

### Added
- **Native Blood search engine (`omarchy-recall`)**: AVX2 256-bit SIMD byte search, 16-core parallel 256-bucket radix trigram index (`RCL1`), incremental mmap'd transcript cache (`RCC1` v7), in-place session-distinct top-K selection, and persistent stdio `serve` daemon.
- **In-process `libsqlite3` FFI bridge (`sqlite_bridge.c` + `sqlite.blood`)**: Direct read-only WAL-aware indexing for OpenCode v1 (`session`/`part`), OpenCode v2 (`session_v2`/`session_message`/`session_part`), and Kilo (`kilo.db`) with single-transaction consistency and migrated-session deduplication.
- **Universal zero-config Omarchy agent coverage**: Auto-discovers installed harnesses from `$OMARCHY_PATH/default/applications/omarchy-agent-*.desktop` and `$OMARCHY_PATH/shell/plugins/agents/assets/*.svg`, indexing Claude Code, Grok, Antigravity/T3 Code, Codex, Cursor, OpenCode, Pi, Oh-My-Pi, Devin, Copilot, Qwen, Kimi, Kilo, Hermes, Muse, DeepSeek (`dsh`), MiniMax (`mcode`), local files, and Omarchy clipboard history.
- **Live agent discovery (`omarchy-recall-live`)**: Parallel non-blocking probes across Herdr, T3 Code (`statev2.sqlite` recursive subagent CTE), `herdr-core` (`hc`), and Hyprland (`hyprctl clients -j` + depth-5 `/proc` BFS) in ~43 ms.
- **OS action dispatcher (`omarchy-recall-open`)**: Focus-before-spawn live Herdr panes (~3 ms), T3 Code deep links (`t3code://threads/...`) with fork-safe subagent lineage climbing, native `omarchy-agent --cli --inline --session` resume, anti-vanish terminal wrappers, sub-2 ms Blood `clip-get` untruncated clipboard recovery, and Omarchy's native `hl.dsp.focus` Lua dispatcher.
- **Modular Omarchy Quickshell overlay (`plugin/qml/`)**: Split-pane `RecallCard` with Quick Look preview, dynamic score-ordered search sections, contiguous `Ctrl+1`–`Ctrl+5` + `By Agent` scrollable `ScopePopover` (`Ctrl+P`), Raycast-style `ActionsPopover` (`Ctrl+K`), live next-scope `Tab` affordances, instant colon prefix chips, 3-char inline Tab completion, full `Text.PlainText` safety, and live 50-language `Commons.Translations` support.
- **Packaging**: `install.sh`, `uninstall.sh`, `packaging/PKGBUILD`, `scripts/release.sh`, and `.github/workflows/release.yml`.
