.pragma library

// Pure stateless data, filter, and row-building helpers for Omarchy Recall.

function bootstrapAgents(assetsDir) {
  function svg(stem, hasLight) {
    const dark = assetsDir + "/" + stem + ".svg"
    const light = hasLight ? (assetsDir + "/" + stem + "-light.svg") : dark
    return { dark: dark, light: light }
  }
  function entry(id, name, aliases, stem, hasLight, sessions) {
    const s = svg(stem, hasLight)
    return {
      id: id,
      name: name,
      prefix: id + ":",
      aliases: aliases,
      svg_dark: s.dark,
      svg_light: s.light,
      sessions: sessions,
      docs: sessions,
      live: 0,
      installed: sessions > 0
    }
  }
  // Core 5 shown immediately; full Omarchy catalog pre-registered so typed prefixes like
  // `opencode:`, `pi:`, `devin:`, `kilo:`, `deepseek:` convert to chips before live discovery finishes.
  return [
    entry("claude",   "Claude Code", ["claude"],                      "claude",     false, 1),
    entry("codex",    "Codex",       ["codex"],                       "codex",      true,  1),
    entry("agy",      "Antigravity", ["agy", "t3", "antigravity"],    "agy",        true,  1),
    entry("grok",     "Grok",        ["grok", "grok-cli"],            "grok",       true,  1),
    entry("cursor",   "Cursor",      ["cursor", "cursor-agent"],      "cursor",     true,  1),
    entry("opencode", "OpenCode",    ["opencode"],                    "opencode",   true,  0),
    entry("pi",       "Pi",          ["pi"],                          "local",      false, 0),
    entry("omp",      "Oh-My-Pi",    ["omp", "oh-my-pi"],             "local",      false, 0),
    entry("devin",    "Devin",       ["devin"],                       "devin",      false, 0),
    entry("copilot",  "Copilot",     ["copilot"],                     "copilot",    true,  0),
    entry("qwen",     "Qwen",        ["qwen"],                        "qwen",       false, 0),
    entry("kimi",     "Kimi",        ["kimi"],                        "kimi",       true,  0),
    entry("kilo",     "Kilo",        ["kilo"],                        "local",      false, 0),
    entry("hermes",   "Hermes",      ["hermes"],                      "hermes",     false, 0),
    entry("muse",     "Muse",        ["muse"],                        "muse",       false, 0),
    entry("ori",      "OpenRouter",  ["ori"],                         "openrouter", true,  0),
    entry("dsh",      "DeepSeek",    ["dsh", "deepseek"],             "deepseek",   false, 0),
    entry("mcode",    "MiniMax",     ["mcode", "minimax"],            "minimax",    false, 0),
    entry("crush",    "Crush",       ["crush"],                       "local",      false, 0),
    entry("amp",      "Amp",         ["amp"],                         "local",      false, 0),
    entry("vibe",     "Vibe",        ["vibe"],                        "vibe",       false, 0),
    entry("freebuff", "Freebuff",    ["freebuff"],                    "local",      false, 0),
    entry("openclaw", "OpenClaw",    ["openclaw"],                    "local",      false, 0),
    entry("grokbot",  "Grok Bot",    ["grokbot"],                     "grokbot",    false, 0)
  ]
}

function buildAgentMap(list) {
  const m = {}
  if (!Array.isArray(list)) return m
  for (let i = 0; i < list.length; i++) {
    if (list[i] && list[i].id) m[String(list[i].id)] = list[i]
  }
  return m
}

function buildScopeMenuItems(agents) {
  // Primary scopes (Ctrl+1..5) stay contiguous at the top so Files and Clipboard
  // are never buried below a long list of installed AI harnesses.
  const out = [
    { kind: "all",   prefix: "",        shortcut: "⌃1", dividerBefore: false },
    { kind: "live",  prefix: "live:",   shortcut: "⌃2", dividerBefore: false },
    { kind: "agent", prefix: "agents:", shortcut: "⌃3", dividerBefore: false },
    { kind: "file",  prefix: "files:",  shortcut: "⌃4", dividerBefore: false },
    { kind: "clip",  prefix: "clip:",   shortcut: "⌃5", dividerBefore: false }
  ]
  let firstHarness = true
  if (Array.isArray(agents)) {
    for (let i = 0; i < agents.length; i++) {
      const a = agents[i]
      if (!a || !a.id) continue
      if (Number(a.sessions || 0) > 0 || Number(a.live || 0) > 0) {
        out.push({
          kind: String(a.id),
          prefix: String(a.prefix || (a.id + ":")),
          shortcut: "",
          dividerBefore: firstHarness
        })
        firstHarness = false
      }
    }
  }
  return out
}

