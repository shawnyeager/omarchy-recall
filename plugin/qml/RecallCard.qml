import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "RecallModel.js" as Model

// The Recall card: theme/contrast surface coordinator composing Header, ListPane, PreviewPane,
// Footer, Popovers, Empty/Error states, and Keyboard Shortcuts sheet.
BorderSurface {
  id: card

  required property var app
  required property var strings
  readonly property var hit: app.currentHit

  // ---- Theme & WCAG-calibrated surface tokens -----------------------------
  readonly property color background: Commons.Color.menu.background
  readonly property color foreground: Commons.Color.menu.text
  readonly property color selectedBackground: Commons.Color.menu.selectedBackground
  readonly property color selectedText: Commons.Color.menu.selectedText
  readonly property var selectedBorderSpec: Border.surfaceSpec("menu", "selected-border", Commons.Color.menu.selectedBorder, 0)
  readonly property int cornerRadius: Style.cornerRadius
  readonly property real bgLum: Util.luminance(background)
  readonly property real fgLum: Util.luminance(foreground)
  readonly property bool isLight: bgLum >= 0.5
  // The selected background may be translucent, so judge it as painted over the card.
  readonly property bool isSelectionLight: Util.luminance(Qt.tint(background, selectedBackground)) >= 0.5
  readonly property int elideEnd: Commons.I18n.rightToLeft ? Text.ElideLeft : Text.ElideRight

  readonly property string uiFont: Qt.font({ family: "Inter Variable" }).family === "Inter Variable"
    ? "Inter Variable" : Style.font.proseFamily
  readonly property string monoFont: Style.font.menuFamily

  readonly property color hairlineColor: ink(0.15, 0.11)
  readonly property color subtleTint: ink(0.038, 0.024)
  readonly property color tileFill: ink(0.085, 0.065)
  // Theme-safe elevated surfaces (mixing toward foreground keeps #000000 themes distinct;
  // forced opaque so popovers & shortcut sheets stay legible even on translucent menu themes).
  readonly property color elevatedSurface: Util.alpha(
    isLight ? Util.mix(background, Qt.rgba(1, 1, 1, 1), 0.55) : Util.mix(background, foreground, 0.065),
    1.0)
  readonly property color matchedSurface: isLight
    ? Util.mix(background, foreground, 0.038)
    : Util.mix(background, foreground, 0.048)
  readonly property color matchedBorder: accent(0.30, 0.26)
  readonly property color codeSurface: isLight
    ? Util.mix(background, foreground, 0.045)
    : Util.mix(background, Qt.rgba(0, 0, 0, 1), 0.32)

  // Dynamically calibrated to maintain >=4.5:1 for secondary copy and >=3.3:1 for tertiary chrome.
  readonly property real mutedOpacity: Model.contrastOpacity(bgLum, fgLum, 4.5, isLight ? 0.66 : 0.64)
  readonly property real subtleOpacity: Model.contrastOpacity(bgLum, fgLum, 3.3, isLight ? 0.58 : 0.56)

  readonly property int headerHeight: Math.max(Style.space(54), Style.font.heading + Style.space(34))
  readonly property int rowHeight: Math.max(Style.space(50), Style.font.title + Style.font.bodySmall + Style.space(20))
  readonly property int footerHeight: Math.max(Style.space(44), Style.font.body + Style.space(28))
  readonly property bool compactFooter: width < Style.space(680)

  readonly property alias searchInput: header.searchInput
  readonly property alias listView: listPane.listView
  readonly property alias pointerMoveGate: pointerGate
  readonly property alias keyCatcher: keyCatcherItem

  shadowSection: "menu"
  radius: cornerRadius
  color: background
  fillGradient: Commons.Color.menu.backgroundGradient
  texture: Border.texture("menu")
  borderSpec: Border.surfaceSpec("menu", "border", Commons.Color.menu.border, Math.max(1, Style.space(2)))
  padding: 0

  function ink(light, dark) { return Util.alpha(foreground, isLight ? light : dark) }
  function accent(light, dark) { return Util.alpha(selectedText, isLight ? light : dark) }

  function scrollPreview(delta) { previewPane.scrollBy(delta) }
  function scrollPreviewPage(direction) { previewPane.scrollPage(direction) }
  function scrollPreviewEdge(toBottom) { previewPane.scrollToEdge(toBottom) }
  function revealPreviewMatch() { previewPane.revealMatch() }

  PointerMoveGate {
    id: pointerGate
    referenceItem: card
  }

  MouseArea {
    anchors.fill: parent
    onClicked: {
      card.app.menu = ""
      card.app.shortcutsOpen = false
      header.searchInput.forceActiveFocus()
    }
  }

  Item {
    id: keyCatcherItem
    anchors.fill: parent
    Keys.onPressed: function(event) { if (card.app.handleKey(event)) event.accepted = true }
  }

  Column {
    anchors.fill: parent
    anchors.topMargin: card.contentTopInset
    anchors.rightMargin: card.contentRightInset
    anchors.bottomMargin: card.contentBottomInset
    anchors.leftMargin: card.contentLeftInset

    RecallHeader {
      id: header
      width: parent.width
      card: card
    }

    // ---- Split body: results (44%) beside preview (56%) -------------------
    Item {
      width: parent.width
      height: parent.height - card.headerHeight - card.footerHeight

      RecallListPane {
        id: listPane
        visible: card.hit !== null
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: Math.floor(parent.width * 0.44)
        card: card
      }

      RecallPreviewPane {
        id: previewPane
        visible: card.hit !== null
        anchors.left: listPane.right
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        card: card
      }

      // ---- Empty / delayed loading / error state with keyboard recovery ---
      Column {
        readonly property bool showLoading: !card.app.hasLoaded && !card.app.serverError && card.app.searchingSlow
        readonly property bool showEmpty: card.app.hasLoaded && !card.app.serverError && card.hit === null
        visible: card.app.serverError || showLoading || showEmpty
        anchors.centerIn: parent
        width: parent.width - Style.space(64)
        spacing: Style.space(10)

        KindIcon {
          anchors.horizontalCenter: parent.horizontalCenter
          theme: card
          size: Style.space(34)
          glyph: card.app.serverError ? "󰅙" : card.app.activeKind === "live" ? "󰚩" : "󰍉"
          fontSize: Style.font.displayLarge
          color: card.app.serverError ? Commons.Color.urgent : card.selectedText
          glyphOpacity: 0.82
        }

        Text {
          width: parent.width
          horizontalAlignment: Text.AlignHCenter
          textFormat: Text.PlainText
          text: card.app.serverError ? card.strings.t("status.error")
            : !card.app.hasLoaded ? card.strings.t("status.searching")
            : (card.app.filterText && card.app.activeKind !== "all")
              ? card.strings.t("status.emptyScoped").arg(card.app.nameOf(card.app.activeKind)).arg(card.app.filterText)
            : card.app.filterText ? card.strings.t("status.empty").arg(card.app.filterText)
            : card.strings.t(card.app.activeKind === "live" ? "status.emptyLive" : "status.emptyDefault")
          color: card.foreground
          opacity: 0.84
          font.family: card.uiFont
          font.pixelSize: Style.font.title
          font.weight: Font.Medium
          elide: card.elideEnd
        }

        Text {
          visible: card.app.serverError
          width: parent.width
          horizontalAlignment: Text.AlignHCenter
          textFormat: Text.PlainText
          text: card.strings.t("status.errorHint")
          color: card.foreground
          opacity: card.mutedOpacity
          font.family: card.uiFont
          font.pixelSize: Style.font.bodySmall
        }

        // Actionable keyboard-first recovery cues.
        Row {
          visible: card.app.serverError || parent.showEmpty
          anchors.horizontalCenter: parent.horizontalCenter
          topPadding: Style.space(4)
          spacing: Style.space(10)

          CornerRectangle {
            id: retryBtn
            visible: card.app.serverError
            width: retryRow.implicitWidth + Style.space(18)
            height: Math.max(Style.space(30), Style.font.body + Style.space(14))
            radius: Math.min(card.cornerRadius, Style.space(6))
            color: retryMouse.containsMouse ? card.accent(0.24, 0.22) : card.selectedBackground
            border.width: Style.normalBorderWidth
            border.color: card.accent(0.38, 0.34)

            Row {
              id: retryRow
              anchors.centerIn: parent
              spacing: Style.space(7)

              Text {
                anchors.verticalCenter: parent.verticalCenter
                textFormat: Text.PlainText
                text: card.strings.t("action.retry")
                color: card.selectedText
                font.family: card.uiFont
                font.pixelSize: Style.font.body
                font.weight: Font.DemiBold
              }

              Keycap {
                anchors.verticalCenter: parent.verticalCenter
                theme: card
                label: "↵"
                accented: true
                subtle: true
                compact: true
              }
            }

            MouseArea {
              id: retryMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: {
                card.app.retryServer()
                header.searchInput.forceActiveFocus()
              }
            }
          }

          CornerRectangle {
            visible: !card.app.serverError && card.app.activeKind !== "all"
            width: allScopeRow.implicitWidth + Style.space(16)
            height: Math.max(Style.space(28), Style.font.body + Style.space(12))
            radius: Math.min(card.cornerRadius, Style.space(6))
            color: allScopeMouse.containsMouse ? card.accent(0.20, 0.18) : card.ink(0.06, 0.05)
            border.width: Style.normalBorderWidth
            border.color: card.hairlineColor

            Row {
              id: allScopeRow
              anchors.centerIn: parent
              spacing: Style.space(6)

              Keycap { anchors.verticalCenter: parent.verticalCenter; theme: card; label: "⌫"; subtle: true; compact: true }

              Text {
                anchors.verticalCenter: parent.verticalCenter
                textFormat: Text.PlainText
                text: card.strings.t("action.searchAll")
                color: card.foreground
                opacity: 0.90
                font.family: card.uiFont
                font.pixelSize: Style.font.bodySmall
                font.weight: Font.Medium
              }
            }

            MouseArea {
              id: allScopeMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: {
                card.app.setKind("all")
                header.searchInput.forceActiveFocus()
              }
            }
          }

          CornerRectangle {
            visible: !card.app.serverError && card.app.filterText !== ""
            width: clearQueryRow.implicitWidth + Style.space(16)
            height: Math.max(Style.space(28), Style.font.body + Style.space(12))
            radius: Math.min(card.cornerRadius, Style.space(6))
            color: clearQueryMouse.containsMouse ? card.accent(0.20, 0.18) : card.ink(0.06, 0.05)
            border.width: Style.normalBorderWidth
            border.color: card.hairlineColor

            Row {
              id: clearQueryRow
              anchors.centerIn: parent
              spacing: Style.space(6)

              Keycap { anchors.verticalCenter: parent.verticalCenter; theme: card; label: "Esc"; subtle: true; compact: true }

              Text {
                anchors.verticalCenter: parent.verticalCenter
                textFormat: Text.PlainText
                text: card.strings.t("action.clearSearch")
                color: card.foreground
                opacity: 0.90
                font.family: card.uiFont
                font.pixelSize: Style.font.bodySmall
                font.weight: Font.Medium
              }
            }

            MouseArea {
              id: clearQueryMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: {
                card.app.setFilter("")
                header.searchInput.forceActiveFocus()
              }
            }
          }
        }
      }
    }

    RecallFooter {
      width: parent.width
      card: card
      previewCanScroll: previewPane.canScroll
    }
  }

  MenuPopover {
    card: card
    menu: "scopes"
    items: card.app.menu === "scopes" ? card.app.menuItems : card.app.scopeItems
    title: card.strings.t("scope.pickerTitle")
    groupTitle: card.strings.t("scope.harnessesTitle")
    emptyText: card.strings.t("scope.emptyFilter")
    width: Style.space(304)
    anchors.top: parent.top
    anchors.topMargin: card.contentTopInset + card.headerHeight + Style.space(6)
    anchors.right: parent.right
    anchors.rightMargin: card.contentRightInset + Style.space(14)
  }

  MenuPopover {
    card: card
    menu: "actions"
    items: card.app.menu === "actions" ? card.app.menuItems : card.app.actionItems
    title: card.strings.t("action.actionsTitle")
    emptyText: card.strings.t("action.emptyFilter")
    width: Style.space(276)
    anchors.bottom: parent.bottom
    anchors.bottomMargin: card.contentBottomInset + card.footerHeight + Style.space(6)
    anchors.right: parent.right
    anchors.rightMargin: card.contentRightInset + Style.space(14)
  }

  ShortcutsOverlay {
    card: card
  }
}
