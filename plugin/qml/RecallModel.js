.pragma library

// Pure data, contrast, highlight, scope, and row-building helpers for Omarchy Recall.

// Icon stem (plus "+light" when a light variant ships), name and extra aliases per agent. Covers
// typed prefixes such as `opencode:` until live discovery replaces it with the installed catalog.
const CATALOG = {
  claude: ["claude", "Claude Code"], codex: ["codex+light", "Codex"],
  agy: ["agy+light", "Antigravity", "t3", "antigravity"], grok: ["grok+light", "Grok", "grok-cli"],
  cursor: ["cursor+light", "Cursor", "cursor-agent"], opencode: ["opencode+light", "OpenCode"],
  pi: ["local", "Pi"], omp: ["local", "Oh-My-Pi", "oh-my-pi"], devin: ["devin", "Devin"],
  copilot: ["copilot+light", "Copilot"], qwen: ["qwen", "Qwen"], kimi: ["kimi+light", "Kimi"],
  kilo: ["local", "Kilo"], hermes: ["hermes", "Hermes"], muse: ["muse", "Muse"],
  ori: ["openrouter+light", "OpenRouter"], dsh: ["deepseek", "DeepSeek", "deepseek"],
  mcode: ["minimax", "MiniMax", "minimax"], crush: ["local", "Crush"], amp: ["local", "Amp"],
  vibe: ["vibe", "Vibe"], freebuff: ["local", "Freebuff"], openclaw: ["local", "OpenClaw"],
  grokbot: ["grokbot", "Grok Bot"]
}
const SHOWN_BEFORE_DISCOVERY = ["claude", "codex", "agy", "grok", "cursor"]

const SCOPES = ["all", "live", "agent", "file", "clip"]
const SCOPE_PREFIXES = ["", "live:", "agents:", "files:", "clip:"]
const SCOPE_WORDS = {
  all: "all", live: "live", running: "live", active: "live", file: "file", files: "file", f: "file",
  agent: "agent", agents: "agent", chat: "agent", chats: "agent", clip: "clip", clipboard: "clip", c: "clip"
}
const SUGGESTED_WORDS = ["live", "running", "active", "files", "agents", "chats", "clipboard"]
const SCOPE_GLYPHS = { all: "󰍉", live: "󰚩", agent: "󰭹", file: "󰈔", clip: "󰅌" }

const IMAGE = /\.(png|jpe?g|webp|gif|svg|bmp|avif|ico)$/i
const BINARY = /\.(bin|exe|so|a|o|rlib|wasm|pdf|zip|tar|gz|xz|zst|bz2|7z|rar|mp4|mkv|mov|webm|mp3|flac|wav|ogg|m4a|ttf|otf|woff2?|db|sqlite3?|pyc|class|jar|appimage|iso|img|parquet|arrow|onnx|safetensors|gguf|lockb)$/i
const COMMAND = /^(omarchy|git|curl|ssh|sudo|docker|kubectl|npm|pnpm|bun|cargo|blood|hyprctl|systemctl|pacman|yay|paru|rg|fd|ls|cd|cp|mv|rm|cat)[^\S\n]+[^\n]*$/i

const LANG_BY_EXT = {
  blood: "Blood", qml: "QML", lua: "Lua", py: "Python", rs: "Rust", go: "Go",
  ts: "TypeScript", tsx: "TSX", js: "JavaScript", jsx: "JSX", mjs: "JavaScript", cjs: "JavaScript",
  c: "C", h: "C Header", cpp: "C++", hpp: "C++ Header", cc: "C++",
  sh: "Shell", bash: "Bash", zsh: "Zsh", fish: "Fish",
  json: "JSON", jsonc: "JSONC", toml: "TOML", yaml: "YAML", yml: "YAML", xml: "XML",
  md: "Markdown", mdx: "MDX", txt: "Text", sql: "SQL", css: "CSS", scss: "SCSS",
  html: "HTML", nix: "Nix", conf: "Config", ini: "INI", cfg: "Config", service: "Systemd",
  dockerfile: "Dockerfile", gitignore: "Gitignore"
}

