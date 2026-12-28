# Architecture & Omarchy Integration

```
Super + Shift + R
  └─ Quickshell Overlay (plugin/qml/RecallOverlay.qml + RecallCard.qml + ScopePopover + ActionsPopover)
       ├─ Persistent stdio daemon: `omarchy-recall serve`  (mmap'd RCL1 index, µs JSONL responses)
       ├─ Live probe (parallel):   `omarchy-recall-live`   (Herdr + T3 SQLite + hc + Hyprland + catalog, ~43 ms)
       └─ Action dispatcher:       `omarchy-recall-open`   (Herdr focus 3 ms, T3 deep-link, omarchy-agent, Blood clip-get 7 ms)
```

---

## Omarchy Integration

Recall plugs directly into Omarchy's shell, compositor, and launcher primitives:

| Subsystem | Integration Point |
|---|---|
| **Overlay UI, theme & motion** | `qs.Ui` (`OverlayWindow`, `BorderSurface`, `FilterInput`, `Button`, `OpticalGlyph`, `PointerMoveGate`, `SizedImage`), `qs.Commons` (`Color.menu.*`, `Style.*`, `Border`, `Util.execArgv`) |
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
- **T3 Code thread mapping** ([`omarchy-recall-live`](../omarchy-recall-live), [`omarchy-recall-open`](../omarchy-recall-open)): Reads `~/.t3/userdata/statev2.sqlite` read-only with a recursive CTE climbing `parentThreadId` only while `relationshipToParent = 'subagent'` (so forked threads deep-link to the fork itself via `t3code://threads/<env>/<id>`).
- **Direct `--resume` for harnesses outside `omarchy-agent --session`** ([`omarchy-recall-open`](../omarchy-recall-open)): Invokes `grok`, `cursor-agent`, and `devin` directly inside `omarchy-launch-terminal` with matching `org.omarchy.<agent>` app-ids and an anti-vanish shell guard so fast or error exits remain readable.
- **Binary trigram index (`RCL1`), incremental cache (`RCC1`), and `clip-get`** ([`index.blood`](../index.blood), [`cache.blood`](../cache.blood), [`main.blood`](../main.blood)): Parallel 256-bucket radix trigram builder, AVX2 SIMD byte search, in-place session-distinct top-K ranking, and FNV-1a full-text clipboard lookup resilient to array index shifts.

---

## Benchmarks

Measured on a 16-core Linux workstation against **137,040 indexed documents** (**1.71 GB** raw corpus across 2,261 transcripts, 116,496 files, and 352 clipboard items):

| Operation | Latency |
|---|---|
| Scoped query (`@agy bloodshot`) | **20 µs** p50 |
| Single-term full-corpus query (`bloodshot`) | **115 µs** p50 |
| Multi-term full-corpus query (`omarchy theme`) | **322 µs** p50 |
| File-scoped query (`f:hyprland`) | **198 µs** p50 |
| Empty query (`all` / `grok`) | **0.36–0.83 ms** / **0.28–0.49 ms** |
| Warm incremental re-index (2,261 transcripts + 116k files + clipboard) | **112 ms** (44 ms scan + 67 ms build) |
| Cold full index build (1.71 GB raw → 90.8 MB `RCL1` binary) | **201 ms (~8.5 GB/s)** |
| Live agent discovery (`omarchy-recall-live`, 5 parallel sources) | **43 ms** |
| Live Herdr pane focus (`herdr agent list \| jq`) | **~3 ms** |
| Full untruncated clipboard copy (`omarchy-recall clip-get`) | **1.8 ms** binary / **7 ms** end-to-end |