// True ONLY for specific agent harnesses (claude, codex, agy, grok, opencode, ...),
// NOT for the aggregate "agent" scope or built-in non-agent kinds.
function isSpecificAgentKind(kind) {
  const k = String(kind || "")
  return k.length > 0
    && k !== "all" && k !== "live" && k !== "agent"
    && k !== "file" && k !== "clip" && k !== "dir" && k !== "hc"
}

function resolveAgentAlias(tok, agents) {
  const t = String(tok || "").toLowerCase()
  const list = Array.isArray(agents) ? agents : []
  for (let i = 0; i < list.length; i++) {
    const a = list[i]
    if (!a || !a.id) continue
    if (a.id === t) return String(a.id)
    const al = a.aliases || []
    for (let j = 0; j < al.length; j++) {
      if (String(al[j]).toLowerCase() === t) return String(a.id)
    }
  }
  return ""
}

function matchInlinePrefix(text, agents) {
  const m = String(text || "").match(/^([a-z0-9-]+):(.*)$/i)
  if (m) {
    const tok = m[1].toLowerCase()
    const rest = m[2].replace(/^\s+/, "")
    if (tok === "live" || tok === "running" || tok === "active") return { kind: "live", rest: rest }
    if (tok === "file" || tok === "files" || tok === "f") return { kind: "file", rest: rest }
    if (tok === "agent" || tok === "agents" || tok === "chat" || tok === "chats") return { kind: "agent", rest: rest }
    if (tok === "clip" || tok === "clipboard" || tok === "c") return { kind: "clip", rest: rest }
    const aid = resolveAgentAlias(tok, agents)
    if (aid) return { kind: aid, rest: rest }
  }
  const at = String(text || "").match(/^@([a-z0-9-]+)\s+(.*)$/i)
  if (at) {
    const tok2 = at[1].toLowerCase()
    if (tok2 === "live") return { kind: "live", rest: at[2] }
    if (tok2 === "agent" || tok2 === "agents") return { kind: "agent", rest: at[2] }
    const aid2 = resolveAgentAlias(tok2, agents)
    if (aid2) return { kind: aid2, rest: at[2] }
  }
  return null
}

// Inline Tab-to-scope autocomplete requires >= 3 characters so 2-character queries
// ("pi", "t3", "cl", "co", "fi", "li") are never hijacked; 2-char prefixes still convert via `:`.
function computeTabSuggestion(text, kind, agents) {
  if (kind !== "all") return ""
  const t = String(text || "").trim().toLowerCase()
  if (t.length < 3 || /\s/.test(t) || t.indexOf(":") >= 0) return ""
  const fixed = [
    { kw: "live",      kind: "live"  },
    { kw: "running",   kind: "live"  },
    { kw: "active",    kind: "live"  },
    { kw: "files",     kind: "file"  },
    { kw: "agents",    kind: "agent" },
    { kw: "chats",     kind: "agent" },
    { kw: "clipboard", kind: "clip"  }
  ]
  for (let i = 0; i < fixed.length; i++) {
    if (fixed[i].kw.indexOf(t) === 0) return fixed[i].kind
  }
  if (Array.isArray(agents)) {
    for (let j = 0; j < agents.length; j++) {
      const a = agents[j]
      if (!a || !a.id) continue
      if (Number(a.sessions || 0) === 0 && Number(a.live || 0) === 0 && !a.installed) continue
      const al = a.aliases || [a.id]
      for (let k = 0; k < al.length; k++) {
        const kw = String(al[k]).toLowerCase()
        if (kw.length >= 3 && kw.indexOf(t) === 0) return String(a.id)
      }
    }
  }
  return ""
}

