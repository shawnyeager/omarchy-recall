# Keyboard Shortcuts, Prefixes & Ranking

## Keyboard Reference

| Shortcut | Action |
|---|---|
| `Super + Shift + R` | Toggle Omarchy Recall |
| `Tab` | Accept inline prefix suggestion (3+ chars) or cycle to next primary scope |
| `Shift + Tab` | Cycle to previous primary scope |
| `Ctrl + P` | Open / close Scope Picker |
| `Ctrl + 1` – `Ctrl + 5` | Jump directly to **All**, **Live**, **Agents**, **Files**, **Clipboard** |
| `Backspace` *(empty input)* | Clear active scope chip back to **All** |
| `↑` / `↓` / `PgUp` / `PgDn` / `Home` / `End` | Navigate results |
| `Alt + ↑` / `Alt + ↓` | Scroll Quick Look preview |
| `Enter` | Execute primary action (`Respond`, `Jump`, `Resume`, `Open`, `Open Link`, `Terminal`, `Copy`) |
| `Shift + Enter` or `Ctrl + C` | Copy full untruncated clipboard item, file path, or message |
| `Ctrl + O` | Open terminal in item's working directory |
| `Ctrl + F` | Reveal file or folder in Folio / file manager |
| `Ctrl + K` | Open contextual Actions menu |
| `Ctrl + R` | Incremental re-index + live refresh |
| `Ctrl + Shift + R` | Full cache-busting re-index + live refresh |
| `Esc` | Clear query → clear scope → close overlay |

---

## Inline Scope Prefixes

Type any prefix followed by `:` to lock into a scope chip immediately:

- **Core scopes:** `live:`, `agents:` (`chats:`), `files:` (`f:`), `clip:` (`clipboard:`, `c:`)
- **Agent harnesses:** `claude:`, `grok:`, `codex:`, `agy:` (`t3:`, `antigravity:`), `cursor:`, `opencode:`, `pi:`, `omp:`, `devin:`, `copilot:`, `qwen:`, `kimi:`, `kilo:`, `hermes:`, `muse:`, `ori:`, `dsh:` (`deepseek:`), `mcode:` (`minimax:`), `crush:`, `amp:`, `vibe:`, `freebuff:`, `openclaw:`
- **Inline Tab completion:** Typing 3+ letters of any scope or installed harness (e.g., `fil`, `cla`, `ope`, `gro`) offers an accented **`Tab → Scope`** chip. Short 2-letter queries (`pi`, `t3`) are never hijacked; type `pi:` or `t3:` explicitly.

---

## Ordering & Ranking Rules

- **Empty query (`Super + Shift + R`):** Working-memory timeline — **Live** sessions (`Needs input` → `Running` → `Live`, pinned up to 5) → **Recent Sessions** (deduplicated to 1 newest turn per session) → **Clipboard** (top 3 recent) → **Folders** → **Files**.
- **Active search:** Single highest-scoring **Top Hit** first → any matching unindexed **Live** sessions → remaining groups (**Sessions**, **Files**, **Folders**, **Clipboard**) ordered dynamically by each group's strongest hit score.
- **Config priority:** Live `~/.config/hypr` and `~/.config/omarchy` files are indexed with modification timestamps and ranked ahead of repo copies in `~/Work/` when filenames tie.
- **Focus-before-spawn:** Activating any session that is already running in Herdr or T3 Code focuses that exact pane or thread instead of opening a duplicate window.
