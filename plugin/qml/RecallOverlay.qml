import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "RecallModel.js" as Model

// State, process orchestration, preview fetching, and keyboard-first input routing.
Item {
  id: root

  property string omarchyPath: Quickshell.env("OMARCHY_PATH")
  readonly property string homeDir: Quickshell.env("HOME")
  readonly property string recallBin: Quickshell.env("RECALL_BIN") || (homeDir + "/.local/bin/omarchy-recall")
  readonly property string openBin: Quickshell.env("RECALL_OPEN_BIN") || (homeDir + "/.local/bin/omarchy-recall-open")
  readonly property string liveBin: Quickshell.env("RECALL_LIVE_BIN") || (homeDir + "/.local/bin/omarchy-recall-live")

  property bool opened: false
  property string filterText: ""
  property string activeKind: "all"
  property var hits: []
  property var displayRows: []
  property int selectedIndex: -1
  property bool userMovedSelection: false
  property int totalDocs: 0

  // Search server.
  property bool hasLoaded: false
  property bool searchingSlow: false
  property bool serverError: false
  property int pendingQueries: 0
  property int staleResponses: 0      // answers still due to a session that was closed
  property string inFlightQuery: ""
  property string pendingAction: ""   // Enter pressed before its results arrived

  // Re-indexing & transient footer status.
  property bool indexing: false       // user-requested, so shown
  property bool awaitingReload: false
  property bool announceReload: false
  property string statusToast: ""
  property double lastAutoReindexMs: 0
  property string restoreTarget: ""   // row to reselect after the reload

  // Live agents.
  property bool liveReady: false
  property bool liveRefreshQueued: false
  property var liveItems: []
  property var agents: Model.bootstrapAgents(omarchyPath + "/shell/plugins/agents/assets")
  readonly property var agentById: Model.agentsById(agents)
  readonly property bool liveWaiting: liveItems.some(l => l.status === "waiting")

  // Open menu ("scopes", "actions" or ""), live type-to-filter text, and highlighted item id.
  property string menu: ""
  property string menuFilter: ""
  property string menuItemId: ""
  property bool shortcutsOpen: false
  readonly property var scopeItems: Model.scopeMenuItems(agents).map(
    item => Object.assign({}, item, { label: nameOf(item.id) }))
  readonly property var actionItems: actionsFor(currentHit)
  readonly property var rawMenuItems: menu === "scopes" ? scopeItems : menu === "actions" ? actionItems : []
  readonly property var menuItems: Model.filterMenuItems(rawMenuItems, menuFilter)

  // Contents of the selected file, directory, session, clipboard entry, or live terminal.
  property string previewKey: ""
  property var previewCommand: []
  property string previewText: ""
  property string previewStatus: ""   // "", loading, ready, binary, empty, directory, or unreadable
  property bool previewTruncated: false
  property var fullText: null         // { messages, matched }: a session message or clip re-read in full
  property int previewMatchIndex: 0

  readonly property var currentHit: displayRows[selectedIndex] ?? null
  readonly property bool currentIsImage: Model.isImage(currentHit)
  readonly property bool currentIsDir: currentHit?.proto === "dir"
  readonly property var previewMessages: fullText?.messages ?? [{ role: "", text: currentHit?.snippet ?? "" }]
  readonly property int previewMatched: fullText?.matched ?? 0
  readonly property bool previewIsDirList: currentIsDir && previewStatus === "ready"
  readonly property bool previewIsCode: (previewStatus === "ready" && !currentIsDir) || Model.isUrl(currentHit) || Model.isCommand(currentHit)
  readonly property string previewBody: previewStatus === "ready" ? previewText : (previewMessages[previewMatched]?.text ?? "")
  // Shown in place of a body: i18n key under "preview.", or "".
  readonly property string previewNotice: (currentIsDir && previewStatus !== "ready")
    ? (previewStatus || "directory")
    : previewStatus === "ready" ? "" : previewStatus
  readonly property var previewMatchOffsets: filterText.trim() && !currentIsImage && !previewIsDirList
    ? Model.matchOffsets(previewBody, filterText, 200) : []
  readonly property int previewMatchCount: previewMatchOffsets.length
  readonly property string tabSuggestion: Model.tabSuggestion(filterText, activeKind, agents)
  readonly property var cycleScopes: Model.SCOPES.filter(s => s !== "live" || liveItems.length > 0)
  readonly property string nextScope: cycleScopes[(Math.max(0, cycleScopes.indexOf(activeKind)) + 1) % cycleScopes.length]

  Commons.Translations { id: i18n; directory: Qt.resolvedUrl("../i18n") }

  Connections {
    target: Commons.I18n
    function onStringsChanged() { if (root.opened) root.showRows(root.currentHit?.target) }
  }

  onMenuItemsChanged: {
    if (!menuItems.length) menuItemId = ""
    else if (!menuItems.some(i => i.id === menuItemId)) menuItemId = menuItems[0].id
  }
  onMenuFilterChanged: {
    if (menuItems.length) menuItemId = menuItems[0].id
    else menuItemId = ""
  }
  onCurrentHitChanged: {
    previewMatchIndex = 0
    loadPreview()
  }
  onFilterTextChanged: previewMatchIndex = 0
  onPreviewBodyChanged: previewMatchIndex = 0

  // Avoid flashing "Searching…" during sub-millisecond cold opens.
  Timer {
    id: slowSearchTimer
    interval: 120
    onTriggered: if (root.opened && !root.hasLoaded && !root.serverError) root.searchingSlow = true
  }

  Timer {
    id: toastTimer
    interval: 2600
    onTriggered: root.statusToast = ""
  }

  function showToast(msg) {
    statusToast = msg
    if (msg) toastTimer.restart()
    else toastTimer.stop()
  }

  // ---- Display text -------------------------------------------------------

  function nameOf(kind) {
    return agentById[kind]?.name ?? i18n.t("scope." + kind, kind.charAt(0).toUpperCase() + kind.slice(1))
  }

  function agentIconUrl(kind, onLight) {
    const agent = agentById[kind]
    const path = agent ? (onLight ? agent.svg_light : agent.svg_dark) : ""
    return path ? Util.fileUrl(path) : ""
  }

  function rowGlyph(hit) { return Model.rowGlyph(hit) }
  function shortPath(path) { return Model.shortPath(path, homeDir) }
  function formatChars(count) { return i18n.tn("preview.chars", count).arg(Commons.I18n.formatNumber(count)) }

  function formatAge(ts, suffix) {
    const age = Math.floor(Date.now() / 1000) - ts
    if (ts <= 0 || age < 0) return ""
    if (age < 60) return i18n.t("age.now" + suffix)
    const [unit, seconds] = age < 3600 ? ["minutes", 60] : age < 86400 ? ["hours", 3600]
      : age < 2592000 ? ["days", 86400] : ["months", 2592000]
    return i18n.t("age." + unit + suffix).arg(Commons.I18n.formatNumber(Math.floor(age / seconds)))
  }

  function previewTitle(hit) {
    if (!hit) return ""
    if (hit.liveOnly || hit.kind === "file") return hit.title
    if (hit.kind === "clip") return Model.isUrl(hit) ? Model.urlHost(hit.snippet) : i18n.t("scope.clip")
    return [nameOf(hit.kind), Model.basename(hit.cwd)].filter(Boolean).join(" · ")
  }

  function previewMeta(hit) {
    if (!hit) return ""
    if (hit.liveOnly) return hit.subtitle
    if (hit.proto === "dir") {
      const items = previewIsDirList
        ? i18n.tn("preview.items", Model.parseDirEntries(previewText, 60).total)
            .arg(Commons.I18n.formatNumber(Model.parseDirEntries(previewText, 60).total))
        : ""
      return [shortPath(hit.path), items].filter(Boolean).join(" · ")
    }
    if (hit.kind === "file") {
      const lang = Model.fileLanguage(hit.path)
      return [shortPath(hit.path), lang, formatAge(hit.ts_sec, "Long")].filter(Boolean).join(" · ")
    }
    const detail = hit.kind === "clip" ? formatChars(Model.clipLength(hit)) : shortPath(hit.cwd)
    return [detail, formatAge(hit.ts_sec, "Long")].filter(Boolean).join(" · ")
  }

  // ---- Actions ------------------------------------------------------------

  function primaryAction(hit) {
    if (hit?.liveStatus) return { glyph: "󰏌", label: i18n.t(hit.liveStatus === "waiting" ? "action.respond" : "action.jump") }
    if (hit?.proto === "dir") return { glyph: "󰆍", label: i18n.t("action.terminalShort") }
    if (hit?.proto === "clip" && !Model.isUrl(hit)) return { glyph: "󰆏", label: i18n.t("action.copy") }
    const name = Model.isUrl(hit) ? "openLink" : Model.isAgent(hit?.proto) ? "resume" : "open"
    return { glyph: "󰏌", label: i18n.t("action." + name) }
  }

  function canRunAction(action, hit) {
    if (action === "reindex" || action === "fullReindex") return true
    if (!hit) return false
    if (action === "files") return hit.kind === "file"
    if (action === "terminal") return !!hit.cwd && hit.proto !== "dir" && (hit.liveMachine || "local") === "local"
    if (action === "copy") return !hit.liveOnly || !!(previewText || hit.snippet)
    return true
  }

  function actionsFor(hit) {
    const isPath = hit?.kind === "file"
    const items = []
    const add = (id, glyph, label, shortcut) => items.push({ id: id, glyph: glyph, label: label, shortcut: shortcut })
    if (hit) {
      const primary = primaryAction(hit)
      add("activate", primary.glyph, primary.label, "↵")
      if (!hit.liveOnly && (hit.proto !== "clip" || Model.isUrl(hit)))
        add("copy", "󰆏", i18n.t(isPath ? "action.copyPath" : hit.proto === "clip" ? "action.copy" : "action.copyMessage"), "⇧↵")
      else if (hit.liveOnly && (previewText || hit.snippet))
        add("copy", "󰆏", i18n.t("action.copyOutput"), "⇧↵")
      if (canRunAction("terminal", hit))
        add("terminal", "󰆍", i18n.t("action.terminal"), "⌃O")
      if (isPath) add("files", "󰉋", i18n.t("action.files"), "⌃F")
    }
    add("reindex", "󰑓", i18n.t("action.reindex"), "⌃R")
    items[items.length - 1].startsGroup = items.length > 1
    add("fullReindex", "󰑓", i18n.t("action.fullReindex"), "⌃⇧R")
    return items
  }

  function run(action) {
    closeMenu()
    if (action === "reindex" || action === "fullReindex") {
      refreshLive()
      reindex(action === "fullReindex", true)
      return
    }
    const hit = currentHit
    if (!canRunAction(action, hit)) return
    close()
    const jump = action === "activate" && hit.liveAction && hit.liveTargetId
    const copyLive = action === "copy" && hit.liveOnly
    Util.execArgv([
      openBin,
      jump ? hit.liveAction : action,
      hit.proto,
      jump ? hit.liveTargetId : hit.session_id,
      hit.cwd,
      copyLive ? "" : hit.path,
      copyLive ? (previewText || hit.snippet) : hit.snippet
    ])
  }

  function closeMenu() {
    menu = ""
    menuFilter = ""
  }

  function toggleMenu(name) {
    shortcutsOpen = false
    if (menu === name) {
      closeMenu()
      return
    }
    menuFilter = ""
    menu = name
    if (name === "scopes") {
      menuItemId = menuItems.some(i => i.id === activeKind) ? activeKind : (menuItems[0]?.id ?? "")
    } else {
      menuItemId = menuItems[0]?.id ?? ""
    }
  }

  function toggleShortcuts() {
    closeMenu()
    shortcutsOpen = !shortcutsOpen
  }

  function moveMenu(delta) {
    const count = menuItems.length
    if (!count) return
    const cur = menuItems.findIndex(i => i.id === menuItemId)
    const next = cur < 0 ? (delta < 0 ? count - 1 : 0) : (cur + delta + count) % count
    menuItemId = menuItems[next].id
  }

  function moveMenuClamped(delta) {
    const count = menuItems.length
    if (!count) return
    const cur = Math.max(0, menuItems.findIndex(i => i.id === menuItemId))
    menuItemId = menuItems[Math.max(0, Math.min(count - 1, cur + delta))].id
  }

  function selectMenuIndex(index) {
    const count = menuItems.length
    if (!count) return
    menuItemId = menuItems[Math.max(0, Math.min(count - 1, index))].id
  }

  function chooseMenuItem(id) {
    if (!id) return
    if (menu === "scopes") setKind(id)
    else run(id)
  }

  function stepPreviewMatch(delta) {
    if (previewMatchCount <= 1) return
    previewMatchIndex = (previewMatchIndex + delta + previewMatchCount) % previewMatchCount
  }

  // ---- Rows and selection -------------------------------------------------

  function pageSize() {
    return Math.max(1, Math.floor(card.listView.height / Math.max(1, card.rowHeight)) - 1)
  }

  // Rebuilds the list, keeping the row with this target selected, or else the first.
  function showRows(target) {
    displayRows = Model.buildRows({
      activeKind: activeKind, filterText: filterText, hits: hits, liveItems: liveItems,
      agentById: agentById, nameOf: nameOf, formatChars: formatChars, t: key => i18n.t(key)
    })
    const kept = target ? displayRows.findIndex(row => row.target === target) : 0
    selectedIndex = displayRows.length ? Math.max(0, kept) : -1
    revealSelection()
  }

  function revealSelection() {
    const view = card.listView
    if (selectedIndex <= 0) {
      view.contentY = view.originY
      return
    }
    view.positionViewAtIndex(selectedIndex, ListView.Contain)
    // Bring a group's header into view along with its first row.
    if (displayRows[selectedIndex].section !== displayRows[selectedIndex - 1].section) {
      const header = Math.max(Style.space(30), Style.font.bodySmall + Style.space(18))
      view.contentY = Math.max(view.originY, view.contentY - header)
    }
  }

  function select(index) {
    userMovedSelection = true
    selectedIndex = Math.max(0, Math.min(index, displayRows.length - 1))
  }

  function moveSelection(index) {
    if (!displayRows.length) return
    card.pointerMoveGate.reset()
    select(index)
    revealSelection()
  }

  function stepSelection(delta) {
    const count = displayRows.length
    if (!count) return
    moveSelection((selectedIndex + delta + count) % count)
  }

  function jumpSection(delta) {
    const target = Model.nextSectionIndex(displayRows, selectedIndex, delta)
    if (target >= 0) moveSelection(target)
  }

  // ---- Searching ----------------------------------------------------------

  function search(kind, text) {
    closeMenu()
    shortcutsOpen = false
    activeKind = kind
    filterText = text
    if (card.searchInput.text !== text) {
      card.searchInput.text = text
      card.searchInput.cursorPosition = text.length
    }
    pendingAction = ""
    userMovedSelection = false
    card.pointerMoveGate.reset()
    sendQuery()
  }

  function setFilter(text) {
    const scoped = activeKind === "all" ? Model.matchInlinePrefix(text, agents) : null
    if (scoped) search(scoped.kind, scoped.rest)
    else if (text !== filterText) search(activeKind, text)
  }

  function setKind(kind) {
    closeMenu()
    if (kind !== activeKind) search(kind, filterText)
  }

  function acceptTabSuggestion() {
    if (tabSuggestion) search(tabSuggestion, "")
    else setKind(nextScope)
  }

  function sendQuery() {
    if (!opened) return
    if (activeKind === "live") {
      hasLoaded = liveReady
      searchingSlow = false
      serverError = false
      showRows()
    } else if (!serverProc.running) {
      serverError = false
      serverProc.running = true   // onStarted sends the query
    } else {
      inFlightQuery = filterText.replace(/[\r\n\t]+/g, " ").trim()
      pendingQueries += 1
      serverProc.write(activeKind + "\t40\t" + inFlightQuery + "\n")
    }
  }

  function retryServer() {
    hasLoaded = false
    searchingSlow = false
    serverError = false
    slowSearchTimer.restart()
    serverProc.running = false
    serverProc.running = true
  }

  function handleResponse(line) {
    let data = null
    try { data = JSON.parse(line) } catch (err) { console.warn("shawn.recall: malformed response:", err) }
    if (data?.reloaded) {
      endReindex()
      if (activeKind !== "live") sendQuery()
      else if (announceReload) {
        announceReload = false
        showToast(i18n.t("status.refreshed").arg(Commons.I18n.formatNumber(totalDocs)))
      }
      return
    }
    if (staleResponses > 0) {
      staleResponses -= 1
      return
    }
    pendingQueries = Math.max(0, pendingQueries - 1)
    if (!data) {
      pendingAction = ""
      serverError = !hasLoaded
      return
    }
    // Only the answer to the latest query counts.
    if (!opened || activeKind === "live" || pendingQueries > 0 || data.query.trim() !== inFlightQuery) return

    hasLoaded = true
    searchingSlow = false
    slowSearchTimer.stop()
    serverError = false
    totalDocs = data.total_docs
    if (announceReload && !indexing && !awaitingReload) {
      announceReload = false
      showToast(i18n.t("status.refreshed").arg(Commons.I18n.formatNumber(totalDocs)))
    }
    hits = data.hits
    if (!restoreTarget) card.pointerMoveGate.reset()
    showRows(restoreTarget)
    restoreTarget = ""
    if (pendingAction) run(pendingAction)
    pendingAction = ""
  }

  function reindex(full, visible) {
    if (reindexProc.running || awaitingReload) return
    indexing = visible
    announceReload = visible
    reindexProc.command = [recallBin, "index", "--json"].concat(full ? ["--full"] : [])
    reindexProc.running = true
  }

  function endReindex() {
    indexing = false
    awaitingReload = false
  }

  function refreshLive() {
    liveRefreshQueued = liveProc.running
    liveProc.running = true
  }

  function showLive(data) {
    const first = !liveReady && !userMovedSelection
    liveReady = true
    if (data) {
      liveItems = data.items
      if (data.agents.length) agents = data.agents
    }
    if (activeKind === "live") {
      hasLoaded = true
      searchingSlow = false
      slowSearchTimer.stop()
    }
    // Until the user moves, stay on row 0 even as live rows arrive above the first results.
    if (opened) showRows(first ? "" : currentHit?.target)
  }

  // ---- Preview ------------------------------------------------------------

  function loadPreview() {
    const hit = currentHit
    let key = ""
    let command = []
    if (hit?.livePaneId) {
      key = "herdr:" + hit.livePaneId
      command = [liveBin, "--read-pane", hit.livePaneId]
    } else if (hit?.liveSource === "hc" && hit.liveTargetId) {
      key = "hc:" + hit.liveTargetId
      command = [liveBin, "--read-hc", hit.liveTargetId]
    } else if (hit?.proto === "dir" && hit.path) {
      key = "dir:" + hit.path
      command = ["sh", "-c", 'ls -1Ap --group-directories-first -- "$1" 2>/dev/null | head -n 81', "_", hit.path]
    } else if (hit?.proto === "file" && !Model.isImage(hit)) {
      key = hit.path
      command = ["head", "-c", "8193", "--", hit.path]
    } else if (hit?.kind === "clip" && Model.clipLength(hit) > hit.snippet.length) {
      key = "clip:" + hit.session_id
      command = [recallBin, "clip-get", hit.session_id]
    } else if (hit && Model.isAgent(hit.kind) && !hit.liveOnly && hit.path) {
      key = [hit.target, hit.ts_sec, hit.snippet].join("\n")
      command = [recallBin, "show", hit.proto, hit.path, hit.session_id, String(hit.ts_sec), hit.snippet]
    }
    if (key === previewKey) return
    previewProc.running = false
    previewKey = key
    previewCommand = command
    previewText = ""
    previewTruncated = false
    fullText = null
    const isBinary = command[0] === "head" && Model.isBinaryPath(key)
    const isSilentUpgrade = command[0] === recallBin || key.startsWith("dir:")
    previewStatus = isBinary ? "binary" : key && !isSilentUpgrade ? "loading" : ""
    if (key && !isBinary) previewDelay.restart()
    else previewDelay.stop()
  }

  function showPreview(output, failed) {
    if (previewKey.startsWith("dir:")) {
      previewText = output
      previewStatus = failed ? "directory" : "ready"
      return
    }
    if (previewCommand[0] === liveBin) {
      previewText = output.trim()
      previewStatus = previewText ? "ready" : ""   // falls back to the snippet
      return
    }
    if (previewCommand[0] === recallBin) {   // the snippet stays up until this arrives, or if it fails
      if (failed) return
      const limit = 65536
      const isClip = previewCommand[1] === "clip-get"
      const view = isClip ? { messages: [{ role: "", text: output.slice(0, limit) }], matched: 0, truncated: output.length > limit }
        : JSON.parse(output)
      previewTruncated = view.truncated
      fullText = view
      return
    }
    // One byte over the limit was requested, to tell whether there is more.
    let bytes = output.length * 2
    try { bytes = unescape(encodeURIComponent(output)).length } catch (e) {}
    previewTruncated = bytes > 8192
    previewText = (previewTruncated ? output.slice(0, -1) : output).replace(/\r\n/g, "\n")
    previewStatus = failed ? "unreadable" : output.includes("\0") ? "binary" : output ? "ready" : "empty"
  }

  Timer {
    id: previewDelay
    interval: 40
    onTriggered: {
      if (previewProc.running) {   // the previous one is still being stopped
        restart()
        return
      }
      previewProc.key = root.previewKey
      previewProc.command = root.previewCommand
      previewProc.running = true
    }
  }

  Process {
    id: previewProc
    property string key: ""
    stdout: StdioCollector { waitForEnd: true; id: previewOutput }
    onExited: function(code) { if (key === root.previewKey) root.showPreview(previewOutput.text, code !== 0) }
  }

  // ---- Lifecycle ----------------------------------------------------------

  function open(payloadJson) {
    let kind = "all"
    try { kind = JSON.parse(payloadJson || "{}").kind || "all" } catch (e) {}

    hits = []
    displayRows = []
    selectedIndex = -1
    liveItems = []
    liveReady = false
    hasLoaded = false
    searchingSlow = false
    serverError = false
    restoreTarget = ""
    shortcutsOpen = false
    statusToast = ""
    slowSearchTimer.restart()
    refreshLive()
    opened = true
    search(kind, "")

    Qt.callLater(function() {
      if (!root.opened) return
      card.searchInput.forceActiveFocus()
      if (Date.now() - root.lastAutoReindexMs > 30000) {
        root.lastAutoReindexMs = Date.now()
        root.reindex(false, false)
      }
    })
  }

  function close() {
    opened = false
    closeMenu()
    shortcutsOpen = false
    slowSearchTimer.stop()
    toastTimer.stop()
    previewDelay.stop()
    previewProc.key = ""
    previewProc.running = false
    staleResponses += pendingQueries
    pendingQueries = 0
    pendingAction = ""
  }

  function toggle() {
    if (opened) close()
    else open("{}")
  }

  // ---- Keyboard -----------------------------------------------------------

  function handleKey(event) {
    const key = event.key
    const mods = event.modifiers & ~Qt.KeypadModifier
    const isEnter = key === Qt.Key_Return || key === Qt.Key_Enter
    // An input method that is composing owns the keys that edit, move or confirm.
    if (card.searchInput.preeditText && (isEnter || [Qt.Key_Escape, Qt.Key_Backspace, Qt.Key_Tab, Qt.Key_Backtab,
        Qt.Key_Up, Qt.Key_Down, Qt.Key_Left, Qt.Key_Right, Qt.Key_Home, Qt.Key_End, Qt.Key_PageUp,
        Qt.Key_PageDown].includes(key))) return false

    // Keyboard shortcuts sheet toggle (Ctrl+/ or Ctrl+? or F1).
    if (key === Qt.Key_F1 || ((mods === Qt.ControlModifier || mods === (Qt.ControlModifier | Qt.ShiftModifier))
        && (key === Qt.Key_Slash || key === Qt.Key_Question))) {
      toggleShortcuts()
      return true
    }
    if (shortcutsOpen) {
      if (key === Qt.Key_Escape) shortcutsOpen = false
      return true
    }

    if (handleShortcut(key, mods, isEnter)) return true

    // Type-to-filter & full keyboard navigation while Scope Picker or Actions menu is open.
    if (menu) {
      if (key === Qt.Key_Escape) {
        if (menuFilter) menuFilter = ""
        else closeMenu()
      } else if (key === Qt.Key_Up || (mods === Qt.AltModifier && key === Qt.Key_P)
          || key === Qt.Key_Backtab || (key === Qt.Key_Tab && (mods & Qt.ShiftModifier))) {
        moveMenu(-1)
      } else if (key === Qt.Key_Down || (mods === Qt.AltModifier && key === Qt.Key_N) || key === Qt.Key_Tab) {
        moveMenu(1)
      } else if (key === Qt.Key_PageUp) {
        moveMenuClamped(-5)
      } else if (key === Qt.Key_PageDown) {
        moveMenuClamped(5)
      } else if (key === Qt.Key_Home) {
        selectMenuIndex(0)
      } else if (key === Qt.Key_End) {
        selectMenuIndex(menuItems.length - 1)
      } else if (isEnter) {
        if (menuItems.length && menuItemId) chooseMenuItem(menuItemId)
      } else if (mods === Qt.ControlModifier && key === Qt.Key_U) {
        menuFilter = ""
      } else if (mods === Qt.ControlModifier && (key === Qt.Key_W || key === Qt.Key_Backspace)) {
        menuFilter = Model.deleteWordBackward(menuFilter).text
      } else if (key === Qt.Key_Backspace) {
        menuFilter = menuFilter.slice(0, -1)
      } else if (!(mods & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))
          && event.text && event.text.length === 1
          && event.text.charCodeAt(0) >= 32 && event.text.charCodeAt(0) !== 127) {
        menuFilter = menuFilter + event.text
      }
      return true
    }

    // ---- Main overlay navigation & search editing -------------------------
    if (key === Qt.Key_Escape) {
      if (filterText) setFilter("")
      else if (activeKind !== "all") setKind("all")
      else close()
    } else if (key === Qt.Key_Backspace && mods === Qt.NoModifier
        && activeKind !== "all"
        && (!filterText || (card.searchInput.cursorPosition === 0 && !card.searchInput.selectedText))) {
      setKind("all")
    } else if (mods === Qt.ControlModifier && (key === Qt.Key_W || key === Qt.Key_Backspace)) {
      if (!filterText && activeKind !== "all") {
        setKind("all")
      } else if (filterText) {
        if (card.searchInput.selectedText) {
          const start = card.searchInput.selectionStart
          const end = card.searchInput.selectionEnd
          setFilter(filterText.slice(0, start) + filterText.slice(end))
          card.searchInput.cursorPosition = start
        } else {
          const res = Model.deleteWordBackward(filterText, card.searchInput.cursorPosition)
          setFilter(res.text)
          card.searchInput.cursorPosition = res.cursor
        }
      }
    } else if (mods === Qt.ControlModifier && key === Qt.Key_U) {
      if (filterText) setFilter("")
      else if (activeKind !== "all") setKind("all")
    } else if (key === Qt.Key_Backtab || (key === Qt.Key_Tab && (mods & Qt.ShiftModifier))) {
      const scopes = cycleScopes
      setKind(scopes[(Math.max(0, scopes.indexOf(activeKind)) + scopes.length - 1) % scopes.length])
    } else if (key === Qt.Key_Tab) {
      acceptTabSuggestion()
    } else if (mods === Qt.ControlModifier && key === Qt.Key_Up) {
      jumpSection(-1)
    } else if (mods === Qt.ControlModifier && key === Qt.Key_Down) {
      jumpSection(1)
    } else if (mods === Qt.AltModifier && (key === Qt.Key_Down || key === Qt.Key_J)) {
      card.scrollPreview(Style.space(120))
    } else if (mods === Qt.AltModifier && (key === Qt.Key_Up || key === Qt.Key_K)) {
      card.scrollPreview(-Style.space(120))
    } else if (mods === Qt.AltModifier && (key === Qt.Key_PageDown || key === Qt.Key_D)) {
      card.scrollPreviewPage(1)
    } else if (mods === Qt.AltModifier && (key === Qt.Key_PageUp || key === Qt.Key_U)) {
      card.scrollPreviewPage(-1)
    } else if (mods === Qt.AltModifier && key === Qt.Key_Home) {
      card.scrollPreviewEdge(false)
    } else if (mods === Qt.AltModifier && key === Qt.Key_End) {
      card.scrollPreviewEdge(true)
    } else if (mods === Qt.AltModifier && key >= Qt.Key_1 && key <= Qt.Key_9) {
      const idx = key - Qt.Key_1
      if (idx < displayRows.length) moveSelection(idx)
    } else if (key === Qt.Key_Up || (mods === Qt.AltModifier && key === Qt.Key_P)) {
      stepSelection(-1)
    } else if (key === Qt.Key_Down || (mods === Qt.AltModifier && key === Qt.Key_N)) {
      stepSelection(1)
    } else if (key === Qt.Key_PageUp) {
      moveSelection(selectedIndex - pageSize())
    } else if (key === Qt.Key_PageDown) {
      moveSelection(selectedIndex + pageSize())
    } else if (key === Qt.Key_Home && mods === Qt.NoModifier) {
      moveSelection(0)
    } else if (key === Qt.Key_End && mods === Qt.NoModifier) {
      moveSelection(displayRows.length - 1)
    } else if (isEnter) {
      if (serverError) retryServer()
      else activate("activate")
    } else {
      return false
    }
    return true
  }

  // Shortcuts that work consistently whether a popover is open or closed.
  function handleShortcut(key, mods, isEnter) {
    if (mods === Qt.ShiftModifier && isEnter) {
      activate("copy")
    } else if (mods === (Qt.ControlModifier | Qt.ShiftModifier) && key === Qt.Key_R) {
      run("fullReindex")
    } else if ((mods === (Qt.ControlModifier | Qt.ShiftModifier) && key === Qt.Key_G)
        || (mods === Qt.ShiftModifier && key === Qt.Key_F3)) {
      stepPreviewMatch(-1)
    } else if (mods === Qt.NoModifier && key === Qt.Key_F3) {
      stepPreviewMatch(1)
    } else if (mods !== Qt.ControlModifier) {
      return false
    } else if (key >= Qt.Key_1 && key <= Qt.Key_5) {
      setKind(Model.SCOPES[key - Qt.Key_1])
    } else if (key === Qt.Key_P) {
      toggleMenu("scopes")
    } else if (key === Qt.Key_K) {
      toggleMenu("actions")
    } else if (key === Qt.Key_G) {
      stepPreviewMatch(1)
    } else if (key === Qt.Key_R) {
      if (serverError) retryServer()
      else run("reindex")
    } else if (key === Qt.Key_C) {
      if (!menu && card.searchInput.selectedText) return false
      run("copy")
    } else if (key === Qt.Key_O) {
      run("terminal")
    } else if (key === Qt.Key_F) {
      run("files")
    } else {
      return false
    }
    return true
  }

  // Runs on the results of what was typed, waiting for them if needed.
  function activate(action) {
    if (pendingQueries > 0) pendingAction = action
    else run(action)
  }

  // ---- Processes ----------------------------------------------------------

  Process {
    id: serverProc
    command: [root.recallBin, "serve"]
    stdinEnabled: true
    stdout: SplitParser { onRead: function(line) { root.handleResponse(line) } }
    onStarted: {
      root.serverError = false
      root.pendingQueries = 0
      root.staleResponses = 0
      if (root.activeKind !== "live") root.sendQuery()
    }
    onRunningChanged: {
      if (running) return
      root.endReindex()
      root.pendingQueries = 0
      root.staleResponses = 0
      root.pendingAction = ""
      if (!root.hasLoaded && root.activeKind !== "live") {
        root.searchingSlow = false
        slowSearchTimer.stop()
        root.serverError = true
      }
    }
  }

  Process {
    id: reindexProc
    onExited: function(code) {
      if (code === 0 && serverProc.running) {
        root.awaitingReload = true
        root.restoreTarget = root.currentHit?.target ?? ""
        serverProc.write("RELOAD\n")
      } else if (code !== 0 && root.indexing) {
        root.announceReload = false
        Util.notify("Recall", "Index refresh failed (exit " + code + ")", "low")
      }
    }
    onRunningChanged: if (!running && !root.awaitingReload) root.endReindex()
  }

  Process {
    id: liveProc
    command: [root.liveBin]
    stdout: StdioCollector { waitForEnd: true; id: liveOutput }
    onExited: {
      let data = null
      try { data = JSON.parse(liveOutput.text) } catch (err) { console.warn("shawn.recall: live refresh failed:", err) }
      root.showLive(data)
      if (root.liveRefreshQueued && root.opened) Qt.callLater(root.refreshLive)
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
      app: root
      strings: i18n
      width: Math.min(Style.space(900), Math.max(Style.space(560), overlay.width - Style.gapsOut * 4))
      height: Math.min(Style.space(590), Math.max(Style.space(420), overlay.height - Style.gapsOut * 4))
      anchors.centerIn: parent
    }
  }
}
