import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Omarchy-native Recall overlay card:
// - Split 44/56 grouped results + Quick Look preview stage
// - Tactile keycap affordances (Tab Filter, Ctrl+P Scopes, Enter Primary, Ctrl+K Actions)
// - Live inline Tab-to-scope autocomplete + scrollable Scope & Actions popovers
BorderSurface {
  id: card

  required property var controller
  required property var strings

  readonly property color background: Commons.Color.menu.background
  readonly property color foreground: Commons.Color.menu.text
  readonly property color borderColor: Commons.Color.menu.border
  readonly property color selectedBackground: Commons.Color.menu.selectedBackground
  readonly property color selectedText: Commons.Color.menu.selectedText
  readonly property color selectedBorder: Commons.Color.menu.selectedBorder
  readonly property var selectedBorderSpec: Border.surfaceSpec("menu", "selected-border", selectedBorder, 0)
  readonly property real rowReservedBorderLeft: Border.left(selectedBorderSpec)
  readonly property real rowReservedBorderRight: Border.right(selectedBorderSpec)
  readonly property int cornerRadius: Style.cornerRadius
  readonly property bool isLight: Util.luminance(card.background) >= 0.5
  readonly property bool rtl: Commons.I18n.rightToLeft

  readonly property string uiFont: Qt.font({ family: "Inter Variable" }).family === "Inter Variable"
    ? "Inter Variable"
    : Style.font.proseFamily
  readonly property string monoFont: Style.font.menuFamily

  readonly property color hairlineColor: Util.alpha(card.foreground, isLight ? 0.14 : 0.09)
  readonly property color subtleTint: Util.alpha(card.foreground, isLight ? 0.04 : 0.024)
  readonly property color previewSurfaceColor: Qt.tint(card.background, card.subtleTint)
  readonly property color codeWellFill: isLight ? Util.alpha(card.foreground, 0.055) : Util.alpha(card.background, 0.62)
  readonly property color codeWellBorder: Util.alpha(card.foreground, isLight ? 0.13 : 0.08)
  readonly property color tileFillIdle: Util.alpha(card.foreground, isLight ? 0.08 : 0.06)
  readonly property color keycapFill: Util.alpha(card.foreground, isLight ? 0.075 : 0.065)
  readonly property color keycapBorder: Util.alpha(card.foreground, isLight ? 0.17 : 0.14)
  readonly property color popoverSurface: isLight ? Qt.lighter(card.background, 1.02) : Qt.lighter(card.background, 1.35)
  readonly property real mutedOpacity: isLight ? 0.62 : 0.50
  readonly property real subtleOpacity: isLight ? 0.56 : 0.44

  readonly property int headerHeight: Math.max(Style.space(54), Style.font.heading + Style.space(34))
  readonly property int rowHeight: Math.max(Style.space(52), Style.font.title + Style.font.bodySmall + Style.space(22))
  readonly property int footerHeight: Math.max(Style.space(44), Style.font.body + Style.space(28))
  readonly property bool compactFooter: width < Style.space(660)

  readonly property alias searchInput: filterInput
  readonly property alias listView: resultList
  readonly property alias previewFlickable: previewFlick
  readonly property alias pointerMoveGate: pointerGate

  shadowSection: "menu"
  radius: card.cornerRadius
  color: card.background
  fillGradient: Commons.Color.menu.backgroundGradient
  borderSpec: Border.surfaceSpec("menu", "border", card.borderColor, Math.max(1, Style.space(2)))
  padding: 0

  function liveStatusColor(status) {
    if (status === "waiting") return Commons.Color.urgent
    if (status === "running") return card.selectedText
    return Util.alpha(card.foreground, card.isLight ? 0.58 : 0.52)
  }

  component UiText: Text {
    textFormat: Text.PlainText
    color: card.foreground
    font.family: card.uiFont
  }

  component MonoText: Text {
    textFormat: Text.PlainText
    color: card.foreground
    font.family: card.monoFont
  }

  component Keycap: CornerRectangle {
    id: kbd
    property string label: ""
    property bool accented: false

    implicitWidth: Math.max(Style.space(20), kbdText.implicitWidth + Style.space(10))
    implicitHeight: Math.max(Style.space(20), Style.font.caption + Style.space(8))
    width: implicitWidth
    height: implicitHeight
    radius: Math.min(card.cornerRadius, Style.space(4))
    color: kbd.accented ? Util.alpha(card.selectedText, card.isLight ? 0.18 : 0.16) : card.keycapFill
    border.width: Style.normalBorderWidth
    border.color: kbd.accented ? Util.alpha(card.selectedText, card.isLight ? 0.36 : 0.32) : card.keycapBorder

    MonoText {
      id: kbdText
      anchors.centerIn: parent
      text: kbd.label
      color: kbd.accented ? card.selectedText : card.foreground
      opacity: kbd.accented ? 0.95 : (card.isLight ? 0.72 : 0.66)
      font.pixelSize: Style.font.caption
      font.weight: Font.Medium
    }
  }

  component LiveBadge: Row {
    id: lb
    property string status: ""
    property string label: ""
    property bool compact: true
    readonly property color tint: card.liveStatusColor(lb.status)
    spacing: Style.space(5)

    Rectangle {
      anchors.verticalCenter: parent.verticalCenter
      width: Style.space(6)
      height: Style.space(6)
      radius: Style.space(3)
      color: lb.status === "live" ? "transparent" : lb.tint
      border.width: lb.status === "live" ? Math.max(1, Style.normalBorderWidth) : 0
      border.color: lb.tint
    }

    UiText {
      anchors.verticalCenter: parent.verticalCenter
      text: lb.label
      color: lb.tint
      font.pixelSize: lb.compact ? Style.font.caption : Style.font.bodySmall
      font.weight: (lb.status === "waiting" || lb.status === "running") ? Font.DemiBold : Font.Medium
    }
  }

  component PreviewAction: Button {
    foreground: card.foreground
    accent: card.selectedText
    fontFamily: card.uiFont
    fontSize: Style.font.body
    iconSize: Style.font.iconSmall
  }

  component PrimaryAction: BorderSurface {
    id: pbtn
    property string text: ""
    property string keyHint: "↵"
    signal clicked()

    implicitWidth: pRow.implicitWidth + Style.space(18) + Border.left(borderSpec) + Border.right(borderSpec)
    implicitHeight: Math.max(Style.space(28), pRow.implicitHeight + Style.space(8))
    radius: Math.min(card.cornerRadius, Style.space(6))
    color: pMouse.pressed
      ? Style.pressedFillFor(card.selectedText, card.selectedText)
      : (pMouse.containsMouse ? Util.alpha(card.selectedText, card.isLight ? 0.22 : 0.20) : card.selectedBackground)
    fillGradient: !pMouse.pressed && !pMouse.containsMouse ? Commons.Color.menu.selectedBackgroundGradient : null
    borderSpec: card.selectedBorderSpec

    Behavior on color { ColorAnimation { duration: Style.duration(100) } }
    scale: pMouse.pressed ? 0.97 : 1
    Behavior on scale {
      NumberAnimation { duration: Style.duration(140); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut }
    }

    Row {
      id: pRow
      anchors.centerIn: parent
      spacing: Style.space(7)

      UiText {
        anchors.verticalCenter: parent.verticalCenter
        text: pbtn.text
        color: card.selectedText
        font.pixelSize: Style.font.body
        font.weight: Font.DemiBold
      }

      Keycap {
        anchors.verticalCenter: parent.verticalCenter
        label: pbtn.keyHint
        accented: true
      }
    }

    MouseArea {
      id: pMouse
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: pbtn.clicked()
    }
  }

  PointerMoveGate {
    id: pointerGate
    referenceItem: card
  }

  MouseArea {
    anchors.fill: parent
    onClicked: {
      card.controller.dismissPopovers()
      filterInput.forceActiveFocus()
    }
  }

  Item {
    id: keyCatcher
    anchors.fill: parent

    Keys.onPressed: function(event) {
      if (card.controller.handleKey(event)) event.accepted = true
    }
  }

  Connections {
    target: card.controller
    function onFilterTextChanged() {
      if (filterInput.text !== card.controller.filterText)
        filterInput.text = card.controller.filterText
    }
  }

  Column {
    anchors.fill: parent
    anchors.topMargin: card.contentTopInset
    anchors.rightMargin: card.contentRightInset
    anchors.bottomMargin: card.contentBottomInset
    anchors.leftMargin: card.contentLeftInset
    spacing: 0

    // ------------------------------------------------------------------
    // Search header
    // ------------------------------------------------------------------
    Item {
      id: headerBar
      width: parent.width
      height: card.headerHeight

      Row {
        id: leadingHeader
        anchors.left: parent.left
        anchors.leftMargin: Style.space(20)
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.space(10)

        Item {
          width: Style.space(18)
          height: Style.space(18)
          anchors.verticalCenter: parent.verticalCenter
          LayoutMirroring.enabled: false
          opacity: (card.controller.filterText || card.controller.activeKind !== "all") ? 0.94 : Math.max(0.72, card.subtleOpacity)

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
              fillColor: (card.controller.filterText || card.controller.activeKind !== "all") ? card.selectedText : card.foreground
              PathSvg {
                path: "M9 1C13.418 1 17 4.582 17 9C17 13.418 13.418 17 9 17C4.582 17 1 13.418 1 9V3C1 1.895 1.895 1 3 1ZM8 3V8H4V10H10V3Z"
              }
            }
          }
        }

        CornerRectangle {
          id: activeChip
          visible: card.controller.activeKind !== "all"
          anchors.verticalCenter: parent.verticalCenter
          height: Math.max(Style.space(26), Style.font.body + Style.space(12))
          width: scopeChipRow.implicitWidth + Style.space(16)
          radius: Math.min(card.cornerRadius, Style.space(6))
          color: activeChipMouse.containsMouse
            ? Util.alpha(card.selectedText, card.isLight ? 0.22 : 0.20)
            : Util.alpha(card.selectedText, card.isLight ? 0.16 : 0.14)
          border.width: Style.normalBorderWidth
          border.color: Util.alpha(card.selectedText, activeChipMouse.containsMouse ? 0.48 : (card.isLight ? 0.34 : 0.28))

          readonly property string chipSvg: card.controller.scopeIconUrl(card.controller.activeKind, card.isLight)

          Row {
            id: scopeChipRow
            anchors.centerIn: parent
            spacing: Style.space(6)

            Rectangle {
              visible: card.controller.activeKind === "live"
              anchors.verticalCenter: parent.verticalCenter
              width: Style.space(7)
              height: Style.space(7)
              radius: Style.space(4)
              color: (card.controller.liveCounts && card.controller.liveCounts.waiting > 0)
                ? Commons.Color.urgent
                : card.selectedText
            }

            Image {
              visible: activeChip.chipSvg.length > 0
              anchors.verticalCenter: parent.verticalCenter
              width: Style.space(13)
              height: Style.space(13)
              sourceSize.width: Math.ceil(width * Screen.devicePixelRatio)
              sourceSize.height: Math.ceil(height * Screen.devicePixelRatio)
              source: activeChip.chipSvg
              fillMode: Image.PreserveAspectFit
              asynchronous: true
              cache: true
              smooth: true
            }

            OpticalGlyph {
              visible: activeChip.chipSvg.length === 0 && card.controller.activeKind !== "live"
              anchors.verticalCenter: parent.verticalCenter
              width: Style.space(13)
              height: Style.space(13)
              text: card.controller.scopeGlyph(card.controller.activeKind)
              fontFamily: card.monoFont
              fontSize: Style.font.iconSmall
              paintedSize: Style.font.iconSmall
              color: card.selectedText
            }

            UiText {
              anchors.verticalCenter: parent.verticalCenter
              text: card.controller.scopeDisplayName(card.controller.activeKind)
              color: card.selectedText
              font.pixelSize: Style.font.body
              font.weight: Font.DemiBold
            }

            // Pure geometric close mark so optical vertical alignment never depends on font baseline metrics.
            Item {
              anchors.verticalCenter: parent.verticalCenter
              width: Style.space(10)
              height: Style.space(10)
              opacity: activeChipMouse.containsMouse ? 0.98 : 0.70

              Rectangle {
                anchors.centerIn: parent
                width: Style.space(9)
                height: Math.max(1.4, Style.space(1.4))
                radius: height / 2
                color: card.selectedText
                rotation: 45
                antialiasing: true
              }

              Rectangle {
                anchors.centerIn: parent
                width: Style.space(9)
                height: Math.max(1.4, Style.space(1.4))
                radius: height / 2
                color: card.selectedText
                rotation: -45
                antialiasing: true
              }
            }
          }

          MouseArea {
            id: activeChipMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
              card.controller.setKind("all")
              filterInput.forceActiveFocus()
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
        onTextChanged: if (text !== card.controller.filterText) card.controller.setFilter(text)
      }

      UiText {
        anchors.fill: filterInput
        verticalAlignment: Text.AlignVCenter
        visible: !card.controller.filterText && !filterInput.preeditText
        text: card.controller.activeKind === "all"
          ? card.strings.t("search.placeholder")
          : card.strings.t("search.placeholderScoped").arg(card.controller.scopeDisplayName(card.controller.activeKind))
        color: card.foreground
        opacity: 0.58
        font.pixelSize: Style.font.heading
        font.weight: Font.Normal
        elide: card.rtl ? Text.ElideLeft : Text.ElideRight
      }

      Row {
        id: trailingHeader
        anchors.right: parent.right
        anchors.rightMargin: Style.space(14)
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.space(6)

        CornerRectangle {
          id: tabSuggestChip
          visible: card.controller.tabSuggestionKind.length > 0
          anchors.verticalCenter: parent.verticalCenter
          height: Math.max(Style.space(28), Style.font.body + Style.space(14))
          width: tabSuggestRow.implicitWidth + Style.space(14)
          radius: Math.min(card.cornerRadius, Style.space(6))
          color: tabSuggestMouse.containsMouse
            ? Util.alpha(card.selectedText, card.isLight ? 0.18 : 0.16)
            : Util.alpha(card.selectedText, card.isLight ? 0.11 : 0.09)
          border.width: Style.normalBorderWidth
          border.color: Util.alpha(card.selectedText, card.isLight ? 0.30 : 0.26)

          Row {
            id: tabSuggestRow
            anchors.centerIn: parent
            spacing: Style.space(6)

            Keycap {
              anchors.verticalCenter: parent.verticalCenter
              label: "Tab"
              accented: true
            }

            UiText {
              anchors.verticalCenter: parent.verticalCenter
              text: card.controller.tabSuggestionKind
                ? card.strings.t("scope.tabSuggest").arg(card.controller.scopeDisplayName(card.controller.tabSuggestionKind))
                : ""
              color: card.selectedText
              font.pixelSize: Style.font.body
              font.weight: Font.DemiBold
            }
          }

          MouseArea {
            id: tabSuggestMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
              card.controller.acceptTabSuggestion()
              filterInput.forceActiveFocus()
            }
          }
        }

        CornerRectangle {
          id: scopeTrigger
          visible: card.controller.tabSuggestionKind.length === 0
          anchors.verticalCenter: parent.verticalCenter
          height: Math.max(Style.space(28), Style.font.body + Style.space(14))
          width: scopeTriggerRow.implicitWidth + Style.space(14)
          radius: Math.min(card.cornerRadius, Style.space(6))
          color: (scopeTriggerMouse.containsMouse || card.controller.scopeMenuOpen)
            ? Style.hoverFillFor(card.foreground, card.selectedText)
            : Util.alpha(card.foreground, card.isLight ? 0.045 : 0.035)
          border.width: Style.normalBorderWidth
          border.color: card.controller.scopeMenuOpen
            ? Util.alpha(card.selectedText, 0.35)
            : card.hairlineColor

          Row {
            id: scopeTriggerRow
            anchors.centerIn: parent
            spacing: Style.space(6)

            UiText {
              anchors.verticalCenter: parent.verticalCenter
              text: card.controller.activeKind === "all"
                ? card.strings.t("scope.all")
                : card.strings.t("scope.scopesHint")
              color: card.foreground
              opacity: card.isLight ? 0.78 : 0.74
              font.pixelSize: Style.font.body
              font.weight: Font.Medium
            }

            OpticalGlyph {
              anchors.verticalCenter: parent.verticalCenter
              width: Style.space(11)
              height: Style.space(11)
              text: "󰅀"
              fontFamily: card.monoFont
              fontSize: Style.font.iconSmall
              paintedSize: Style.font.iconSmall
              color: card.foreground
              opacity: card.subtleOpacity
            }

            Keycap {
              anchors.verticalCenter: parent.verticalCenter
              label: "⌃P"
              accented: card.controller.scopeMenuOpen
            }
          }

          MouseArea {
            id: scopeTriggerMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
              card.controller.toggleScopeMenu()
              filterInput.forceActiveFocus()
            }
          }
        }

        Button {
          id: reindexButton
          anchors.verticalCenter: parent.verticalCenter
          enabled: !card.controller.indexing
          iconText: "󰑓"
          iconSpinning: card.controller.indexing
          iconSize: Style.font.icon
          horizontalPadding: Style.spacing.md
          verticalPadding: Style.spacing.md
          foreground: Util.alpha(card.foreground, card.subtleOpacity)
          accent: card.selectedText
          fontFamily: card.monoFont
          tooltipText: card.controller.lastTotalDocs > 0
            ? card.strings.t("action.reindexWithCount").arg(Commons.I18n.formatNumber(card.controller.lastTotalDocs))
            : card.strings.t("action.reindexTooltip")
          onClicked: {
            card.controller.refreshLive()
            card.controller.triggerReindex(false, false)
            filterInput.forceActiveFocus()
          }
        }
      }

      Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: Style.normalBorderWidth
        color: card.hairlineColor
      }
    }

    // ------------------------------------------------------------------
    // Split body: left grouped feed (44%) | right Quick Look stage (56%)
    // ------------------------------------------------------------------
    Item {
      width: parent.width
      height: parent.height - card.headerHeight - card.footerHeight

      Row {
        anchors.fill: parent
        spacing: 0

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
            layer.enabled: scrollMask.active
            layer.effect: MultiEffect {
              maskEnabled: true
              maskSource: scrollMask
              maskThresholdMin: 0.5
              maskSpreadAtMin: 1.0
            }
            model: card.controller.displayRows
            clip: true
            spacing: Style.space(2)
            boundsBehavior: Flickable.StopAtBounds

            WheelHandler {
              acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
              target: null
              onWheel: function(event) { Util.wheelScroll(resultList, event, card.rowHeight * 3) }
            }

            section.property: "section"
            section.criteria: ViewSection.FullString
            section.delegate: Item {
              required property string section
              width: ListView.view ? ListView.view.width : 0
              height: section.length > 0 ? Math.max(Style.space(28), Style.font.bodySmall + Style.space(16)) : 0
              visible: section.length > 0

              UiText {
                anchors.left: parent.left
                anchors.leftMargin: Style.space(10)
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Style.space(5)
                text: section
                color: card.foreground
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

              readonly property var item: modelData || ({})
              readonly property bool hasCursor: card.controller.cursorActive && row.index === card.controller.selectedIndex
              readonly property string svgUrl: card.controller.agentIconUrl(item.kind, row.hasCursor)
              readonly property bool usesSvg: svgUrl.length > 0
              readonly property bool isLive: Boolean(item.liveStatus && String(item.liveStatus).length > 0)
              readonly property string ageText: card.controller.formatAge(Number(item.ts_sec || 0), false)

              width: ListView.view ? ListView.view.width : 0
              height: card.rowHeight
              radius: Math.min(card.cornerRadius, Style.space(8))
              color: row.hasCursor ? card.selectedBackground : "transparent"
              fillGradient: row.hasCursor ? Commons.Color.menu.selectedBackgroundGradient : null
              borderSpec: row.hasCursor ? card.selectedBorderSpec : Border.none()

              CornerRectangle {
                id: iconTile
                width: Style.space(30)
                height: Style.space(30)
                radius: Math.min(card.cornerRadius, Style.space(7))
                anchors.left: parent.left
                anchors.leftMargin: card.rowReservedBorderLeft + Style.space(9)
                anchors.verticalCenter: parent.verticalCenter
                color: row.hasCursor
                  ? Util.alpha(card.selectedText, card.isLight ? 0.18 : 0.14)
                  : card.tileFillIdle

                Image {
                  visible: row.usesSvg
                  anchors.centerIn: parent
                  width: Style.space(16)
                  height: Style.space(16)
                  sourceSize.width: Math.ceil(width * Screen.devicePixelRatio)
                  sourceSize.height: Math.ceil(height * Screen.devicePixelRatio)
                  source: row.svgUrl
                  fillMode: Image.PreserveAspectFit
                  asynchronous: true
                  cache: true
                  smooth: true
                  opacity: row.hasCursor ? 1.0 : 0.88
                }

                OpticalGlyph {
                  visible: !row.usesSvg
                  anchors.centerIn: parent
                  width: Style.space(16)
                  height: Style.space(16)
                  text: card.controller.rowGlyph(row.item)
                  fontFamily: card.monoFont
                  fontSize: Style.font.icon
                  paintedSize: Style.font.icon
                  color: row.hasCursor ? card.selectedText : Util.alpha(card.foreground, 0.76)
                }
              }

              Column {
                anchors.left: iconTile.right
                anchors.leftMargin: Style.space(11)
                anchors.right: parent.right
                anchors.rightMargin: card.rowReservedBorderRight + Style.space(10)
                anchors.verticalCenter: parent.verticalCenter
                spacing: Style.space(2)

                UiText {
                  width: parent.width
                  text: String(row.item.displayTitle || "")
                  color: row.hasCursor ? card.selectedText : card.foreground
                  font.pixelSize: Style.font.title
                  font.weight: Font.Medium
                  elide: card.rtl ? Text.ElideLeft : Text.ElideRight
                }

                Item {
                  width: parent.width
                  height: Math.max(subLabel.implicitHeight, rowLiveBadge.implicitHeight)

                  UiText {
                    id: subLabel
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.right: rowLiveBadge.visible
                      ? rowLiveBadge.left
                      : (ageLabel.visible ? ageLabel.left : parent.right)
                    anchors.rightMargin: (rowLiveBadge.visible || ageLabel.visible) ? Style.space(8) : 0
                    text: String(row.item.displaySubtitle || "")
                    color: card.foreground
                    opacity: row.hasCursor ? (card.isLight ? 0.78 : 0.70) : card.mutedOpacity
                    font.pixelSize: Style.font.bodySmall
                    elide: row.item.kind === "file" ? Text.ElideLeft : Text.ElideMiddle
                  }

                  LiveBadge {
                    id: rowLiveBadge
                    visible: row.isLive
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    status: String(row.item.liveStatus || "")
                    label: String(row.item.liveLabel || "")
                    compact: true
                  }

                  UiText {
                    id: ageLabel
                    visible: !row.isLive && row.ageText.length > 0
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.ageText
                    color: card.foreground
                    opacity: row.hasCursor ? (card.isLight ? 0.68 : 0.58) : card.subtleOpacity
                    font.pixelSize: Style.font.bodySmall
                  }
                }
              }

              MouseArea {
                id: rowMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: card.controller.selectFromPointer(row.index, row, { x: rowMouse.mouseX, y: rowMouse.mouseY })
                onPositionChanged: function(mouse) { card.controller.selectFromPointer(row.index, row, mouse) }
                onClicked: {
                  card.controller.dismissPopovers()
                  card.controller.selectFromClick(row.index)
                  filterInput.forceActiveFocus()
                }
                onDoubleClicked: {
                  card.controller.dismissPopovers()
                  card.controller.selectFromClick(row.index)
                  card.controller.activateHit(row.item)
                }
              }
            }
          }

          Rectangle {
            id: scrollMask
            readonly property bool active: !!Commons.Color.menu.backgroundGradient && resultList.contentHeight > resultList.height
            readonly property real fade: height > 0 ? topFade.height / height : 0
            anchors.fill: resultList
            visible: false
            layer.enabled: active
            gradient: Gradient {
              GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 1 - topFade.opacity) }
              GradientStop { position: scrollMask.fade; color: "white" }
              GradientStop { position: 1 - scrollMask.fade; color: "white" }
              GradientStop { position: 1; color: Qt.rgba(1, 1, 1, 1 - bottomFade.opacity) }
            }
          }

          Rectangle {
            id: topFade
            anchors.left: resultList.left
            anchors.right: resultList.right
            anchors.top: resultList.top
            height: Math.min(Style.space(24), resultList.height / 2)
            visible: opacity > 0 && !scrollMask.active
            opacity: resultList.contentHeight > resultList.height
              ? Math.max(0, Math.min(1, (resultList.contentY - resultList.originY) / height))
              : 0
            gradient: Gradient {
              GradientStop { position: 0; color: card.background }
              GradientStop { position: 1; color: Util.alpha(card.background, 0) }
            }
          }

          Rectangle {
            id: bottomFade
            anchors.left: resultList.left
            anchors.right: resultList.right
            anchors.bottom: resultList.bottom
            height: Math.min(Style.space(24), resultList.height / 2)
            visible: opacity > 0 && !scrollMask.active
            opacity: resultList.contentHeight > resultList.height
              ? Math.max(0, Math.min(1, (resultList.originY + resultList.contentHeight - resultList.height - resultList.contentY) / height))
              : 0
            gradient: Gradient {
              GradientStop { position: 0; color: Util.alpha(card.background, 0) }
              GradientStop { position: 1; color: card.background }
            }
          }
        }

        // Right pane: Quick Look preview stage
        Item {
          id: previewPane
          width: parent.width - leftPane.width
          height: parent.height
          clip: true

          Rectangle {
            visible: card.controller.displayRows.length > 0
            anchors.fill: parent
            color: card.subtleTint
          }

          Rectangle {
            visible: card.controller.displayRows.length > 0
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: Style.normalBorderWidth
            color: card.hairlineColor
          }

          Item {
            id: previewIdentity
            visible: card.controller.currentHit !== null
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            height: Math.max(Style.space(70), Style.font.title + Style.font.bodySmall + Style.space(42))

            CornerRectangle {
              id: previewIconTile
              width: Style.space(36)
              height: Style.space(36)
              radius: Math.min(card.cornerRadius, Style.space(8))
              anchors.left: parent.left
              anchors.leftMargin: Style.space(22)
              anchors.verticalCenter: parent.verticalCenter
              color: card.tileFillIdle

              readonly property string url: card.controller.currentHit
                ? card.controller.agentIconUrl(card.controller.currentHit.kind, false)
                : ""

              Image {
                visible: previewIconTile.url.length > 0
                anchors.centerIn: parent
                width: Style.space(20)
                height: Style.space(20)
                sourceSize.width: Math.ceil(width * Screen.devicePixelRatio)
                sourceSize.height: Math.ceil(height * Screen.devicePixelRatio)
                source: previewIconTile.url
                fillMode: Image.PreserveAspectFit
                asynchronous: true
                cache: true
                smooth: true
              }

              OpticalGlyph {
                visible: previewIconTile.url.length === 0
                anchors.centerIn: parent
                width: Style.space(20)
                height: Style.space(20)
                text: card.controller.rowGlyph(card.controller.currentHit)
                fontFamily: card.monoFont
                fontSize: Style.font.iconLarge
                paintedSize: Style.font.iconLarge
                color: card.selectedText
                opacity: 0.88
              }
            }

            LiveBadge {
              id: previewLiveBadge
              visible: Boolean(card.controller.currentHit && card.controller.currentHit.liveStatus)
              anchors.right: parent.right
              anchors.rightMargin: Style.space(22)
              anchors.verticalCenter: parent.verticalCenter
              status: card.controller.currentHit ? String(card.controller.currentHit.liveStatus || "") : ""
              label: card.controller.currentHit ? String(card.controller.currentHit.liveLabel || "") : ""
              compact: false
            }

            Column {
              anchors.left: previewIconTile.right
              anchors.leftMargin: Style.space(13)
              anchors.right: previewLiveBadge.visible ? previewLiveBadge.left : parent.right
              anchors.rightMargin: previewLiveBadge.visible ? Style.space(12) : Style.space(22)
              anchors.verticalCenter: parent.verticalCenter
              spacing: Style.space(2)

              UiText {
                width: parent.width
                text: card.controller.previewPrimaryTitle(card.controller.currentHit)
                color: card.foreground
                font.pixelSize: Style.font.title
                font.weight: Font.DemiBold
                elide: Text.ElideMiddle
              }

              UiText {
                width: parent.width
                text: card.controller.previewSecondaryMeta(card.controller.currentHit)
                color: card.foreground
                opacity: card.mutedOpacity
                font.pixelSize: Style.font.bodySmall
                elide: Text.ElideMiddle
              }
            }

            Rectangle {
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.leftMargin: Style.space(22)
              anchors.rightMargin: Style.space(22)
              anchors.bottom: parent.bottom
              height: Style.normalBorderWidth
              color: card.hairlineColor
            }
          }

          Item {
            id: previewStage
            visible: card.controller.currentHit !== null
              && !card.controller.currentIsImage
              && !card.controller.currentIsDir
              && !card.controller.livePaneLoading
              && !(card.controller.currentIsFile && card.controller.previewFileStatus !== "ready")
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: previewIdentity.bottom
            anchors.bottom: parent.bottom
            anchors.leftMargin: Style.space(22)
            anchors.rightMargin: Style.space(22)
            anchors.topMargin: Style.space(16)
            anchors.bottomMargin: Style.space(12)
            clip: true

            Flickable {
              id: previewFlick
              anchors.fill: parent
              clip: true
              boundsBehavior: Flickable.StopAtBounds
              contentWidth: width
              contentHeight: card.controller.previewUsesCodeStyle ? codeColumn.implicitHeight : proseBody.implicitHeight

              WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                target: null
                onWheel: function(event) { Util.wheelScroll(previewFlick, event, Style.space(64)) }
              }

              UiText {
                id: proseBody
                visible: !card.controller.previewUsesCodeStyle
                width: previewFlick.width
                text: card.controller.currentHit ? String(card.controller.currentHit.snippet || "") : ""
                color: card.foreground
                opacity: 0.92
                font.pixelSize: Style.font.subtitle
                font.weight: Font.Normal
                lineHeight: 1.56
                wrapMode: Text.Wrap
                onTextChanged: previewFlick.contentY = 0
              }

              Column {
                id: codeColumn
                visible: card.controller.previewUsesCodeStyle
                width: previewFlick.width
                spacing: Style.space(8)

                CornerRectangle {
                  width: parent.width
                  implicitHeight: codeBody.implicitHeight + Style.space(24)
                  height: implicitHeight
                  radius: Math.min(card.cornerRadius, Style.space(6))
                  color: card.codeWellFill
                  border.width: Style.normalBorderWidth
                  border.color: card.codeWellBorder

                  MonoText {
                    id: codeBody
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: Style.space(12)
                    text: card.controller.currentHasLivePane
                      ? card.controller.livePaneText
                      : (card.controller.currentHit
                        ? (card.controller.currentIsFile ? card.controller.previewFileText : String(card.controller.currentHit.snippet || ""))
                        : "")
                    color: card.foreground
                    opacity: 0.90
                    font.pixelSize: Style.font.body
                    lineHeight: 1.48
                    wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                    onTextChanged: previewFlick.contentY = 0
                  }
                }

                UiText {
                  visible: card.controller.currentIsFile && card.controller.previewFileTruncated
                  text: card.strings.t("preview.truncated")
                  color: card.foreground
                  opacity: card.subtleOpacity
                  font.pixelSize: Style.font.caption
                }
              }
            }

            Rectangle {
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.bottom: parent.bottom
              height: Style.space(26)
              visible: opacity > 0
              opacity: previewFlick.contentHeight > previewFlick.height
                ? Math.max(0, Math.min(1, (previewFlick.contentHeight - previewFlick.height - previewFlick.contentY) / height))
                : 0
              gradient: Gradient {
                GradientStop { position: 0; color: Util.alpha(card.previewSurfaceColor, 0) }
                GradientStop { position: 1; color: card.previewSurfaceColor }
              }
            }
          }

          SizedImage {
            visible: card.controller.currentHit !== null && card.controller.currentIsImage
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: previewIdentity.bottom
            anchors.bottom: parent.bottom
            anchors.leftMargin: Style.space(22)
            anchors.rightMargin: Style.space(22)
            anchors.topMargin: Style.space(16)
            anchors.bottomMargin: Style.space(16)
            url: card.controller.currentIsImage ? Util.fileUrl(card.controller.currentTarget.path) : ""
            verticalAlignment: Image.AlignTop
            asynchronous: true
            smooth: true
          }

          Column {
            visible: card.controller.currentHit !== null && (card.controller.currentIsDir
              || card.controller.livePaneLoading
              || (card.controller.currentIsFile && card.controller.previewFileStatus !== "ready"))
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: Style.space(28)
            anchors.rightMargin: Style.space(28)
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: Style.space(12)
            spacing: Style.space(10)

            OpticalGlyph {
              width: Style.space(34)
              height: Style.space(34)
              anchors.horizontalCenter: parent.horizontalCenter
              text: card.controller.livePaneLoading ? "󰆍" : (card.controller.currentIsDir ? "󰉋" : "󰈔")
              fontFamily: card.monoFont
              fontSize: Style.font.displayLarge
              paintedSize: Style.font.displayLarge
              color: card.selectedText
              opacity: 0.65
            }

            MonoText {
              visible: !card.controller.livePaneLoading && (!card.controller.currentIsFile || card.controller.previewFileStatus !== "loading")
              width: parent.width
              horizontalAlignment: Text.AlignHCenter
              text: card.controller.currentHit ? card.controller.displayPath(card.controller.currentTarget.path) : ""
              color: card.foreground
              opacity: 0.74
              font.pixelSize: Style.font.body
              elide: Text.ElideMiddle
            }

            UiText {
              width: parent.width
              horizontalAlignment: Text.AlignHCenter
              text: card.controller.livePaneLoading
                ? card.strings.t("preview.loading")
                : (card.controller.currentIsDir
                  ? card.strings.t("preview.directory")
                  : ((card.controller.previewFileStatus === "loading" || card.controller.previewFileStatus === "") ? card.strings.t("preview.loading")
                    : (card.controller.previewFileStatus === "binary" ? card.strings.t("preview.binary")
                      : (card.controller.previewFileStatus === "empty" ? card.strings.t("preview.emptyFile")
                        : card.strings.t("preview.unreadable")))))
              color: card.foreground
              opacity: card.mutedOpacity
              font.pixelSize: Style.font.body
            }
          }
        }
      }

      Column {
        anchors.centerIn: parent
        width: parent.width - Style.space(64)
        spacing: Style.space(10)
        visible: card.controller.displayRows.length === 0

        OpticalGlyph {
          width: Style.space(32)
          height: Style.space(32)
          anchors.horizontalCenter: parent.horizontalCenter
          text: card.controller.serverError ? "󰅙" : (card.controller.activeKind === "live" ? "󰚩" : "󰍉")
          fontFamily: card.monoFont
          fontSize: Style.font.displayLarge
          paintedSize: Style.font.displayLarge
          color: card.controller.serverError ? Commons.Color.urgent : card.selectedText
          opacity: 0.78
        }

        UiText {
          width: parent.width
          horizontalAlignment: Text.AlignHCenter
          text: card.controller.serverError
            ? card.strings.t("status.error")
            : (!card.controller.hasLoaded
              ? card.strings.t("status.searching")
              : (card.controller.filterText
                ? card.strings.t("status.empty").arg(card.controller.filterText)
                : (card.controller.activeKind === "live"
                  ? card.strings.t("status.emptyLive")
                  : card.strings.t("status.emptyDefault"))))
          color: card.foreground
          opacity: 0.68
          font.pixelSize: Style.font.title
          elide: card.rtl ? Text.ElideLeft : Text.ElideRight
        }

        PreviewAction {
          visible: card.controller.serverError
          anchors.horizontalCenter: parent.horizontalCenter
          iconText: "󰑓"
          text: card.strings.t("action.retry")
          onClicked: card.controller.retryServer()
        }
      }
    }

    // ------------------------------------------------------------------
    // Full-width Action Bar with tactile keycaps
    // ------------------------------------------------------------------
    Item {
      id: actionBar
      width: parent.width
      height: card.footerHeight

      Rectangle {
        anchors.fill: parent
        color: Util.alpha(card.foreground, card.isLight ? 0.025 : 0.015)
      }

      Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: Style.normalBorderWidth
        color: card.hairlineColor
      }

      Row {
        anchors.left: parent.left
        anchors.leftMargin: Style.space(18)
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.space(14)

        Item {
          visible: !card.compactFooter
          anchors.verticalCenter: parent.verticalCenter
          implicitWidth: tabCueRow.implicitWidth
          implicitHeight: tabCueRow.implicitHeight
          width: implicitWidth
          height: implicitHeight

          Row {
            id: tabCueRow
            spacing: Style.space(6)

            Keycap {
              anchors.verticalCenter: parent.verticalCenter
              label: "Tab"
              accented: card.controller.tabSuggestionKind.length > 0
            }

            UiText {
              anchors.verticalCenter: parent.verticalCenter
              text: card.controller.tabSuggestionKind
                ? card.strings.t("scope.tabSuggest").arg(card.controller.scopeDisplayName(card.controller.tabSuggestionKind))
                : card.controller.nextScopeLabel
              color: card.controller.tabSuggestionKind ? card.selectedText : card.foreground
              opacity: tabCueMouse.containsMouse ? 0.90 : card.mutedOpacity
              font.pixelSize: Style.font.bodySmall
            }
          }

          MouseArea {
            id: tabCueMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
              if (!card.controller.acceptTabSuggestion()) card.controller.cycleScope(1)
              filterInput.forceActiveFocus()
            }
          }
        }

        Item {
          visible: !card.compactFooter && card.controller.activeKind !== "all"
          anchors.verticalCenter: parent.verticalCenter
          implicitWidth: clearCueRow.implicitWidth
          implicitHeight: clearCueRow.implicitHeight
          width: implicitWidth
          height: implicitHeight

          Row {
            id: clearCueRow
            spacing: Style.space(6)

            Keycap {
              anchors.verticalCenter: parent.verticalCenter
              label: "⌫"
            }

            UiText {
              anchors.verticalCenter: parent.verticalCenter
              text: card.strings.t("scope.clearHint")
              color: card.foreground
              opacity: clearCueMouse.containsMouse ? 0.88 : card.mutedOpacity
              font.pixelSize: Style.font.bodySmall
            }
          }

          MouseArea {
            id: clearCueMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
              card.controller.setKind("all")
              filterInput.forceActiveFocus()
            }
          }
        }

        Item {
          anchors.verticalCenter: parent.verticalCenter
          implicitWidth: scopesCueRow.implicitWidth
          implicitHeight: scopesCueRow.implicitHeight
          width: implicitWidth
          height: implicitHeight

          Row {
            id: scopesCueRow
            spacing: Style.space(6)

            Keycap {
              anchors.verticalCenter: parent.verticalCenter
              label: "⌃P"
              accented: card.controller.scopeMenuOpen
            }

            UiText {
              visible: !card.compactFooter
              anchors.verticalCenter: parent.verticalCenter
              text: card.strings.t("scope.scopesHint")
              color: card.controller.scopeMenuOpen ? card.selectedText : card.foreground
              opacity: (card.controller.scopeMenuOpen || scopesCueMouse.containsMouse) ? 0.88 : card.mutedOpacity
              font.pixelSize: Style.font.bodySmall
            }
          }

          MouseArea {
            id: scopesCueMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
              card.controller.toggleScopeMenu()
              filterInput.forceActiveFocus()
            }
          }
        }
      }

      Row {
        visible: card.controller.currentHit !== null
        anchors.right: parent.right
        anchors.rightMargin: Style.space(14)
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.space(10)

        PrimaryAction {
          anchors.verticalCenter: parent.verticalCenter
          text: card.controller.primaryActionLabel(card.controller.currentHit)
          keyHint: "↵"
          onClicked: card.controller.activateHit(card.controller.currentHit)
        }

        Rectangle {
          anchors.verticalCenter: parent.verticalCenter
          width: Style.normalBorderWidth
          height: Style.space(16)
          color: card.hairlineColor
        }

        CornerRectangle {
          id: actionsBtn
          anchors.verticalCenter: parent.verticalCenter
          height: Math.max(Style.space(28), Style.font.body + Style.space(12))
          width: actionsBtnRow.implicitWidth + Style.space(14)
          radius: Math.min(card.cornerRadius, Style.space(6))
          color: (actionsBtnMouse.containsMouse || card.controller.actionsMenuOpen)
            ? Style.hoverFillFor(card.foreground, card.selectedText)
            : "transparent"
          border.width: card.controller.actionsMenuOpen ? Style.normalBorderWidth : 0
          border.color: Util.alpha(card.selectedText, 0.35)

          Row {
            id: actionsBtnRow
            anchors.centerIn: parent
            spacing: Style.space(6)

            UiText {
              anchors.verticalCenter: parent.verticalCenter
              text: card.strings.t("action.actions")
              color: card.controller.actionsMenuOpen ? card.selectedText : card.foreground
              opacity: card.controller.actionsMenuOpen ? 1.0 : (card.isLight ? 0.78 : 0.74)
              font.pixelSize: Style.font.body
              font.weight: Font.Medium
            }

            Keycap {
              anchors.verticalCenter: parent.verticalCenter
              label: "⌃K"
              accented: card.controller.actionsMenuOpen
            }
          }

          MouseArea {
            id: actionsBtnMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
              card.controller.toggleActionsMenu()
              filterInput.forceActiveFocus()
            }
          }
        }
      }
    }
  }

  ScopePopover {
    card: card
    controller: card.controller
    strings: card.strings
    focusTarget: filterInput
    anchors.top: parent.top
    anchors.topMargin: card.contentTopInset + card.headerHeight + Style.space(6)
    anchors.right: parent.right
    anchors.rightMargin: card.contentRightInset + Style.space(14)
  }

  ActionsPopover {
    card: card
    controller: card.controller
    focusTarget: filterInput
    anchors.bottom: parent.bottom
    anchors.bottomMargin: card.contentBottomInset + card.footerHeight + Style.space(6)
    anchors.right: parent.right
    anchors.rightMargin: card.contentRightInset + Style.space(14)
  }
}
