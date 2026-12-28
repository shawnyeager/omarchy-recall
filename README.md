# <img src="assets/logo.svg" alt="Omarchy Recall" width="36" height="36" align="absmiddle" /> &nbsp;Omarchy Recall

**Sub-millisecond, 100% local search for Omarchy Linux — across every running and past AI coding agent, local files, and clipboard history.**

Press **`Super + Shift + R`** anywhere to jump to an agent waiting for input, resume any past session across every installed Omarchy harness, Quick Look a file, or copy an untruncated clipboard entry, with zero cloud calls and zero config.

![Omarchy Recall demo — Super+Shift+R across live agents, files, and clipboard](assets/demo.webp)

## Install

```bash
curl -fsSL https://raw.githubusercontent.com/shawnyeager/omarchy-recall/main/install.sh | bash
```

Installs `omarchy-recall`, `omarchy-recall-open`, and `omarchy-recall-live` to `~/.local/bin`, enables the Quickshell overlay plugin in `~/.config/omarchy/plugins/shawn.recall`, binds `Super + Shift + R` in `~/.config/hypr/bindings.lua`, builds your local index, and live-reloads Omarchy plugins with no shell restart.

> Pin a version with `--version v0.4.0`, build locally with `./install.sh --from-local`, or use the [Arch package](docs/CONTRIBUTING.md#arch-linux). Remove anytime with `./uninstall.sh`.

## Highlights

- **Live agents + history in one view** — Surfaces active Herdr panes, T3 Code threads (`Needs input` / `Running`), remote `hc` terminals, and standalone agent windows above past sessions from Claude Code, Grok, Codex, Antigravity, Cursor, OpenCode, Pi, Devin, Kilo, and more. Selecting a live session focuses that pane or thread instead of spawning duplicates.
- **Native [Blood](https://github.com/anomalyco/bloodshot) engine** — Compiled AVX2 trigram index + in-process `libsqlite3` WAL reader searches **137k docs in 105–950 µs**, re-indexes incrementally in **150 ms**, and finds live agents in **36 ms**.
- **Zero-config Omarchy integration** — Inherits your live theme, animations, 50-language `Translations`, and RTL layout, and auto-discovers installed harnesses and icons straight from Omarchy's `.desktop` catalog.
- **Fast keyboard flow** — Type `files:`, `claude:`, `opencode:`, `live:`, or `clip:` for instant scope chips; press `Tab` (footer previews the exact next scope) or `Ctrl+P` for a type-to-filter Scope Picker; jump sections with `Ctrl+↑/↓`, quick-select rows with `Alt+1–9`, step preview matches with `Ctrl+G`, open contextual actions with `Ctrl+K`, or press `Ctrl+/` for the built-in shortcut sheet.

| Live Agents & Overview | Scope Picker (`Ctrl+P`) |
|---|---|
| ![Live Agents & Overview](assets/recall-overview.png) | ![Scope Picker](assets/recall-scopes.png) |

| Prefix Chips & Quick Look (`files:`) | Context Actions (`Ctrl+K`) |
|---|---|
| ![Files Quick Look](assets/recall-search.png) | ![Actions Menu](assets/recall-actions.png) |

## Docs

- [**Architecture & Omarchy Integration**](docs/ARCHITECTURE.md) — How Recall hooks into Omarchy, where transcript/SQLite storage lives, and full benchmarks
- [**Keyboard Shortcuts & Ranking**](docs/SHORTCUTS.md) — Keybindings, inline prefixes, and dynamic section ordering
- [**Development & Packaging**](docs/CONTRIBUTING.md) — Building from source, Arch `PKGBUILD`, and releases

---

[MIT License](LICENSE) © 2026 Shawn Yeager