// ---- Contrast & safety helpers --------------------------------------------

function clamp(n, min, max) {
  return Math.max(min, Math.min(max, n))
}

// Minimum alpha over `bgLum` for `fgLum` to meet `targetRatio` contrast (WCAG relative luminance).
// Falls back cleanly to `floor` (and caps at 0.96) when the palette itself has lower max contrast.
function contrastOpacity(bgLum, fgLum, targetRatio, floor) {
  const b = clamp(Number(bgLum) || 0, 0, 1)
  const f = clamp(Number(fgLum) || 0, 0, 1)
  const minAlpha = clamp(Number(floor) || 0.5, 0.1, 0.96)
  if (Math.abs(f - b) < 0.01) return minAlpha
  // Solve linear luminance blend (approximate sRGB alpha compositing safely conservatively).
  const targetLum = f > b
    ? targetRatio * (b + 0.05) - 0.05
    : (b + 0.05) / targetRatio - 0.05
  // Gamma-correct rough sRGB blend: t_srgb ~= ((L_target - L_bg) / (L_fg - L_bg))^(1/1.7)
  const linearT = clamp((targetLum - b) / (f - b), 0, 1)
  const needed = Math.pow(linearT, 0.62)
  return clamp(Math.max(minAlpha, needed), minAlpha, 0.96)
}

