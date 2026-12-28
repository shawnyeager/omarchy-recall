import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "RecallModel.js" as Model

Item {
  id: root

  property string omarchyPath: Quickshell.env("OMARCHY_PATH")
  readonly property string homeDir: Quickshell.env("HOME")
  readonly property string recallBin: Quickshell.env("RECALL_BIN") || (homeDir + "/.local/bin/omarchy-recall")
  readonly property string openBin: Quickshell.env("RECALL_OPEN_BIN") || (homeDir + "/.local/bin/omarchy-recall-open")
  readonly property string liveBin: Quickshell.env("RECALL_LIVE_BIN") || (homeDir + "/.local/bin/omarchy-recall-live")
  readonly property string agentAssetsDir: omarchyPath + "/shell/plugins/agents/assets"

  property bool opened: false
  property string filterText: ""
  property string activeKind: "all"
  property int selectedIndex: 0
  property bool cursorActive: true
  property bool userMovedSelection: false
  property bool indexing: false
  property bool silentRefresh: false
  property bool awaitingReload: false
  property double lastAutoReindexMs: 0
  property bool hasLoaded: false
  property bool serverError: false
  property int pendingQueries: 0
  property int staleResponses: 0
  property string inFlightQuery: ""
  property string pendingActivateAction: ""
  property string restoreTarget: ""
  property int lastTotalDocs: 0
  property var rawHits: []
  property var displayRows: []

  // Structured live-agent state + auto-discovered Omarchy agent registry.
  property bool liveReady: false
  property bool liveRefreshQueued: false
  property var liveItems: []
  property var liveBySession: ({})
  property var liveCounts: ({ waiting: 0, running: 0, done: 0, live: 0, total: 0 })
  property var agentRegistry: Model.bootstrapAgents(agentAssetsDir)
  property var agentById: Model.buildAgentMap(agentRegistry)

  // Live terminal pane preview state (generation-guarded).
  property string livePaneLoadedId: ""
  property string livePaneText: ""
  property bool livePaneLoading: false
  property int paneReadGen: 0

  // Popover state keyed by stable IDs (never raw indices).
  property bool scopeMenuOpen: false
  property bool actionsMenuOpen: false
  property string popoverScopeKind: "all"
  property string popoverActionId: "activate"

  // Live file preview state.
  property string previewLoadedPath: ""
  property string previewFileText: ""
  property string previewFileStatus: ""
  property bool previewFileTruncated: false

  readonly property var scopeMenuItems: Model.buildScopeMenuItems(agentRegistry)
  readonly property string tabSuggestionKind: Model.computeTabSuggestion(filterText, activeKind, agentRegistry)
  readonly property string nextScopeLabel: nextCycleScopeLabel(activeKind, liveItems.length, i18n.strings)
  readonly property var actionMenuItems: actionsMenuOpen ? buildActionMenuItems(currentHit, i18n.strings) : []

  readonly property var currentHit: selectedIndex >= 0 && selectedIndex < displayRows.length ? displayRows[selectedIndex] : null
  readonly property var currentTarget: Model.targetOf(currentHit)
  readonly property bool currentIsImage: currentTarget.proto === "file" && Model.isImagePath(currentTarget.path)
  readonly property bool currentIsFile: currentTarget.proto === "file" && !currentIsImage
  readonly property bool currentIsDir: currentTarget.proto === "dir"
  readonly property bool currentIsUrl: currentTarget.proto === "clip" && Model.isUrlText(currentHit ? currentHit.snippet : "")
  readonly property string currentLiveTermKey: currentHit
    ? (currentHit.livePaneId
      ? ("herdr:" + currentHit.livePaneId)
      : (currentHit.liveSource === "hc" && currentHit.liveTargetId ? ("hc:" + currentHit.liveTargetId) : ""))
    : ""
  readonly property bool currentHasLivePane: Boolean(currentLiveTermKey && root.livePaneLoadedId === currentLiveTermKey && root.livePaneText.length > 0)
  readonly property bool previewUsesCodeStyle: currentIsFile || currentIsUrl || currentHasLivePane || (currentTarget.proto === "clip" && Model.looksLikeCommand(currentHit ? currentHit.snippet : ""))

  Commons.Translations { id: i18n; directory: Qt.resolvedUrl("../i18n") }

  Connections {
    target: Commons.I18n
    function onStringsChanged() {
      if (root.opened && (root.rawHits.length > 0 || root.liveItems.length > 0)) {
        const keep = root.currentHit ? root.currentHit.target : ""
        root.displayRows = root.buildRows(root.rawHits)
        root.restoreSelectionByTarget(keep)
      }
    }
  }

  onScopeMenuItemsChanged: {
    if (!root.scopeMenuOpen) return
    if (findScopeIndex(root.popoverScopeKind) < 0 && root.scopeMenuItems.length > 0) {
      root.popoverScopeKind = String(root.scopeMenuItems[0].kind)
    }
  }

  onActionMenuItemsChanged: {
    if (!root.actionsMenuOpen) return
    if (findActionIndex(root.popoverActionId) < 0 && root.actionMenuItems.length > 0) {
      root.popoverActionId = String(root.actionMenuItems[0].id)
    }
  }

  function findScopeIndex(kind) {
    const list = root.scopeMenuItems
    for (let i = 0; i < list.length; i++) {
      if (String(list[i].kind) === String(kind)) return i
    }
    return -1
  }

  function findActionIndex(actId) {
    const list = root.actionMenuItems
    for (let i = 0; i < list.length; i++) {
      if (String(list[i].id) === String(actId)) return i
    }
    return -1
  }

  function scopeDisplayName(kind) {
    const k = String(kind || "")
    const a = root.agentById[k]
    if (a && a.name) return String(a.name)
    if (k === "all" || k === "live" || k === "agent" || k === "file" || k === "clip"
        || k === "claude" || k === "codex" || k === "agy") {
      return i18n.t("scope." + k)
    }
    return k ? (k.charAt(0).toUpperCase() + k.slice(1)) : ""
  }

  function sourceDisplayName(kind) {
    const k = String(kind || "")
    const a = root.agentById[k]
    if (a && a.name) return String(a.name)
    if (k === "claude" || k === "codex" || k === "agy" || k === "hc" || k === "herdr" || k === "clip" || k === "link") {
      return i18n.t("source." + k)
    }
    return k ? (k.charAt(0).toUpperCase() + k.slice(1)) : ""
  }

  function primaryScopesList() {
    return root.liveItems.length > 0
      ? ["all", "live", "agent", "file", "clip"]
      : ["all", "agent", "file", "clip"]
  }

  function nextCycleScopeKind() {
    const scopes = primaryScopesList()
    const idx = scopes.indexOf(root.activeKind)
    const base = idx >= 0 ? idx : 0
    return scopes[(base + 1) % scopes.length]
  }

  function nextCycleScopeLabel() {
    return scopeDisplayName(nextCycleScopeKind())
  }

  function acceptTabSuggestion() {
    const k = root.tabSuggestionKind
    if (!k) return false
    root.activeKind = k
    root.filterText = ""
    if (card.searchInput.text !== "") card.searchInput.text = ""
    root.pendingActivateAction = ""
    root.userMovedSelection = false
    card.pointerMoveGate.reset()
    root.sendQuery()
    return true
  }

  function scopeIconUrl(kind, onLightSurface) {
    const a = root.agentById[String(kind || "")]
    if (a) {
      const p = onLightSurface ? (a.svg_light || a.svg_dark) : (a.svg_dark || a.svg_light)
      if (p) return Util.fileUrl(String(p))
    }
    return ""
  }

  function agentIconUrl(kind, onSelectedSurface) {
    const a = root.agentById[String(kind || "")]
    if (!a) return ""
    // Composite translucent selectedBackground over menu.background so low-alpha white overlays
    // on dark themes never falsely register as light surfaces.
    const bg = Commons.Color.menu.background
    const sel = Commons.Color.menu.selectedBackground
    const surface = onSelectedSurface ? Qt.tint(bg, sel) : bg
    const light = Util.luminance(surface) >= 0.5
    const p = light ? (a.svg_light || a.svg_dark) : (a.svg_dark || a.svg_light)
    return p ? Util.fileUrl(String(p)) : ""
  }

  function scopeGlyph(kind) { return Model.scopeGlyph(kind) }
  function rowGlyph(hit) { return Model.rowGlyph(hit) }
  function displayPath(path) { return Model.displayPath(path, root.homeDir) }

  function formatAge(ts, longForm) {
    const d = ts > 0 ? Math.floor(Date.now() / 1000) - ts : -1
    if (d < 0) return ""
    const suf = longForm ? "Long" : ""
    if (d < 60) return i18n.t("age.now" + suf)
    if (d < 3600) return i18n.t("age.minutes" + suf).arg(Commons.I18n.formatNumber(Math.floor(d / 60)))
    if (d < 86400) return i18n.t("age.hours" + suf).arg(Commons.I18n.formatNumber(Math.floor(d / 3600)))
    if (d < 2592000) return i18n.t("age.days" + suf).arg(Commons.I18n.formatNumber(Math.floor(d / 86400)))
    return i18n.t("age.months" + suf).arg(Commons.I18n.formatNumber(Math.floor(d / 2592000)))
  }

  function buildRows(hits) {
    return Model.buildDisplayRows({
      activeKind: root.activeKind,
      filterText: root.filterText,
      rawHits: hits,
      liveItems: root.liveItems,
      liveBySession: root.liveBySession,
      agentById: root.agentById,
      liveActive: i18n.t("live.active"),
      sourceLink: i18n.t("source.link"),
      sectionTop: i18n.t("section.top"),
      sectionLive: i18n.t("section.live"),
      sectionRecentAgents: i18n.t("section.recentAgents"),
      sectionAgents: i18n.t("section.agents"),
      sectionFiles: i18n.t("section.files"),
      sectionFolders: i18n.t("section.folders"),
      sectionClip: i18n.t("section.clip"),
      sourceName: function(k) { return root.sourceDisplayName(k) },
      formatChars: function(len) { return i18n.tn("preview.chars", len).arg(Commons.I18n.formatNumber(len)) }
    })
  }

  function buildActionMenuItems(hit, _stringsRevision) {
    const items = []
    if (hit) {
      const info = Model.targetOf(hit)
      items.push({
        id: "activate",
        icon: primaryActionIcon(hit),
        label: primaryActionLabel(hit),
        shortcut: "↵",
        dividerBefore: false
      })
      if (!(info.proto === "clip" && !Model.isUrlText(hit.snippet)) && !hit.liveOnly) {
        const copyLabel = (info.proto === "file" || info.proto === "dir")
          ? i18n.t("action.copyPath")
          : Model.isSpecificAgentKind(info.proto)
            ? i18n.t("action.copyMessage")
            : i18n.t("action.copy")
        items.push({
          id: "copy",
          icon: "󰆏",
          label: copyLabel,
          shortcut: "⇧↵",
          dividerBefore: false
        })
      }
      if (Boolean(info.cwd) && info.proto !== "dir" && (!hit.liveMachine || hit.liveMachine === "local")) {
        items.push({
          id: "terminal",
          icon: "󰆍",
          label: i18n.t("action.terminal"),
          shortcut: "⌃O",
          dividerBefore: false
        })
      }
      if (info.proto === "dir" || info.proto === "file") {
        items.push({
          id: "files",
          icon: "󰉋",
          label: i18n.t("action.files"),
          shortcut: "⌃F",
          dividerBefore: false
        })
      }
    }
    items.push({
      id: "reindex",
      icon: "󰑓",
      label: i18n.t("action.reindex"),
      shortcut: "⌃R",
      dividerBefore: items.length > 0
    })
    items.push({
      id: "fullReindex",
      icon: "󰑓",
      label: i18n.t("action.fullReindex"),
      shortcut: "⌃⇧R",
      dividerBefore: false
    })
    return items
  }

  function dismissPopovers() {
    root.scopeMenuOpen = false
    root.actionsMenuOpen = false
  }

  function toggleScopeMenu() {
    const next = !root.scopeMenuOpen
    root.actionsMenuOpen = false
    root.scopeMenuOpen = next
    if (next) {
      root.popoverScopeKind = findScopeIndex(root.activeKind) >= 0
        ? root.activeKind
        : (root.scopeMenuItems.length > 0 ? String(root.scopeMenuItems[0].kind) : "all")
    }
  }

  function toggleActionsMenu() {
    const next = !root.actionsMenuOpen
    root.scopeMenuOpen = false
    root.actionsMenuOpen = next
    if (next) {
      const items = root.actionMenuItems
      root.popoverActionId = items.length > 0 ? String(items[0].id) : "reindex"
    }
  }

  function selectScopeByKind(kind) {
    root.scopeMenuOpen = false
    if (!kind || findScopeIndex(kind) < 0) return
    root.setKind(kind)
  }

  function executeActionById(act) {
    root.actionsMenuOpen = false
    if (!act) return
    if (act === "activate") root.activateHit(root.currentHit)
    else if (act === "copy") root.copyHit(root.currentHit)
    else if (act === "terminal") root.openTerminalIn(root.currentHit)
    else if (act === "files") root.openFilesIn(root.currentHit)
    else if (act === "reindex") { root.refreshLive(); root.triggerReindex(false, false) }
    else if (act === "fullReindex") { root.refreshLive(); root.triggerReindex(true, false) }
  }

  function previewPrimaryTitle(hit) {
    if (!hit) return ""
    const info = Model.targetOf(hit)
    if (hit.liveOnly) return String(hit.displayTitle || hit.title || "")
    if (info.proto === "file" || info.proto === "dir") return String(hit.title || "").replace(/\/+$/, "")
    if (Model.isSpecificAgentKind(hit.kind)) {
      const source = sourceDisplayName(hit.kind)
      const repo = Model.workspaceBasename(info.cwd)
      return repo ? (source + " · " + repo) : source
    }
    if (hit.kind === "clip") {
      if (Model.isUrlText(hit.snippet)) return Model.urlHost(hit.snippet) || i18n.t("source.link")
      return i18n.t("source.clip")
    }
    return String(hit.title || "")
  }

  function previewSecondaryMeta(hit) {
    if (!hit) return ""
    const info = Model.targetOf(hit)
    if (hit.liveOnly) return String(hit.displaySubtitle || hit.subtitle || "")
    const age = formatAge(Number(hit.ts_sec || 0), true)
    if (info.proto === "file" || info.proto === "dir") return displayPath(info.path)
    if (Model.isSpecificAgentKind(hit.kind)) {
      const path = info.cwd ? displayPath(info.cwd) : ""
      return path && age ? (path + " · " + age) : (path || age)
    }
    if (hit.kind === "clip") {
      const len = Model.clipByteLength(hit)
      const chars = i18n.tn("preview.chars", len).arg(Commons.I18n.formatNumber(len))
      return age ? (chars + " · " + age) : chars
    }
    return ""
  }

  function primaryActionLabel(hit) {
    if (!hit) return i18n.t("action.open")
    if (hit.liveStatus === "waiting") return i18n.t("action.respond")
    if (hit.liveStatus) return i18n.t("action.jump")
    const info = Model.targetOf(hit)
    if (Model.isSpecificAgentKind(info.proto)) return i18n.t("action.resume")
    if (info.proto === "dir") return i18n.t("action.terminalShort")
    if (info.proto === "clip") return Model.isUrlText(hit.snippet) ? i18n.t("action.openLink") : i18n.t("action.copy")
    return i18n.t("action.open")
  }

  function primaryActionIcon(hit) {
    if (!hit) return "󰏌"
    if (hit.liveStatus) return "󰏌"
    const info = Model.targetOf(hit)
    if (info.proto === "dir") return "󰆍"
    if (info.proto === "clip" && !Model.isUrlText(hit.snippet)) return "󰆏"
    return "󰏌"
  }

  function scheduleFilePreview() {
    previewDebounce.stop()
    paneReadDebounce.stop()
    if (filePreviewProc.running) filePreviewProc.running = false

    // Derive target/kind directly from `hit` so onCurrentHitChanged never reads stale sibling bindings.
    const hit = root.currentHit
    const info = Model.targetOf(hit)
    const termKey = hit
      ? (hit.livePaneId
        ? ("herdr:" + hit.livePaneId)
        : (hit.liveSource === "hc" && hit.liveTargetId ? ("hc:" + hit.liveTargetId) : ""))
      : ""
    if (hit && termKey) {
      root.previewLoadedPath = ""
      root.previewFileText = ""
      root.previewFileStatus = ""
      root.previewFileTruncated = false
      if (root.livePaneLoadedId === termKey && root.livePaneText.length > 0 && !root.livePaneLoading) {
        return
      }
      root.paneReadGen += 1
      root.livePaneLoadedId = termKey
      root.livePaneText = ""
      root.livePaneLoading = true
      paneReadDebounce.restart()
      return
    }
    root.paneReadGen += 1
    root.livePaneLoadedId = ""
    root.livePaneText = ""
    root.livePaneLoading = false

    const isFile = Boolean(hit && info.proto === "file" && !Model.isImagePath(info.path))
    if (!isFile) {
      root.previewLoadedPath = ""
      root.previewFileText = ""
      root.previewFileStatus = ""
      root.previewFileTruncated = false
      return
    }

    const path = info.path
    if (!path) {
      root.previewLoadedPath = ""
      root.previewFileText = ""
      root.previewFileStatus = "unreadable"
      root.previewFileTruncated = false
      return
    }
    if (Model.isBinaryPath(path)) {
      root.previewLoadedPath = path
      root.previewFileText = ""
      root.previewFileStatus = "binary"
      root.previewFileTruncated = false
      return
    }
    if (path === root.previewLoadedPath && root.previewFileStatus === "ready") return

    root.previewLoadedPath = path
    root.previewFileText = ""
    root.previewFileStatus = "loading"
    root.previewFileTruncated = false
    previewDebounce.restart()
  }

  onCurrentHitChanged: scheduleFilePreview()

  function revealSelection() {
    const view = card.listView
    const count = root.displayRows.length
    if (count === 0 || root.selectedIndex < 0) return
    if (root.selectedIndex === 0) {
      view.contentY = view.originY
      return
    }
    view.positionViewAtIndex(root.selectedIndex, ListView.Contain)
    const row = root.displayRows[root.selectedIndex]
    const prev = root.displayRows[root.selectedIndex - 1]
    if (row && prev && row.section && row.section !== prev.section) {
      const headerLead = Math.max(Style.space(32), Style.font.bodySmall + Style.space(20))
      const minY = view.originY
      if (view.contentY > minY) {
        view.contentY = Math.max(minY, view.contentY - headerLead)
      }
    }
  }

  function restoreSelectionByTarget(targetKey) {
    if (!targetKey || root.displayRows.length === 0) {
      root.selectedIndex = root.displayRows.length > 0 ? 0 : -1
      root.cursorActive = root.displayRows.length > 0
      revealSelection()
      return
    }
    for (let i = 0; i < root.displayRows.length; i++) {
      if (root.displayRows[i].target === targetKey) {
        root.selectedIndex = i
        root.cursorActive = true
        revealSelection()
        return
      }
    }
    root.selectedIndex = 0
    root.cursorActive = true
    revealSelection()
  }

  function refreshLive() {
    if (liveProc.running) {
      root.liveRefreshQueued = true
      return
    }
    root.liveRefreshQueued = false
    liveProc.running = true
  }

  function sendQuery() {
    if (!root.opened) return
    if (root.activeKind === "live") {
      root.hasLoaded = root.liveReady
      root.serverError = false
      const rows = buildRows(root.rawHits)
      root.displayRows = rows
      root.selectedIndex = rows.length > 0 ? 0 : -1
      root.cursorActive = rows.length > 0
      card.pointerMoveGate.reset()
      revealSelection()
      scheduleFilePreview()
      return
    }
    if (!serverProc.running) {
      root.serverError = false
      serverProc.running = true
      return
    }
    const cleanQ = root.filterText.replace(/[\r\n\t]+/g, " ").trim()
    root.inFlightQuery = cleanQ
    root.pendingQueries += 1
    serverProc.write(root.activeKind + "\t40\t" + cleanQ + "\n")
  }

  function retryServer() {
    root.serverError = false
    root.hasLoaded = false
    root.pendingQueries = 0
    root.staleResponses = 0
    if (serverProc.running) serverProc.running = false
    serverProc.running = true
  }

  function handleResponse(line) {
    if (!line) return
    try {
      const data = JSON.parse(line)
      if (!data || typeof data !== "object") {
        if (root.staleResponses > 0) { root.staleResponses -= 1; return }
        if (root.pendingQueries > 0) root.pendingQueries -= 1
        root.pendingActivateAction = ""
        if (root.opened && !root.hasLoaded) root.serverError = true
        return
      }
      if (data.reloaded) {
        root.indexing = false
        root.silentRefresh = false
        root.awaitingReload = false
        if (root.opened && root.activeKind !== "live") root.sendQuery()
        return
      }
      // Drop any responses belonging to a previous open() session before touching live state.
      if (root.staleResponses > 0) {
        root.staleResponses -= 1
        return
      }
      if (root.pendingQueries > 0) root.pendingQueries -= 1
      if (!root.opened || root.activeKind === "live") return
      if (root.pendingQueries > 0) return
      if (String(data.query || "").trim() !== root.inFlightQuery) return

      root.hasLoaded = true
      root.serverError = false
      root.lastTotalDocs = Number(data.total_docs) || 0
      const list = Array.isArray(data.hits) ? data.hits : []
      root.rawHits = list
      const rows = buildRows(list)
      root.displayRows = rows
      if (root.restoreTarget) {
        const key = root.restoreTarget
        root.restoreTarget = ""
        restoreSelectionByTarget(key)
      } else {
        root.selectedIndex = rows.length > 0 ? 0 : -1
        root.cursorActive = rows.length > 0
        card.pointerMoveGate.reset()
        revealSelection()
      }
      scheduleFilePreview()
      if (root.pendingActivateAction && root.pendingQueries === 0) {
        const act = root.pendingActivateAction
        root.pendingActivateAction = ""
        if (root.currentHit) root.dispatchOpen(act, root.currentHit)
      }
    } catch (err) {
      console.warn("shawn.recall: malformed response:", err)
      if (root.staleResponses > 0) { root.staleResponses -= 1; return }
      if (root.pendingQueries > 0) root.pendingQueries -= 1
      root.pendingActivateAction = ""
      if (root.opened && !root.hasLoaded) root.serverError = true
    }
  }

  function open(payloadJson) {
    let initialKind = "all"
    try {
      const parsed = JSON.parse(payloadJson || "{}")
      if (parsed && typeof parsed.kind === "string" && parsed.kind.length > 0) initialKind = parsed.kind
    } catch (e) {}

    root.opened = true
    root.filterText = ""
    root.activeKind = initialKind
    root.selectedIndex = -1
    root.cursorActive = false
    root.userMovedSelection = false
    root.scopeMenuOpen = false
    root.actionsMenuOpen = false
    root.popoverScopeKind = initialKind
    root.popoverActionId = "activate"
    root.hasLoaded = false
    root.serverError = false
    root.inFlightQuery = ""
    root.pendingActivateAction = ""
    root.restoreTarget = ""
    root.rawHits = []
    root.displayRows = []
    root.liveReady = false
    root.liveItems = []
    root.liveBySession = ({})
    root.liveCounts = ({ waiting: 0, running: 0, done: 0, live: 0, total: 0 })
    root.paneReadGen += 1
    root.livePaneLoadedId = ""
    root.livePaneText = ""
    root.livePaneLoading = false
    card.pointerMoveGate.reset()

    const alreadyRunning = serverProc.running
    if (!alreadyRunning) serverProc.running = true
    root.refreshLive()

    Qt.callLater(function() {
      if (!root.opened) return
      card.searchInput.forceActiveFocus()
      // Avoid cold-start double query: if serverProc just started, onStarted triggers sendQuery().
      if (alreadyRunning || root.activeKind === "live") {
        root.sendQuery()
      }
      const now = Date.now()
      if (!root.indexing && !reindexProc.running && (now - root.lastAutoReindexMs) > 30000) {
        root.lastAutoReindexMs = now
        root.triggerReindex(false, true)
      }
    })
  }

  function close() {
    previewDebounce.stop()
    paneReadDebounce.stop()
    if (filePreviewProc.running) filePreviewProc.running = false
    if (paneReadProc.running) paneReadProc.running = false
    root.paneReadGen += 1
    root.livePaneLoading = false
    root.dismissPopovers()
    root.staleResponses += root.pendingQueries
    root.pendingQueries = 0
    root.pendingActivateAction = ""
    root.opened = false
  }

  function toggle() {
    if (root.opened) root.close()
    else root.open("{}")
  }

  function setFilter(next) {
    if (root.activeKind === "all") {
      const m = Model.matchInlinePrefix(next, root.agentRegistry)
      if (m) {
        root.dismissPopovers()
        root.activeKind = m.kind
        root.filterText = m.rest
        if (card.searchInput.text !== m.rest) card.searchInput.text = m.rest
        root.pendingActivateAction = ""
        root.userMovedSelection = false
        card.pointerMoveGate.reset()
        root.sendQuery()
        return
      }
    }
    if (root.filterText === next) return
    root.dismissPopovers()
    root.filterText = next
    root.pendingActivateAction = ""
    root.userMovedSelection = false
    card.pointerMoveGate.reset()
    root.sendQuery()
  }

  function setKind(nextKind) {
    root.dismissPopovers()
    if (root.activeKind === nextKind) return
    root.activeKind = nextKind
    root.pendingActivateAction = ""
    root.userMovedSelection = false
    card.pointerMoveGate.reset()
    root.sendQuery()
  }

  function cycleScope(delta) {
    const scopes = primaryScopesList()
    const idx = scopes.indexOf(root.activeKind)
    const base = idx >= 0 ? idx : 0
    const next = (base + delta + scopes.length) % scopes.length
    root.setKind(scopes[next])
  }

  function moveSelection(delta) {
    const count = root.displayRows.length
    if (count === 0) return
    card.pointerMoveGate.reset()
    root.cursorActive = true
    root.userMovedSelection = true
    if (delta === -1 && root.selectedIndex <= 0) root.selectedIndex = count - 1
    else if (delta === 1 && root.selectedIndex >= count - 1) root.selectedIndex = 0
    else root.selectedIndex = Math.max(0, Math.min(count - 1, root.selectedIndex + delta))
    revealSelection()
  }

  function selectAbsolute(index) {
    const count = root.displayRows.length
    if (count === 0) return
    card.pointerMoveGate.reset()
    root.cursorActive = true
    root.userMovedSelection = true
    root.selectedIndex = Math.max(0, Math.min(index, count - 1))
    revealSelection()
  }

  function selectFromPointer(index, item, mouse) {
    if (root.scopeMenuOpen || root.actionsMenuOpen) return
    if (!card.pointerMoveGate.moved(item, mouse)) return
    root.cursorActive = true
    root.userMovedSelection = true
    root.selectedIndex = index
  }

  function selectFromClick(index) {
    root.cursorActive = true
    root.userMovedSelection = true
    root.selectedIndex = index
  }

  function scrollPreview(deltaPx) {
    const flick = card.previewFlickable
    const maxY = Math.max(0, flick.contentHeight - flick.height)
    flick.contentY = Math.max(0, Math.min(maxY, flick.contentY + deltaPx))
  }

  function movePopover(delta) {
    if (root.scopeMenuOpen) {
      const list = root.scopeMenuItems
      if (list.length === 0) return
      const cur = findScopeIndex(root.popoverScopeKind)
      const base = cur >= 0 ? cur : 0
      const next = (base + delta + list.length) % list.length
      root.popoverScopeKind = String(list[next].kind)
    } else if (root.actionsMenuOpen) {
      const list = root.actionMenuItems
      if (list.length === 0) return
      const cur = findActionIndex(root.popoverActionId)
      const base = cur >= 0 ? cur : 0
      const next = (base + delta + list.length) % list.length
      root.popoverActionId = String(list[next].id)
    }
  }

  function handleKey(event) {
    // Always yield to active IME preedit composition before intercepting navigation or popovers.
    const composing = card.searchInput.preeditText && card.searchInput.preeditText.length > 0
    if (composing && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter
        || event.key === Qt.Key_Escape || event.key === Qt.Key_Backspace
        || event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab
        || event.key === Qt.Key_Up || event.key === Qt.Key_Down
        || event.key === Qt.Key_Left || event.key === Qt.Key_Right
        || event.key === Qt.Key_Home || event.key === Qt.Key_End
        || event.key === Qt.Key_PageUp || event.key === Qt.Key_PageDown)) {
      return false
    }

    const mods = event.modifiers & ~Qt.KeypadModifier

    if (root.scopeMenuOpen || root.actionsMenuOpen) {
      if (event.key === Qt.Key_Escape) { root.dismissPopovers(); return true }
      if (mods === Qt.ControlModifier && event.key === Qt.Key_P) { root.toggleScopeMenu(); return true }
      if (mods === Qt.ControlModifier && event.key === Qt.Key_K) { root.toggleActionsMenu(); return true }
      if (root.scopeMenuOpen && mods === Qt.ControlModifier) {
        if (event.key === Qt.Key_1) { root.setKind("all"); return true }
        if (event.key === Qt.Key_2) { root.setKind("live"); return true }
        if (event.key === Qt.Key_3) { root.setKind("agent"); return true }
        if (event.key === Qt.Key_4) { root.setKind("file"); return true }
        if (event.key === Qt.Key_5) { root.setKind("clip"); return true }
      }
      if (root.actionsMenuOpen) {
        if (mods === Qt.ShiftModifier && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)) {
          root.dismissPopovers(); root.copyHit(root.currentHit); return true
        }
        if (mods === Qt.ControlModifier && event.key === Qt.Key_O) {
          root.dismissPopovers(); if (root.currentHit) root.openTerminalIn(root.currentHit); return true
        }
        if (mods === Qt.ControlModifier && event.key === Qt.Key_F) {
          root.dismissPopovers(); if (root.currentHit && (root.currentIsDir || root.currentIsFile)) root.openFilesIn(root.currentHit); return true
        }
        if (mods === (Qt.ControlModifier | Qt.ShiftModifier) && event.key === Qt.Key_R) {
          root.dismissPopovers(); root.refreshLive(); root.triggerReindex(true, false); return true
        }
        if (mods === Qt.ControlModifier && event.key === Qt.Key_R) {
          root.dismissPopovers(); root.refreshLive(); root.triggerReindex(false, false); return true
        }
      }
      if (event.key === Qt.Key_Up) { root.movePopover(-1); return true }
      if (event.key === Qt.Key_Down) { root.movePopover(1); return true }
      if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
        if (root.scopeMenuOpen) root.selectScopeByKind(root.popoverScopeKind)
        else root.executeActionById(root.popoverActionId)
        return true
      }
      return true
    }

    if (event.key === Qt.Key_Escape) {
      if (root.filterText) root.setFilter("")
      else if (root.activeKind !== "all") root.setKind("all")
      else root.close()
      return true
    }
    if (event.key === Qt.Key_Backspace && !root.filterText && root.activeKind !== "all") {
      root.setKind("all")
      return true
    }
    if (event.key === Qt.Key_Backtab || (event.key === Qt.Key_Tab && (mods & Qt.ShiftModifier))) {
      root.cycleScope(-1)
      return true
    }
    if (event.key === Qt.Key_Tab) {
      if (root.acceptTabSuggestion()) return true
      root.cycleScope(1)
      return true
    }
    if (mods === Qt.ControlModifier && event.key === Qt.Key_1) { root.setKind("all"); return true }
    if (mods === Qt.ControlModifier && event.key === Qt.Key_2) { root.setKind("live"); return true }
    if (mods === Qt.ControlModifier && event.key === Qt.Key_3) { root.setKind("agent"); return true }
    if (mods === Qt.ControlModifier && event.key === Qt.Key_4) { root.setKind("file"); return true }
    if (mods === Qt.ControlModifier && event.key === Qt.Key_5) { root.setKind("clip"); return true }
    if (mods === Qt.ControlModifier && event.key === Qt.Key_P) { root.toggleScopeMenu(); return true }
    if (mods === Qt.ControlModifier && event.key === Qt.Key_K) { root.toggleActionsMenu(); return true }
    if (mods === (Qt.ControlModifier | Qt.ShiftModifier) && event.key === Qt.Key_R) {
      root.refreshLive(); root.triggerReindex(true, false); return true
    }
    if (mods === Qt.ControlModifier && event.key === Qt.Key_R) {
      root.refreshLive(); root.triggerReindex(false, false); return true
    }
    if (mods === Qt.ControlModifier && event.key === Qt.Key_C) { root.copyHit(root.currentHit); return true }
    if (mods === Qt.ControlModifier && event.key === Qt.Key_O) {
      if (root.currentHit) root.openTerminalIn(root.currentHit); return true
    }
    if (mods === Qt.ControlModifier && event.key === Qt.Key_F) {
      if (root.currentHit && (root.currentIsDir || root.currentIsFile || root.currentIsImage)) root.openFilesIn(root.currentHit); return true
    }
    if ((mods & Qt.AltModifier) && (event.key === Qt.Key_Down || event.key === Qt.Key_Up)) {
      root.scrollPreview(event.key === Qt.Key_Down ? Style.space(120) : -Style.space(120))
      return true
    }
    if (Util.editsFilter(event, root.filterText)) {
      root.setFilter(Util.editedFilter(event, root.filterText))
      return true
    }
    if (event.key === Qt.Key_Up) { root.moveSelection(-1); return true }
    if (event.key === Qt.Key_Down) { root.moveSelection(1); return true }
    if (event.key === Qt.Key_PageUp) { root.moveSelection(-6); return true }
    if (event.key === Qt.Key_PageDown) { root.moveSelection(6); return true }
    if (event.key === Qt.Key_Home) { root.selectAbsolute(0); return true }
    if (event.key === Qt.Key_End) { root.selectAbsolute(root.displayRows.length - 1); return true }
    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
      const action = (mods === Qt.ShiftModifier) ? "copy" : "activate"
      if (root.pendingQueries > 0) {
        root.pendingActivateAction = action
        return true
      }
      if (root.currentHit) root.dispatchOpen(action, root.currentHit)
      return true
    }
    return false
  }

  function dispatchOpen(action, hit) {
    if (!hit) return
    const info = Model.targetOf(hit)
    const payload = String(hit.snippet || "")
    root.close()
    if (action === "activate" && hit.liveAction && hit.liveTargetId) {
      Util.execArgv([root.openBin, hit.liveAction, info.proto, hit.liveTargetId, info.cwd, info.path, payload])
      return
    }
    Util.execArgv([root.openBin, action, info.proto, info.id, info.cwd, info.path, payload])
  }

  function copyHit(hit) { dispatchOpen("copy", hit) }
  function openTerminalIn(hit) { dispatchOpen("terminal", hit) }
  function openFilesIn(hit) { dispatchOpen("files", hit) }
  function activateHit(hit) { dispatchOpen("activate", hit) }

  function triggerReindex(full, silent) {
    if (reindexProc.running || root.awaitingReload) return
    root.silentRefresh = Boolean(silent)
    if (!root.silentRefresh) root.indexing = true
    root.awaitingReload = false
    root.restoreTarget = root.currentHit ? root.currentHit.target : ""
    reindexProc.command = full
      ? [root.recallBin, "index", "--full", "--json"]
      : [root.recallBin, "index", "--json"]
    reindexProc.running = true
  }

  Process {
    id: liveProc
    command: [root.liveBin]
    onExited: {
      if (root.liveRefreshQueued && root.opened) {
        root.liveRefreshQueued = false
        liveProc.running = true
      }
    }
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        try {
          const data = JSON.parse(String(text || ""))
          const items = Array.isArray(data.items) ? data.items : []
          const bySess = {}
          for (let i = 0; i < items.length; i++) {
            const sid = String(items[i].session_id || "")
            if (sid && !bySess[sid]) bySess[sid] = items[i]
          }
          const wasReady = root.liveReady
          root.liveReady = true
          root.liveItems = items
          root.liveBySession = bySess
          root.liveCounts = data.counts || { waiting: 0, running: 0, done: 0, live: 0, total: items.length }
          if (Array.isArray(data.agents) && data.agents.length > 0) {
            root.agentRegistry = data.agents
            root.agentById = Model.buildAgentMap(data.agents)
          }
          if (root.opened) {
            const keep = root.currentHit ? root.currentHit.target : ""
            root.displayRows = root.buildRows(root.rawHits)
            if (root.activeKind === "live") root.hasLoaded = true
            // Deterministic first-open selection: if user hasn't moved cursor yet, land on row 0
            // even when Live pins arrive after the initial history response.
            if (!wasReady && !root.userMovedSelection) {
              root.selectedIndex = root.displayRows.length > 0 ? 0 : -1
              root.cursorActive = root.displayRows.length > 0
              root.revealSelection()
            } else {
              root.restoreSelectionByTarget(keep)
            }
            root.scheduleFilePreview()
          }
        } catch (err) {
          root.liveReady = true
          if (root.opened && root.activeKind === "live") root.hasLoaded = true
          console.warn("shawn.recall: live refresh failed:", err)
        }
      }
    }
  }

  Timer {
    id: paneReadDebounce
    interval: 35
    repeat: false
    onTriggered: {
      if (!root.opened || !root.livePaneLoadedId) return
      const key = root.livePaneLoadedId
      const gen = root.paneReadGen
      if (paneReadProc.running) paneReadProc.running = false
      paneReadProc.requestedPane = key
      paneReadProc.requestedGen = gen
      if (key.indexOf("herdr:") === 0) {
        paneReadProc.command = [root.liveBin, "--read-pane", key.substring(6)]
      } else if (key.indexOf("hc:") === 0) {
        paneReadProc.command = [root.liveBin, "--read-hc", key.substring(3)]
      } else {
        root.livePaneLoading = false
        return
      }
      paneReadProc.running = true
    }
  }

  Process {
    id: paneReadProc
    property string requestedPane: ""
    property int requestedGen: 0
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        if (paneReadProc.requestedGen !== root.paneReadGen || paneReadProc.requestedPane !== root.livePaneLoadedId) return
        root.livePaneText = String(text || "").trim()
        root.livePaneLoading = false
      }
    }
    onExited: {
      if (paneReadProc.requestedGen === root.paneReadGen) {
        root.livePaneLoading = false
      }
    }
  }

  Timer {
    id: previewDebounce
    interval: 40
    repeat: false
    onTriggered: {
      if (!root.opened || !root.currentIsFile || !root.previewLoadedPath) return
      filePreviewProc.requestedPath = root.previewLoadedPath
      filePreviewProc.command = ["head", "-c", "8193", "--", root.previewLoadedPath]
      filePreviewProc.running = true
    }
  }

  Process {
    id: filePreviewProc
    property string requestedPath: ""
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        if (filePreviewProc.requestedPath !== root.previewLoadedPath) return
        const raw = String(text || "")
        if (raw.indexOf("\u0000") >= 0) {
          root.previewFileText = ""
          root.previewFileStatus = "binary"
          root.previewFileTruncated = false
          return
        }
        let byteLen = raw.length
        try { byteLen = unescape(encodeURIComponent(raw)).length } catch (e) { byteLen = raw.length * 2 }
        root.previewFileTruncated = byteLen > 8192
        const clipped = root.previewFileTruncated ? raw.slice(0, -1) : raw
        const normalized = clipped.replace(/\r\n/g, "\n")
        root.previewFileText = normalized
        root.previewFileStatus = normalized.length > 0 ? "ready" : "empty"
      }
    }
    onExited: function(code) {
      if (filePreviewProc.requestedPath !== root.previewLoadedPath) return
      if (code !== 0 && root.previewFileStatus === "loading") {
        root.previewFileText = ""
        root.previewFileStatus = "unreadable"
        root.previewFileTruncated = false
      }
    }
  }

  Process {
    id: serverProc
    command: [root.recallBin, "serve"]
    stdinEnabled: true
    onStarted: {
      root.serverError = false
      root.staleResponses = 0
      if (root.opened && root.activeKind !== "live") root.sendQuery()
    }
    onRunningChanged: {
      if (!running && root.opened && !root.hasLoaded && root.activeKind !== "live") {
        root.serverError = true
      }
    }
    onExited: function(code) {
      root.indexing = false
      root.silentRefresh = false
      root.awaitingReload = false
      root.pendingQueries = 0
      root.staleResponses = 0
      root.pendingActivateAction = ""
      if (root.opened && code !== 0 && root.activeKind !== "live") root.serverError = true
    }
    stdout: SplitParser {
      onRead: function(line) { root.handleResponse(line) }
    }
  }

  Process {
    id: reindexProc
    command: [root.recallBin, "index", "--json"]
    onRunningChanged: {
      if (!running && !root.awaitingReload) {
        root.indexing = false
        root.silentRefresh = false
      }
    }
    onExited: function(code) {
      if (code === 0 && serverProc.running) {
        root.awaitingReload = true
        root.restoreTarget = root.currentHit ? root.currentHit.target : ""
        serverProc.write("RELOAD\n")
      } else {
        const wasSilent = root.silentRefresh
        root.indexing = false
        root.silentRefresh = false
        root.awaitingReload = false
        if (code !== 0 && !wasSilent) {
          Util.notify("Recall", "Index refresh failed (exit " + code + ")", "low")
        }
      }
    }
  }

  OverlayWindow {
    id: overlay
    shown: root.opened
    WlrLayershell.namespace: "omarchy-recall"

    Rectangle {
      anchors.fill: parent
      color: Commons.Color.menu.scrim

      MouseArea {
        anchors.fill: parent
        onClicked: root.close()
      }
    }

    RecallCard {
      id: card
      controller: root
      strings: i18n
      width: Math.min(Style.space(900), Math.max(Style.space(560), overlay.width - Style.gapsOut * 4))
      height: Math.min(Style.space(590), Math.max(Style.space(420), overlay.height - Style.gapsOut * 4))
      anchors.centerIn: parent
    }
  }
}
