.pragma library

// Pure data, scope and row-building helpers for Omarchy Recall.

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
  live: "live", running: "live", active: "live", file: "file", files: "file", f: "file",
  agent: "agent", agents: "agent", chat: "agent", chats: "agent", clip: "clip", clipboard: "clip", c: "clip"
}
const SUGGESTED_WORDS = ["live", "running", "active", "files", "agents", "chats", "clipboard"]
const SCOPE_GLYPHS = { all: "󰍉", live: "󰚩", agent: "󰭹", file: "󰈔", clip: "󰅌" }

const IMAGE = /\.(png|jpe?g|webp|gif|svg|bmp|avif|ico)$/i
const BINARY = /\.(bin|exe|so|a|o|rlib|wasm|pdf|zip|tar|gz|xz|zst|bz2|7z|rar|mp4|mkv|mov|webm|mp3|flac|wav|ogg|m4a|ttf|otf|woff2?|db|sqlite3?|pyc|class|jar|appimage|iso|img|parquet|arrow|onnx|safetensors|gguf|lockb)$/i
const COMMAND = /^(omarchy|git|curl|ssh|sudo|docker|kubectl|npm|pnpm|bun|cargo|blood|hyprctl|systemctl|pacman|yay|paru|rg|fd|ls|cd|cp|mv|rm|cat)[^\S\n]+[^\n]*$/i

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

// The five primary scopes (Ctrl+1..5) stay on top, above however many agents are installed.
function scopeMenuItems(agents) {
  const primary = SCOPES.map((id, i) => ({
    id: id, glyph: SCOPE_GLYPHS[id], prefix: SCOPE_PREFIXES[i], shortcut: "⌃" + (i + 1)
  }))
  return primary.concat(agents.filter(inUse).map((a, i) => ({
    id: a.id, prefix: a.prefix, startsGroup: i === 0
  })))
}

// Whether a kind is one agent (claude, codex, ...) rather than a scope or another kind of item.
function isAgent(kind) {
  return !!kind && !SCOPES.includes(kind) && kind !== "dir" && kind !== "hc"
}

// `files:query` or `@files query` -> { kind, rest }, or null without a known scope.
function matchInlinePrefix(text, agents) {
  const m = text.match(/^(?:([a-z0-9-]+):\s*|@([a-z0-9-]+)\s+)(.*)$/i)
  if (!m) return null
  const word = (m[1] || m[2]).toLowerCase()
  const agent = agents.find(a => a.aliases.includes(word))
  const kind = SCOPE_WORDS[word] || (agent && agent.id)
  return kind ? { kind: kind, rest: m[3] } : null
}

// Scope that Tab would complete to. Needs 3+ letters so that queries like "pi" are not hijacked.
function tabSuggestion(text, kind, agents) {
  const typed = text.trim().toLowerCase()
  if (kind !== "all" || typed.length < 3 || /[\s:]/.test(typed)) return ""
  const word = SUGGESTED_WORDS.find(w => w.startsWith(typed))
  if (word) return SCOPE_WORDS[word]
  const agent = agents.find(a => (inUse(a) || a.installed) && a.aliases.some(w => w.startsWith(typed)))
  return agent ? agent.id : ""
}

function isImage(hit) { return !!hit && hit.proto === "file" && IMAGE.test(hit.path) }
function isBinaryPath(path) { return BINARY.test(path) }
function isUrl(hit) { return !!hit && hit.proto === "clip" && /^\s*https?:\/\/\S+\s*$/i.test(hit.snippet) }
function isCommand(hit) { return !!hit && hit.proto === "clip" && COMMAND.test(hit.snippet.trim()) }

function urlHost(url) {
  const m = url.trim().match(/^https?:\/\/(?:www\.)?([^\/\?#]+)/i)
  return m ? m[1] : ""
}

function shortPath(path, home) {
  return path === home || path.startsWith(home + "/") ? "~" + path.substring(home.length) : path
}

function basename(path) { return path.replace(/\/+$/, "").split("/").pop() }

// A clipboard hit carries the full entry's size in `path`; its snippet may be cut short.
function clipLength(hit) { return parseInt(hit.path, 10) || hit.snippet.length }

// Matches any word of the query, longest first, or null when there is nothing worth marking.
function queryPattern(query) {
  const words = query.trim().split(/\s+/).filter(w => w.length > 1).sort((a, b) => b.length - a.length)
  return words.length ? new RegExp("(" + words.map(w => w.replace(/[.*+?^${}()|[\]\\]/g, "\\$&")).join("|") + ")", "gi") : null
}

// Where the query first appears in the text: as a phrase, else its longest word, else 0.
function matchOffset(text, query) {
  const lower = text.toLowerCase()
  const words = query.toLowerCase().trim().split(/\s+/).sort((a, b) => b.length - a.length)
  for (const needle of [query.toLowerCase().trim()].concat(words)) {
    const at = needle.length > 1 ? lower.indexOf(needle) : -1
    if (at >= 0) return at
  }
  return 0
}

// `text` as StyledText with the words of the query colored.
function highlight(text, query, color) {
  const escape = s => s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
    .replace(/\t/g, "    ").replace(/  /g, "&nbsp; ").replace(/\r?\n/g, "<br>")
  const pattern = queryPattern(query)
  if (!pattern) return escape(text)
  return text.split(pattern).map((part, i) => i % 2 ? '<font color="' + color + '">' + escape(part) + "</font>" : escape(part)).join("")
}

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
  return query.toLowerCase().split(/\s+/).every(word => text.includes(word))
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
  const query = ctx.filterText.trim()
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