function escapeHtml(text) {
  return String(text ?? "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
}

// Neutralize markup for third-party / shared Omarchy tooltip or notification sinks.
function plainText(text) {
  return String(text ?? "").replace(/[<>]/g, ch => ch === "<" ? "\u2039" : "\u203A")
}

function sanitizeColor(color) {
  const s = String(color ?? "").trim()
  return /^#([0-9a-fA-F]{3}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$/.test(s) ? s : ""
}

// ---- Agents & scopes ------------------------------------------------------

function bootstrapAgents(assetsDir) {
  return Object.keys(CATALOG).map(function(id) {
    const [icon, name, ...aliases] = CATALOG[id]
    const [stem, light] = icon.split("+")
    return {
      id: id, name: name, prefix: id + ":", aliases: [id].concat(aliases),
      svg_dark: assetsDir + "/" + stem + ".svg",
      svg_light: assetsDir + "/" + stem + (light ? "-light" : "") + ".svg",
      sessions: SHOWN_BEFORE_DISCOVERY.includes(id) ? 1 : 0, live: 0, installed: false
    }
  })
}

function agentsById(agents) {
  return Object.assign({}, ...agents.map(a => ({ [a.id]: a })))
}

function inUse(agent) { return agent.sessions > 0 || agent.live > 0 }

// The five primary scopes (Ctrl+1..5) stay on top, above however many agents are in use.
function scopeMenuItems(agents) {
  const primary = SCOPES.map((id, i) => ({
    id: id, glyph: SCOPE_GLYPHS[id], prefix: SCOPE_PREFIXES[i], shortcut: "⌃" + (i + 1)
  }))
  return primary.concat(agents.filter(inUse).map((a, i) => ({
    id: a.id, prefix: a.prefix, aliases: a.aliases || [a.id],
    sessions: a.sessions || 0, live: a.live || 0, startsGroup: i === 0
  })))
}

// Filter scope or action popover items as the user types, preserving clean relevance order.
// Matches prefix/word-start on label, id, prefix, and aliases (plus substring on label/prefix)
// so e.g. "cl" matches Clipboard and Claude Code without pulling in "grok-cli".
function filterMenuItems(items, query) {
  const list = items || []
  const q = String(query ?? "").trim().toLowerCase()
  if (!q) return list
  const words = q.split(/\s+/).filter(Boolean)
  const scored = []
  for (let i = 0; i < list.length; i++) {
    const item = list[i]
    const label = String(item.label || "").toLowerCase()
    const prefix = String(item.prefix || "").replace(/:$/, "").toLowerCase()
    const id = String(item.id || "").toLowerCase()
    const aliases = Array.isArray(item.aliases) ? item.aliases.map(a => String(a).toLowerCase()) : []
    const wordMatches = w =>
      label.includes(w)
      || prefix.includes(w)
      || id.startsWith(w)
      || aliases.some(a => a.startsWith(w))
    if (!words.every(wordMatches)) continue
    let rank = 3
    if (label.startsWith(q) || prefix.startsWith(q) || id.startsWith(q)) rank = 0
    else if (label.split(/\s+/).some(part => part.startsWith(q)) || aliases.some(a => a.startsWith(q))) rank = 1
    else if (label.includes(q)) rank = 2
    scored.push({ item: item, rank: rank, orig: i })
  }
  scored.sort((a, b) => a.rank - b.rank || a.orig - b.orig)
  return scored.map(entry => Object.assign({}, entry.item, { startsGroup: false }))
}

// Whether a kind is one agent (claude, codex, ...) rather than a scope or another kind of item.
function isAgent(kind) {
  return !!kind && !SCOPES.includes(kind) && kind !== "dir" && kind !== "hc"
}

// `files:query` or `@files query` -> { kind, rest }, or null without a known scope.
function matchInlinePrefix(text, agents) {
  const m = String(text ?? "").match(/^(?:([a-z0-9-]+):\s*|@([a-z0-9-]+)\s+)(.*)$/i)
  if (!m) return null
  const word = (m[1] || m[2]).toLowerCase()
  const agent = (agents || []).find(a => (a.aliases || []).includes(word))
  const kind = SCOPE_WORDS[word] || (agent && agent.id)
  return kind ? { kind: kind, rest: m[3] } : null
}

// Scope that Tab would complete to. Needs 3+ letters so that queries like "pi" are not hijacked.
// Only suggests agents that actually have sessions or live items so Tab never lands on an empty scope.
function tabSuggestion(text, kind, agents) {
  const typed = String(text ?? "").trim().toLowerCase()
  if (kind !== "all" || typed.length < 3 || /[\s:]/.test(typed)) return ""
  const word = SUGGESTED_WORDS.find(w => w.startsWith(typed))
  if (word) return SCOPE_WORDS[word]
  const agent = (agents || []).find(a => inUse(a) && (a.aliases || []).some(w => w.startsWith(typed)))
  return agent ? agent.id : ""
}

// ---- Item classification & metadata ---------------------------------------

function isImage(hit) { return !!hit && hit.proto === "file" && IMAGE.test(hit.path || "") }
function isBinaryPath(path) { return BINARY.test(path || "") }
function isUrl(hit) { return !!hit && hit.proto === "clip" && /^\s*https?:\/\/\S+\s*$/i.test(hit.snippet || "") }
function isCommand(hit) { return !!hit && hit.proto === "clip" && COMMAND.test(String(hit.snippet || "").trim()) }

function fileLanguage(path) {
  const base = basename(String(path || "")).toLowerCase()
  if (!base) return ""
  if (base === "dockerfile" || base.startsWith("dockerfile.")) return "Dockerfile"
  if (base === ".gitignore") return "Gitignore"
  if (base === "pkgbuild") return "PKGBUILD"
  if (base === "makefile" || base === "cmakelists.txt") return base === "makefile" ? "Makefile" : "CMake"
  const dot = base.lastIndexOf(".")
  if (dot <= 0) return ""
  return LANG_BY_EXT[base.slice(dot + 1)] || ""
}

function urlHost(url) {
  const m = String(url ?? "").trim().match(/^https?:\/\/(?:www\.)?([^\/\?#]+)/i)
  return m ? m[1] : ""
}

function shortPath(path, home) {
  const p = String(path ?? "")
  const h = String(home ?? "")
  return h && (p === h || p.startsWith(h + "/")) ? "~" + p.substring(h.length) : p
}

function basename(path) { return String(path ?? "").replace(/\/+$/, "").split("/").pop() || "" }

// A clipboard hit carries the full entry's size in `path`; its snippet may be cut short.
function clipLength(hit) { return parseInt(hit?.path, 10) || String(hit?.snippet || "").length }

function lineCount(text) {
  const s = String(text ?? "")
  if (!s) return 0
  return s.split(/\r?\n/).length
}

// Parse `ls -1Ap --group-directories-first` output into { entries, overflow }.
function parseDirEntries(raw, maxItems) {
  const cap = maxItems || 60
  const lines = String(raw ?? "").split(/\r?\n/).filter(l => l.length > 0)
  const dirs = []
  const files = []
  for (let i = 0; i < lines.length; i++) {
    const line = lines[i]
    if (line.endsWith("/")) dirs.push({ name: line.slice(0, -1), isDir: true })
    else files.push({ name: line, isDir: false })
  }
  const all = dirs.concat(files)
  return {
    entries: all.slice(0, cap),
    overflow: Math.max(0, all.length - cap),
    total: all.length
  }
}

// ---- Query matching & safe StyledText highlighting ------------------------

// Matches any word of the query (length >= 2), longest first, or null when nothing to mark.
function queryPattern(query) {
  const words = String(query ?? "").trim().split(/\s+/).filter(w => w.length > 1)
    .sort((a, b) => b.length - a.length)
  return words.length
    ? new RegExp("(" + words.map(w => w.replace(/[.*+?^${}()|[\]\\]/g, "\\$&")).join("|") + ")", "gi")
    : null
}

// All character offsets where query words (or full phrase) occur in `text`, up to `cap`.
function matchOffsets(text, query, cap) {
  const limit = cap || 200
  const s = String(text ?? "")
  const pattern = queryPattern(query)
  if (!s || !pattern) return []
  const offsets = []
  let m
  while ((m = pattern.exec(s)) !== null && offsets.length < limit) {
    offsets.push(m.index)
    if (m[0].length === 0) pattern.lastIndex += 1
  }
  return offsets
}

// Where the query first appears in the text: as a phrase, else its longest word, else 0.
function matchOffset(text, query) {
  const s = String(text ?? "")
  const lower = s.toLowerCase()
  const trimmed = String(query ?? "").toLowerCase().trim()
  if (!trimmed) return 0
  const words = trimmed.split(/\s+/).sort((a, b) => b.length - a.length)
  for (const needle of [trimmed].concat(words)) {
    const at = needle.length > 1 ? lower.indexOf(needle) : -1
    if (at >= 0) return at
  }
  return 0
}

// 0-based line index of a character offset inside `text`.
function lineIndexAtOffset(text, offset) {
  const s = String(text ?? "")
  const pos = clamp(offset || 0, 0, s.length)
  let line = 0
  for (let i = 0; i < pos; i++) {
    if (s.charCodeAt(i) === 10) line += 1
  }
  return line
}

// `text` as safe multi-line StyledText with query matches bolded and accented.
function highlight(text, query, color) {
  const format = s => escapeHtml(s).replace(/\t/g, "    ").replace(/  /g, "&nbsp; ").replace(/\r?\n/g, "<br>")
  const s = String(text ?? "")
  const pattern = queryPattern(query)
  const hex = sanitizeColor(color)
  if (!pattern || !hex) return format(s)
  return s.split(pattern).map((part, i) =>
    i % 2 ? '<b><font color="' + hex + '">' + format(part) + "</font></b>" : format(part)
  ).join("")
}

// Safe single-line StyledText for result titles/subtitles. On selected rows, bolds matches without
// lowering contrast against the selection background; on unselected rows, accents + bolds matches.
function highlightInline(text, query, color, isSelected) {
  const clean = String(text ?? "").replace(/[\r\n\t]+/g, " ")
  const pattern = queryPattern(query)
  const hex = sanitizeColor(color)
  if (!pattern) return escapeHtml(clean)
  return clean.split(pattern).map((part, i) => {
    if (i % 2 === 0) return escapeHtml(part)
    if (isSelected || !hex) return "<b>" + escapeHtml(part) + "</b>"
    return '<b><font color="' + hex + '">' + escapeHtml(part) + "</font></b>"
  }).join("")
}

// Preserve indentation and column spacing for code blocks while allowing natural word wrapping.
function highlightCode(text, query, color) {
  const format = (s, atLineStart) => {
    let out = escapeHtml(s)
      .replace(/\t/g, "&nbsp;&nbsp;&nbsp;&nbsp;")
      .replace(/  /g, "&nbsp; ")
      .replace(/\r?\n /g, "<br>&nbsp;")
      .replace(/\r?\n/g, "<br>")
    if (atLineStart && out.startsWith(" ")) out = "&nbsp;" + out.slice(1)
    return out
  }
  const s = String(text ?? "")
  const pattern = queryPattern(query)
  const hex = sanitizeColor(color)
  if (!pattern || !hex) return format(s, true)
  return s.split(pattern).map((part, i) =>
    i % 2 ? '<b><font color="' + hex + '">' + format(part, false) + "</font></b>" : format(part, i === 0)
  ).join("")
}

// Build a column of 1-based line numbers matching `text`.
function lineNumbersText(text) {
  const n = lineCount(text)
  if (n <= 0) return ""
  const out = new Array(n)
  for (let i = 0; i < n; i++) out[i] = String(i + 1)
  return out.join("\n")
}

// ---- Text editing helper (for Ctrl+W word delete at caret) ----------------

function deleteWordBackward(text, cursorPos) {
  const s = String(text ?? "")
  const pos = clamp(cursorPos === undefined ? s.length : cursorPos, 0, s.length)
  const before = s.slice(0, pos)
  const after = s.slice(pos)
  const trimmed = before.replace(/\s+$/, "").replace(/\S+$/, "")
  return { text: trimmed + after, cursor: trimmed.length }
}

// ---- Section navigation & counts ------------------------------------------

// Jump to the first row of the next (delta > 0) or previous (delta < 0) section.
function nextSectionIndex(rows, currentIndex, delta) {
  const list = rows || []
  const len = list.length
  if (len === 0) return -1
  const starts = []
  for (let i = 0; i < len; i++) {
    if (i === 0 || list[i].section !== list[i - 1].section) starts.push(i)
  }
  if (starts.length <= 1) return delta > 0 ? len - 1 : 0
  const cur = clamp(currentIndex, 0, len - 1)
  if (delta > 0) {
    for (let j = 0; j < starts.length; j++) {
      if (starts[j] > cur) return starts[j]
    }
    return starts[0]
  }
  // Going backwards: if mid-section, jump to start of current section; if already at section start, jump to previous.
  let prev = starts[starts.length - 1]
  for (let j = 0; j < starts.length; j++) {
    if (starts[j] < cur) prev = starts[j]
    else break
  }
  return prev
}

function sectionCounts(rows) {
  const counts = {}
  const list = rows || []
  for (let i = 0; i < list.length; i++) {
    const s = list[i].section || ""
    if (s) counts[s] = (counts[s] || 0) + 1
  }
  return counts
}

// ---- Row building ---------------------------------------------------------

function rowGlyph(hit) {
  if (!hit) return ""
  if (hit.liveSource === "hc") return "󰆍"
  if (hit.kind === "clip") return isUrl(hit) ? "󰌹" : SCOPE_GLYPHS.clip
  if (hit.proto === "dir") return "󰉋"
  if (hit.kind === "file") return isImage(hit) ? "󰋩" : SCOPE_GLYPHS.file
  return SCOPE_GLYPHS.live
}

function matchesQuery(live, query) {
  const text = [
    live.title, live.subtitle, live.agent, live.source, live.machine,
    live.cwd, live.status, live.status_label, live.detail, live.target_id
  ].join(" ").toLowerCase()
  return String(query ?? "").toLowerCase().split(/\s+/).every(word => text.includes(word))
}

// What a row shows and does when its session is live right now.
function liveState(live) {
  return {
    liveStatus: live.status, liveLabel: live.status_label, liveSource: live.source, liveAction: live.action,
    liveTargetId: live.target_id, livePaneId: live.pane_id, liveMachine: live.machine
  }
}

function liveRow(live, section, ctx) {
  const kind = ctx.agentById[live.agent] || live.source !== "hc" ? live.agent : "hc"
  return Object.assign({
    kind: kind, proto: live.proto || kind, session_id: live.session_id || live.target_id,
    cwd: live.cwd, path: live.cwd, target: live.key, ts_sec: live.ts_sec, snippet: live.detail,
    title: live.title, subtitle: live.subtitle, section: section, liveOnly: true
  }, liveState(live))
}

function hitRow(hit, section, ctx) {
  const row = Object.assign({}, hit, { section: section })
  if (hit.proto === "dir") {
    row.title = hit.title.replace(/\/+$/, "")
  } else if (isUrl(hit)) {
    row.title = hit.snippet.trim().replace(/^https?:\/\/(www\.)?/i, "")
    row.subtitle = urlHost(hit.snippet)
  } else if (hit.kind === "clip") {
    row.subtitle = ctx.formatChars(clipLength(hit))
  } else if (isAgent(hit.kind)) {
    // "Claude · ~/Work/api": the icon already says which agent it is.
    row.subtitle = hit.subtitle.split(" · ").slice(1).join(" · ") || ctx.nameOf(hit.kind)
  }
  const live = ctx.liveItems.find(l => l.session_id && l.session_id === hit.session_id)
  return live ? Object.assign(row, liveState(live)) : row
}

function buildRows(ctx) {
  const query = String(ctx.filterText || "").trim()
  const scope = ctx.activeKind
  const matching = ctx.liveItems.filter(l => matchesQuery(l, query))
  const hitSessions = ctx.hits.map(h => h.session_id)
  const unlisted = matching.filter(l => !l.session_id || !hitSessions.includes(l.session_id))
  const liveRows = (items, section) => items.map(l => liveRow(l, section, ctx))
  const hitRows = (hits, section) => hits.map(h => hitRow(h, section, ctx))

  if (scope === "live") return liveRows(matching, "")
  if (scope !== "all") {
    const live = unlisted.filter(l => scope === "agent" || l.agent === scope)
    return liveRows(live, "").concat(hitRows(ctx.hits, ""))
  }

  const pinned = query ? [] : ctx.liveItems.slice(0, 5)
  const pinnedSessions = pinned.map(l => l.session_id).filter(Boolean)
  const rest = ctx.hits.slice(query ? 1 : 0).filter(h => !pinnedSessions.includes(h.session_id))
  const agents = rest.filter(h => isAgent(h.kind))
  const clips = rest.filter(h => h.kind === "clip")
  const folders = rest.filter(h => h.proto === "dir")
  const files = rest.filter(h => h.proto === "file")

  if (!query) {
    return liveRows(pinned, ctx.t("section.live")).concat(
      hitRows(agents, ctx.t("section.recentAgents")), hitRows(clips, ctx.t("section.clip")),
      hitRows(folders, ctx.t("section.folders")), hitRows(files, ctx.t("section.files")))
  }
  // Groups follow their strongest hit, so a file query lists Files first; ties keep this order.
  const groups = [[agents, "agents"], [files, "files"], [folders, "folders"], [clips, "clip"]]
    .filter(([hits]) => hits.length)
    .sort(([a], [b]) => b[0].score - a[0].score)
    .map(([hits, name]) => hitRows(hits, ctx.t("section." + name)))
  return hitRows(ctx.hits.slice(0, 1), ctx.t("section.top"))
    .concat(liveRows(unlisted, ctx.t("section.live")), ...groups)
}