function targetOf(hit) {
  if (!hit) return { proto: "", id: "", cwd: "", path: "" }
  if (hit.proto !== undefined && hit.proto !== null && String(hit.proto).length > 0) {
    return {
      proto: String(hit.proto || ""),
      id: String(hit.session_id || ""),
      cwd: String(hit.cwd || ""),
      path: String(hit.path || "")
    }
  }
  const raw = String(hit.target || "")
  const sep = raw.indexOf("\u001f") >= 0 ? "\u001f" : "|"
  const p = raw.split(sep)
  return {
    proto: p[0] || "",
    id: p[1] || "",
    cwd: p[2] || "",
    path: p.slice(3).join(sep)
  }
}

function isImagePath(path) {
  return /\.(png|jpe?g|webp|gif|svg|bmp|avif|ico)$/i.test(String(path || ""))
}

function isBinaryPath(path) {
  return /\.(bin|exe|so|a|o|rlib|wasm|pdf|zip|tar|gz|xz|zst|bz2|7z|rar|mp4|mkv|mov|webm|mp3|flac|wav|ogg|m4a|ttf|otf|woff2?|db|sqlite3?|pyc|class|jar|appimage|iso|img|parquet|arrow|onnx|safetensors|gguf|lockb|png|jpe?g|webp|gif|bmp|avif|ico)$/i.test(String(path || ""))
}

function isUrlText(text) {
  return /^https?:\/\/\S+$/i.test(String(text || "").trim())
}

function looksLikeCommand(text) {
  const s = String(text || "").trim()
  if (!s || s.indexOf("\n") >= 0) return false
  return /^(omarchy|git|curl|ssh|sudo|docker|kubectl|npm|pnpm|bun|cargo|blood|hyprctl|systemctl|pacman|yay|paru|rg|fd|ls|cd|cp|mv|rm|cat)\s+/i.test(s)
}

