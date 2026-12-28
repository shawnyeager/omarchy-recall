# Architecture & Omarchy Integration

```
Super + Shift + R
  └─ Quickshell Overlay (plugin/qml/RecallOverlay.qml)
       ├─ Modular UI: RecallCard → RecallHeader, RecallListPane, RecallPreviewPane,
       │              RecallFooter, MenuPopover, ShortcutsOverlay, LiveBadge, Keycap,
       │              KindIcon, ScrollIndicator + RecallModel.js
       ├─ Persistent stdio daemon: `omarchy-recall serve`  (mmap'd RCL1 index, µs JSONL responses)
       ├─ Message preview:         `omarchy-recall show`   (matched message + neighbors, re-read from the transcript)
       ├─ Live probe (parallel):   `omarchy-recall-live`   (Herdr + T3 SQLite + hc + Hyprland + catalog)
       └─ Action dispatcher:       `omarchy-recall-open`   (Herdr focus, T3 deep-link, omarchy-agent, clip-get)
```

---

## Omarchy Integration

Recall plugs directly into Omarchy's shell, compositor, and launcher primitives:

| Subsystem | Integration Point |
|---|---|
| **Overlay UI, theme & motion** | `qs.Ui` (`OverlayWindow`, `BorderSurface`, `Button`, `OpticalGlyph`, `PointerMoveGate`, `SizedImage`), `qs.Commons` (`Color.menu.*`, `Style.*`, `Border`, `Border.texture("menu")`, `Util.execArgv`, `Util.luminance`) |
| **Localization & RTL** | `Commons.Translations`, `Commons.I18n.formatNumber`, `Commons.I18n.rightToLeft` (switches live with Setup → Region → Language) |
| **Installed agent catalog & icons** | Dynamic scan of `$OMARCHY_PATH/default/applications/omarchy-agent-*.desktop` and `$OMARCHY_PATH/shell/plugins/agents/assets/*.svg` |
| **Live agent discovery & focus** | `herdr agent list` / `focus` / `read`, `hc ls --json` / `read`, `hyprctl clients -j`, and `hl.dsp.focus` |
| **Session resume & launchers** | `omarchy-agent --cli --inline --agent <id> --session <id> --dir <cwd>` (for `claude`, `codex`, `agy`, `opencode`, `pi`, `kilo`), `omarchy-launch-terminal --dir=`, `omarchy-launch-editor`, `omarchy-launch-browser`, `omarchy-agent-desktop`, `omarchy-hyprland-focus-app`, `omarchy-notification-send` |
| **Clipboard store** | `~/.local/state/omarchy/clipboard-history.json` |
| **Keybinding** | `o.bind("SUPER + SHIFT + R", "Recall", { panel = "shawn.recall" })` in `~/.config/hypr/bindings.lua` |

---

## Storage, Parsers & Fallbacks

Where Omarchy does not expose an upstream metadata registry or session-resume flag, Recall ships self-contained readers:

- **Transcript discovery & streaming parsers** ([`scanner.blood`](../scanner.blood), [`jsonl.blood`](../jsonl.blood)): Omarchy provides a launcher registry (`omarchy-agent-*.desktop`) but no transcript-path registry, so Recall scans known per-harness roots (honoring `CLAUDE_CONFIG_DIR`, `CODEX_HOME`, `GROK_HOME`, `PI_CODING_AGENT_DIR`, `PI_CODING_AGENT_SESSION_DIR`, `DSH_HOME`, and `XDG_DATA_HOME`) using zero-DOM streaming JSONL parsers.
- **OpenCode & Kilo SQLite WAL FFI** ([`sqlite_bridge.c`](../sqlite_bridge.c), [`sqlite.blood`](../sqlite.blood)): Linked directly against `libsqlite3` in-process. Reads OpenCode v1 (`session`/`part`), OpenCode v2 (`session_v2`/`session_message`/`session_part`), and Kilo (`kilo.db`) in a single read-only transaction with migrated-session deduplication and WAL mtime/size cache invalidation.
- **T3 Code thread mapping** ([`omarchy-recall-live`](../omarchy-recall-live), [`omarchy-recall-open`](../omarchy-recall-open)): Reads `~/.t3/userdata/statev2.sqlite` read-only, climbing `parentThreadId` only while `relationshipToParent = 'subagent'` (so forked threads deep-link to the fork itself via `t3code://threads/<env>/<id>`).
- **Direct `--resume` for harnesses outside `omarchy-agent --session`** ([`omarchy-recall-open`](../omarchy-recall-open)): Invokes `grok`, `cursor-agent`, and `devin` directly inside `omarchy-launch-terminal` with matching `org.omarchy.<agent>` app-ids and an anti-vanish shell guard so fast or error exits remain readable.
- **Binary trigram index (`RCL1`), incremental cache (`RCC1`), and `clip-get`** ([`index.blood`](../index.blood), [`cache.blood`](../cache.blood), [`main.blood`](../main.blood)): Parallel 256-bucket radix trigram builder, AVX2 SIMD byte search, in-place session-distinct top-K ranking, and FNV-1a full-text clipboard lookup resilient to array index shifts.

---

## Benchmarks

Measured with v0.3.0 on a 16-core Linux workstation against **137,448 indexed documents** (**1.75 GB** of raw transcripts, files, and clipboard history). Query times are the p50 of `omarchy-recall bench`:

| Operation | Latency |
|---|---|
| Single-term query (`bloodshot`) | **108 µs** |
| Scoped query (`@agy bloodshot`) | **119 µs** |
| File-scoped query (`f:hyprland`) | **145 µs** |
| Multi-term query (`omarchy theme`) | **839 µs** |
| Empty query (everything / `grok:`) | **305 µs** / **298 µs** |
| Incremental re-index | **147 ms** |
| Full index build (1.75 GB raw → 115 MB index) | **225 ms** with files in the page cache |
| Full message for the preview (`omarchy-recall show`) | **1 ms** typical, **54 ms** for a 377 MB transcript |
| Live agent discovery (`omarchy-recall-live`) | **36 ms** |
| Action dispatch before the target app starts (`omarchy-recall-open`) | **27–43 ms**, mostly Python start-up |
