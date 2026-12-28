import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// The scope picker (Ctrl+P) and actions menu (Ctrl+K).
BorderSurface {
  id: popover

  required property var card
  required property string menu
  required property var items
  property string title: ""
  property string groupTitle: ""
  readonly property var app: card.app
  readonly property int maxListHeight: Math.max(Style.space(180), card.height - card.headerHeight - Style.space(64))

  visible: app.menu === menu
  z: 40
  height: content.implicitHeight + Style.space(title ? 20 : 14)
  shadowSection: "menu"
  radius: Math.min(card.cornerRadius, Style.space(8))
  color: Qt.lighter(card.background, card.isLight ? 1.02 : 1.35)
  borderSpec: Border.flat(card.ink(0.18, 0.16), Math.max(1, Style.normalBorderWidth))
  padding: 0

  component Label: Text {
    textFormat: Text.PlainText
    color: popover.card.foreground
    font.family: popover.card.uiFont
    font.pixelSize: Style.font.body
  }

  component Heading: Label {
    opacity: popover.card.subtleOpacity
    font.pixelSize: Style.font.caption
    font.weight: Font.DemiBold
    font.letterSpacing: 0.4
  }

  MouseArea { anchors.fill: parent }

  Connections {
    target: popover.app
    enabled: popover.visible
    function onMenuItemIdChanged() {
      const row = rows.itemAt(popover.items.findIndex(i => i.id === popover.app.menuItemId))
      if (row) list.contentY = Math.max(row.y + row.height - list.height, Math.min(row.y, list.contentY))
    }
  }

  Column {
    id: content
    anchors.fill: parent
    anchors.margins: Style.space(7)
    spacing: Style.space(2)

    Heading {
      visible: text !== ""
      leftPadding: Style.space(9)
      topPadding: Style.space(4)
      bottomPadding: Style.space(5)
      text: popover.title
    }

    Flickable {
      id: list
      width: parent.width
      height: Math.min(popover.maxListHeight, contentHeight)
      implicitHeight: height
      contentHeight: column.implicitHeight
      clip: true
      boundsBehavior: Flickable.StopAtBounds

      WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        target: null
        onWheel: function(event) { Util.wheelScroll(list, event, Style.space(72)) }
      }

      Column {
        id: column
        width: list.width
        spacing: Style.space(2)

        Repeater {
          id: rows
          model: popover.items

          delegate: Item {
            id: row
            required property var modelData
            readonly property bool hot: modelData.id === popover.app.menuItemId
            readonly property bool current: modelData.id === popover.app.activeKind
            readonly property bool isLive: modelData.id === "live"
            readonly property int liveCount: isLive ? popover.app.liveItems.length : 0
            readonly property color textColor: hot ? popover.card.selectedText : popover.card.foreground
            readonly property int groupHeight: !modelData.startsGroup ? 0
              : popover.groupTitle ? Style.space(18) + groupHeading.implicitHeight : Style.space(9)

            width: column.width
            height: groupHeight + surface.height

            Rectangle {
              visible: row.groupHeight > 0
              x: Style.space(6)
              y: popover.groupTitle ? Style.space(5) : Style.space(4)
              width: parent.width - Style.space(12)
              height: Style.normalBorderWidth
              color: popover.card.hairlineColor
            }

            Heading {
              id: groupHeading
              visible: row.groupHeight > 0
              x: Style.space(9)
              y: Style.space(11)
              text: popover.groupTitle
            }

            BorderSurface {
              id: surface
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.bottom: parent.bottom
              height: Math.max(Style.space(34), Style.font.body + Style.space(18))
              radius: Math.min(popover.card.cornerRadius, Style.space(6))
              color: row.hot ? popover.card.selectedBackground : "transparent"
              borderSpec: row.hot ? popover.card.selectedBorderSpec : Border.none()

              Row {
                anchors.left: parent.left
                anchors.leftMargin: Style.space(9)
                anchors.verticalCenter: parent.verticalCenter
                spacing: Style.space(9)

                KindIcon {
                  anchors.verticalCenter: parent.verticalCenter
                  theme: popover.card
                  url: popover.app.agentIconUrl(row.modelData.id, popover.card.isLight)
                  glyph: row.isLive ? "" : row.modelData.glyph ?? "󰍉"
                  paintedSize: Style.font.iconSmall
                  color: row.hot || row.current ? popover.card.selectedText : Util.alpha(popover.card.foreground, 0.72)

                  Rectangle {
                    visible: row.isLive
                    anchors.centerIn: parent
                    width: Style.space(8)
                    height: width
                    radius: width / 2
                    color: popover.app.liveWaiting ? Commons.Color.urgent
                      : row.liveCount ? popover.card.selectedText : Util.alpha(popover.card.foreground, 0.42)
                  }
                }

                Label {
                  anchors.verticalCenter: parent.verticalCenter
                  text: row.modelData.label
                  color: row.textColor
                  font.weight: row.hot || row.current ? Font.DemiBold : Font.Normal
                }

                Label {
                  visible: row.liveCount > 0
                  anchors.verticalCenter: parent.verticalCenter
                  text: Commons.I18n.formatNumber(row.liveCount)
                  color: row.textColor
                  opacity: row.hot ? 0.85 : popover.card.subtleOpacity
                  font.pixelSize: Style.font.caption
                  font.weight: Font.Medium
                }

                KindIcon {
                  visible: row.current
                  anchors.verticalCenter: parent.verticalCenter
                  theme: popover.card
                  size: Style.space(12)
                  glyph: "󰄬"
                  fontSize: Style.font.iconSmall
                  color: popover.card.selectedText
                }
              }

              Label {
                visible: text !== ""
                anchors.right: parent.right
                anchors.rightMargin: Style.space(9) + (shortcut.visible ? Style.space(34) : 0)
                anchors.verticalCenter: parent.verticalCenter
                text: row.modelData.prefix ?? ""
                color: row.textColor
                opacity: row.hot ? 0.85 : popover.card.subtleOpacity
                font.family: popover.card.monoFont
                font.pixelSize: Style.font.caption
              }

              Keycap {
                id: shortcut
                visible: label !== ""
                anchors.right: parent.right
                anchors.rightMargin: Style.space(9)
                anchors.verticalCenter: parent.verticalCenter
                theme: popover.card
                label: row.modelData.shortcut ?? ""
                accented: row.hot
              }

              MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: popover.app.menuItemId = row.modelData.id
                onClicked: {
                  popover.app.chooseMenuItem(row.modelData.id)
                  popover.card.searchInput.forceActiveFocus()
                }
              }
            }
          }
        }
      }
    }
  }
}
