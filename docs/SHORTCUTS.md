# Keyboard Shortcuts, Prefixes & Ranking

## Keyboard Reference

### Navigate
| Shortcut | Action |
|---|---|
| `Super + Shift + R` | Toggle Omarchy Recall |
| `↑` / `↓` or `Alt + P` / `Alt + N` | Move result selection (wraps at bounds) |
| `Ctrl + ↑` / `Ctrl + ↓` | Jump to previous / next section |
| `PgUp` / `PgDn` | Scroll results by one viewport page |
| `Home` / `End` | Jump to first / last result |
| `Alt + 1` – `Alt + 9` | Select result #1–#9 directly |

### Search & Scopes
| Shortcut | Action |
|---|---|
| `Tab` | Accept inline prefix suggestion (3+ chars) or cycle to next primary scope |
| `Shift + Tab` | Cycle to previous primary scope |
| `Ctrl + P` | Open / close Scope Picker *(type to filter, `↑`/`↓`/`Tab`/`PgUp`/`PgDn`/`Home`/`End`, `Enter` to apply)* |
| `Ctrl + 1` – `Ctrl + 5` | Jump directly to **All**, **Live**, **Agents**, **Files**, **Clipboard** |
| `Backspace` *(empty input or caret at start)* | Clear active scope chip back to **All** |
| `←` / `→` / `Ctrl + ←` / `Ctrl + →` / `Ctrl + A` | Edit query in place with full caret & selection support |
| `Ctrl + W` / `Ctrl + Backspace` | Delete previous word *(or clear scope when empty)* |
| `Ctrl + U` | Clear search query *(or clear scope when empty)* |
| `Esc` | Clear popover filter → close popover/shortcuts → clear query → clear scope → close overlay |

### Preview & Matches
| Shortcut | Action |
|---|---|
| `Alt + ↑` / `Alt + ↓` or `Alt + K` / `Alt + J` | Scroll Quick Look preview |
| `Alt + PgUp` / `Alt + PgDn` or `Alt + U` / `Alt + D` | Scroll preview by one viewport page |
| `Alt + Home` / `Alt + End` | Jump preview to top / bottom |
| `Ctrl + G` / `F3` | Jump to next search match in preview |
| `Ctrl + Shift + G` / `Shift + F3` | Jump to previous search match in preview |

### Actions & Help
| Shortcut | Action |
|---|---|
| `Enter` | Execute primary action (`Respond`, `Jump`, `Resume`, `Open`, `Open Link`, `Terminal`, `Copy`), or retry if engine is unavailable |
| `Shift + Enter` or `Ctrl + C` | Copy full untruncated clipboard item, file path, message, or live preview *(copies selected search text when highlighted)* |
| `Ctrl + O` | Open terminal in item's working directory |
| `Ctrl + F` | Reveal file or folder in Folio / file manager |
| `Ctrl + K` | Open contextual Actions menu *(type to filter)* |
| `Ctrl + R` | Incremental re-index + live refresh |
| `Ctrl + Shift + R` | Full cache-busting re-index + live refresh |
| `Ctrl + /` or `F1` | Open / close in-app Keyboard Shortcuts sheet |

---

## Inline Scope Prefixes

Type any prefix followed by `:` (or `@prefix `) to lock into a scope chip immediately:

- **Core scopes:** `all:`, `live:`, `agents:` (`chats:`), `files:` (`f:`), `clip:` (`clipboard:`, `c:`)
- **Agent harnesses:** `claude:`, `grok:`, `codex:`, `agy:` (`t3:`, `antigravity:`), `cursor:`, `opencode:`, `pi:`, `omp:`, `devin:`, `copilot:`, `qwen:`, `kimi:`, `kilo:`, `hermes:`, `muse:`, `ori:`, `dsh:` (`deepseek:`), `mcode:` (`minimax:`), `crush:`, `amp:`, `vibe:`, `freebuff:`, `openclaw:`
- **Inline Tab completion:** Typing 3+ letters of any core scope or active harness (e.g., `fil`, `cla`, `ope`, `gro`) offers an accented **`Tab → Scope`** chip. Short 2-letter queries (`pi`, `t3`) are never hijacked; type `pi:` or `t3:` explicitly.

---

## Ordering & Ranking Rules

- **Empty query (`Super + Shift + R`):** Working-memory timeline — **Live** sessions (`Needs input` → `Running` → `Live`, pinned up to 5) → **Recent Sessions** (deduplicated to 1 newest turn per session) → **Clipboard** (top 3 recent) → **Folders** → **Files**.
- **Active search:** Single highest-scoring **Top Hit** first → any matching unindexed **Live** sessions → remaining groups (**Sessions**, **Files**, **Folders**, **Clipboard**) ordered dynamically by each group's strongest hit score.
- **Config priority:** Live `~/.config/hypr` and `~/.config/omarchy` files are indexed with modification timestamps and ranked ahead of repo copies in `~/Work/` when filenames tie.
- **Focus-before-spawn:** Activating any session that is already running in Herdr or T3 Code focuses that exact pane or thread instead of opening a duplicate window.
