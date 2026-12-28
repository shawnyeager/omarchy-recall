import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "RecallModel.js" as Model

// The card: search header, grouped results beside a preview, and an action bar.
BorderSurface {
  id: card

  required property var app
  required property var strings
  readonly property var hit: app.currentHit

  readonly property color background: Commons.Color.menu.background
  readonly property color foreground: Commons.Color.menu.text
  readonly property color selectedBackground: Commons.Color.menu.selectedBackground
  readonly property color selectedText: Commons.Color.menu.selectedText
  readonly property var selectedBorderSpec: Border.surfaceSpec("menu", "selected-border", Commons.Color.menu.selectedBorder, 0)
  readonly property int cornerRadius: Style.cornerRadius
  readonly property bool isLight: Util.luminance(background) >= 0.5
  // The selected background may be translucent, so judge it as painted over the card.
  readonly property bool isSelectionLight: Util.luminance(Qt.tint(background, selectedBackground)) >= 0.5
  readonly property int elideEnd: Commons.I18n.rightToLeft ? Text.ElideLeft : Text.ElideRight

  readonly property string uiFont: Qt.font({ family: "Inter Variable" }).family === "Inter Variable"
    ? "Inter Variable" : Style.font.proseFamily
  readonly property string monoFont: Style.font.menuFamily

  readonly property color hairlineColor: ink(0.14, 0.09)
  readonly property color subtleTint: ink(0.04, 0.024)
  readonly property color tileFill: ink(0.08, 0.06)
  readonly property real mutedOpacity: isLight ? 0.62 : 0.50
  readonly property real subtleOpacity: isLight ? 0.56 : 0.44

  readonly property int headerHeight: Math.max(Style.space(54), Style.font.heading + Style.space(34))
  readonly property int rowHeight: Math.max(Style.space(52), Style.font.title + Style.font.bodySmall + Style.space(22))
  readonly property int footerHeight: Math.max(Style.space(44), Style.font.body + Style.space(28))
  readonly property bool compactFooter: width < Style.space(660)

  readonly property alias searchInput: filterInput
  readonly property alias listView: resultList
  readonly property alias pointerMoveGate: pointerGate

  shadowSection: "menu"
  radius: cornerRadius
  color: background
  fillGradient: Commons.Color.menu.backgroundGradient
  borderSpec: Border.surfaceSpec("menu", "border", Commons.Color.menu.border, Math.max(1, Style.space(2)))
  padding: 0

  // Text and accent colors at an alpha for light and for dark themes.
  function ink(light, dark) { return Util.alpha(foreground, isLight ? light : dark) }
  function accent(light, dark) { return Util.alpha(selectedText, isLight ? light : dark) }

  function scrollPreview(delta) {
    previewFlick.contentY = Math.max(0, Math.min(previewFlick.contentHeight - previewFlick.height, previewFlick.contentY + delta))
  }

  // Start at the matched message, or further down when its first match would be out of sight.
  function revealMatch() {
    thread.forceLayout()
    const item = messages.itemAt(app.previewMatched)
    let y = 0
    if (item && !app.previewIsCode) {
      const text = item.modelData.text
      ruler.text = text.slice(0, Model.matchOffset(text, app.filterText))
      const depth = item.body.y + ruler.implicitHeight
      y = item.y + (depth > previewFlick.height * 0.7 ? depth - previewFlick.height * 0.4 : 0)
    }
    previewFlick.contentY = 0
    scrollPreview(y)
  }

  Connections {
    target: card.app
    function onPreviewMessagesChanged() { Qt.callLater(card.revealMatch) }
    function onFilterTextChanged() { Qt.callLater(card.revealMatch) }
    function onPreviewBodyChanged() { Qt.callLater(card.revealMatch) }
  }

  component UiText: Text {
    textFormat: Text.PlainText
    color: card.foreground
    font.family: card.uiFont
    font.pixelSize: Style.font.body
  }

  component Prose: UiText {
    width: previewFlick.width
    font.pixelSize: Style.font.subtitle
    lineHeight: 1.56
    wrapMode: Text.Wrap
  }

  component TruncatedNote: UiText {
    visible: card.app.previewTruncated
    text: card.strings.t("preview.truncated").arg(card.app.fullText ? 64 : 8)
    opacity: card.subtleOpacity
    font.pixelSize: Style.font.caption
  }

  component Key: Keycap {
    theme: card
    anchors.verticalCenter: parent.verticalCenter
  }

  component Icon: KindIcon { theme: card }

  component Hairline: Rectangle {
    height: Style.normalBorderWidth
    color: card.hairlineColor
  }

  component Dot: Rectangle {
    width: Style.space(7)
    height: width
    radius: width / 2
  }

  // A clickable row of content that hands focus back to the search field.
  component Pill: CornerRectangle {
    id: pill
    default property alias content: pillRow.data
    readonly property alias hovered: pillMouse.containsMouse
    property int padding: Style.space(14)
    signal clicked()

    anchors.verticalCenter: parent.verticalCenter
    width: pillRow.implicitWidth + padding
    height: Math.max(Style.space(28), Style.font.body + Style.space(14))
    radius: Math.min(card.cornerRadius, Style.space(6))
    border.width: Style.normalBorderWidth

    Row {
      id: pillRow
      anchors.centerIn: parent
      spacing: Style.space(6)
    }

    MouseArea {
      id: pillMouse
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: {
        pill.clicked()
        filterInput.forceActiveFocus()
      }
    }
  }

  // A key and what it does, in the action bar.
  component Cue: Pill {
    id: cue
    property alias keyLabel: cueKey.label
    property alias text: cueText.text
    property alias textVisible: cueText.visible
    property bool active: false

    padding: 0
    height: cueKey.height
    color: "transparent"
    border.width: 0

    Key {
      id: cueKey
      accented: cue.active
    }

    UiText {
      id: cueText
      anchors.verticalCenter: parent.verticalCenter
      color: cue.active ? card.selectedText : card.foreground
      opacity: cue.hovered || cue.active ? 0.88 : card.mutedOpacity
      font.pixelSize: Style.font.bodySmall
    }
  }

  component LiveBadge: Row {
    id: badge
    property var item: null
    readonly property string status: item?.liveStatus ?? ""
    readonly property color tint: status === "waiting" ? Commons.Color.urgent
      : status === "running" ? card.selectedText : card.ink(0.58, 0.52)
    visible: status !== ""
    spacing: Style.space(5)

    Dot {
      anchors.verticalCenter: parent.verticalCenter
      width: Style.space(6)
      color: badge.status === "live" ? "transparent" : badge.tint
      border.width: badge.status === "live" ? Math.max(1, Style.normalBorderWidth) : 0
      border.color: badge.tint
    }

    UiText {
      anchors.verticalCenter: parent.verticalCenter
      text: badge.item?.liveLabel ?? ""
      color: badge.tint
      font.pixelSize: Style.font.caption
      font.weight: badge.status === "waiting" || badge.status === "running" ? Font.DemiBold : Font.Medium
    }
  }

  // Softens a scrolling edge while there is `overflow` pixels of content beyond it.
  component EdgeFade: Rectangle {
    property bool atTop: false
    property color tint: card.background
    property real overflow: 0
    height: Style.space(24)
    opacity: Math.max(0, Math.min(1, overflow / height))
    gradient: Gradient {
      GradientStop { position: atTop ? 0 : 1; color: tint }
      GradientStop { position: atTop ? 1 : 0; color: Util.alpha(tint, 0) }
    }
  }

  component PreviewArea: Item {
    anchors.fill: parent
    anchors.leftMargin: Style.space(22)
    anchors.rightMargin: Style.space(22)
    anchors.topMargin: previewIdentity.height + Style.space(16)
    anchors.bottomMargin: Style.space(12)
  }

  PointerMoveGate {
    id: pointerGate
    referenceItem: card
  }

  MouseArea {
    anchors.fill: parent
    onClicked: {
      card.app.menu = ""
      filterInput.forceActiveFocus()
    }
  }

  Item {
    id: keyCatcher
    anchors.fill: parent
    Keys.onPressed: function(event) { if (card.app.handleKey(event)) event.accepted = true }
  }

  Column {
    anchors.fill: parent
    anchors.topMargin: card.contentTopInset
    anchors.rightMargin: card.contentRightInset
    anchors.bottomMargin: card.contentBottomInset
    anchors.leftMargin: card.contentLeftInset

    // ---- Search header ----------------------------------------------------
    Item {
      width: parent.width
      height: card.headerHeight

      Row {
        id: leadingHeader
        anchors.left: parent.left
        anchors.leftMargin: Style.space(20)
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.space(10)

        Item {
          id: logo
          readonly property bool active: card.app.filterText !== "" || card.app.activeKind !== "all"
          width: Style.space(18)
          height: Style.space(18)
          anchors.verticalCenter: parent.verticalCenter
          opacity: active ? 0.94 : 0.72

          Shape {
            width: 18
            height: 18
            anchors.centerIn: parent
            scale: parent.width / 18
            antialiasing: true
            layer.enabled: true
            layer.samples: 4

            ShapePath {
              strokeWidth: -1
              strokeColor: "transparent"
              fillRule: ShapePath.OddEvenFill
              fillColor: logo.active ? card.selectedText : card.foreground
              PathSvg {
                path: "M9 1C13.418 1 17 4.582 17 9C17 13.418 13.418 17 9 17C4.582 17 1 13.418 1 9V3C1 1.895 1.895 1 3 1ZM8 3V8H4V10H10V3Z"
              }
            }
          }
        }

        Pill {
          id: scopeChip
          visible: card.app.activeKind !== "all"
          height: Math.max(Style.space(26), Style.font.body + Style.space(12))
          padding: Style.space(16)
          color: hovered ? card.accent(0.22, 0.20) : card.accent(0.16, 0.14)
          border.color: hovered ? card.accent(0.48, 0.48) : card.accent(0.34, 0.28)
          onClicked: card.app.setKind("all")

          Dot {
            visible: card.app.activeKind === "live"
            anchors.verticalCenter: parent.verticalCenter
            color: card.app.liveWaiting ? Commons.Color.urgent : card.selectedText
          }

          Icon {
            visible: card.app.activeKind !== "live"
            anchors.verticalCenter: parent.verticalCenter
            size: Style.space(13)
            url: card.app.agentIconUrl(card.app.activeKind, card.isLight)
            glyph: card.app.scopeItems.find(s => s.id === card.app.activeKind)?.glyph ?? "󰍉"
            fontSize: Style.font.iconSmall
            color: card.selectedText
          }

          UiText {
            anchors.verticalCenter: parent.verticalCenter
            text: card.app.nameOf(card.app.activeKind)
            color: card.selectedText
            font.weight: Font.DemiBold
          }

          // Drawn, not typed, so it stays centered whatever the font.
          Item {
            anchors.verticalCenter: parent.verticalCenter
            width: Style.space(10)
            height: Style.space(10)
            opacity: scopeChip.hovered ? 0.98 : 0.70

            Repeater {
              model: [45, -45]
              Rectangle {
                required property int modelData
                anchors.centerIn: parent
                width: Style.space(9)
                height: Math.max(1.4, Style.space(1.4))
                radius: height / 2
                color: card.selectedText
                rotation: modelData
                antialiasing: true
              }
            }
          }
        }
      }

      FilterInput {
        id: filterInput
        anchors.left: leadingHeader.right
        anchors.leftMargin: Style.space(12)
        anchors.right: trailingHeader.left
        anchors.rightMargin: Style.space(10)
        anchors.verticalCenter: parent.verticalCenter
        keyHandler: keyCatcher
        color: card.foreground
        font.family: card.uiFont
        font.pixelSize: Style.font.heading
        font.weight: Font.Normal
        onTextChanged: if (text !== card.app.filterText) card.app.setFilter(text)
      }

      UiText {
        anchors.fill: filterInput
        verticalAlignment: Text.AlignVCenter
        visible: !card.app.filterText && !filterInput.preeditText
        text: card.app.activeKind === "all" ? card.strings.t("search.placeholder")
          : card.strings.t("search.placeholderScoped").arg(card.app.nameOf(card.app.activeKind))
        opacity: 0.58
        font.pixelSize: Style.font.heading
        elide: card.elideEnd
      }

      Row {
        id: trailingHeader
        anchors.right: parent.right
        anchors.rightMargin: Style.space(14)
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.space(6)

        Pill {
          visible: card.app.tabSuggestion !== ""
          color: hovered ? card.accent(0.18, 0.16) : card.accent(0.11, 0.09)
          border.color: card.accent(0.30, 0.26)
          onClicked: card.app.acceptTabSuggestion()

          Key { label: "Tab"; accented: true }

          UiText {
            anchors.verticalCenter: parent.verticalCenter
            text: card.strings.t("scope.tabSuggest").arg(card.app.nameOf(card.app.tabSuggestion))
            color: card.selectedText
            font.weight: Font.DemiBold
          }
        }

        Pill {
          readonly property bool open: card.app.menu === "scopes"
          visible: card.app.tabSuggestion === ""
          color: hovered || open ? Style.hoverFillFor(card.foreground, card.selectedText) : card.ink(0.045, 0.035)
          border.color: open ? card.accent(0.35, 0.35) : card.hairlineColor
          onClicked: card.app.toggleMenu("scopes")

          UiText {
            anchors.verticalCenter: parent.verticalCenter
            text: card.strings.t(card.app.activeKind === "all" ? "scope.all" : "scope.scopesHint")
            opacity: card.isLight ? 0.78 : 0.74
            font.weight: Font.Medium
          }

          Icon {
            anchors.verticalCenter: parent.verticalCenter
            size: Style.space(11)
            glyph: "󰅀"
            fontSize: Style.font.iconSmall
            color: card.foreground
            opacity: card.subtleOpacity
          }

          Key { label: "⌃P"; accented: card.app.menu === "scopes" }
        }

        Button {
          anchors.verticalCenter: parent.verticalCenter
          enabled: !card.app.indexing
          iconText: "󰑓"
          iconSpinning: card.app.indexing
          iconSize: Style.font.icon
          horizontalPadding: Style.spacing.md
          verticalPadding: Style.spacing.md
          foreground: Util.alpha(card.foreground, card.subtleOpacity)
          accent: card.selectedText
          fontFamily: card.monoFont
          tooltipText: card.app.totalDocs > 0
            ? card.strings.t("action.reindexWithCount").arg(Commons.I18n.formatNumber(card.app.totalDocs))
            : card.strings.t("action.reindexTooltip")
          onClicked: {
            card.app.run("reindex")
            filterInput.forceActiveFocus()
          }
        }
      }

      Hairline {
        width: parent.width
        anchors.bottom: parent.bottom
      }
    }

    // ---- Results (44%) and preview (56%) ----------------------------------
    Item {
      width: parent.width
      height: parent.height - card.headerHeight - card.footerHeight

      Item {
        id: leftPane
        width: Math.floor(parent.width * 0.44)
        height: parent.height
        clip: true

        ListView {
          id: resultList
          anchors.fill: parent
          anchors.leftMargin: Style.space(10)
          anchors.rightMargin: Style.space(10)
          anchors.topMargin: Style.space(6)
          anchors.bottomMargin: Style.space(8)
          model: card.app.displayRows
          clip: true
          spacing: Style.space(2)
          boundsBehavior: Flickable.StopAtBounds
          layer.enabled: scrollMask.active
          layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: scrollMask
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1.0
          }

          WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            target: null
            onWheel: function(event) { Util.wheelScroll(resultList, event, card.rowHeight * 3) }
          }

          section.property: "section"
          section.delegate: Item {
            required property string section
            width: ListView.view ? ListView.view.width : 0
            height: section ? Math.max(Style.space(28), Style.font.bodySmall + Style.space(16)) : 0
            visible: section !== ""

            UiText {
              anchors.left: parent.left
              anchors.leftMargin: Style.space(10)
              anchors.bottom: parent.bottom
              anchors.bottomMargin: Style.space(5)
              text: section
              opacity: card.subtleOpacity
              font.pixelSize: Style.font.bodySmall
              font.weight: Font.DemiBold
              font.letterSpacing: 0.3
            }
          }

          delegate: BorderSurface {
            id: row
            required property int index
            required property var modelData
            readonly property bool selected: index === card.app.selectedIndex

            width: ListView.view ? ListView.view.width : 0
            height: card.rowHeight
            radius: Math.min(card.cornerRadius, Style.space(8))
            color: selected ? card.selectedBackground : "transparent"
            fillGradient: selected ? Commons.Color.menu.selectedBackgroundGradient : null
            borderSpec: selected ? card.selectedBorderSpec : Border.none()

            CornerRectangle {
              id: iconTile
              width: Style.space(30)
              height: Style.space(30)
              radius: Math.min(card.cornerRadius, Style.space(7))
              anchors.left: parent.left
              anchors.leftMargin: Border.left(card.selectedBorderSpec) + Style.space(9)
              anchors.verticalCenter: parent.verticalCenter
              color: row.selected ? card.accent(0.18, 0.14) : card.tileFill

              Icon {
                anchors.centerIn: parent
                url: card.app.agentIconUrl(row.modelData.kind, row.selected ? card.isSelectionLight : card.isLight)
                glyph: card.app.rowGlyph(row.modelData)
                color: row.selected ? card.selectedText : Util.alpha(card.foreground, 0.76)
                svgOpacity: row.selected ? 1.0 : 0.88
              }
            }

            Column {
              anchors.left: iconTile.right
              anchors.leftMargin: Style.space(11)
              anchors.right: parent.right
              anchors.rightMargin: Border.right(card.selectedBorderSpec) + Style.space(10)
              anchors.verticalCenter: parent.verticalCenter
              spacing: Style.space(2)

              UiText {
                width: parent.width
                text: row.modelData.title
                color: row.selected ? card.selectedText : card.foreground
                font.pixelSize: Style.font.title
                font.weight: Font.Medium
                elide: card.elideEnd
              }

              Item {
                width: parent.width
                height: Math.max(subtitle.implicitHeight, trailing.implicitHeight)

                UiText {
                  id: subtitle
                  anchors.left: parent.left
                  anchors.right: trailing.left
                  anchors.rightMargin: trailing.width > 0 ? Style.space(8) : 0
                  anchors.verticalCenter: parent.verticalCenter
                  text: row.modelData.subtitle
                  opacity: row.selected ? (card.isLight ? 0.78 : 0.70) : card.mutedOpacity
                  font.pixelSize: Style.font.bodySmall
                  elide: row.modelData.kind === "file" ? Text.ElideLeft : Text.ElideMiddle
                }

                Row {
                  id: trailing
                  anchors.right: parent.right
                  anchors.verticalCenter: parent.verticalCenter

                  LiveBadge {
                    id: liveBadge
                    item: row.modelData
                  }

                  UiText {
                    visible: !liveBadge.visible && text !== ""
                    text: card.app.formatAge(row.modelData.ts_sec, "")
                    opacity: row.selected ? (card.isLight ? 0.68 : 0.58) : card.subtleOpacity
                    font.pixelSize: Style.font.bodySmall
                  }
                }
              }
            }

            MouseArea {
              id: rowMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              // The gate ignores rows that scroll under a pointer that is not moving.
              function hover(point) {
                if (!card.app.menu && pointerGate.moved(row, point)) card.app.select(row.index)
              }
              onEntered: hover({ x: mouseX, y: mouseY })
              onPositionChanged: function(mouse) { hover(mouse) }
              onClicked: {
                card.app.menu = ""
                card.app.select(row.index)
                filterInput.forceActiveFocus()
              }
              onDoubleClicked: card.app.run("activate")
            }
          }
        }

        // Over a gradient background the list is masked instead, as a fade needs one solid color.
        Rectangle {
          id: scrollMask
          readonly property bool active: !!Commons.Color.menu.backgroundGradient && resultList.contentHeight > resultList.height
          readonly property real edge: height > 0 ? topFade.height / height : 0
          anchors.fill: resultList
          visible: false
          layer.enabled: active
          gradient: Gradient {
            GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 1 - topFade.opacity) }
            GradientStop { position: scrollMask.edge; color: "white" }
            GradientStop { position: 1 - scrollMask.edge; color: "white" }
            GradientStop { position: 1; color: Qt.rgba(1, 1, 1, 1 - bottomFade.opacity) }
          }
        }

        EdgeFade {
          id: topFade
          atTop: true
          visible: !scrollMask.active
          anchors.left: resultList.left
          anchors.right: resultList.right
          anchors.top: resultList.top
          overflow: resultList.contentY - resultList.originY
        }

        EdgeFade {
          id: bottomFade
          visible: !scrollMask.active
          anchors.left: resultList.left
          anchors.right: resultList.right
          anchors.bottom: resultList.bottom
          overflow: resultList.originY + resultList.contentHeight - resultList.height - resultList.contentY
        }
      }

      Rectangle {
        visible: card.hit !== null
        anchors.left: leftPane.right
        anchors.right: parent.right
        height: parent.height
        color: card.subtleTint
        clip: true

        Rectangle {
          width: Style.normalBorderWidth
          height: parent.height
          color: card.hairlineColor
        }

        Item {
          id: previewIdentity
          width: parent.width
          height: Math.max(Style.space(70), Style.font.title + Style.font.bodySmall + Style.space(42))

          CornerRectangle {
            id: previewTile
            width: Style.space(36)
            height: Style.space(36)
            radius: Math.min(card.cornerRadius, Style.space(8))
            anchors.left: parent.left
            anchors.leftMargin: Style.space(22)
            anchors.verticalCenter: parent.verticalCenter
            color: card.tileFill

            Icon {
              anchors.centerIn: parent
              size: Style.space(20)
              url: card.app.agentIconUrl(card.hit?.kind, card.isLight)
              glyph: card.app.rowGlyph(card.hit)
              fontSize: Style.font.iconLarge
              color: card.selectedText
              glyphOpacity: 0.88
            }
          }

          LiveBadge {
            id: previewBadge
            item: card.hit
            anchors.right: parent.right
            anchors.rightMargin: Style.space(22)
            anchors.verticalCenter: parent.verticalCenter
          }

          Column {
            anchors.left: previewTile.right
            anchors.leftMargin: Style.space(13)
            anchors.right: previewBadge.visible ? previewBadge.left : parent.right
            anchors.rightMargin: previewBadge.visible ? Style.space(12) : Style.space(22)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(2)

            UiText {
              width: parent.width
              text: card.app.previewTitle(card.hit)
              font.pixelSize: Style.font.title
              font.weight: Font.DemiBold
              elide: Text.ElideMiddle
            }

            UiText {
              width: parent.width
              text: card.app.previewMeta(card.hit)
              opacity: card.mutedOpacity
              font.pixelSize: Style.font.bodySmall
              elide: Text.ElideMiddle
            }
          }

          Hairline {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: Style.space(22)
            anchors.rightMargin: Style.space(22)
            anchors.bottom: parent.bottom
          }
        }

        PreviewArea {
          visible: !card.app.currentIsImage && !card.app.previewNotice
          clip: true

          Flickable {
            id: previewFlick
            anchors.fill: parent
            boundsBehavior: Flickable.StopAtBounds
            contentHeight: card.app.previewIsCode ? code.implicitHeight : thread.implicitHeight

            WheelHandler {
              acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
              target: null
              onWheel: function(event) { Util.wheelScroll(previewFlick, event, Style.space(64)) }
            }

            Column {
              id: thread
              visible: !card.app.previewIsCode
              width: previewFlick.width
              spacing: Style.space(18)

              Repeater {
                id: messages
                model: card.app.previewMessages

                Column {
                  required property var modelData
                  required property int index
                  readonly property bool isMatch: index === card.app.previewMatched
                  readonly property alias body: messageText
                  width: thread.width
                  spacing: Style.space(4)

                  UiText {
                    visible: parent.modelData.role !== ""
                    text: parent.modelData.role === "user" ? card.strings.t("preview.you") : card.app.nameOf(card.hit?.kind ?? "")
                    color: parent.isMatch ? card.selectedText : card.foreground
                    opacity: parent.isMatch ? 1 : card.mutedOpacity
                    font.pixelSize: Style.font.bodySmall
                    font.weight: Font.DemiBold
                  }

                  Prose {
                    id: messageText
                    textFormat: parent.isMatch ? Text.StyledText : Text.PlainText
                    text: parent.isMatch ? Model.highlight(parent.modelData.text, card.app.filterText, card.selectedText)
                      : parent.modelData.text
                    opacity: parent.isMatch ? 0.92 : card.mutedOpacity
                  }
                }
              }

              TruncatedNote {}
            }

            // Text up to the first match, laid out like the message to find how far down it is.
            Prose {
              id: ruler
              visible: false
            }

            Column {
              id: code
              visible: card.app.previewIsCode
              width: previewFlick.width
              spacing: Style.space(8)

              CornerRectangle {
                width: parent.width
                height: codeText.implicitHeight + Style.space(24)
                radius: Math.min(card.cornerRadius, Style.space(6))
                color: card.isLight ? Util.alpha(card.foreground, 0.055) : Util.alpha(card.background, 0.62)
                border.width: Style.normalBorderWidth
                border.color: card.ink(0.13, 0.08)

                UiText {
                  id: codeText
                  anchors.left: parent.left
                  anchors.right: parent.right
                  anchors.top: parent.top
                  anchors.margins: Style.space(12)
                  text: card.app.previewBody
                  opacity: 0.90
                  font.family: card.monoFont
                  lineHeight: 1.48
                  wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                }
              }

              TruncatedNote {}
            }
          }

          EdgeFade {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: Style.space(26)
            tint: Qt.tint(card.background, card.subtleTint)
            overflow: previewFlick.contentHeight - previewFlick.height - previewFlick.contentY
          }
        }

        PreviewArea {
          visible: card.app.currentIsImage

          SizedImage {
            anchors.fill: parent
            url: card.app.currentIsImage ? Util.fileUrl(card.hit?.path ?? "") : ""
            verticalAlignment: Image.AlignTop
            asynchronous: true
            smooth: true
          }
        }

        Column {
          readonly property bool isTerminal: card.app.previewKey !== (card.hit?.path ?? "")
          visible: card.app.previewNotice !== ""
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.margins: Style.space(28)
          anchors.verticalCenter: parent.verticalCenter
          anchors.verticalCenterOffset: Style.space(12)
          spacing: Style.space(10)

          Icon {
            anchors.horizontalCenter: parent.horizontalCenter
            size: Style.space(34)
            glyph: card.app.currentIsDir ? "󰉋" : parent.isTerminal ? "󰆍" : "󰈔"
            fontSize: Style.font.displayLarge
            color: card.selectedText
            opacity: 0.65
          }

          UiText {
            visible: card.app.previewNotice !== "loading"
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: card.app.shortPath(card.hit?.path ?? "")
            opacity: 0.74
            font.family: card.monoFont
            elide: Text.ElideMiddle
          }

          UiText {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: card.strings.t("preview." + card.app.previewNotice)
            opacity: card.mutedOpacity
          }
        }
      }

      Column {
        visible: card.hit === null
        anchors.centerIn: parent
        width: parent.width - Style.space(64)
        spacing: Style.space(10)

        Icon {
          anchors.horizontalCenter: parent.horizontalCenter
          size: Style.space(32)
          glyph: card.app.serverError ? "󰅙" : card.app.activeKind === "live" ? "󰚩" : "󰍉"
          fontSize: Style.font.displayLarge
          color: card.app.serverError ? Commons.Color.urgent : card.selectedText
          opacity: 0.78
        }

        UiText {
          width: parent.width
          horizontalAlignment: Text.AlignHCenter
          text: card.app.serverError ? card.strings.t("status.error")
            : !card.app.hasLoaded ? card.strings.t("status.searching")
            : card.app.filterText ? card.strings.t("status.empty").arg(card.app.filterText)
            : card.strings.t(card.app.activeKind === "live" ? "status.emptyLive" : "status.emptyDefault")
          opacity: 0.68
          font.pixelSize: Style.font.title
          elide: card.elideEnd
        }

        Button {
          visible: card.app.serverError
          anchors.horizontalCenter: parent.horizontalCenter
          foreground: card.foreground
          accent: card.selectedText
          fontFamily: card.uiFont
          fontSize: Style.font.body
          iconSize: Style.font.iconSmall
          iconText: "󰑓"
          text: card.strings.t("action.retry")
          onClicked: card.app.retryServer()
        }
      }
    }

    // ---- Action bar -------------------------------------------------------
    Rectangle {
      width: parent.width
      height: card.footerHeight
      color: card.ink(0.025, 0.015)

      Hairline { width: parent.width }

      Row {
        anchors.left: parent.left
        anchors.leftMargin: Style.space(18)
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.space(14)

        Cue {
          visible: !card.compactFooter
          keyLabel: "Tab"
          active: card.app.tabSuggestion !== ""
          text: active ? card.strings.t("scope.tabSuggest").arg(card.app.nameOf(card.app.tabSuggestion))
            : card.app.nameOf(card.app.nextScope)
          onClicked: card.app.acceptTabSuggestion()
        }

        Cue {
          visible: !card.compactFooter && card.app.activeKind !== "all"
          keyLabel: "⌫"
          text: card.strings.t("scope.all")
          onClicked: card.app.setKind("all")
        }

        Cue {
          keyLabel: "⌃P"
          active: card.app.menu === "scopes"
          text: card.strings.t("scope.scopesHint")
          textVisible: !card.compactFooter
          onClicked: card.app.toggleMenu("scopes")
        }
      }

      Row {
        visible: card.hit !== null
        anchors.right: parent.right
        anchors.rightMargin: Style.space(14)
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.space(10)

        BorderSurface {
          anchors.verticalCenter: parent.verticalCenter
          implicitWidth: primaryRow.implicitWidth + Style.space(18) + Border.left(borderSpec) + Border.right(borderSpec)
          implicitHeight: Math.max(Style.space(28), primaryRow.implicitHeight + Style.space(8))
          radius: Math.min(card.cornerRadius, Style.space(6))
          color: primaryMouse.pressed ? Style.pressedFillFor(card.selectedText, card.selectedText)
            : primaryMouse.containsMouse ? card.accent(0.22, 0.20) : card.selectedBackground
          fillGradient: primaryMouse.containsMouse ? null : Commons.Color.menu.selectedBackgroundGradient
          borderSpec: card.selectedBorderSpec
          scale: primaryMouse.pressed ? 0.97 : 1

          Behavior on color { ColorAnimation { duration: Style.duration(100) } }
          Behavior on scale {
            NumberAnimation { duration: Style.duration(140); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut }
          }

          Row {
            id: primaryRow
            anchors.centerIn: parent
            spacing: Style.space(7)

            UiText {
              anchors.verticalCenter: parent.verticalCenter
              text: card.app.primaryAction(card.hit).label
              color: card.selectedText
              font.weight: Font.DemiBold
            }

            Key { label: "↵"; accented: true }
          }

          MouseArea {
            id: primaryMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: card.app.run("activate")
          }
        }

        Rectangle {
          anchors.verticalCenter: parent.verticalCenter
          width: Style.normalBorderWidth
          height: Style.space(16)
          color: card.hairlineColor
        }

        Pill {
          id: actionsButton
          readonly property bool open: card.app.menu === "actions"
          height: Math.max(Style.space(28), Style.font.body + Style.space(12))
          color: hovered || open ? Style.hoverFillFor(card.foreground, card.selectedText) : "transparent"
          border.width: open ? Style.normalBorderWidth : 0
          border.color: card.accent(0.35, 0.35)
          onClicked: card.app.toggleMenu("actions")

          UiText {
            anchors.verticalCenter: parent.verticalCenter
            text: card.strings.t("action.actions")
            color: actionsButton.open ? card.selectedText : card.foreground
            opacity: actionsButton.open ? 1.0 : (card.isLight ? 0.78 : 0.74)
            font.weight: Font.Medium
          }

          Key { label: "⌃K"; accented: actionsButton.open }
        }
      }
    }
  }

  MenuPopover {
    card: card
    menu: "scopes"
    items: card.app.scopeItems
    title: card.strings.t("scope.pickerTitle")
    groupTitle: card.strings.t("scope.harnessesTitle")
    width: Style.space(296)
    anchors.top: parent.top
    anchors.topMargin: card.contentTopInset + card.headerHeight + Style.space(6)
    anchors.right: parent.right
    anchors.rightMargin: card.contentRightInset + Style.space(14)
  }

  MenuPopover {
    card: card
    menu: "actions"
    items: card.app.actionItems
    width: Style.space(264)
    anchors.bottom: parent.bottom
    anchors.bottomMargin: card.contentBottomInset + card.footerHeight + Style.space(6)
    anchors.right: parent.right
    anchors.rightMargin: card.contentRightInset + Style.space(14)
  }
}
