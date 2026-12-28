import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Keyboard-first filterable popover for the Scope Picker (Ctrl+P) and Actions Menu (Ctrl+K).
BorderSurface {
  id: popover

  required property var card
  required property string menu
  required property var items
  property string title: ""
  property string groupTitle: ""
  property string emptyText: ""
  readonly property var app: card.app
  readonly property bool isOpen: app.menu === menu
  readonly property int maxListHeight: Math.max(Style.space(180), card.height - card.headerHeight - Style.space(92))

  visible: opacity > 0
  opacity: isOpen ? 1 : 0
  scale: isOpen ? 1 : 0.97
  transformOrigin: menu === "actions" ? Item.BottomRight : Item.TopRight
  z: 40
  height: content.implicitHeight + Style.space(14)
  shadowSection: "menu"
  radius: Math.min(card.cornerRadius, Style.space(8))
  // Mix toward foreground rather than Qt.lighter so pure-black themes (#000000) still gain clear elevation.
  color: card.elevatedSurface
  borderSpec: Border.flat(card.ink(0.20, 0.18), Math.max(1, Style.normalBorderWidth))
  padding: 0

  Behavior on opacity {
    NumberAnimation { duration: Style.duration(popover.isOpen ? 120 : 80); easing.type: Easing.OutCubic }
  }
  Behavior on scale {
    NumberAnimation { duration: Style.duration(120); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut }
  }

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

  PointerMoveGate {
    id: menuPointerGate
    referenceItem: popover
  }

  MouseArea { anchors.fill: parent }

  Connections {
    target: popover.app
    enabled: popover.isOpen
    function onMenuItemIdChanged() {
      menuPointerGate.reset()
      const idx = popover.items.findIndex(i => i.id === popover.app.menuItemId)
      const row = idx >= 0 ? rows.itemAt(idx) : null
      if (row) list.contentY = Math.max(row.y + row.height - list.height, Math.min(row.y, list.contentY))
    }
    function onMenuChanged() {
      if (popover.isOpen) {
        menuPointerGate.reset()
        list.contentY = 0
      }
    }
  }

  Column {
    id: content
    anchors.fill: parent
    anchors.margins: Style.space(7)
    spacing: Style.space(4)

    // Filterable header strip: shows the menu title + live type-to-filter text.
    CornerRectangle {
      id: filterBar
      width: parent.width
      height: Math.max(Style.space(30), Style.font.body + Style.space(14))
      radius: Math.min(popover.card.cornerRadius, Style.space(6))
      color: popover.app.menuFilter ? popover.card.accent(0.10, 0.10) : popover.card.ink(0.05, 0.04)
      border.width: Style.normalBorderWidth
      border.color: popover.app.menuFilter ? popover.card.accent(0.32, 0.28) : popover.card.hairlineColor

      Row {
        anchors.left: parent.left
        anchors.right: filterBadge.visible ? filterBadge.left : parent.right
        anchors.leftMargin: Style.space(9)
        anchors.rightMargin: Style.space(8)
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.space(6)

        KindIcon {
          anchors.verticalCenter: parent.verticalCenter
          theme: popover.card
          size: Style.space(12)
          glyph: "󰍉"
          fontSize: Style.font.iconSmall
          color: popover.app.menuFilter ? popover.card.selectedText : popover.card.foreground
          glyphOpacity: popover.app.menuFilter ? 0.95 : popover.card.subtleOpacity
        }

        Label {
          anchors.verticalCenter: parent.verticalCenter
          text: popover.app.menuFilter !== ""
            ? popover.app.menuFilter
            : (popover.title || popover.card.strings.t("scope.filterPlaceholder"))
          color: popover.app.menuFilter !== "" ? popover.card.foreground : popover.card.foreground
          opacity: popover.app.menuFilter !== "" ? 0.96 : popover.card.mutedOpacity
          font.weight: popover.app.menuFilter !== "" ? Font.Medium : Font.DemiBold
          font.pixelSize: popover.app.menuFilter !== "" ? Style.font.body : Style.font.bodySmall
          elide: popover.card.elideEnd
        }

        Rectangle {
          visible: popover.isOpen && popover.app.menuFilter !== ""
          anchors.verticalCenter: parent.verticalCenter
          width: Math.max(1.5, Style.space(1.5))
          height: Style.font.body + Style.space(2)
          radius: width / 2
          color: popover.card.selectedText
        }
      }

      Label {
        id: filterBadge
        visible: popover.app.menuFilter === "" || popover.items.length > 0
        anchors.right: parent.right
        anchors.rightMargin: Style.space(9)
        anchors.verticalCenter: parent.verticalCenter
        text: popover.app.menuFilter !== ""
          ? Commons.I18n.formatNumber(popover.items.length)
          : popover.card.strings.t("scope.filterPlaceholder")
        opacity: popover.card.subtleOpacity
        font.pixelSize: Style.font.caption
      }
    }

    Item {
      width: parent.width
      height: popover.items.length > 0 ? list.height : emptyState.implicitHeight

      Flickable {
        id: list
        visible: popover.items.length > 0
        width: parent.width
        height: Math.min(popover.maxListHeight, contentHeight)
        contentHeight: column.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        WheelHandler {
          acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
          target: null
          onWheel: function(event) {
            menuPointerGate.reset()
            Util.wheelScroll(list, event, Style.space(72))
          }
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
              readonly property bool current: popover.menu === "scopes" && modelData.id === popover.app.activeKind
              readonly property bool isLive: modelData.id === "live"
              readonly property int liveCount: isLive ? popover.app.liveItems.length : (modelData.live || 0)
              readonly property color textColor: hot ? popover.card.selectedText : popover.card.foreground
              readonly property int groupHeight: !modelData.startsGroup ? 0
                : popover.groupTitle ? Style.space(18) + groupHeading.implicitHeight : Style.space(9)

              width: column.width
              height: groupHeight + surface.height

              Rectangle {
                visible: row.groupHeight > 0
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: Style.space(6)
                anchors.rightMargin: Style.space(6)
                y: popover.groupTitle ? Style.space(5) : Style.space(4)
                height: Style.normalBorderWidth
                color: popover.card.hairlineColor
              }

              Heading {
                id: groupHeading
                visible: row.groupHeight > 0 && popover.groupTitle !== ""
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: Style.space(9)
                anchors.rightMargin: Style.space(9)
                y: Style.space(11)
                horizontalAlignment: Commons.I18n.rightToLeft ? Text.AlignRight : Text.AlignLeft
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
                fillGradient: row.hot ? Commons.Color.menu.selectedBackgroundGradient : null
                borderSpec: row.hot ? popover.card.selectedBorderSpec : Border.none()

                Row {
                  id: leadingRow
                  anchors.left: parent.left
                  anchors.leftMargin: Style.space(9)
                  anchors.right: trailingRow.left
                  anchors.rightMargin: Style.space(8)
                  anchors.verticalCenter: parent.verticalCenter
                  spacing: Style.space(9)

                  KindIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    theme: popover.card
                    url: popover.app.agentIconUrl(row.modelData.id, row.hot ? popover.card.isSelectionLight : popover.card.isLight)
                    glyph: row.isLive ? "" : row.modelData.glyph ?? "󰍉"
                    paintedSize: Style.font.iconSmall
                    color: row.hot || row.current ? popover.card.selectedText : Util.alpha(popover.card.foreground, 0.80)

                    Rectangle {
                      visible: row.isLive
                      anchors.centerIn: parent
                      width: Style.space(8)
                      height: width
                      radius: width / 2
                      color: popover.app.liveWaiting ? Commons.Color.urgent
                        : row.liveCount ? popover.card.selectedText : Util.alpha(popover.card.foreground, popover.card.subtleOpacity)
                    }
                  }

                  Label {
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.modelData.label
                    color: row.textColor
                    font.weight: row.hot || row.current ? Font.DemiBold : Font.Normal
                    elide: popover.card.elideEnd
                  }

                  CornerRectangle {
                    visible: row.liveCount > 0
                    anchors.verticalCenter: parent.verticalCenter
                    width: countText.implicitWidth + Style.space(10)
                    height: Math.max(Style.space(16), countText.implicitHeight + Style.space(2))
                    radius: height / 2
                    color: row.isLive && popover.app.liveWaiting
                      ? Util.alpha(Commons.Color.urgent, 0.16)
                      : popover.card.accent(0.14, 0.14)

                    Label {
                      id: countText
                      anchors.centerIn: parent
                      text: Commons.I18n.formatNumber(row.liveCount)
                      color: row.isLive && popover.app.liveWaiting ? Commons.Color.urgent : popover.card.selectedText
                      font.pixelSize: Style.font.caption
                      font.weight: Font.DemiBold
                    }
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

                Row {
                  id: trailingRow
                  anchors.right: parent.right
                  anchors.rightMargin: Style.space(9)
                  anchors.verticalCenter: parent.verticalCenter
                  spacing: Style.space(7)

                  Label {
                    visible: text !== ""
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.modelData.prefix ?? ""
                    color: row.textColor
                    opacity: row.hot ? 0.88 : popover.card.subtleOpacity
                    font.family: popover.card.monoFont
                    font.pixelSize: Style.font.caption
                  }

                  Keycap {
                    id: shortcut
                    visible: label !== ""
                    anchors.verticalCenter: parent.verticalCenter
                    theme: popover.card
                    label: row.modelData.shortcut ?? ""
                    accented: row.hot
                    subtle: row.hot
                    compact: true
                  }
                }

                MouseArea {
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  function hover(point) {
                    if (menuPointerGate.moved(surface, point)) popover.app.menuItemId = row.modelData.id
                  }
                  onEntered: hover({ x: mouseX, y: mouseY })
                  onPositionChanged: function(mouse) { hover(mouse) }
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

      ScrollIndicator {
        theme: popover.card
        target: list
        anchors.top: list.top
        anchors.bottom: list.bottom
        anchors.right: list.right
        anchors.rightMargin: Style.space(1)
      }

      Rectangle {
        visible: popover.items.length > 0
        anchors.left: list.left
        anchors.right: list.right
        anchors.top: list.top
        height: Style.space(16)
        opacity: Math.max(0, Math.min(1, list.contentY / height))
        gradient: Gradient {
          GradientStop { position: 0; color: popover.color }
          GradientStop { position: 1; color: Util.alpha(popover.color, 0) }
        }
      }

      Rectangle {
        visible: popover.items.length > 0
        anchors.left: list.left
        anchors.right: list.right
        anchors.bottom: list.bottom
        height: Style.space(16)
        opacity: Math.max(0, Math.min(1, (list.contentHeight - list.height - list.contentY) / height))
        gradient: Gradient {
          GradientStop { position: 0; color: Util.alpha(popover.color, 0) }
          GradientStop { position: 1; color: popover.color }
        }
      }

      Item {
        id: emptyState
        visible: popover.items.length === 0
        width: parent.width
        implicitHeight: Style.space(56)

        Label {
          anchors.centerIn: parent
          text: popover.emptyText
          opacity: popover.card.mutedOpacity
          font.pixelSize: Style.font.bodySmall
        }
      }
    }
  }
}
