# Changelog

All notable changes to Omarchy Recall are documented in this file.

## [0.1.0] - 2026-12-27

### Added
- **Native Blood search engine (`omarchy-recall`)**: AVX2 256-bit SIMD byte search, 16-core parallel 256-bucket radix trigram index (`RCL1`), incremental mmap'd transcript cache (`RCC1` v7), in-place session-distinct top-K selection, and persistent stdio `serve` daemon.
- **In-process `libsqlite3` FFI bridge (`sqlite_bridge.c` + `sqlite.blood`)**: Direct read-only WAL-aware indexing for OpenCode v1 (`session`/`part`), OpenCode v2 (`session_v2`/`session_message`/`session_part`), and Kilo (`kilo.db`) with single-transaction consistency and migrated-session deduplication.
- **Universal zero-config Omarchy agent coverage**: Auto-discovers installed harnesses from `$OMARCHY_PATH/default/applications/omarchy-agent-*.desktop` and `$OMARCHY_PATH/shell/plugins/agents/assets/*.svg`, indexing Claude Code, Grok, Antigravity/T3 Code, Codex, Cursor, OpenCode, Pi, Oh-My-Pi, Devin, Copilot, Qwen, Kimi, Kilo, Hermes, Muse, DeepSeek (`dsh`), MiniMax (`mcode`), local files, and Omarchy clipboard history.
- **Live agent discovery (`omarchy-recall-live`)**: Parallel non-blocking probes across Herdr, T3 Code (`statev2.sqlite` recursive subagent CTE), `herdr-core` (`hc`), and Hyprland (`hyprctl clients -j` + depth-5 `/proc` BFS) in ~43 ms.
- **OS action dispatcher (`omarchy-recall-open`)**: Focus-before-spawn live Herdr panes (~3 ms), T3 Code deep links (`t3code://threads/...`) with fork-safe subagent lineage climbing, native `omarchy-agent --cli --inline --session` resume, anti-vanish terminal wrappers, sub-2 ms Blood `clip-get` untruncated clipboard recovery, and Omarchy's native `hl.dsp.focus` Lua dispatcher.
- **Modular Omarchy Quickshell overlay (`plugin/qml/`)**: Split-pane `RecallCard` with Quick Look preview, dynamic score-ordered search sections, contiguous `Ctrl+1`–`Ctrl+5` + `By Agent` scrollable `ScopePopover` (`Ctrl+P`), Raycast-style `ActionsPopover` (`Ctrl+K`), live next-scope `Tab` affordances, instant colon prefix chips, 3-char inline Tab completion, full `Text.PlainText` safety, and live 50-language `Commons.Translations` support.
- **Packaging & zero-PII demo tooling**: `install.sh`, `uninstall.sh`, `packaging/PKGBUILD`, `scripts/release.sh`, `.github/workflows/release.yml`, `scripts/demo-sandbox.sh`, and `scripts/record-demo.sh`.