function urlHost(text) {
  const m = String(text || "").trim().match(/^https?:\/\/([^\/\?#]+)/i)
  return m ? m[1].replace(/^www\./i, "") : ""
}

function shortUrlLabel(text) {
  return String(text || "").trim().replace(/^https?:\/\/(www\.)?/i, "")
}

function displayPath(path, homeDir) {
  const p = String(path || "")
  if (!p) return ""
  if (homeDir && p === homeDir) return "~"
  if (homeDir && p.indexOf(homeDir + "/") === 0) return "~" + p.substring(homeDir.length)
  return p
}

function workspaceBasename(path) {
  const p = String(path || "").replace(/\/+$/, "")
  const idx = p.lastIndexOf("/")
  return idx >= 0 ? p.substring(idx + 1) : p
}

function stripAgentPrefix(sub) {
  return String(sub || "").replace(/^(Antigravity|Claude Code|Claude|Codex|Grok Bot|Grok|Cursor|OpenCode|Oh-My-Pi|Pi|Devin|Copilot|Qwen|Kimi|Kilo|Hermes|Muse|Ori|DeepSeek|MiniMax|Crush|Amp|Vibe|Freebuff|OpenClaw)\s*·\s*/i, "")
}

function scopeGlyph(kind) {
  if (kind === "live") return "󰚩"
  if (kind === "agent") return "󰭹"
  if (kind === "file") return "󰈔"
  if (kind === "clip") return "󰅌"
  return "󰍉"
}

function rowGlyph(hit) {
  if (!hit) return ""
  if (hit.liveSource === "hc" || hit.proto === "hc" || hit.proto === "herdr") return "󰆍"
  if (hit.kind === "clip") return isUrlText(hit.snippet) ? "󰌹" : "󰅌"
  if (hit.kind === "file") {
    const info = targetOf(hit)
    if (info.proto === "dir") return "󰉋"
    if (isImagePath(info.path)) return "󰋩"
    return "󰈔"
  }
  return "󰚩"
}

function clipByteLength(hit) {
  const info = targetOf(hit)
  const n = parseInt(info.path, 10)
  return (isFinite(n) && n > 0) ? n : String(hit.snippet || "").length
}

function liveMatchesQuery(lv, queryText) {
  const q = String(queryText || "").trim().toLowerCase()
  if (!q) return true
  const hay = [
    lv.title, lv.subtitle, lv.agent, lv.source, lv.machine,
    lv.cwd, lv.status, lv.status_label, lv.detail, lv.target_id
  ].join(" ").toLowerCase()
  const parts = q.split(/\s+/)
  for (let i = 0; i < parts.length; i++) {
    if (parts[i] && hay.indexOf(parts[i]) < 0) return false
  }
  return true
}

function liveItemToRow(lv, sectionLabel, agentById, liveActiveLabel) {
  const rawAgent = String(lv.agent || "")
  const kind = agentById[rawAgent] ? rawAgent : (lv.source === "hc" ? "hc" : (rawAgent || "agent"))
  return {
    kind: kind,
    badge: lv.status_label || liveActiveLabel,
    proto: lv.proto || kind,
    session_id: lv.session_id || lv.target_id || "",
    path: lv.cwd || "",
    title: lv.title || "",
    subtitle: lv.subtitle || "",
    snippet: lv.detail || "",
    target: lv.key || ("live:" + (lv.target_id || "")),
    cwd: lv.cwd || "",
    ts_sec: Number(lv.ts_sec || 0),
    score: 10000,
    section: sectionLabel,
    displayTitle: String(lv.title || ""),
    displaySubtitle: String(lv.subtitle || ""),
    liveStatus: String(lv.status || "live"),
    liveLabel: String(lv.status_label || liveActiveLabel),
    liveSource: String(lv.source || ""),
    liveAction: String(lv.action || ""),
    liveTargetId: String(lv.target_id || ""),
    livePaneId: String(lv.pane_id || ""),
    liveMachine: String(lv.machine || "local"),
    liveOnly: true
  }
}

function enrichHit(hit, sectionLabel, ctx) {
  const info = targetOf(hit)
  const isDir = info.proto === "dir"
  const isUrl = hit.kind === "clip" && isUrlText(hit.snippet)
  let title = String(hit.title || "")
  let subtitle = String(hit.subtitle || "")

  if (isDir) {
    title = title.replace(/\/+$/, "")
  } else if (isUrl) {
    title = shortUrlLabel(hit.snippet)
    subtitle = urlHost(hit.snippet) || ctx.sourceLink
  } else if (isSpecificAgentKind(hit.kind)) {
    subtitle = stripAgentPrefix(subtitle)
    const srcName = ctx.sourceName(hit.kind)
    if (!subtitle || subtitle.toLowerCase() === srcName.toLowerCase() || subtitle.toLowerCase() === String(hit.kind).toLowerCase()) {
      subtitle = srcName
    }
  } else if (hit.kind === "clip") {
    subtitle = ctx.formatChars(clipByteLength(hit))
  }

  const lv = info.id ? ctx.liveBySession[info.id] : null
  return {
    kind: hit.kind,
    badge: hit.badge,
    proto: info.proto,
    session_id: info.id,
    path: info.path,
    title: hit.title,
    subtitle: hit.subtitle,
    snippet: hit.snippet,
    target: hit.target,
    cwd: info.cwd,
    ts_sec: hit.ts_sec,
    score: hit.score,
    section: sectionLabel,
    displayTitle: title,
    displaySubtitle: subtitle,
    liveStatus: lv ? String(lv.status || "live") : "",
    liveLabel: lv ? String(lv.status_label || ctx.liveActive) : "",
    liveSource: lv ? String(lv.source || "") : "",
    liveAction: lv ? String(lv.action || "") : "",
    liveTargetId: lv ? String(lv.target_id || "") : "",
    livePaneId: lv ? String(lv.pane_id || "") : "",
    liveMachine: lv ? String(lv.machine || "local") : "",
    liveOnly: false
  }
}

function buildDisplayRows(ctx) {
  const liveItems = Array.isArray(ctx.liveItems) ? ctx.liveItems : []
  if (ctx.activeKind === "live") {
    const out = []
    for (let i = 0; i < liveItems.length; i++) {
      if (liveMatchesQuery(liveItems[i], ctx.filterText)) {
        out.push(liveItemToRow(liveItems[i], "", ctx.agentById, ctx.liveActive))
      }
    }
    return out
  }

  const hits = Array.isArray(ctx.rawHits) ? ctx.rawHits : []
  const scoped = ctx.activeKind !== "all"
  const isEmptyQuery = String(ctx.filterText || "").trim().length === 0

  if (scoped) {
    const rows = hits.map(function(h) { return enrichHit(h, "", ctx) })
    if (ctx.activeKind === "agent" || isSpecificAgentKind(ctx.activeKind)) {
      const seen = {}
      for (let i = 0; i < rows.length; i++) {
        if (rows[i].session_id) seen[rows[i].session_id] = true
      }
      const extra = []
      for (let j = 0; j < liveItems.length; j++) {
        const lv = liveItems[j]
        if (lv.session_id && seen[lv.session_id]) continue
        if (ctx.activeKind !== "agent" && lv.agent !== ctx.activeKind) continue
        if (liveMatchesQuery(lv, ctx.filterText)) {
          extra.push(liveItemToRow(lv, "", ctx.agentById, ctx.liveActive))
        }
      }
      return extra.concat(rows)
    }
    return rows
  }

  const agents = []
  const files = []
  const folders = []
  const clips = []

  if (isEmptyQuery) {
    const liveRows = []
    const liveSessionSeen = {}
    const maxPinned = Math.min(liveItems.length, 5)
    for (let k = 0; k < maxPinned; k++) {
      const lv = liveItems[k]
      liveRows.push(liveItemToRow(lv, ctx.sectionLive, ctx.agentById, ctx.liveActive))
      if (lv.session_id) liveSessionSeen[lv.session_id] = true
    }

    for (let i = 0; i < hits.length; i++) {
      const h = hits[i]
      const info = targetOf(h)
      if (isSpecificAgentKind(h.kind) && info.id && liveSessionSeen[info.id]) continue
      if (isSpecificAgentKind(h.kind)) agents.push(enrichHit(h, ctx.sectionRecentAgents || ctx.sectionAgents, ctx))
      else if (h.kind === "clip") clips.push(enrichHit(h, ctx.sectionClip, ctx))
      else if (info.proto === "dir") folders.push(enrichHit(h, ctx.sectionFolders, ctx))
      else files.push(enrichHit(h, ctx.sectionFiles, ctx))
    }
    return liveRows.concat(agents).concat(clips).concat(folders).concat(files)
  }

  const hitSessionSeen = {}
  for (let m = 0; m < hits.length; m++) {
    const inf = targetOf(hits[m])
    if (inf.id) hitSessionSeen[inf.id] = true
  }
  const matchingLive = []
  for (let n = 0; n < liveItems.length; n++) {
    const lv = liveItems[n]
    if (lv.session_id && hitSessionSeen[lv.session_id]) continue
    if (liveMatchesQuery(lv, ctx.filterText)) {
      matchingLive.push(liveItemToRow(lv, ctx.sectionLive, ctx.agentById, ctx.liveActive))
    }
  }

  if (hits.length === 0) return matchingLive

  const top = [enrichHit(hits[0], ctx.sectionTop, ctx)]
  for (let j = 1; j < hits.length; j++) {
    const h = hits[j]
    const info = targetOf(h)
    if (isSpecificAgentKind(h.kind)) agents.push(enrichHit(h, ctx.sectionAgents, ctx))
    else if (h.kind === "clip") clips.push(enrichHit(h, ctx.sectionClip, ctx))
    else if (info.proto === "dir") folders.push(enrichHit(h, ctx.sectionFolders, ctx))
    else files.push(enrichHit(h, ctx.sectionFiles, ctx))
  }

  // Order remaining result groups dynamically by each group's strongest hit score
  // so file queries surface Files first, session queries surface Sessions first, etc.
  const groups = [
    { rows: agents, prio: 0 },
    { rows: files,  prio: 1 },
    { rows: folders, prio: 2 },
    { rows: clips,  prio: 3 }
  ].filter(function(g) { return g.rows.length > 0 })
  groups.sort(function(a, b) {
    const sa = Number(a.rows[0].score || 0)
    const sb = Number(b.rows[0].score || 0)
    if (sa !== sb) return sb - sa
    return a.prio - b.prio
  })

  let ordered = top.concat(matchingLive)
  for (let g = 0; g < groups.length; g++) {
    ordered = ordered.concat(groups[g].rows)
  }
  return ordered
}
