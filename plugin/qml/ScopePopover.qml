import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Scrollable floating Scope Picker popover (Ctrl+P or header scope trigger).
// Groups the 5 primary scopes (Ctrl+1..5) at the top, separated by a clean section header
// from all auto-discovered Omarchy agent harnesses and their colon prefixes.
BorderSurface {
  id: popover

  required property var card
  required property var controller
  required property var strings
  required property var focusTarget

  readonly property int maxBodyHeight: Math.max(Style.space(180), card.height - card.headerHeight - Style.space(64))
  readonly property int desiredHeight: titleLabel.implicitHeight + Style.space(22) + Math.min(maxBodyHeight, listCol.implicitHeight)

  visible: controller.scopeMenuOpen
  z: 40
  width: Style.space(296)
  height: desiredHeight
  shadowSection: "menu"
  radius: Math.min(card.cornerRadius, Style.space(8))
  color: card.popoverSurface
  borderSpec: Border.flat(Util.alpha(card.foreground, card.isLight ? 0.18 : 0.16), Math.max(1, Style.normalBorderWidth))
  padding: 0

  MouseArea { anchors.fill: parent; onClicked: {} }

  Connections {
    target: popover.controller
    function onPopoverScopeKindChanged() {
      if (!popover.controller.scopeMenuOpen) return
      const idx = popover.controller.findScopeIndex(popover.controller.popoverScopeKind)
      if (idx < 0 || idx >= scopeRep.count) return
      const item = scopeRep.itemAt(idx)
      if (!item) return
      const y0 = item.y
      const y1 = item.y + item.height
      if (y0 < scopeFlick.contentY) scopeFlick.contentY = y0
      else if (y1 > scopeFlick.contentY + scopeFlick.height) {
        scopeFlick.contentY = Math.min(Math.max(0, scopeFlick.contentHeight - scopeFlick.height), y1 - scopeFlick.height)
      }
    }
  }

  Column {
    anchors.fill: parent
    anchors.margins: Style.space(7)
    spacing: Style.space(2)

    Text {
      id: titleLabel
      textFormat: Text.PlainText
      leftPadding: Style.space(9)
      topPadding: Style.space(4)
      bottomPadding: Style.space(5)
      text: popover.strings.t("scope.pickerTitle")
      color: popover.card.foreground
      opacity: popover.card.subtleOpacity
      font.family: popover.card.uiFont
      font.pixelSize: Style.font.caption
      font.weight: Font.DemiBold
      font.letterSpacing: 0.4
    }

    Flickable {
      id: scopeFlick
      width: parent.width
      height: Math.min(popover.maxBodyHeight, listCol.implicitHeight)
      contentWidth: width
      contentHeight: listCol.implicitHeight
      clip: true
      boundsBehavior: Flickable.StopAtBounds

      WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        target: null
        onWheel: function(event) { Util.wheelScroll(scopeFlick, event, Style.space(72)) }
      }

      Column {
        id: listCol
        width: scopeFlick.width
        spacing: Style.space(2)

        Repeater {
          id: scopeRep
          model: popover.controller.scopeMenuItems

          delegate: Item {
            id: sWrap
            required property int index
            required property var modelData
            readonly property bool hasDivider: Boolean(modelData.dividerBefore)
            readonly property int rowH: Math.max(Style.space(34), Style.font.body + Style.space(18))
            readonly property int dividerH: hasDivider ? (Style.space(12) + harnessHeader.implicitHeight + Style.space(6)) : 0
            readonly property bool hot: String(modelData.kind) === popover.controller.popoverScopeKind
            readonly property bool current: String(modelData.kind) === popover.controller.activeKind
            readonly property string svgUrl: popover.controller.scopeIconUrl(modelData.kind, popover.card.isLight)
            readonly property int liveTotal: (popover.controller.liveCounts && popover.controller.liveCounts.total)
              ? popover.controller.liveCounts.total
              : 0

            width: listCol.width
            height: dividerH + rowH

            Rectangle {
              visible: sWrap.hasDivider
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.leftMargin: Style.space(6)
              anchors.rightMargin: Style.space(6)
              anchors.top: parent.top
              anchors.topMargin: Style.space(5)
              height: Style.normalBorderWidth
              color: popover.card.hairlineColor
            }

            Text {
              id: harnessHeader
              visible: sWrap.hasDivider
              textFormat: Text.PlainText
              anchors.left: parent.left
              anchors.leftMargin: Style.space(9)
              anchors.top: parent.top
              anchors.topMargin: Style.space(11)
              text: popover.strings.t("scope.harnessesTitle")
              color: popover.card.foreground
              opacity: popover.card.subtleOpacity
              font.family: popover.card.uiFont
              font.pixelSize: Style.font.caption
              font.weight: Font.DemiBold
              font.letterSpacing: 0.4
            }

            BorderSurface {
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.bottom: parent.bottom
              height: sWrap.rowH
              radius: Math.min(popover.card.cornerRadius, Style.space(6))
              color: sWrap.hot ? popover.card.selectedBackground : "transparent"
              borderSpec: sWrap.hot ? popover.card.selectedBorderSpec : Border.none()

              Row {
                anchors.left: parent.left
                anchors.leftMargin: Style.space(9)
                anchors.verticalCenter: parent.verticalCenter
                spacing: Style.space(9)

                Item {
                  width: Style.space(16)
                  height: Style.space(16)
                  anchors.verticalCenter: parent.verticalCenter

                  Rectangle {
                    visible: sWrap.modelData.kind === "live"
                    anchors.centerIn: parent
                    width: Style.space(8)
                    height: Style.space(8)
                    radius: Style.space(4)
                    color: (popover.controller.liveCounts && popover.controller.liveCounts.waiting > 0)
                      ? Commons.Color.urgent
                      : (sWrap.liveTotal > 0 ? popover.card.selectedText : Util.alpha(popover.card.foreground, 0.42))
                  }

                  Image {
                    visible: sWrap.svgUrl.length > 0
                    anchors.fill: parent
                    sourceSize.width: Math.ceil(width * Screen.devicePixelRatio)
                    sourceSize.height: Math.ceil(height * Screen.devicePixelRatio)
                    source: sWrap.svgUrl
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    cache: true
                    smooth: true
                  }

                  OpticalGlyph {
                    visible: sWrap.svgUrl.length === 0 && sWrap.modelData.kind !== "live"
                    anchors.fill: parent
                    text: popover.controller.scopeGlyph(sWrap.modelData.kind)
                    fontFamily: popover.card.monoFont
                    fontSize: Style.font.icon
                    paintedSize: Style.font.iconSmall
                    color: sWrap.hot || sWrap.current ? popover.card.selectedText : Util.alpha(popover.card.foreground, 0.72)
                  }
                }

                Text {
                  textFormat: Text.PlainText
                  anchors.verticalCenter: parent.verticalCenter
                  text: popover.controller.scopeDisplayName(sWrap.modelData.kind)
                  color: sWrap.hot ? popover.card.selectedText : popover.card.foreground
                  font.family: popover.card.uiFont
                  font.pixelSize: Style.font.body
                  font.weight: (sWrap.hot || sWrap.current) ? Font.DemiBold : Font.Normal
                }

                Text {
                  textFormat: Text.PlainText
                  visible: sWrap.modelData.kind === "live" && sWrap.liveTotal > 0
                  anchors.verticalCenter: parent.verticalCenter
                  text: Commons.I18n.formatNumber(sWrap.liveTotal)
                  color: sWrap.hot ? popover.card.selectedText : popover.card.foreground
                  opacity: sWrap.hot ? 0.85 : popover.card.subtleOpacity
                  font.family: popover.card.uiFont
                  font.pixelSize: Style.font.caption
                  font.weight: Font.Medium
                }

                OpticalGlyph {
                  visible: sWrap.current
                  anchors.verticalCenter: parent.verticalCenter
                  width: Style.space(12)
                  height: Style.space(12)
                  text: "󰄬"
                  fontFamily: popover.card.monoFont
                  fontSize: Style.font.iconSmall
                  paintedSize: Style.font.iconSmall
                  color: popover.card.selectedText
                }
              }

              Row {
                anchors.right: parent.right
                anchors.rightMargin: Style.space(9)
                anchors.verticalCenter: parent.verticalCenter
                spacing: Style.space(8)

                Text {
                  textFormat: Text.PlainText
                  visible: Boolean(sWrap.modelData.prefix)
                  anchors.verticalCenter: parent.verticalCenter
                  text: String(sWrap.modelData.prefix || "")
                  color: sWrap.hot ? popover.card.selectedText : popover.card.foreground
                  opacity: sWrap.hot ? 0.85 : popover.card.subtleOpacity
                  font.family: popover.card.monoFont
                  font.pixelSize: Style.font.caption
                }

                Item {
                  visible: Boolean(sWrap.modelData.shortcut)
                  width: Style.space(26)
                  height: Math.max(Style.space(20), Style.font.caption + Style.space(8))
                  anchors.verticalCenter: parent.verticalCenter

                  CornerRectangle {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    implicitWidth: Math.max(Style.space(20), skTxt.implicitWidth + Style.space(10))
                    implicitHeight: Math.max(Style.space(20), Style.font.caption + Style.space(8))
                    width: implicitWidth
                    height: implicitHeight
                    radius: Math.min(popover.card.cornerRadius, Style.space(4))
                    color: sWrap.hot
                      ? Util.alpha(popover.card.selectedText, popover.card.isLight ? 0.18 : 0.16)
                      : popover.card.keycapFill
                    border.width: Style.normalBorderWidth
                    border.color: sWrap.hot
                      ? Util.alpha(popover.card.selectedText, popover.card.isLight ? 0.36 : 0.32)
                      : popover.card.keycapBorder

                    Text {
                      id: skTxt
                      textFormat: Text.PlainText
                      anchors.centerIn: parent
                      text: String(sWrap.modelData.shortcut || "")
                      color: sWrap.hot ? popover.card.selectedText : popover.card.foreground
                      opacity: sWrap.hot ? 0.95 : (popover.card.isLight ? 0.72 : 0.66)
                      font.family: popover.card.monoFont
                      font.pixelSize: Style.font.caption
                      font.weight: Font.Medium
                    }
                  }
                }
              }

              MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: popover.controller.popoverScopeKind = String(sWrap.modelData.kind)
                onClicked: {
                  popover.controller.selectScopeByKind(String(sWrap.modelData.kind))
                  popover.focusTarget.forceActiveFocus()
                }
              }
            }
          }
        }
      }
    }
  }
}
